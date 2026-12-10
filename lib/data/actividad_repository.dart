import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import '../core/network/api_response_parser.dart';
import '../config/api_config.dart';
import '../models/actividad.dart';
import '../models/actividad_remota.dart';
import 'agrovida_database.dart';
import 'sesion_api_movil.dart';

class ActividadApiResult {
  const ActividadApiResult({
    required this.isSuccess,
    required this.message,
    this.data = const {},
    this.actividadPublicId = '',
    this.estado,
    this.reintentable = false,
    this.confirmacionPendiente = false,
  });

  final bool isSuccess;
  final String message;
  final Map<String, Object?> data;
  final String actividadPublicId;
  final EstadoActividad? estado;
  final bool reintentable;
  final bool confirmacionPendiente;
}

abstract interface class ActividadApiRepository {
  Future<List<ActividadRemota>> listar({required String workerPublicId});

  Future<ActividadApiResult> crear({
    required String workerPublicId,
    required Actividad actividad,
  });

  Future<ActividadApiResult> cambiarEstado({
    required String workerPublicId,
    required String actividadPublicId,
    required ActividadAccion accion,
  });

  void dispose();
}

class HttpActividadApiRepository implements ActividadApiRepository {
  HttpActividadApiRepository({
    http.Client? client,
    this._sesionActual,
    this.timeout = const Duration(seconds: 15),
  }) : _client = client ?? http.Client(),
       _ownsClient = client == null;

  final http.Client _client;
  final bool _ownsClient;
  final ObtenerSesionMovil? _sesionActual;
  final Duration timeout;

  static const _headers = {
    'Accept': 'application/json',
    'ngrok-skip-browser-warning': 'true',
  };

  @override
  Future<List<ActividadRemota>> listar({required String workerPublicId}) async {
    final workerId = workerPublicId.trim();
    if (workerId.isEmpty) {
      throw const ActividadConsultaException(
        'Vuelve a iniciar sesión para consultar las actividades.',
      );
    }
    final credencial = credencialParaTrabajador(_sesionActual, workerId);
    if (!credencial.vigente) {
      throw const ActividadConsultaException(
        'Vuelve a iniciar sesión para consultar las actividades.',
      );
    }
    try {
      final uri = ApiConfig.actividadesGetUrl.replace(
        queryParameters: {'trabajador_public_id': workerId},
      );
      final response = await _client
          .get(
            uri,
            headers: {..._headers, 'Authorization': ?credencial.autorizacion},
          )
          .timeout(timeout);
      if (response.statusCode == 401) {
        throw const ActividadConsultaException(
          'Vuelve a iniciar sesión para consultar las actividades.',
        );
      }
      final body = ApiResponseParser.decodeBody(response.bodyBytes).trim();
      final data = ApiResponseParser.decodeObject(body);
      if (response.statusCode < 200 ||
          response.statusCode >= 300 ||
          ApiResponseParser.backendSuccess(data) == false) {
        throw ActividadConsultaException(
          ApiResponseParser.messageFrom(data, body) ??
              'El servidor no pudo consultar las actividades.',
        );
      }
      final worker = data['worker'];
      if (worker is Map) {
        final returnedId = worker['publicId'] ?? worker['public_id'];
        if (returnedId is String &&
            returnedId.trim().toLowerCase() != workerId.toLowerCase()) {
          throw const ActividadConsultaException(
            'El servidor devolvió actividades para otra cuenta.',
          );
        }
      }
      final nested = data['data'];
      final rows =
          data['actividades'] ??
          (nested is Map ? nested['actividades'] : nested);
      if (rows is! List) throw const FormatException();
      final actividades = <String, ActividadRemota>{};
      for (final row in rows) {
        if (row is! Map<String, Object?>) throw const FormatException();
        final actividad = ActividadRemota.fromJson(row);
        actividades[actividad.publicId.toLowerCase()] = actividad;
      }
      return List.unmodifiable(actividades.values);
    } on TimeoutException {
      throw const ActividadConsultaException(
        'El servidor tardó demasiado en responder.',
      );
    } on SocketException {
      throw const ActividadConsultaException(
        'No hay conexión con el servidor.',
      );
    } on http.ClientException {
      throw const ActividadConsultaException(
        'No se pudo conectar con el servidor.',
      );
    } on FormatException {
      throw const ActividadConsultaException(
        'El servidor no devolvió una lista de actividades válida.',
      );
    }
  }

