import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import '../core/network/api_response_parser.dart';
import '../config/api_config.dart';

class LoginResult {
  const LoginResult({
    required this.isSuccess,
    this.message,
    this.data = const {},
  });

  final bool isSuccess;
  final String? message;
  final Map<String, Object?> data;
}

class AuthenticatedUser {
  const AuthenticatedUser({
    this.publicId = '',
    this.workerPublicId = '',
    this.accessToken = '',
    required this.username,
    required this.email,
    required this.names,
    required this.lastNames,
    required this.role,
  });

  final String publicId;
  final String workerPublicId;
  final String accessToken;
  final String username;
  final String email;
  final String names;
  final String lastNames;
  final String role;

  bool get esAdministrador => role.trim().toLowerCase() == 'administrador';

  bool get puedeAdministrarTerrenos =>
      esAdministrador && workerPublicId.trim().isNotEmpty;

  bool get puedeCrearActividades =>
      esAdministrador && workerPublicId.trim().isNotEmpty;

  bool get puedeCrearObservaciones =>
      role.trim().toLowerCase() == 'supervisor' &&
      workerPublicId.trim().isNotEmpty;

  bool get puedeEjecutarActividades =>
      workerPublicId.trim().isNotEmpty &&
      switch (role.trim().toLowerCase()) {
        'trabajador' || 'supervisor' => true,
        _ => false,
      };

  bool tieneParcelaAsignada(String trabajadorPublicId) {
    final workerId = workerPublicId.trim().toLowerCase();
    return workerId.isNotEmpty &&
        trabajadorPublicId.trim().toLowerCase() == workerId;
  }

  factory AuthenticatedUser.fromLoginData(
    Map<String, Object?> data, {
    required String fallbackIdentifier,
  }) {
    final rawUser = data['user'];
    final user = rawUser is Map
        ? rawUser.map((key, value) => MapEntry(key.toString(), value))
        : const <String, Object?>{};
    final rawWorker = data['worker'];
    final worker = rawWorker is Map
        ? rawWorker.map((key, value) => MapEntry(key.toString(), value))
        : const <String, Object?>{};

    String read(String key) => user[key]?.toString().trim() ?? '';
    String readWorker(String key) => worker[key]?.toString().trim() ?? '';

    final username = read('username');
    final email = read('email');
    return AuthenticatedUser(
      publicId: read('publicId'),
      workerPublicId: readWorker('publicId'),
      accessToken: _leerAccessToken(data['accessToken']),
      username: username.isNotEmpty ? username : fallbackIdentifier,
      email: email.isNotEmpty
          ? email
          : (fallbackIdentifier.contains('@') ? fallbackIdentifier : ''),
      names: read('names'),
      lastNames: read('lastNames'),
      role: read('role'),
    );
  }

  factory AuthenticatedUser.fromStoredData(Map<String, Object?> data) {
    String read(String key) => data[key]?.toString().trim() ?? '';

    return AuthenticatedUser(
      publicId: read('publicId'),
      workerPublicId: read('workerPublicId'),
      accessToken: _leerAccessToken(data['accessToken']),
      username: read('username'),
      email: read('email'),
      names: read('names'),
      lastNames: read('lastNames'),
      role: read('role'),
    );
  }

  Map<String, Object?> toStoredData() => {
    'publicId': publicId,
    'workerPublicId': workerPublicId,
    if (accessToken.isNotEmpty) 'accessToken': accessToken,
    'username': username,
    'email': email,
    'names': names,
    'lastNames': lastNames,
    'role': role,
  };

  static final _formatoToken = RegExp(r'^[0-9a-fA-F]{64}$');

  static String _leerAccessToken(Object? value) {
    final token = value is String ? value.trim() : '';
    return _formatoToken.hasMatch(token) ? token : '';
  }

  String get displayName {
    final fullName = [
      names,
      lastNames,
    ].where((part) => part.isNotEmpty).join(' ');
    if (fullName.isNotEmpty) return fullName;
    if (username.isNotEmpty) return username;
    return email;
  }

  String get accountIdentifier => email.isNotEmpty ? email : username;

  String get initials {
    final parts = displayName
        .split(RegExp(r'\s+'))
        .where((part) => part.isNotEmpty)
        .toList();
    if (parts.isEmpty) return 'A';
    if (parts.length == 1) return parts.first[0].toUpperCase();
    return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
  }
}

abstract interface class AuthRepository {
  Future<LoginResult> login({
    required String usuario,
    required String contrasena,
  });

  void dispose();
}

class HttpAuthRepository implements AuthRepository {
  HttpAuthRepository({
    http.Client? client,
    this.timeout = const Duration(seconds: 15),
  }) : _client = client ?? http.Client(),
       _ownsClient = client == null;

  final http.Client _client;
  final bool _ownsClient;
  final Duration timeout;

  @override
  Future<LoginResult> login({
    required String usuario,
    required String contrasena,
  }) async {
    try {
      final response = await _client
          .post(
            ApiConfig.loginUrl,
            headers: const {
              'Accept': 'application/json',
              'Content-Type': 'application/json; charset=UTF-8',
              // Evita la página informativa de ngrok en solicitudes de API.
              'ngrok-skip-browser-warning': 'true',
            },
            body: jsonEncode({'usuario': usuario, 'contrasena': contrasena}),
          )
          .timeout(timeout);

      final body = ApiResponseParser.decodeBody(response.bodyBytes).trim();
      final data = ApiResponseParser.decodeObject(body);
      final message = ApiResponseParser.messageFrom(data, body);
      final statusIsSuccess =
          response.statusCode >= 200 && response.statusCode < 300;
      final backendSuccess = ApiResponseParser.backendSuccess(
        data,
        extraSuccessKeys: const ['autenticado', 'authenticated'],
        inferFailureFromMessage: true,
      );

      if (statusIsSuccess &&
          backendSuccess != false &&
          !ApiResponseParser.looksLikeHtml(body)) {
        return LoginResult(isSuccess: true, message: message, data: data);
      }

      return LoginResult(
        isSuccess: false,
        message:
            message ??
            (response.statusCode == 401 || response.statusCode == 403
                ? 'Usuario o contraseña incorrectos.'
                : 'No se pudo iniciar sesión. Inténtalo nuevamente.'),
        data: data,
      );
    } on TimeoutException {
      return const LoginResult(
        isSuccess: false,
        message: 'El servidor tardó demasiado en responder.',
      );
    } on SocketException {
      return const LoginResult(
        isSuccess: false,
        message: 'No hay conexión con el servidor.',
      );
    } on http.ClientException {
      return const LoginResult(
        isSuccess: false,
        message: 'No se pudo conectar con el servidor.',
      );
    } on FormatException {
      return const LoginResult(
        isSuccess: false,
        message: 'El servidor devolvió una respuesta no válida.',
      );
    }
  }

  @override
  void dispose() {
    if (_ownsClient) _client.close();
  }
}
