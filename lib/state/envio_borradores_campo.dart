import 'dart:async';

import '../models/borradores_campo.dart';
import 'borradores_campo.dart';

class EnvioBorradoresCampo {
  EnvioBorradoresCampo({
    required this.borradores,
    required this.hayServidor,
    this.registrarTerreno,
    this.registrarActividad,
  });

  final BorradoresCampo borradores;
  final Future<bool> Function() hayServidor;
  final Future<EnvioBorrador?> Function(BorradorTerreno)? registrarTerreno;
  final Future<EnvioBorrador?> Function(BorradorActividad)? registrarActividad;

  Timer? _reloj;
  Future<void>? _enCurso;
  bool _activo = false;

  void activar(bool activo) {
    _activo = activo;
    _reloj?.cancel();
    if (!activo) return;
    _reloj = Timer.periodic(const Duration(seconds: 15), (_) {
      unawaited(sincronizar());
    });
    unawaited(sincronizar());
  }

  Future<void> sincronizar() async {
    if (!_activo) return;
    await (_enCurso ??= _procesar().whenComplete(() => _enCurso = null));
  }

  Future<void> _procesar() async {
    try {
      await borradores.listo;
      final pendientes = borradores.pendientes;
      if (!_activo || pendientes.isEmpty || !await hayServidor()) return;
      for (final id in pendientes) {
        if (!_activo) break;
        final envio = await borradores.prepararEnvio(id);
        if (envio == null) continue;
        final resultado = _activo
            ? await _registrar(envio.terreno, envio.actividad)
            : const EnvioBorrador(EstadoEnvioBorrador.pendiente);
        await borradores.terminarEnvio(id, resultado);
        if (resultado?.estado == EstadoEnvioBorrador.pendiente) break;
      }
    } on Exception {
      // Si falló la lectura del servidor, la cola sigue en el teléfono.
    } on StateError {
      // La cuenta pudo cerrarse mientras había una consulta en curso.
    }
  }

  Future<EnvioBorrador?> _registrar(
    BorradorTerreno? terreno,
    BorradorActividad? actividad,
  ) async {
    try {
      if (terreno != null && registrarTerreno != null) {
        return await registrarTerreno!(terreno);
      }
      if (actividad != null && registrarActividad != null) {
        return await registrarActividad!(actividad);
      }
      return const EnvioBorrador(
        EstadoEnvioBorrador.rechazado,
        'Esta cuenta no tiene permiso para registrar el borrador.',
      );
    } catch (_) {
      return EnvioBorrador.interrumpido;
    }
  }

  void dispose() => activar(false);
}