  @override
  Future<ActividadApiResult> crear({
    required String workerPublicId,
    required Actividad actividad,
  }) async {
    if (workerPublicId.trim().isEmpty) {
      return const ActividadApiResult(
        isSuccess: false,
        message: 'Vuelve a iniciar sesión para registrar la actividad.',
      );
    }
    if (actividad.parcelaPublicId.trim().isEmpty) {
      return const ActividadApiResult(
        isSuccess: false,
        message:
            'La parcela no tiene identificador del servidor. Regístrala nuevamente antes de agregar actividades.',
      );
    }
    return _enviar(
      _crearPayload(workerPublicId, actividad),
      workerPublicId: workerPublicId,
      mensajeExito: 'Actividad registrada correctamente.',
      mensajeError: 'El servidor no pudo registrar la actividad.',
    );
  }

  @override
  Future<ActividadApiResult> cambiarEstado({
    required String workerPublicId,
    required String actividadPublicId,
    required ActividadAccion accion,
  }) async {
    if (workerPublicId.trim().isEmpty || actividadPublicId.trim().isEmpty) {
      return const ActividadApiResult(
        isSuccess: false,
        message: 'Faltan los datos de la sesión o de la actividad.',
      );
    }
    final resultado = await _enviar(
      {
        'accion': accion.name,
        'trabajador_public_id': workerPublicId.trim(),
        'actividad_public_id': actividadPublicId.trim(),
      },
      workerPublicId: workerPublicId,
      mensajeExito: 'Estado de la actividad actualizado.',
      mensajeError: 'El servidor no pudo cambiar el estado de la actividad.',
    );
    if (!resultado.isSuccess &&
        resultado.message == 'La acción solicitada no es válida.') {
      return ActividadApiResult(
        isSuccess: false,
        message:
            'El servidor aún no permite ${accion.name} actividades desde la app.',
        data: resultado.data,
      );
    }
    if (resultado.isSuccess &&
        resultado.estado != null &&
        resultado.estado != accion.estadoDestino) {
      return const ActividadApiResult(
        isSuccess: false,
        message:
            'El servidor no confirmó el estado solicitado. Actualiza el listado.',
        reintentable: true,
      );
    }
    return resultado;
  }

  Future<ActividadApiResult> _enviar(
    Map<String, Object?> payload, {
    required String workerPublicId,
    required String mensajeExito,
    required String mensajeError,
  }) async {
    final credencial = credencialParaTrabajador(_sesionActual, workerPublicId);
    const sesionVencida = ActividadApiResult(
      isSuccess: false,
      message: 'Vuelve a iniciar sesión para actualizar las actividades.',
      reintentable: true,
    );
    if (!credencial.vigente) return sesionVencida;
    try {
      final response = await _client
          .post(
            ApiConfig.actividadesUrl,
            headers: {
              ..._headers,
              'Content-Type': 'application/json; charset=UTF-8',
              'Authorization': ?credencial.autorizacion,
            },
            body: jsonEncode(payload),
          )
          .timeout(timeout);

      if (response.statusCode == 401) return sesionVencida;

      final body = ApiResponseParser.decodeBody(response.bodyBytes).trim();
      final data = ApiResponseParser.decodeObject(body);
      final message = ApiResponseParser.messageFrom(data, body);
      final statusIsSuccess =
          response.statusCode >= 200 && response.statusCode < 300;
      final backendSuccess = ApiResponseParser.backendSuccess(data);

      if (statusIsSuccess && backendSuccess == true) {
        final estado = _campoActividadFrom(data, const ['estado']);
        return ActividadApiResult(
          isSuccess: true,
          message: message ?? mensajeExito,
          data: data,
          actividadPublicId: _campoActividadFrom(data, const [
            'actividad_public_id',
            'actividadPublicId',
            'public_id',
            'publicId',
          ]),
          estado: estado.isEmpty
              ? null
              : EstadoActividadLabel.fromValue(estado),
        );
      }

      final upstreamInaccesible = const {
        'ERR_NGROK_3200',
        'ERR_NGROK_8012',
      }.contains(response.headers['ngrok-error-code']);
      return ActividadApiResult(
        isSuccess: false,
        message: message ?? mensajeError,
        data: data,
        reintentable:
            upstreamInaccesible ||
            response.statusCode >= 500 ||
            response.statusCode == 408 ||
            response.statusCode == 429 ||
            data.isEmpty,
        confirmacionPendiente:
            !upstreamInaccesible &&
            (response.statusCode >= 500 ||
                response.statusCode == 408 ||
                (statusIsSuccess && backendSuccess != false)),
      );
    } on TimeoutException {
      return const ActividadApiResult(
        isSuccess: false,
        message: 'El servidor tardó demasiado en responder.',
        reintentable: true,
        confirmacionPendiente: true,
      );
    } on SocketException {
      return const ActividadApiResult(
        isSuccess: false,
        message: 'No hay conexión con el servidor.',
        reintentable: true,
        confirmacionPendiente: true,
      );
    } on http.ClientException {
      return const ActividadApiResult(
        isSuccess: false,
        message: 'No se pudo conectar con el servidor.',
        reintentable: true,
        confirmacionPendiente: true,
      );
    } on FormatException {
      return const ActividadApiResult(
        isSuccess: false,
        message: 'El servidor devolvió una respuesta no válida.',
        reintentable: true,
        confirmacionPendiente: true,
      );
    }
  }

