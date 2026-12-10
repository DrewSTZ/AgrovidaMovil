import 'dart:async';
import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:uuid/uuid.dart';

import '../data/chat_cercano_confianza.dart';
import '../data/chat_cercano_transport.dart';
import '../data/chat_local_repository.dart';
import '../models/chat_local.dart';

enum EstadoChatCercano { inactivo, buscando, verificar, conectando, conectado }

class ChatCercano extends ChangeNotifier {
  ChatCercano({
    required this.cuenta,
    required this.contacto,
    required List<MensajeChat> historial,
    required this._repository,
    this._transport = const NearbyChatTransport(),
  }) : _mensajes = [...historial];

  final ContactoChat cuenta;
  final ContactoChat contacto;
  final List<MensajeChat> _mensajes;
  final ChatLocalRepository _repository;
  final ChatCercanoTransport _transport;

  List<MensajeChat> get mensajes => List.unmodifiable(_mensajes);
  EstadoChatCercano estado = EstadoChatCercano.inactivo;
  String? codigo;
  String? aviso;
  bool requierePermisos = false;

  String? _sesion;
  String? _codigoEnlace;
  ConfianzaChatCercano? _confianza;
  String? _enviando;
  bool _cerrado = false;
  bool _deteniendo = false;
  Timer? _limite;
  StreamSubscription<Map<Object?, Object?>>? _suscripcion;
  Future<void> _eventosEnCurso = Future.value();

  Future<void> iniciar() async {
    if (_cerrado || _deteniendo || _sesion != null) return;
    final sesion = const Uuid().v4();
    _sesion = sesion;
    aviso = null;
    requierePermisos = false;
    estado = EstadoChatCercano.buscando;
    notifyListeners();
    _suscripcion = _transport.eventos.listen(
      _encolarEvento,
      onError: (Object error) => unawaited(_fallo(sesion, error)),
    );

    final participantes = [cuenta.publicId, contacto.publicId]..sort();
    // Ambos teléfonos ordenan la misma pareja y adoptan papeles opuestos.
    final modo = participantes.first == cuenta.publicId
        ? ModoChatCercano.buscar
        : ModoChatCercano.recibir;
    if (_repository.parcelaPublicId case final parcela?) {
      participantes.insert(0, 'parcela:$parcela');
    }
    participantes.insert(0, ConfianzaChatCercano.protocolo);
    final etiqueta = sha256
        .convert(utf8.encode(participantes.join(':')))
        .toString();
    _confianza = ConfianzaChatCercano(
      cuentaPublicId: cuenta.publicId,
      contactoPublicId: contacto.publicId,
      etiqueta: etiqueta,
      busca: modo == ModoChatCercano.buscar,
      enviar: (datos) async {
        if (_sesion == sesion) await _transport.enviar(sesion, datos);
      },
    );
    try {
      await _transport.iniciar(sesion, etiqueta, modo);
      if (_sesion == sesion && estado != EstadoChatCercano.conectado) {
        _temporizar(
          sesion,
          const Duration(minutes: 1),
          'No se estableció la conexión. Vuelve a intentarlo con ambos chats abiertos.',
        );
      }
    } on Exception catch (error) {
      await _fallo(sesion, error);
    }
  }

  Future<void> verificar(bool aceptar) async {
    final sesion = _sesion;
    final confianza = _confianza;
    if (sesion == null ||
        confianza == null ||
        estado != EstadoChatCercano.verificar) {
      return;
    }
    if (!aceptar) {
      await detener();
      return;
    }
    await _programar(sesion, () async {
      if (estado != EstadoChatCercano.verificar) return;
      estado = EstadoChatCercano.conectando;
      codigo = null;
      notifyListeners();
      await confianza.confirmar();
      _actualizarVerificacion(sesion, confianza);
    });
  }

  Future<void> guardar(String texto) async {
    final mensaje = await _repository.guardar(
      cuentaPublicId: cuenta.publicId,
      destinatario: contacto,
      texto: texto,
    );
    agregarPendientes([mensaje]);
  }

  void agregarPendientes(Iterable<MensajeChat> mensajes) {
    if (_cerrado) return;
    final conocidos = _mensajes
        .where((mensaje) => mensaje.esPropio(cuenta.publicId))
        .map((mensaje) => mensaje.clientPublicId)
        .toSet();
    _mensajes.addAll(
      mensajes.where(
        (mensaje) =>
            mensaje.esPropio(cuenta.publicId) &&
            mensaje.destinatario.publicId == contacto.publicId &&
            conocidos.add(mensaje.clientPublicId),
      ),
    );
    notifyListeners();
    unawaited(_enviarSiguiente());
  }

  Future<void> detener({String? mensaje}) async {
    if (_deteniendo) return;
    _deteniendo = true;
    final sesion = _sesion;
    _sesion = null;
    _confianza = null;
    _codigoEnlace = null;
    _enviando = null;
    _limite?.cancel();
    final suscripcion = _suscripcion;
    _suscripcion = null;
    estado = EstadoChatCercano.inactivo;
    codigo = null;
    aviso = mensaje;
    if (!_cerrado) notifyListeners();
    try {
      if (sesion != null) await _transport.detener(sesion);
    } on Exception {
      // La cola se mantiene disponible aunque el enlace ya haya terminado.
    } finally {
      await suscripcion?.cancel();
      _deteniendo = false;
    }
  }

