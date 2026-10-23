import 'dart:convert';

/// Normaliza las respuestas de los endpoints PHP de AgroVida.
///
/// Algunos endpoints responden con nombres distintos para el estado y otros
/// pueden omitir el charset. Mantener estas reglas aquí evita que cada
/// repositorio interprete una misma respuesta de manera diferente.
abstract final class ApiResponseParser {
  static Map<String, Object?> decodeObject(String body) {
    if (body.isEmpty || looksLikeHtml(body)) return const {};
    try {
      final decoded = jsonDecode(body);
      if (decoded is! Map) return const {};
      return Map<String, Object?>.from(decoded);
    } on FormatException {
      return const {};
    }
  }

  static String decodeBody(List<int> bytes) {
    try {
      return utf8.decode(bytes);
    } on FormatException {
      return latin1.decode(bytes);
    }
  }

  static bool? backendSuccess(
    Map<String, Object?> data, {
    Iterable<String> extraSuccessKeys = const [],
    bool inferFailureFromMessage = false,
  }) {
    final error = data['error'];
    if (error != null && error != false && error.toString().trim().isNotEmpty) {
      return false;
    }

    for (final key in ['success', 'ok', ...extraSuccessKeys]) {
      final value = data[key];
      if (value is bool) return value;
      if (value is num) return value != 0;
      if (value is String) {
        final normalized = value.toLowerCase().trim();
        if (const {
          'true',
          'ok',
          'success',
          'exito',
          'éxito',
        }.contains(normalized)) {
          return true;
        }
        if (const {'false', 'error', 'failed', 'fallo'}.contains(normalized)) {
          return false;
        }
      }
    }

    final status = (data['status'] ?? data['estado'])
        ?.toString()
        .toLowerCase()
        .trim();
    if (status != null) {
      if (const {'ok', 'success', 'exito', 'éxito'}.contains(status)) {
        return true;
      }
      if (const {'error', 'failed', 'fallo'}.contains(status)) return false;
    }

    if (inferFailureFromMessage) {
      final message = messageFrom(data, '');
      if (message != null) {
        final normalized = message.toLowerCase();
        if (const {
          'incorrect',
          'invál',
          'invalid',
          'deneg',
          'no existe',
          'error',
          'falló',
        }.any(normalized.contains)) {
          return false;
        }
      }
    }
    return null;
  }

  static String? messageFrom(
    Map<String, Object?> data,
    String rawBody, {
    int maximumRawLength = 180,
  }) {
    for (final key in const {
      'mensaje',
      'message',
      'error',
      'detalle',
      'detail',
    }) {
      final value = data[key];
      if (value is String && value.trim().isNotEmpty) return value.trim();
    }
    if (data.isEmpty && rawBody.isNotEmpty && !looksLikeHtml(rawBody)) {
      return rawBody.length <= maximumRawLength ? rawBody : null;
    }
    return null;
  }

  static bool looksLikeHtml(String value) {
    final normalized = value.toLowerCase();
    return normalized.startsWith('<!doctype html') ||
        normalized.startsWith('<html');
  }
}
