import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import '../core/network/api_response_parser.dart';
import '../config/api_config.dart';
import '../models/banana_diagnosis.dart';
import '../models/banana_leaf_validation.dart';

class DiagnosticoUpload {
  const DiagnosticoUpload({
    required this.workerPublicId,
    required this.parcelaPublicId,
    this.cicloPublicId,
    required this.imagePath,
    required this.imageName,
    required this.origin,
    required this.capturedAt,
    required this.diagnosis,
    required this.leafValidation,
    required this.confidenceThreshold,
  });

  final String workerPublicId;
  final String parcelaPublicId;
  final String? cicloPublicId;
  final String imagePath;
  final String imageName;
  final String origin;
  final DateTime capturedAt;
  final BananaDiagnosisResult diagnosis;
  final BananaLeafValidationResult leafValidation;
  final double confidenceThreshold;
}

class DiagnosticoApiResult {
  const DiagnosticoApiResult({
    required this.isSuccess,
    required this.message,
    this.data = const {},
    this.fotoPublicId = '',
    this.diagnosticoPublicId = '',
  });

  final bool isSuccess;
  final String message;
  final Map<String, Object?> data;
  final String fotoPublicId;
  final String diagnosticoPublicId;
}

abstract interface class DiagnosticoApiRepository {
  Future<DiagnosticoApiResult> crear(DiagnosticoUpload upload);

  void dispose();
}

class HttpDiagnosticoApiRepository implements DiagnosticoApiRepository {
  HttpDiagnosticoApiRepository({
    http.Client? client,
    this.timeout = const Duration(seconds: 30),
  }) : _client = client ?? http.Client(),
       _ownsClient = client == null;

  final http.Client _client;
  final bool _ownsClient;
  final Duration timeout;

  @override
  Future<DiagnosticoApiResult> crear(DiagnosticoUpload upload) async {
    if (upload.workerPublicId.trim().isEmpty) {
      return const DiagnosticoApiResult(
        isSuccess: false,
        message: 'Vuelve a iniciar sesión para guardar el diagnóstico.',
      );
    }
    if (upload.parcelaPublicId.trim().isEmpty) {
      return const DiagnosticoApiResult(
        isSuccess: false,
        message: 'Selecciona una parcela registrada en el servidor.',
      );
    }
    if (!upload.leafValidation.isBananaLeaf) {
      return const DiagnosticoApiResult(
        isSuccess: false,
        message: 'Solo se pueden guardar fotografías de hojas de banano.',
      );
    }

    final image = File(upload.imagePath);
    if (!await image.exists()) {
      return const DiagnosticoApiResult(
        isSuccess: false,
        message: 'La fotografía ya no está disponible en el dispositivo.',
      );
    }

    try {
      final request = http.MultipartRequest('POST', ApiConfig.diagnosticosUrl)
        ..headers.addAll(const {
          'Accept': 'application/json',
          'ngrok-skip-browser-warning': 'true',
        })
        ..fields['datos'] = jsonEncode(_payload(upload))
        ..files.add(
          await http.MultipartFile.fromPath(
            'imagen',
            upload.imagePath,
            filename: upload.imageName,
          ),
        );

      final streamedResponse = await _client.send(request).timeout(timeout);
      final bytes = await streamedResponse.stream.toBytes();
      final body = ApiResponseParser.decodeBody(bytes).trim();
      final data = ApiResponseParser.decodeObject(body);
      final message = ApiResponseParser.messageFrom(
        data,
        body,
        maximumRawLength: 220,
      );
      final statusIsSuccess =
          streamedResponse.statusCode >= 200 &&
          streamedResponse.statusCode < 300;
      final backendSuccess = ApiResponseParser.backendSuccess(data);

      if (statusIsSuccess &&
          backendSuccess != false &&
          !ApiResponseParser.looksLikeHtml(body)) {
        return DiagnosticoApiResult(
          isSuccess: true,
          message: message ?? 'Fotografía y diagnóstico guardados.',
          data: data,
          fotoPublicId: _publicIdFrom(data, 'foto'),
          diagnosticoPublicId: _publicIdFrom(data, 'diagnostico'),
        );
      }

      return DiagnosticoApiResult(
        isSuccess: false,
        message:
            message ??
            'El servidor no pudo guardar el diagnóstico. Inténtalo nuevamente.',
        data: data,
      );
    } on TimeoutException {
      return const DiagnosticoApiResult(
        isSuccess: false,
        message: 'El servidor tardó demasiado en guardar el diagnóstico.',
      );
    } on SocketException {
      return const DiagnosticoApiResult(
        isSuccess: false,
        message: 'No hay conexión con el servidor.',
      );
    } on http.ClientException {
      return const DiagnosticoApiResult(
        isSuccess: false,
        message: 'No se pudo conectar con el servidor.',
      );
    } on FormatException {
      return const DiagnosticoApiResult(
        isSuccess: false,
        message: 'El servidor devolvió una respuesta no válida.',
      );
    }
  }