  void _encolarEvento(Map<Object?, Object?> evento) {
    final sesion = _sesion;
    final confianza = _confianza;
    if (sesion == null || confianza == null || evento['sesion'] != sesion) {
      return;
    }
    unawaited(
      _programar(sesion, () async {
        switch (evento['tipo']) {
          case 'verificar' when estado == EstadoChatCercano.buscando:
            final token = evento['codigo'];
            if (token is! String || token.isEmpty) {
              await detener(
                mensaje: 'No se recibió un código de verificación.',
              );
              return;
            }
            _codigoEnlace = token;
            estado = EstadoChatCercano.conectando;
            notifyListeners();
            // Abrimos el enlace para verificar al equipo antes de permitir mensajes.
            await _transport.verificar(sesion, true);
          case 'conectado' when estado == EstadoChatCercano.conectando:
            await confianza.iniciar();
          case 'desconectado':
            await detener(mensaje: 'Finalizó la conexión cercana.');
          case 'error':
            await detener(
              mensaje:
                  evento['mensaje'] as String? ??
                  'Se interrumpió la conexión cercana.',
            );
          case 'datos' when evento['datos'] is Uint8List:
            final paquete = await confianza.recibir(
              evento['datos'] as Uint8List,
            );
            if (_sesion != sesion) return;
            _actualizarVerificacion(sesion, confianza);
            if (paquete != null && estado == EstadoChatCercano.conectado) {
              await _recibir(sesion, paquete);
            }
        }
      }),
    );
  }

  Future<void> _programar(String sesion, Future<void> Function() accion) =>
      _eventosEnCurso = _eventosEnCurso.then((_) async {
        if (_sesion != sesion) return;
        try {
          await accion();
        } on Exception catch (error) {
          await _fallo(sesion, error);
        }
      });

  void _actualizarVerificacion(String sesion, ConfianzaChatCercano confianza) {
    if (_sesion != sesion || estado != EstadoChatCercano.conectando) return;
    if (confianza.autenticada) {
      _limite?.cancel();
      _codigoEnlace = null;
      estado = EstadoChatCercano.conectado;
      notifyListeners();
      unawaited(_enviarSiguiente());
    } else if (confianza.pideCodigo) {
      codigo = _codigoEnlace;
      estado = EstadoChatCercano.verificar;
      notifyListeners();
    }
  }

  Future<void> _recibir(String sesion, Map<String, Object?> paquete) async {
    final confianza = _confianza;
    if (confianza == null) return;
    if (paquete['tipo'] == 'mensaje') {
      final mensaje = MensajeChat.desdeJson(
        paquete['mensaje'],
        parcelaPublicId: _repository.parcelaPublicId,
      );
      if (mensaje == null ||
          mensaje.destinatario.publicId != cuenta.publicId ||
          mensaje.remitentePublicId != contacto.publicId) {
        return;
      }
      final recibido = await _repository.guardarRecibido(
        cuenta: cuenta,
        contacto: contacto,
        mensaje: mensaje,
      );
      if (_sesion != sesion) return;
      if (!_mensajes.any(
        (item) =>
            !item.esPropio(cuenta.publicId) &&
            item.clientPublicId == recibido.clientPublicId,
      )) {
        _mensajes.add(recibido);
        notifyListeners();
      }
      await confianza.enviarSeguro({
        'tipo': 'recibo',
        'id': recibido.clientPublicId,
      });
    } else if (paquete['tipo'] == 'recibo' &&
        _enviando != null &&
        paquete['id'] == _enviando) {
      final id = _enviando!;
      _limite?.cancel();
      await _repository.confirmarEntrega(
        cuentaPublicId: cuenta.publicId,
        contactoPublicId: contacto.publicId,
        clientPublicId: id,
      );
      final indice = _mensajes.indexWhere(
        (item) => item.esPropio(cuenta.publicId) && item.clientPublicId == id,
      );
      if (!_cerrado && indice != -1) {
        _mensajes[indice] = _mensajes[indice].conEntrega();
        notifyListeners();
      }
      if (_sesion != sesion) return;
      _enviando = null;
      unawaited(_enviarSiguiente());
    }
  }

  Future<void> _enviarSiguiente() async {
    final sesion = _sesion;
    final confianza = _confianza;
    if (sesion == null ||
        confianza == null ||
        estado != EstadoChatCercano.conectado ||
        _enviando != null) {
      return;
    }
    final mensaje = _mensajes
        .where(
          (item) =>
              item.esPropio(cuenta.publicId) &&
              item.destinatario.publicId == contacto.publicId &&
              !item.entregado,
        )
        .firstOrNull;
    if (mensaje == null) return;
    _enviando = mensaje.clientPublicId;
    _temporizar(
      sesion,
      const Duration(seconds: 20),
      'El otro teléfono no confirmó la recepción. El mensaje sigue pendiente.',
    );
    try {
      await confianza.enviarSeguro({
        'tipo': 'mensaje',
        'mensaje': mensaje.toJson(),
      });
    } on Exception catch (error) {
      if (_enviando == mensaje.clientPublicId) await _fallo(sesion, error);
    }
  }

  void _temporizar(String sesion, Duration duracion, String mensaje) {
    _limite?.cancel();
    _limite = Timer(duracion, () {
      if (_sesion == sesion) unawaited(detener(mensaje: mensaje));
    });
  }

  Future<void> _fallo(String sesion, Object error) async {
    if (_sesion != sesion) return;
    requierePermisos = error is PlatformException && error.code == 'permisos';
    await detener(
      mensaje: switch (error) {
        MissingPluginException() =>
          'Las conexiones cercanas están disponibles en Android y iPhone.',
        PlatformException(:final message) when message != null => message,
        _ =>
          'No se pudo continuar la conexión. Los mensajes pendientes siguen guardados.',
      },
    );
  }

  @override
  void dispose() {
    _cerrado = true;
    unawaited(detener());
    super.dispose();
  }
}
