import 'dart:convert';

import 'package:http/http.dart' as http;

import '../config/api_config.dart';
import '../core/network/api_response_parser.dart';
import '../models/chat_local.dart';
import '../models/chat_parcela.dart';
import '../models/observacion_campo.dart';
import 'auth_repository.dart';

class ChatParcelaApiException implements Exception {
  const ChatParcelaApiException(this.mensaje, {this.estado});

  final String mensaje;
  final int? estado;
}

class ChatParcelaApi {
  ChatParcelaApi({http.Client? client})
    : _client = client ?? http.Client(),
      _propio = client == null;

  static const _timeout = Duration(seconds: 12);
  final http.Client _client;
  final bool _propio;

  Future<List<MensajeChatServidor>> listar({
    required AuthenticatedUser usuario,
    required String parcelaPublicId,
  }) async {
    final respuesta = await _client
        .get(
          ApiConfig.mensajesGetUrl.replace(
            queryParameters: {'parcela_public_id': parcelaPublicId},
          ),
          headers: _headers(usuario),
        )
        .timeout(_timeout);
    final datos = _respuestaJson(respuesta);
    final filas = datos['messages'];
    if (ContactoChat.normalizarId(datos['parcelPublicId']) != parcelaPublicId ||
        filas is! List) {
      throw const FormatException(
        'El servidor devolvió un historial inválido.',
      );
    }
    final mensajes = <MensajeChatServidor>[];
    for (final fila in filas.whereType<Map>()) {
      final mensaje = MensajeChatServidor.desdeJson(fila, parcelaPublicId);
      if (mensaje != null) {
        mensajes.add(mensaje);
      } else if (fila['type'] == 'TEXTO') {
        throw const FormatException(
          'El servidor devolvió un mensaje inválido.',
        );
      }
    }
    return mensajes;
  }

  Future<MensajeChatServidor> enviar({
    required AuthenticatedUser usuario,
    required String parcelaPublicId,
    required MensajeChat mensaje,
  }) async {
    if (mensaje.observacion case final observacion?) {
      return _enviarObservacion(
        usuario: usuario,
        parcelaPublicId: parcelaPublicId,
        clientPublicId: mensaje.clientPublicId,
        observacion: observacion,
      );
    }
    final respuesta = await _client
        .post(
          ApiConfig.mensajesUrl,
          headers: {
            ..._headers(usuario),
            'Content-Type': 'application/json; charset=utf-8',
          },
          body: jsonEncode({
            'parcela_public_id': parcelaPublicId,
            'client_public_id': mensaje.clientPublicId,
            'tipo': 'TEXTO',
            'texto': mensaje.texto,
          }),
        )
        .timeout(_timeout);
    final datos = _respuestaJson(respuesta)['data'];
    final guardado = MensajeChatServidor.desdeJson(datos, parcelaPublicId);
    if (datos is! Map ||
        ContactoChat.normalizarId(datos['parcelPublicId']) != parcelaPublicId ||
        guardado == null ||
        guardado.observacion != null ||
        guardado.clientPublicId != mensaje.clientPublicId ||
        guardado.texto != mensaje.texto ||
        guardado.remitenteUsuarioId !=
            ContactoChat.normalizarId(usuario.publicId)) {
      throw const FormatException(
        'El servidor no confirmó el mensaje enviado.',
      );
    }
    return guardado;
  }

  Future<MensajeChatServidor> _enviarObservacion({
    required AuthenticatedUser usuario,
    required String parcelaPublicId,
    required String clientPublicId,
    required ObservacionCampo observacion,
  }) async {
    if (!usuario.puedeCrearObservaciones) {
      throw const ChatParcelaApiException(
        'Solo un supervisor puede crear observaciones.',
        estado: 403,
      );
    }
    if (observacion.parcelaPublicId != parcelaPublicId) {
      throw ArgumentError('La observación pertenece a otra parcela.');
    }
    final respuesta = await _client
        .post(
          ApiConfig.observacionesUrl,
          headers: {
            ..._headers(usuario),
            'Content-Type': 'application/json; charset=utf-8',
          },
          body: jsonEncode({
            ...observacion.toJson(),
            'client_public_id': clientPublicId,
          }),
        )
        .timeout(_timeout);
    final datos = _respuestaJson(respuesta)['data'];
    final mensaje = datos is Map ? datos['message'] : null;
    final guardado = mensaje is Map && datos is Map
        ? MensajeChatServidor.desdeJson({
            ...mensaje,
            'observation': datos['observation'],
          }, parcelaPublicId)
        : null;
    if (guardado == null ||
        guardado.clientPublicId != clientPublicId ||
        guardado.observacion?.datos != observacion ||
        guardado.remitenteUsuarioId !=
            ContactoChat.normalizarId(usuario.publicId) ||
        guardado.remitenteTrabajadorId !=
            ContactoChat.normalizarId(usuario.workerPublicId)) {
      throw const FormatException(
        'El servidor no confirmó la observación enviada.',
      );
    }
    return guardado;
  }

  Map<String, String> _headers(AuthenticatedUser usuario) {
    final token = usuario.accessToken.trim();
    if (token.isEmpty) {
      throw const ChatParcelaApiException(
        'Vuelve a iniciar sesión para sincronizar el chat.',
        estado: 401,
      );
    }
    return {
      'Accept': 'application/json',
      'ngrok-skip-browser-warning': 'true',
      'Authorization': 'Bearer $token',
    };
  }

  Map<String, Object?> _respuestaJson(http.Response respuesta) {
    final estado = respuesta.statusCode;
    if (estado == 401) {
      throw const ChatParcelaApiException(
        'Vuelve a iniciar sesión para sincronizar el chat.',
        estado: 401,
      );
    }
    if (estado == 403) {
      throw const ChatParcelaApiException(
        'El servidor rechazó el acceso al chat de esta parcela.',
        estado: 403,
      );
    }
    final cuerpo = ApiResponseParser.decodeBody(respuesta.bodyBytes);
    final datos = ApiResponseParser.decodeObject(cuerpo);
    if (estado < 200 ||
        estado >= 300 ||
        ApiResponseParser.backendSuccess(datos) != true) {
      throw ChatParcelaApiException(
        ApiResponseParser.messageFrom(datos, '') ??
            'El servidor de mensajes no respondió correctamente.',
        estado: estado,
      );
    }
    return datos;
  }

  void dispose() {
    if (_propio) _client.close();
  }
}
