import 'dart:async';
import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:uuid/uuid.dart';

import '../data/chat_cercano_transport.dart';
import '../data/chat_local_repository.dart';
import '../models/chat_local.dart';
import 'chat_cercano.dart';

class ChatGrupoCercano extends ChangeNotifier {
  ChatGrupoCercano({
    required this.cuenta,
    required String parcelaPublicId,
    required Iterable<ContactoChat> integrantes,
    required this._repository,
    this._transport = const NearbyChatTransport(),
  }) : _etiqueta = _identificar(parcelaPublicId, cuenta.publicId),
       _integrantes = {
         for (final persona in integrantes)
           if (persona.publicId != cuenta.publicId)
             _identificar(parcelaPublicId, persona.publicId): persona,
       };

  final ContactoChat cuenta;
  final ChatLocalRepository _repository;
  final ChatGrupoCercanoTransport _transport;
  final String _etiqueta;
  final Map<String, ContactoChat> _integrantes;
  final _enlaces = <String, _ConexionIntegrante>{};

  StreamSubscription<Map<Object?, Object?>>? _suscripcion;
  Future<void> _eventosEnCurso = Future.value();
  String? _sesion;
  bool _deteniendo = false;
  bool _cerrado = false;
  String? aviso;
  bool requierePermisos = false;

  bool get activo => _sesion != null;
  int get conectados => _enlaces.values
      .where((enlace) => enlace.chat.estado == EstadoChatCercano.conectado)
      .length;
  ChatCercano? get porVerificar => _enlaces.values
      .map((enlace) => enlace.chat)
      .where((chat) => chat.estado == EstadoChatCercano.verificar)
      .firstOrNull;

  static String _identificar(String parcela, String cuenta) => sha256
      .convert(utf8.encode('agrovida-grupo-cercano-v1:$parcela:$cuenta'))
      .toString()
      .substring(0, 32);

  Future<void> iniciar() async {
    if (_cerrado || _deteniendo || activo || _integrantes.isEmpty) return;
    final sesion = _sesion = const Uuid().v4();
    aviso = null;
    requierePermisos = false;
    _suscripcion = _transport.eventos.listen((evento) {
      if (evento['sesion'] == sesion) {
        _encolar(() => _procesar(sesion, evento));
      }
    }, onError: (Object error) => unawaited(_fallo(sesion, error)));
    notifyListeners();
    try {
      await _transport.iniciarGrupo(
        sesion,
        _etiqueta,
        _integrantes.keys.toList(),
      );
    } on Exception catch (error) {
      await _fallo(sesion, error);
    }
  }

  void agregarPendientes(List<MensajeChat> mensajes) {
    _encolar(() async {
      if (_cerrado) return;
      for (final enlace in _enlaces.values) {
        enlace.chat.agregarPendientes(mensajes);
      }
      notifyListeners();
    });
  }

  void _encolar(Future<void> Function() accion) {
    _eventosEnCurso = _eventosEnCurso.then((_) async {
      try {
        await accion();
      } on Exception {
        if (_cerrado) return;
        aviso = 'No se pudo continuar el enlace con un integrante.';
        notifyListeners();
      }
    });
  }

  Future<void> _procesar(String sesion, Map<Object?, Object?> evento) async {
    if (_sesion != sesion) return;
    final endpoint = evento['endpoint'];
    if (endpoint is! String) {
      if (evento['tipo'] == 'error') {
        await detener(mensaje: evento['mensaje'] as String?);
      }
      return;
    }
    final enlace = _enlaces[endpoint];
    if (enlace != null) {
      enlace.transport.recibir(evento);
    } else if (evento['tipo'] == 'verificar') {
      await _abrirEnlace(sesion, endpoint, evento);
    }
  }

