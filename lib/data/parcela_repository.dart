import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import '../core/network/api_response_parser.dart';
import '../config/api_config.dart';
import '../models/terreno.dart';

class ParcelaResult {
  const ParcelaResult({
    required this.isSuccess,
    this.message,
    this.data = const {},
    this.parcelaPublicId = '',
  });

  final bool isSuccess;
  final String? message;
  final Map<String, Object?> data;
  final String parcelaPublicId;
}

class ParcelasListadoResult {
  const ParcelasListadoResult({
    required this.isSuccess,
    this.parcelas = const [],
    this.message,
  });

  final bool isSuccess;
  final List<Terreno> parcelas;
  final String? message;
}

abstract interface class ParcelaSyncRepository {
  Future<ParcelasListadoResult> listar({required String workerPublicId});
}

abstract interface class ParcelaRepository {
  Future<ParcelaResult> crear({
    required String workerPublicId,
    required Terreno terreno,
  });

  Future<ParcelaResult> editar({
    required String workerPublicId,
    required String parcelaPublicId,
    required Terreno terreno,
  });

  Future<ParcelaResult> eliminar({
    required String workerPublicId,
    required String parcelaPublicId,
  });

  void dispose();
}

class HttpParcelaRepository
    implements ParcelaRepository, ParcelaSyncRepository {
  HttpParcelaRepository({
    http.Client? client,
    this.timeout = const Duration(seconds: 15),
  }) : _client = client ?? http.Client(),
       _ownsClient = client == null;

  final http.Client _client;
  final bool _ownsClient;
  final Duration timeout;

  @override
  Future<ParcelasListadoResult> listar({required String workerPublicId}) async {
    final normalizedWorkerId = workerPublicId.trim();
    if (normalizedWorkerId.isEmpty) {
      return const ParcelasListadoResult(
        isSuccess: false,
        message: 'Vuelve a iniciar sesión para consultar las parcelas.',
      );
    }

    try {
      final url = ApiConfig.parcelasGetUrl.replace(
        queryParameters: {'trabajador_public_id': normalizedWorkerId},
      );
      final response = await _client
          .get(
            url,
            headers: const {
              'Accept': 'application/json',
              'ngrok-skip-browser-warning': 'true',
            },
          )
          .timeout(timeout);
      final body = ApiResponseParser.decodeBody(response.bodyBytes).trim();
      if (ApiResponseParser.looksLikeHtml(body)) {
        return const ParcelasListadoResult(
          isSuccess: false,
          message: 'El servidor no devolvió la lista de parcelas.',
        );
      }
      final decoded = jsonDecode(body);
      final data = decoded is Map
          ? Map<String, Object?>.from(decoded)
          : const <String, Object?>{};
      final statusIsSuccess =
          response.statusCode >= 200 && response.statusCode < 300;
      if (!statusIsSuccess || ApiResponseParser.backendSuccess(data) == false) {
        return ParcelasListadoResult(
          isSuccess: false,
          message:
              ApiResponseParser.messageFrom(data, body) ??
              'El servidor no pudo consultar las parcelas.',
        );
      }

      final rawParcelas = decoded is List ? decoded : _readParcelasList(data);
      final parcelas = <Terreno>[];
      for (final rawParcela in rawParcelas) {
        if (rawParcela is! Map) continue;
        final parcela = _terrenoFromBackend(
          Map<String, Object?>.from(rawParcela),
          fallbackWorkerPublicId: normalizedWorkerId,
        );
        if (parcela != null) parcelas.add(parcela);
      }
      return ParcelasListadoResult(
        isSuccess: true,
        parcelas: List.unmodifiable(parcelas),
        message: ApiResponseParser.messageFrom(data, ''),
      );
    } on TimeoutException {
      return const ParcelasListadoResult(
        isSuccess: false,
        message: 'El servidor tardó demasiado en consultar las parcelas.',
      );
    } on SocketException {
      return const ParcelasListadoResult(
        isSuccess: false,
        message: 'Sin conexión. Se mostrarán las parcelas guardadas.',
      );
    } on http.ClientException {
      return const ParcelasListadoResult(
        isSuccess: false,
        message: 'No se pudo conectar con el servidor de parcelas.',
      );
    } on FormatException {
      return const ParcelasListadoResult(
        isSuccess: false,
        message: 'El servidor devolvió una lista de parcelas no válida.',
      );
    }
  }

  @override
  Future<ParcelaResult> crear({
    required String workerPublicId,
    required Terreno terreno,
  }) async {
    if (workerPublicId.trim().isEmpty) {
      return const ParcelaResult(
        isSuccess: false,
        message: 'Vuelve a iniciar sesión para registrar la parcela.',
      );
    }

    return _post(
      _crearPayload(workerPublicId, terreno),
      successMessage: 'Parcela registrada correctamente.',
      failureMessage:
          'El servidor no pudo registrar la parcela. Inténtalo nuevamente.',
      timeoutMessage: 'El servidor tardó demasiado en registrar la parcela.',
    );
  }

  @override
  Future<ParcelaResult> editar({
    required String workerPublicId,
    required String parcelaPublicId,
    required Terreno terreno,
  }) {
    if (workerPublicId.trim().isEmpty) {
      return Future.value(
        const ParcelaResult(
          isSuccess: false,
          message: 'Vuelve a iniciar sesión para editar la parcela.',
        ),
      );
    }
    if (parcelaPublicId.trim().isEmpty) {
      return Future.value(
        const ParcelaResult(
          isSuccess: false,
          message:
              'Esta parcela no tiene el identificador del servidor y no se puede editar todavía.',
        ),
      );
    }

    return _post(
      _editarPayload(workerPublicId, parcelaPublicId, terreno),
      successMessage: 'Parcela actualizada correctamente.',
      failureMessage:
          'El servidor no pudo actualizar la parcela. Inténtalo nuevamente.',
      timeoutMessage: 'El servidor tardó demasiado en actualizar la parcela.',
    );
  }

  @override
  Future<ParcelaResult> eliminar({
    required String workerPublicId,
    required String parcelaPublicId,
  }) {
    if (workerPublicId.trim().isEmpty) {
      return Future.value(
        const ParcelaResult(
          isSuccess: false,
          message: 'Vuelve a iniciar sesión para eliminar la parcela.',
        ),
      );
    }
    if (parcelaPublicId.trim().isEmpty) {
      return Future.value(
        const ParcelaResult(
          isSuccess: false,
          message:
              'Esta parcela no tiene el identificador del servidor y no se puede eliminar todavía.',
        ),
      );
    }

    return _post(
      {
        'accion': 'eliminar',
        'trabajador_public_id': workerPublicId.trim(),
        'parcela_public_id': parcelaPublicId.trim(),
      },
      successMessage: 'Parcela eliminada correctamente.',
      failureMessage:
          'El servidor no pudo eliminar la parcela. Inténtalo nuevamente.',
      timeoutMessage: 'El servidor tardó demasiado en eliminar la parcela.',
    );
  }

  Future<ParcelaResult> _post(
    Map<String, Object?> payload, {
    required String successMessage,
    required String failureMessage,
    required String timeoutMessage,
  }) async {
    try {
      final response = await _client
          .post(
            ApiConfig.parcelasUrl,
            headers: const {
              'Accept': 'application/json',
              'Content-Type': 'application/json; charset=UTF-8',
              'ngrok-skip-browser-warning': 'true',
            },
            body: jsonEncode(payload),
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
        return ParcelaResult(
          isSuccess: true,
          message: message ?? successMessage,
          data: data,
          parcelaPublicId: _parcelaPublicIdFrom(data),
        );
      }

      return ParcelaResult(
        isSuccess: false,
        message: message ?? failureMessage,
        data: data,
        parcelaPublicId: _parcelaPublicIdFrom(data),
      );
    } on TimeoutException {
      return ParcelaResult(isSuccess: false, message: timeoutMessage);
    } on SocketException {
      return const ParcelaResult(
        isSuccess: false,
        message: 'No hay conexión con el servidor.',
      );
    } on http.ClientException {
      return const ParcelaResult(
        isSuccess: false,
        message: 'No se pudo conectar con el servidor.',
      );
    } on FormatException {
      return const ParcelaResult(
        isSuccess: false,
        message: 'El servidor devolvió una respuesta no válida.',
      );
    }
  }

  String _parcelaPublicIdFrom(Map<String, Object?> data) {
    String read(Map<Object?, Object?> source, List<String> keys) {
      for (final key in keys) {
        final value = source[key]?.toString().trim() ?? '';
        if (value.isNotEmpty) return value;
      }
      return '';
    }

    final direct = read(data, const ['parcela_public_id', 'parcelaPublicId']);
    if (direct.isNotEmpty) return direct;

    for (final containerKey in const ['parcela', 'data', 'resultado']) {
      final rawContainer = data[containerKey];
      if (rawContainer is! Map) continue;
      final nested = read(rawContainer, const [
        'parcela_public_id',
        'parcelaPublicId',
        'public_id',
        'publicId',
      ]);
      if (nested.isNotEmpty) return nested;

      final rawParcela = rawContainer['parcela'];
      if (rawParcela is Map) {
        final nestedParcela = read(rawParcela, const [
          'parcela_public_id',
          'parcelaPublicId',
          'public_id',
          'publicId',
        ]);
        if (nestedParcela.isNotEmpty) return nestedParcela;
      }
    }
    return '';
  }

  Map<String, Object?> _crearPayload(String workerPublicId, Terreno terreno) {
    final puntos = terreno.limite.isNotEmpty
        ? terreno.limite
        : [PuntoBorde(latitud: terreno.latitud, longitud: terreno.longitud)];

    return {
      'accion': 'crear',
      'trabajador_public_id': workerPublicId.trim(),
      'finca': {
        'nombre': terreno.fincaNombre,
        'propietario': terreno.propietario,
        'descripcion': terreno.fincaDescripcion,
      },
      'parcela': {
        'nombre': terreno.nombre,
        'descripcion': terreno.descripcion,
        'puntos': [
          for (var index = 0; index < puntos.length; index++)
            {
              'orden': index + 1,
              'latitud': puntos[index].latitud,
              'longitud': puntos[index].longitud,
            },
        ],
      },
    };
  }

  Map<String, Object?> _editarPayload(
    String workerPublicId,
    String parcelaPublicId,
    Terreno terreno,
  ) {
    final puntos = terreno.limite.isNotEmpty
        ? terreno.limite
        : [PuntoBorde(latitud: terreno.latitud, longitud: terreno.longitud)];

    return {
      'accion': 'editar',
      'trabajador_public_id': workerPublicId.trim(),
      'parcela_public_id': parcelaPublicId.trim(),
      'parcela': {
        'nombre': terreno.nombre,
        'descripcion': terreno.descripcion,
        'puntos': [
          for (final punto in puntos)
            {'latitud': punto.latitud, 'longitud': punto.longitud},
        ],
      },
    };
  }

  List<Object?> _readParcelasList(Map<String, Object?> data) {
    for (final key in const ['parcelas', 'data', 'resultado']) {
      final value = data[key];
      if (value is List) return value;
      if (value is Map) {
        final nested = value['parcelas'];
        if (nested is List) return nested;
      }
    }
    return const [];
  }

  Terreno? _terrenoFromBackend(
    Map<String, Object?> data, {
    required String fallbackWorkerPublicId,
  }) {
    String read(Map<String, Object?> source, List<String> keys) {
      for (final key in keys) {
        final value = source[key]?.toString().trim() ?? '';
        if (value.isNotEmpty && value.toLowerCase() != 'null') return value;
      }
      return '';
    }

    final publicId = read(data, const [
      'publicId',
      'public_id',
      'parcelaPublicId',
      'parcela_public_id',
    ]);
    if (publicId.isEmpty) return null;

    final rawFinca = data['finca'];
    final finca = rawFinca is Map
        ? rawFinca.map((key, value) => MapEntry(key.toString(), value))
        : const <String, Object?>{};
    final rawPuntos = data['puntos'];
    final orderedPoints = <({int orden, PuntoBorde punto})>[];
    if (rawPuntos is List) {
      for (var index = 0; index < rawPuntos.length; index++) {
        final rawPoint = rawPuntos[index];
        if (rawPoint is! Map) continue;
        final point = rawPoint.map(
          (key, value) => MapEntry(key.toString(), value),
        );
        final latitude = _asDouble(point['latitud'] ?? point['latitude']);
        final longitude = _asDouble(point['longitud'] ?? point['longitude']);
        if (latitude == null || longitude == null) continue;
        orderedPoints.add((
          orden: _asInt(point['orden']) ?? index + 1,
          punto: PuntoBorde(latitud: latitude, longitud: longitude),
        ));
      }
    }
    orderedPoints.sort((first, second) => first.orden.compareTo(second.orden));
    final points = orderedPoints.map((entry) => entry.punto).toList();
    final centerLatitude = points.isEmpty
        ? _asDouble(data['latitud'] ?? data['latitude']) ?? 0
        : points.fold<double>(0, (sum, point) => sum + point.latitud) /
              points.length;
    final centerLongitude = points.isEmpty
        ? _asDouble(data['longitud'] ?? data['longitude']) ?? 0
        : points.fold<double>(0, (sum, point) => sum + point.longitud) /
              points.length;
    final createdAtText = read(data, const [
      'createdAt',
      'created_at',
      'fechaCreacion',
      'fecha_creacion',
    ]);

    return Terreno(
      parcelaPublicId: publicId,
      // La consulta pertenece a la sesión actual. No confiamos en un UUID
      // distinto dentro de un elemento para evitar mezclar cuentas localmente.
      trabajadorPublicId: fallbackWorkerPublicId.trim().toLowerCase(),
      nombre: read(data, const ['nombre', 'name']),
      descripcion: read(data, const ['descripcion', 'description']),
      propietario: read(finca, const ['propietario', 'owner']),
      fincaNombre: read(finca, const ['nombre', 'name']),
      fincaDescripcion: read(finca, const ['descripcion', 'description']),
      latitud: centerLatitude,
      longitud: centerLongitude,
      creadoEn:
          DateTime.tryParse(createdAtText.replaceFirst(' ', 'T')) ??
          DateTime.now(),
      limite: List.unmodifiable(points),
    );
  }

  double? _asDouble(Object? value) {
    if (value is num) return value.toDouble();
    return double.tryParse(value?.toString() ?? '');
  }

  int? _asInt(Object? value) {
    if (value is num) return value.toInt();
    return int.tryParse(value?.toString() ?? '');
  }

  @override
  void dispose() {
    if (_ownsClient) _client.close();
  }
}
