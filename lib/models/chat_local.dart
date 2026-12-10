import 'dart:convert';

import 'observacion_campo.dart';

class ContactoChat {
  const ContactoChat({required this.publicId, required this.nombre});

  static const _prefijo = 'agrovida-chat-v1:';
  static final _uuid = RegExp(
    r'^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$',
  );

  final String publicId;
  final String nombre;

  static String? normalizarId(Object? valor) {
    if (valor is! String) return null;
    final id = valor.trim().toLowerCase();
    return _uuid.hasMatch(id) ? id : null;
  }

  static ContactoChat? desdeDatos(Object? id, Object? nombre) {
    final publicId = normalizarId(id);
    final nombreVisible = nombre is String ? nombre.trim() : '';
    if (publicId == null ||
        nombreVisible.isEmpty ||
        nombreVisible.length > 150) {
      return null;
    }
    return ContactoChat(publicId: publicId, nombre: nombreVisible);
  }

  String get codigo {
    final datos = {'publicId': publicId, 'nombre': nombre};
    return '$_prefijo${base64Url.encode(utf8.encode(jsonEncode(datos)))}';
  }

  static ContactoChat? desdeCodigo(String entrada) {
    final texto = entrada.trim();
    if (!texto.startsWith(_prefijo) || texto.length > 2048) return null;
    try {
      final datos = jsonDecode(
        utf8.decode(base64Url.decode(texto.substring(_prefijo.length))),
      );
      return datos is Map
          ? desdeDatos(datos['publicId'], datos['nombre'])
          : null;
    } on FormatException {
      return null;
    }
  }
}

class MensajeChat {
  const MensajeChat({
    required this.clientPublicId,
    required this.remitentePublicId,
    required this.destinatario,
    required this.texto,
    required this.creadoEn,
    this.remitenteNombre = '',
    this.entregado = false,
    this.observacion,
  });

  static const maximoCaracteres = 2000;

  final String clientPublicId;
  final String remitentePublicId;
  final ContactoChat destinatario;
  final String texto;
  final DateTime creadoEn;
  final String remitenteNombre;
  final bool entregado;
  final ObservacionCampo? observacion;

  bool esPropio(String cuenta) => remitentePublicId == cuenta;

  ContactoChat contactoPara(String cuenta) => esPropio(cuenta)
      ? destinatario
      : ContactoChat(publicId: remitentePublicId, nombre: remitenteNombre);

  MensajeChat conEntrega() => MensajeChat(
    clientPublicId: clientPublicId,
    remitentePublicId: remitentePublicId,
    destinatario: destinatario,
    texto: texto,
    creadoEn: creadoEn,
    remitenteNombre: remitenteNombre,
    entregado: true,
    observacion: observacion,
  );

  Map<String, Object?> toJson({bool incluirObservacion = true}) => {
    'client_public_id': clientPublicId,
    'remitente_public_id': remitentePublicId,
    'destinatario_public_id': destinatario.publicId,
    'destinatario_nombre': destinatario.nombre,
    'texto': observacion?.titulo ?? texto,
    'creado_en': creadoEn.toUtc().toIso8601String(),
    if (remitenteNombre.isNotEmpty) 'remitente_nombre': remitenteNombre,
    if (observacion case final observacion?) ...{
      'tipo': 'OBSERVACION',
      if (incluirObservacion) 'observacion': observacion.toJson(),
    },
  };

  static MensajeChat? desdeJson(
    Object? datos, {
    String? parcelaPublicId,
    ObservacionCampo? observacionGuardada,
  }) {
    if (datos is! Map) return null;
    final id = ContactoChat.normalizarId(datos['client_public_id']);
    final remitente = ContactoChat.normalizarId(datos['remitente_public_id']);
    final destinatario = ContactoChat.desdeDatos(
      datos['destinatario_public_id'],
      datos['destinatario_nombre'],
    );
    final texto = datos['texto'];
    final fecha = DateTime.tryParse(datos['creado_en']?.toString() ?? '');
    final tipo = datos['tipo'];
    if (tipo != null && tipo != 'TEXTO' && tipo != 'OBSERVACION') return null;
    final esObservacion = tipo == 'OBSERVACION';
    final observacion = esObservacion && parcelaPublicId != null
        ? observacionGuardada ??
              ObservacionCampo.desdeJson(datos['observacion'], parcelaPublicId)
        : null;
    if (id == null ||
        remitente == null ||
        destinatario == null ||
        destinatario.publicId == remitente ||
        (esObservacion && observacion == null) ||
        texto is! String ||
        texto.trim().isEmpty ||
        texto.runes.length > maximoCaracteres ||
        fecha == null) {
      return null;
    }
    return MensajeChat(
      clientPublicId: id,
      remitentePublicId: remitente,
      destinatario: destinatario,
      texto: observacion?.texto ?? texto,
      creadoEn: fecha,
      remitenteNombre: datos['remitente_nombre'] is String
          ? datos['remitente_nombre'] as String
          : '',
      observacion: observacion,
    );
  }
}

class ConversacionLocal {
  const ConversacionLocal({required this.contacto, required this.mensajes});

  final ContactoChat contacto;
  final List<MensajeChat> mensajes;
}