  Future<void> _abrirEnlace(
    String sesion,
    String endpoint,
    Map<Object?, Object?> evento,
  ) async {
    final contacto = _integrantes[evento['etiqueta']];
    if (contacto == null ||
        _enlaces.values.any((enlace) => enlace.chat.contacto == contacto)) {
      await _transport.cerrarEnlace(sesion, endpoint);
      return;
    }
    try {
      final historial = await _repository.listar(cuenta.publicId);
      if (_sesion != sesion) return;
      final transport = _TransporteIntegrante(_transport, sesion, endpoint);
      final chat = ChatCercano(
        cuenta: cuenta,
        contacto: contacto,
        historial:
            historial
                .where((item) => item.contacto.publicId == contacto.publicId)
                .firstOrNull
                ?.mensajes ??
            const [],
        repository: _repository,
        transport: transport,
      );
      void cambio() {
        if (chat.estado == EstadoChatCercano.inactivo) {
          aviso = chat.aviso;
          _encolar(() async {
            if (_enlaces[endpoint]?.chat != chat) return;
            await _cerrar(_enlaces.remove(endpoint)!);
          });
        }
        if (!_cerrado) notifyListeners();
      }

      _enlaces[endpoint] = _ConexionIntegrante(chat, transport, cambio);
      chat.addListener(cambio);
      await chat.iniciar();
      if (_sesion == sesion) transport.recibir(evento);
    } on Exception {
      await _transport.cerrarEnlace(sesion, endpoint);
      rethrow;
    }
  }

  Future<void> _fallo(String sesion, Object error) async {
    if (_sesion != sesion) return;
    requierePermisos = error is PlatformException && error.code == 'permisos';
    await detener(
      mensaje: switch (error) {
        PlatformException(:final message) when message != null => message,
        MissingPluginException() =>
          'Actualiza AgroVida para usar la conexión cercana del grupo.',
        _ => 'No se pudo buscar integrantes cerca.',
      },
    );
  }

  Future<void> detener({String? mensaje}) async {
    if (_deteniendo) return;
    _deteniendo = true;
    final sesion = _sesion;
    _sesion = null;
    final suscripcion = _suscripcion;
    _suscripcion = null;
    final enlaces = _enlaces.values.toList();
    _enlaces.clear();
    aviso = mensaje;
    if (!_cerrado) notifyListeners();
    try {
      if (sesion != null) await _transport.detener(sesion);
    } on Exception {
      // Los envíos que falten se conservan en el teléfono.
    } finally {
      await suscripcion?.cancel();
      await Future.wait(enlaces.map(_cerrar));
      _deteniendo = false;
      if (!_cerrado) notifyListeners();
    }
  }

  Future<void> _cerrar(_ConexionIntegrante enlace) async {
    enlace.chat.removeListener(enlace.escuchar);
    await enlace.chat.detener();
    enlace.chat.dispose();
    await enlace.transport.dispose();
  }

  @override
  void dispose() {
    _cerrado = true;
    unawaited(detener());
    super.dispose();
  }
}

class _ConexionIntegrante {
  const _ConexionIntegrante(this.chat, this.transport, this.escuchar);

  final ChatCercano chat;
  final _TransporteIntegrante transport;
  final VoidCallback escuchar;
}

class _TransporteIntegrante implements ChatCercanoTransport {
  _TransporteIntegrante(this._grupo, this._sesionGrupo, this._endpoint);

  final ChatGrupoCercanoTransport _grupo;
  final String _sesionGrupo;
  final String _endpoint;
  final _eventos = StreamController<Map<Object?, Object?>>.broadcast();
  String? _sesionLocal;

  @override
  Stream<Map<Object?, Object?>> get eventos => _eventos.stream;

  @override
  Future<void> iniciar(
    String sesion,
    String etiqueta,
    ModoChatCercano modo,
  ) async {
    _sesionLocal = sesion;
  }

  void recibir(Map<Object?, Object?> evento) {
    if (_sesionLocal case final sesion?) {
      _eventos.add({...evento, 'sesion': sesion});
    }
  }

  @override
  Future<void> verificar(String sesion, bool aceptar) =>
      _grupo.verificarEnlace(_sesionGrupo, _endpoint, aceptar);

  @override
  Future<void> enviar(String sesion, Uint8List datos) =>
      _grupo.enviarEnlace(_sesionGrupo, _endpoint, datos);

  @override
  Future<void> detener(String sesion) async {
    _sesionLocal = null;
    await _grupo.cerrarEnlace(_sesionGrupo, _endpoint);
  }

  Future<void> dispose() => _eventos.close();
}
