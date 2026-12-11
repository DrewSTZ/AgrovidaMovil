import 'dart:async';

import 'package:flutter/foundation.dart';

import '../data/auth_repository.dart';
import '../data/chat_local_repository.dart';
import '../data/chat_parcela_api.dart';
import '../models/chat_local.dart';
import '../models/grupo_chat_parcela.dart';
import '../models/terreno.dart';

class ChatParcelasSync extends ChangeNotifier {
  ChatParcelasSync({
    required this.usuario,
    required this._terrenos,
    ChatParcelaApi? api,
    ChatLocalRepository Function(String)? crearRepositorio,
  }) : _api = api ?? ChatParcelaApi(),
       _crearRepositorio =
           crearRepositorio ??
           ((id) => ChatLocalRepository(parcelaPublicId: id));

  final AuthenticatedUser usuario;
  final Iterable<Terreno> Function() _terrenos;
  final ChatParcelaApi _api;
  final ChatLocalRepository Function(String) _crearRepositorio;
  final _repositorios = <String, ChatLocalRepository>{};
  final _abiertos = <String>{};
  final _avisos = <String, String>{};
  Timer? _reloj;
  bool _enPrimerPlano = true;
  Future<void>? _enCurso;
  bool _cerrado = false;
  bool _sesionRechazada = false;

  bool get _tieneSesion => usuario.accessToken.trim().isNotEmpty;
  bool get _puedeSincronizar =>
      !_cerrado && _enPrimerPlano && _tieneSesion && !_sesionRechazada;

  String? aviso(String parcela) => !_tieneSesion || _sesionRechazada
      ? 'Vuelve a iniciar sesión para sincronizar el chat.'
      : _avisos[parcela];

  ChatLocalRepository repositorio(String parcela) =>
      _repositorios.putIfAbsent(parcela, () => _crearRepositorio(parcela));

  void activar(bool enPrimerPlano) {
    _enPrimerPlano = enPrimerPlano;
    _reloj?.cancel();
    _reloj = null;
    if (!_puedeSincronizar) return;
    _reloj = Timer.periodic(
      const Duration(seconds: 15),
      (_) => unawaited(sincronizar()),
    );
    unawaited(sincronizar());
  }

  Future<void> abrir(String parcela) {
    _abiertos.add(parcela);
    return sincronizar();
  }

  void cerrar(String parcela) => _abiertos.remove(parcela);

  Future<void> sincronizar() {
    if (!_puedeSincronizar) return Future.value();
    return _enCurso ??= _sincronizar().whenComplete(() => _enCurso = null);
  }

  Future<void> _sincronizar() async {
    final grupos = _grupos();
    final ordenados = {..._abiertos.where(grupos.containsKey), ...grupos.keys};
    for (final parcela in ordenados) {
      if (!_puedeSincronizar || !await _sincronizarGrupo(grupos[parcela]!)) {
        break;
      }
    }
  }

  Map<String, GrupoChatParcela> _grupos() {
    final trabajador = ContactoChat.desdeDatos(
      usuario.workerPublicId,
      usuario.displayName,
    );
    if (trabajador == null) return const {};
    final login = ContactoChat.desdeDatos(
      usuario.publicId,
      usuario.displayName,
    );
    final grupos = _terrenos()
        .map(
          (terreno) => GrupoChatParcela.paraTrabajador(
            terreno,
            trabajador,
            cuentaLogin: login,
          ),
        )
        .nonNulls;
    return {for (final grupo in grupos) grupo.publicId: grupo};
  }

  Future<bool> _sincronizarGrupo(GrupoChatParcela grupo) async {
    final parcela = grupo.publicId;
    final cuenta = grupo.cuenta.publicId;
    final local = repositorio(parcela);
    var cambio = false;
    String? aviso;
    var continuar = true;
    var envioTextoNoDisponible = false;
    var envioObservacionesNoDisponible = false;
    try {
      for (final pendiente in await local.pendientesServidor(cuenta)) {
        if (!_puedeSincronizar) break;
        final esObservacion = pendiente.observacion != null;
        if (esObservacion &&
            (!usuario.puedeCrearObservaciones ||
                grupo.tieneCicloActivo != true)) {
          continue;
        }
        if (esObservacion
            ? envioObservacionesNoDisponible
            : envioTextoNoDisponible) {
          continue;
        }
        try {
          final guardado = await _api.enviar(
            usuario: usuario,
            parcelaPublicId: parcela,
            mensaje: pendiente,
          );
          if (await local.guardarServidor(cuenta, [guardado])) cambio = true;
        } on ChatParcelaApiException catch (error) {
          if (esObservacion && error.estado != 401) {
            envioObservacionesNoDisponible =
                error.estado != 400 && error.estado != 422;
            continue;
          }
          if (!esObservacion && (error.estado == 404 || error.estado == 405)) {
            envioTextoNoDisponible = true;
            aviso =
                'El envío de mensajes de texto no está disponible. Los mensajes siguen guardados.';
            continue;
          }
          if (error.estado != 400 && error.estado != 422) {
            rethrow;
          }
          aviso = error.mensaje;
        } on FormatException {
          if (!esObservacion) rethrow;
        } on Exception {
          if (!esObservacion) rethrow;
          envioObservacionesNoDisponible = true;
        }
      }
      if (_puedeSincronizar && _abiertos.contains(parcela)) {
        final mensajes = await _api.listar(
          usuario: usuario,
          parcelaPublicId: parcela,
        );
        if (await local.guardarServidor(cuenta, mensajes)) cambio = true;
      }
    } on ChatParcelaApiException catch (error) {
      aviso = error.mensaje;
      if (error.estado == 401) {
        _sesionRechazada = true;
        _reloj?.cancel();
      }
      continuar = error.estado == 403 || error.estado == 404;
    } on FormatException {
      aviso = 'El servidor devolvió mensajes con un formato inesperado.';
    } on Exception {
      aviso = 'No se pudo sincronizar el chat. Se reintentará automáticamente.';
      continuar = false;
    } finally {
      final anterior = _avisos[parcela];
      if (aviso == null) {
        _avisos.remove(parcela);
      } else {
        _avisos[parcela] = aviso;
      }
      if (!_cerrado && (cambio || aviso != anterior)) notifyListeners();
    }
    return continuar;
  }

  @override
  void dispose() {
    _cerrado = true;
    _reloj?.cancel();
    _api.dispose();
    super.dispose();
  }
}
