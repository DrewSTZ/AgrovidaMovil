import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import '../core/network/api_response_parser.dart';
import '../config/api_config.dart';
import '../models/actividad.dart';
import 'agrovida_database.dart';

class ActividadApiResult {
  const ActividadApiResult({
    required this.isSuccess,
    required this.message,
    this.data = const {},
    this.actividadPublicId = '',
  });

  final bool isSuccess;
  final String message;
  final Map<String, Object?> data;
  final String actividadPublicId;
}

abstract interface class ActividadApiRepository {
  Future<ActividadApiResult> crear({
    required String workerPublicId,
    required Actividad actividad,
  });

  void dispose();
}

class HttpActividadApiRepository implements ActividadApiRepository {
  HttpActividadApiRepository({
    http.Client? client,
    this.timeout = const Duration(seconds: 15),
  }) : _client = client ?? http.Client(),
       _ownsClient = client == null;

  final http.Client _client;
  final bool _ownsClient;
  final Duration timeout;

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
    if (actividad.responsablePublicId.trim().isEmpty) {
      return const ActividadApiResult(
        isSuccess: false,
        message: 'Selecciona un responsable para la actividad.',
      );
    }

    try {
      final response = await _client
          .post(
            ApiConfig.actividadesUrl,
            headers: const {
              'Accept': 'application/json',
              'Content-Type': 'application/json; charset=UTF-8',
              'ngrok-skip-browser-warning': 'true',
            },
            body: jsonEncode(_crearPayload(workerPublicId, actividad)),
          )
          .timeout(timeout);

      final body = ApiResponseParser.decodeBody(response.bodyBytes).trim();
      final data = ApiResponseParser.decodeObject(body);
      final message = ApiResponseParser.messageFrom(data, body);
      final statusIsSuccess =
          response.statusCode >= 200 && response.statusCode < 300;
      final backendSuccess = ApiResponseParser.backendSuccess(data);

      if (statusIsSuccess &&
          backendSuccess != false &&
          !ApiResponseParser.looksLikeHtml(body)) {
        return ActividadApiResult(
          isSuccess: true,
          message: message ?? 'Actividad registrada correctamente.',
          data: data,
          actividadPublicId: _actividadPublicIdFrom(data),
        );
      }

      return ActividadApiResult(
        isSuccess: false,
        message:
            message ??
            'El servidor no pudo registrar la actividad. Inténtalo nuevamente.',
        data: data,
      );
    } on TimeoutException {
      return const ActividadApiResult(
        isSuccess: false,
        message: 'El servidor tardó demasiado en registrar la actividad.',
      );
    } on SocketException {
      return const ActividadApiResult(
        isSuccess: false,
        message: 'No hay conexión con el servidor.',
      );
    } on http.ClientException {
      return const ActividadApiResult(
        isSuccess: false,
        message: 'No se pudo conectar con el servidor.',
      );
    } on FormatException {
      return const ActividadApiResult(
        isSuccess: false,
        message: 'El servidor devolvió una respuesta no válida.',
      );
    }
  }

  Map<String, Object?> _crearPayload(
    String workerPublicId,
    Actividad actividad,
  ) {
    return {
      'accion': 'crear',
      'trabajador_public_id': workerPublicId.trim(),
      'actividad': {
        'parcela_public_id': actividad.parcelaPublicId.trim(),
        'responsable_public_id': actividad.responsablePublicId.trim(),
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

  String _actividadPublicIdFrom(Map<String, Object?> data) {
    String read(Map<Object?, Object?> source) {
      for (final key in const [
        'actividad_public_id',
        'actividadPublicId',
        'public_id',
        'publicId',
      ]) {
        final value = source[key]?.toString().trim() ?? '';
        if (value.isNotEmpty) return value;
      }
      return '';
    }

    final direct = read(data);
    if (direct.isNotEmpty) return direct;
    for (final key in const ['actividad', 'data', 'resultado']) {
      final nested = data[key];
      if (nested is Map) {
        final value = read(nested);
        if (value.isNotEmpty) return value;
        final nestedActivity = nested['actividad'];
        if (nestedActivity is Map) {
          final activityValue = read(nestedActivity);
          if (activityValue.isNotEmpty) return activityValue;
        }
      }
    }
    return '';
  }

  @override
  void dispose() {
    if (_ownsClient) _client.close();
  }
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
