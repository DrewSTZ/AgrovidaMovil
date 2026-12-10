import 'dart:async';

import 'package:flutter/foundation.dart';

import '../data/auth_repository.dart';
import '../data/diagnostico_repository.dart';
import '../data/diagnosticos_local.dart';

class DiagnosticosOffline extends ChangeNotifier
    implements DiagnosticoApiRepository {
  DiagnosticosOffline({
    required AuthenticatedUser usuario,
    required this._remoto,
    DiagnosticosLocal? local,
  }) : _trabajador = usuario.workerPublicId.trim().toLowerCase(),
       _local =
           local ??
           DiagnosticosLocal(
             usuarioPublicId: usuario.publicId,
             trabajadorPublicId: usuario.workerPublicId,
           );

  final String _trabajador;
  final DiagnosticoApiRepository _remoto;
  final DiagnosticosLocal _local;
  final _guardados = <String, DiagnosticoGuardado>{};
  final _reintentos = <String>{};
  late final Future<void> _carga = _leer();
  Future<void>? _envio;
  Timer? _reloj;
  bool _primerPlano = true;
  bool _cerrado = false;
  String? _aviso;

  bool get _activo => !_cerrado && _primerPlano && _trabajador.isNotEmpty;
  String? get aviso => _aviso;
  DiagnosticoGuardado? obtener(String id) => _guardados[id];
  List<DiagnosticoGuardado> get guardados =>
      _guardados.values.toList()
        ..sort((a, b) => b.upload.capturedAt.compareTo(a.upload.capturedAt));
  int get cantidadPendientes => _guardados.values
      .where((item) => item.estado != EstadoDiagnosticoLocal.sincronizado)
      .length;

  void activar(bool primerPlano) {
    _primerPlano = primerPlano;
    _reloj?.cancel();
    if (!_activo) return;
    unawaited(sincronizar());
    _reloj = Timer.periodic(const Duration(seconds: 15), (_) {
      if (_guardados.values.any(
        (item) => item.estado == EstadoDiagnosticoLocal.pendiente,
      )) {
        unawaited(sincronizar());
      }
    });
  }

  @override
  Future<DiagnosticoApiResult> crear(DiagnosticoUpload upload) async {
    if (_trabajador.isEmpty ||
        upload.workerPublicId.trim().toLowerCase() != _trabajador) {
      return const DiagnosticoApiResult(
        isSuccess: false,
        message: 'Vuelve a iniciar sesión para guardar el diagnóstico.',
      );
    }
    if (upload.parcelaPublicId.trim().isEmpty ||
        !upload.leafValidation.isBananaLeaf) {
      return const DiagnosticoApiResult(
        isSuccess: false,
        message:
            'Selecciona una parcela y una fotografía aprobada de una hoja de banano.',
      );
    }
    await _carga;
    if (_cerrado) {
      return const DiagnosticoApiResult(
        isSuccess: false,
        message: 'La sesión de diagnóstico terminó.',
      );
    }
    try {
      final guardado = await _local.crear(upload);
      _guardados[guardado.id] = guardado;
      _notificar();
      unawaited(sincronizar());
      return DiagnosticoApiResult(
        isSuccess: true,
        registroLocalId: guardado.id,
        message: 'Foto y diagnóstico guardados en el teléfono.',
      );
    } on Exception {
      return const DiagnosticoApiResult(
        isSuccess: false,
        message:
            'No se pudieron guardar la foto y el diagnóstico en el teléfono.',
      );
    }
  }

  Future<void> sincronizar() {
    if (!_activo) return Future.value();
    return _envio ??= _sincronizar().whenComplete(() => _envio = null);
  }

  Future<void> reintentar(String id) async {
    if (_cerrado) return;
    final guardado = _guardados[id];
    if (guardado == null ||
        (guardado.estado != EstadoDiagnosticoLocal.porConfirmar &&
            guardado.estado != EstadoDiagnosticoLocal.rechazado)) {
      return;
    }
    if (!_reintentos.add(id)) return;
    try {
      await _actualizar(guardado.conEstado(EstadoDiagnosticoLocal.pendiente));
      await sincronizar();
    } on Exception {
      _aviso = 'No se pudo actualizar el diagnóstico guardado.';
      _notificar();
    } finally {
      _reintentos.remove(id);
    }
  }

  Future<void> _sincronizar() async {
    await _carga;
    final pendientes = guardados.reversed.where(
      (item) => item.estado == EstadoDiagnosticoLocal.pendiente,
    );
    try {
      for (final pendiente in pendientes) {
        if (!_activo) return;
        await _actualizar(pendiente.conEstado(EstadoDiagnosticoLocal.enviando));
        if (!_activo) {
          await _actualizar(pendiente);
          return;
        }
        final resultado = await _enviar(pendiente.upload);
        final estado = resultado.isSuccess
            ? EstadoDiagnosticoLocal.sincronizado
            : resultado.confirmacionPendiente
            ? EstadoDiagnosticoLocal.porConfirmar
            : resultado.reintentable
            ? EstadoDiagnosticoLocal.pendiente
            : EstadoDiagnosticoLocal.rechazado;
        try {
          await _actualizar(pendiente.conEstado(estado, resultado: resultado));
        } on Exception {
          _guardados[pendiente.id] = pendiente.conEstado(
            EstadoDiagnosticoLocal.porConfirmar,
            detalle:
                'No se pudo registrar la respuesta del servidor en el teléfono.',
          );
          rethrow;
        }
        if (estado == EstadoDiagnosticoLocal.pendiente) return;
      }
    } on Exception {
      // Una marca de envío que no pudo actualizarse se verifica al volver a abrir la app.
      _aviso =
          'No se pudo actualizar el estado del diagnóstico en el teléfono.';
      _notificar();
    }
  }

  Future<DiagnosticoApiResult> _enviar(DiagnosticoUpload upload) async {
    try {
      return await _remoto.crear(upload);
    } on Exception {
      return const DiagnosticoApiResult(
        isSuccess: false,
        message: 'El servidor no confirmó el envío.',
        confirmacionPendiente: true,
      );
    }
  }

  Future<void> _leer() async {
    if (_trabajador.isEmpty) return;
    try {
      for (final guardado in await _local.leer()) {
        final recuperado = guardado.estado == EstadoDiagnosticoLocal.enviando
            ? guardado.conEstado(
                EstadoDiagnosticoLocal.porConfirmar,
                detalle: 'La app se cerró durante el envío.',
              )
            : guardado;
        _guardados[recuperado.id] = recuperado;
      }
    } on Exception {
      _aviso = 'No se pudieron abrir los diagnósticos guardados.';
    }
    _notificar();
  }

  Future<void> _actualizar(DiagnosticoGuardado guardado) async {
    await _local.actualizar(guardado);
    _guardados[guardado.id] = guardado;
    _notificar();
  }

  void _notificar() {
    if (!_cerrado) notifyListeners();
  }

  @override
  void dispose() {
    _cerrado = true;
    _reloj?.cancel();
    super.dispose();
  }
}
