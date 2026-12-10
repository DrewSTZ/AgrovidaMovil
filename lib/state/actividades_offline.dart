import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';

import '../data/actividad_repository.dart';
import '../data/actividades_local.dart';
import '../data/auth_repository.dart';
import '../models/actividad.dart';
import '../models/actividad_remota.dart';

class ActividadesOffline extends ChangeNotifier
    implements ActividadApiRepository {
  ActividadesOffline({
    required this.usuario,
    required this._remoto,
    ActividadesLocal? local,
  }) : _local =
           local ??
           ActividadesLocal(
             usuarioPublicId: usuario.publicId,
             trabajadorPublicId: usuario.workerPublicId,
           );

  final AuthenticatedUser usuario;
  final ActividadApiRepository _remoto;
  final ActividadesLocal _local;
  late final Future<void> _carga = _restaurar();
  ActividadesGuardadas _datos = const ActividadesGuardadas();
  Future<void> _escritura = Future.value();
  Future<void>? _enCurso;
  Timer? _reloj;
  int _vistas = 0;
  bool _primerPlano = true;
  bool _cerrado = false;
  String? _errorLocal;
  String? _avisoServidor;

  bool get _puedeConsultar =>
      usuario.puedeCrearActividades || usuario.puedeEjecutarActividades;
  bool get _activo => !_cerrado && _primerPlano && _puedeConsultar;
  int get cantidadPendientes => _datos.pendientes.length;
  int get cantidadRechazados =>
      _datos.pendientes.where((cambio) => cambio.error != null).length;
  bool get tieneListadoGuardado => _datos.descargadas;
  List<ActividadRemota> get guardadas =>
      _datos.actividades.map(_proyectar).toList(growable: false);

  String? get aviso {
    if (_errorLocal != null) return _errorLocal;
    if (_avisoServidor != null) return _avisoServidor;
    if (_datos.pendientes.any(
      (cambio) => _confirmada(cambio.actividadId) == null,
    )) {
      return 'Hay cambios pendientes en actividades que ya no están disponibles para esta cuenta.';
    }
    return null;
  }

  bool pendiente(String actividadId) =>
      _datos.pendientes.any((cambio) => _mismaActividad(cambio, actividadId));

  String? error(String actividadId) => _datos.pendientes
      .where((cambio) => _mismaActividad(cambio, actividadId))
      .map((cambio) => cambio.error)
      .nonNulls
      .firstOrNull;

  ActividadRemota? actividad(String id) {
    final confirmada = _confirmada(id);
    return confirmada == null ? null : _proyectar(confirmada);
  }

  ActividadRemota _proyectar(ActividadRemota base) {
    var actual = base;
    for (final cambio in _datos.pendientes.where(
      (cambio) => _mismaActividad(cambio, base.publicId),
    )) {
      if (cambio.error != null || _accionPermitida(actual) != cambio.accion) {
        break;
      }
      actual = actual.conEstado(cambio.accion.estadoDestino);
    }
    return actual;
  }

  void activar(bool primerPlano) {
    _primerPlano = primerPlano;
    _reloj?.cancel();
    if (!_activo) return;
    _reloj = Timer.periodic(const Duration(seconds: 15), (_) {
      if (_vistas > 0 || cantidadPendientes > 0 || !_datos.descargadas) {
        unawaited(sincronizar());
      }
    });
    unawaited(sincronizar());
  }

  void abrir() {
    _vistas++;
    unawaited(sincronizar());
  }

  void cerrar() => _vistas--;

  @override
  Future<List<ActividadRemota>> listar({required String workerPublicId}) async {
    _validarTitular(workerPublicId);
    await _carga;
    if (!_datos.descargadas) await sincronizar();
    final mensaje = aviso;
    if (!_datos.descargadas && mensaje != null) {
      throw ActividadConsultaException(mensaje);
    }
    return guardadas;
  }

  @override
  Future<ActividadApiResult> crear({
    required String workerPublicId,
    required Actividad actividad,
  }) async {
    _validarTitular(workerPublicId);
    return _remoto.crear(workerPublicId: workerPublicId, actividad: actividad);
  }

  @override
  Future<ActividadApiResult> cambiarEstado({
    required String workerPublicId,
    required String actividadPublicId,
    required ActividadAccion accion,
  }) async {
    _validarTitular(workerPublicId);
    await _guardar((datos) {
      final actual = actividad(actividadPublicId);
      if (actual == null ||
          error(actividadPublicId) != null ||
          _accionPermitida(actual) != accion) {
        throw const ActividadConsultaException(
          'El cambio de estado ya no está disponible para esta actividad.',
        );
      }
      return datos.copyWith(
        pendientes: [
          ...datos.pendientes,
          CambioActividadPendiente(
            id: const Uuid().v4(),
            actividadId: actual.publicId,
            accion: accion,
          ),
        ],
      );
    });
    unawaited(sincronizar());
    return const ActividadApiResult(
      isSuccess: true,
      message: 'Cambio guardado en el teléfono.',
    );
  }

  Future<void> sincronizar({bool reintentarRechazados = false}) async {
    if (!_activo) return;
    if (_enCurso case final enCurso?) {
      await enCurso;
      if (reintentarRechazados && _activo) {
        await sincronizar(reintentarRechazados: true);
      }
      return;
    }
    await (_enCurso = _sincronizar(
      reintentarRechazados,
    ).whenComplete(() => _enCurso = null));
  }

  Future<void> _sincronizar(bool reintentarRechazados) async {
    await _carga;
    if (!_activo || _errorLocal != null) return;
    try {
      // La lectura permite reconocer una operación aplicada aunque su POST haya perdido la respuesta.
      await _descargar();
      _mostrarAviso(null);
      var huboEnvios = false;
      final bloqueadas = <String>{};
      for (final cambio in _datos.pendientes) {
        if (!_activo) return;
        final id = cambio.actividadId.toLowerCase();
        if (bloqueadas.contains(id)) continue;
        final confirmada = _confirmada(id);
        if (_cumplido(confirmada?.estado, cambio.accion)) {
          await _resolver(cambio);
        } else if (confirmada == null ||
            _accionPermitida(confirmada) != cambio.accion) {
          await _resolver(
            cambio,
            error: confirmada == null
                ? 'La actividad ya no está disponible para esta cuenta.'
                : 'El servidor muestra «${confirmada.estado.label}» y ese cambio ya no se puede aplicar.',
          );
          bloqueadas.add(id);
        } else if (cambio.error != null && !reintentarRechazados) {
          bloqueadas.add(id);
        } else {
          final resultado = await _remoto.cambiarEstado(
            workerPublicId: usuario.workerPublicId,
            actividadPublicId: cambio.actividadId,
            accion: cambio.accion,
          );
          if (_cerrado) return;
          if (resultado.isSuccess) {
            await _resolver(cambio, estado: cambio.accion.estadoDestino);
            huboEnvios = true;
          } else if (resultado.reintentable) {
            _mostrarAviso(resultado.message);
            return;
          } else {
            await _resolver(cambio, error: resultado.message);
            bloqueadas.add(id);
          }
        }
      }
      if (huboEnvios && _activo) await _descargar();
    } on ActividadConsultaException catch (error) {
      _mostrarAviso(error.message);
    } on Exception {
      _mostrarAviso('No se pudieron sincronizar las actividades.');
    }
  }

  Future<void> _descargar() async {
    final actividades = (await _remoto.listar(
      workerPublicId: usuario.workerPublicId,
    )).where(_visible).toList(growable: false);
    if (_cerrado) return;
    await _guardar((datos) {
      final anteriores = datos.actividades;
      if (datos.descargadas &&
          anteriores.length == actividades.length &&
          actividades.indexed.every(
            (fila) => mapEquals(anteriores[fila.$1].toJson(), fila.$2.toJson()),
          )) {
        return datos;
      }
      return datos.copyWith(actividades: actividades, descargadas: true);
    });
  }

  Future<void> _resolver(
    CambioActividadPendiente cambio, {
    String? error,
    EstadoActividad? estado,
  }) => _guardar((datos) {
    final actual = datos.pendientes
        .where((item) => item.id == cambio.id)
        .firstOrNull;
    if (actual == null || (error != null && actual.error == error)) {
      return datos;
    }
    return datos.copyWith(
      actividades: estado == null
          ? null
          : [
              for (final actividad in datos.actividades)
                _mismaActividad(cambio, actividad.publicId)
                    ? actividad.conEstado(estado)
                    : actividad,
            ],
      pendientes: [
        for (final item in datos.pendientes)
          if (item.id != cambio.id)
            item
          else if (error != null)
            item.rechazado(error),
      ],
    );
  });

  Future<void> _restaurar() async {
    try {
      final datos = await _local.leer();
      _datos = datos.copyWith(
        actividades: datos.actividades.where(_visible).toList(),
      );
    } on Exception {
      _errorLocal =
          'No se pudo abrir la copia de actividades guardadas en el teléfono.';
    }
  }

  Future<void> _guardar(
    ActividadesGuardadas Function(ActividadesGuardadas datos) cambiar,
  ) {
    final siguiente = _escritura.then((_) async {
      await _carga;
      if (_cerrado) {
        throw const ActividadConsultaException(
          'La sesión de actividades terminó.',
        );
      }
      if (_errorLocal case final error?) {
        throw ActividadConsultaException(error);
      }
      final datos = cambiar(_datos);
      if (identical(datos, _datos)) return;
      await _local.guardar(datos);
      _datos = datos;
      if (!_cerrado) notifyListeners();
    });
    _escritura = siguiente.then<void>((_) {}, onError: (Object _) {});
    return siguiente;
  }

  void _mostrarAviso(String? mensaje) {
    if (_cerrado || _avisoServidor == mensaje) return;
    _avisoServidor = mensaje;
    notifyListeners();
  }

  bool _visible(ActividadRemota actividad) =>
      usuario.esAdministrador || actividad.asignadaA(usuario.workerPublicId);

  ActividadRemota? _confirmada(String id) => _datos.actividades
      .where(
        (actividad) => actividad.publicId.toLowerCase() == id.toLowerCase(),
      )
      .firstOrNull;

  ActividadAccion? _accionPermitida(ActividadRemota actividad) =>
      actividad.accionDisponible(
        puedeAdministrar: usuario.puedeCrearActividades,
        puedeEjecutar: usuario.puedeEjecutarActividades,
        workerPublicId: usuario.workerPublicId,
      );

  static bool _mismaActividad(CambioActividadPendiente cambio, String id) =>
      cambio.actividadId.toLowerCase() == id.toLowerCase();

  static bool _cumplido(EstadoActividad? estado, ActividadAccion accion) =>
      estado == accion.estadoDestino ||
      (accion == ActividadAccion.iniciar &&
          estado == EstadoActividad.completada);

  void _validarTitular(String workerPublicId) {
    if (!_puedeConsultar ||
        workerPublicId.trim().toLowerCase() !=
            usuario.workerPublicId.trim().toLowerCase()) {
      throw const ActividadConsultaException(
        'La sesión actual no tiene acceso a las actividades.',
      );
    }
  }

  @override
  void dispose() {
    _cerrado = true;
    _reloj?.cancel();
    super.dispose();
  }
}