  Map<String, Object?> _payload(DiagnosticoUpload upload) {
    final diagnosis = upload.diagnosis;
    final leafValidation = upload.leafValidation;
    return {
      'accion': 'crear',
      'trabajador_public_id': upload.workerPublicId.trim(),
      'foto': {
        'parcela_public_id': upload.parcelaPublicId.trim(),
        'ciclo_public_id': _nullableText(upload.cicloPublicId),
        'origen': upload.origin.trim().toUpperCase(),
        'fecha_captura': _toBackendDateTime(upload.capturedAt),
      },
      'diagnostico': {
        'resultado_estado': diagnosis.isConclusive
            ? 'CONCLUYENTE'
            : 'NO_CONCLUYENTE',
        'clase_predicha': _label(diagnosis.predictedLabel),
        'confianza': diagnosis.confidence,
        'probabilidades': {
          'cordana': diagnosis.probabilities[BananaDiagnosisLabel.cordana] ?? 0,
          'pestalotiopsis':
              diagnosis.probabilities[BananaDiagnosisLabel.pestalotiopsis] ?? 0,
          'sigatoka':
              diagnosis.probabilities[BananaDiagnosisLabel.sigatoka] ?? 0,
          'saludable':
              diagnosis.probabilities[BananaDiagnosisLabel.saludable] ?? 0,
        },
        'umbral_confianza': upload.confidenceThreshold,
        'confianza_hoja_banano': leafValidation.bananaProbability,
        'nombre_modelo': _modelName(diagnosis.modelVersion),
        'version_modelo': _modelVersion(diagnosis.modelVersion),
        'version_modelo_filtro': _modelVersion(leafValidation.modelVersion),
        'tiempo_inferencia_ms': diagnosis.elapsed.inMilliseconds,
        'estado_revision': 'PENDIENTE',
      },
    };
  }

  String _label(BananaDiagnosisLabel label) => switch (label) {
    BananaDiagnosisLabel.cordana => 'CORDANA',
    BananaDiagnosisLabel.pestalotiopsis => 'PESTALOTIOPSIS',
    BananaDiagnosisLabel.saludable => 'SALUDABLE',
    BananaDiagnosisLabel.sigatoka => 'SIGATOKA',
    BananaDiagnosisLabel.noConcluyente => 'NO_CONCLUYENTE',
  };

  String _modelName(String value) {
    final normalized = value.trim();
    final match = RegExp(r'^(.*)-(v\d+)$').firstMatch(normalized);
    return match?.group(1) ?? normalized;
  }

  String _modelVersion(String value) {
    final normalized = value.trim();
    final match = RegExp(r'^(.*)-(v\d+)$').firstMatch(normalized);
    return match?.group(2) ?? normalized;
  }

  String? _nullableText(String? value) {
    final normalized = value?.trim() ?? '';
    return normalized.isEmpty ? null : normalized;
  }

  String _toBackendDateTime(DateTime dateTime) {
    final local = dateTime.toLocal();
    String two(int value) => value.toString().padLeft(2, '0');
    final offset = local.timeZoneOffset;
    final sign = offset.isNegative ? '-' : '+';
    final absoluteMinutes = offset.inMinutes.abs();
    final offsetHours = absoluteMinutes ~/ 60;
    final offsetMinutes = absoluteMinutes % 60;
    return '${local.year}-${two(local.month)}-${two(local.day)}T'
        '${two(local.hour)}:${two(local.minute)}:${two(local.second)}'
        '$sign${two(offsetHours)}:${two(offsetMinutes)}';
  }

  String _publicIdFrom(Map<String, Object?> data, String resource) {
    String read(Map<Object?, Object?> source) {
      for (final key in [
        '${resource}_public_id',
        '${resource}PublicId',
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
    for (final key in [resource, 'data', 'resultado']) {
      final nested = data[key];
      if (nested is Map) {
        final value = read(nested);
        if (value.isNotEmpty) return value;
        final resourceData = nested[resource];
        if (resourceData is Map) {
          final nestedValue = read(resourceData);
          if (nestedValue.isNotEmpty) return nestedValue;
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