  Map<String, Object?> _crearPayload(
    String workerPublicId,
    Actividad actividad,
  ) {
    final responsablePublicId = actividad.responsablePublicId.trim();
    final cicloPublicId = actividad.cicloPublicId.trim();
    return {
      'accion': 'crear',
      'trabajador_public_id': workerPublicId.trim(),
      'actividad': {
        'parcela_public_id': actividad.parcelaPublicId.trim(),
        if (responsablePublicId.isNotEmpty)
          'responsable_public_id': responsablePublicId,
        if (cicloPublicId.isNotEmpty) 'ciclo_public_id': cicloPublicId,
        'tipo': actividad.tipo.trim().toUpperCase(),
        'titulo': actividad.titulo.trim(),
        'descripcion': actividad.descripcion.trim(),
        'prioridad': actividad.prioridad.value,
        'fecha_programada': _toBackendDateTime(actividad.fecha),
      },
    };
  }

  String _toBackendDateTime(DateTime dateTime) {
    final local = dateTime.toLocal();
    String two(int value) => value.toString().padLeft(2, '0');
    return '${local.year}-${two(local.month)}-${two(local.day)}T'
        '${two(local.hour)}:${two(local.minute)}:${two(local.second)}';
  }

  String _campoActividadFrom(Map<String, Object?> data, List<String> keys) {
    String read(Map<Object?, Object?> source) {
      for (final key in keys) {
        final value = source[key]?.toString().trim() ?? '';
        if (value.isNotEmpty) return value;
      }
      return '';
    }

    for (final key in const ['actividad', 'data', 'resultado']) {
      final nested = data[key];
      if (nested is Map) {
        final nestedActivity = nested['actividad'];
        if (nestedActivity is Map) {
          final activityValue = read(nestedActivity);
          if (activityValue.isNotEmpty) return activityValue;
        }
        final value = read(nested);
        if (value.isNotEmpty) return value;
      }
    }
    return read(data);
  }

  @override
  void dispose() {
    if (_ownsClient) _client.close();
  }
}

class ActividadConsultaException implements Exception {
  const ActividadConsultaException(this.message);

  final String message;
}

abstract interface class ActividadRepository {
  Future<List<Actividad>> obtenerPorTerreno(int terrenoId);

  Future<Actividad> crear(Actividad actividad);

  Future<void> actualizar(Actividad actividad);

  Future<void> eliminar(int id);
}

class SqliteActividadRepository implements ActividadRepository {
  SqliteActividadRepository._();

  static final SqliteActividadRepository instance =
      SqliteActividadRepository._();

  @override
  Future<List<Actividad>> obtenerPorTerreno(int terrenoId) async {
    final db = await AgrovidaDatabase.instance.database;
    final rows = await db.query(
      'actividades',
      where: 'terreno_id = ?',
      whereArgs: [terrenoId],
      orderBy: 'fecha DESC, creado_en DESC',
    );
    return rows.map(Actividad.fromMap).toList(growable: false);
  }

  @override
  Future<Actividad> crear(Actividad actividad) async {
    if (actividad.terrenoId == null) {
      throw ArgumentError('Selecciona un terreno para la actividad local.');
    }
    final db = await AgrovidaDatabase.instance.database;
    final values = actividad.toMap()..remove('id');
    final id = await db.insert('actividades', values);
    return actividad.copyWith(id: id);
  }

  @override
  Future<void> actualizar(Actividad actividad) async {
    final id = actividad.id;
    if (id == null) {
      throw ArgumentError('La actividad debe tener un identificador.');
    }

    final db = await AgrovidaDatabase.instance.database;
    final values = actividad.toMap()..remove('id');
    await db.update('actividades', values, where: 'id = ?', whereArgs: [id]);
  }

  @override
  Future<void> eliminar(int id) async {
    final db = await AgrovidaDatabase.instance.database;
    await db.delete('actividades', where: 'id = ?', whereArgs: [id]);
  }
}
