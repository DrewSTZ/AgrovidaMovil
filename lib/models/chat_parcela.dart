import 'chat_local.dart';
import 'observacion_campo.dart';

class ObservacionChatServidor {
  const ObservacionChatServidor({
    required this.publicId,
    required this.datos,
    required this.estado,
    required this.observadaEn,
  });

  final String publicId;
  final ObservacionCampo datos;
  final String estado;
  final DateTime observadaEn;

  static ObservacionChatServidor? desdeJson(Object? valor, String parcela) {
    if (valor is! Map) return null;
    final id = ContactoChat.normalizarId(valor['publicId']);
    final estado = valor['status'];
    final fecha = DateTime.tryParse(valor['observedAt']?.toString() ?? '');
    final datos = ObservacionCampo.desdeJson({
      'parcelaPublicId': parcela,
      'titulo': valor['title'],
      'texto': valor['text'],
      'categoria': valor['category'],
      'requiereAtencion': valor['requiresAttention'],
    }, parcela);
    if (id == null ||
        estado is! String ||
        estado.trim().isEmpty ||
        fecha == null ||
        !fecha.isUtc ||
        datos == null) {
      return null;
    }
    return ObservacionChatServidor(
      publicId: id,
      datos: datos,
      estado: estado.trim(),
      observadaEn: fecha,
    );
  }

  Map<String, Object?> toJson() => {
    'publicId': publicId,
    'title': datos.titulo,
    'text': datos.texto,
    'category': datos.categoria.codigo,
    'requiresAttention': datos.requiereAtencion,
    'status': estado,
    'observedAt': observadaEn.toUtc().toIso8601String(),
  };

  @override
  bool operator ==(Object other) =>
      other is ObservacionChatServidor &&
      publicId == other.publicId &&
      datos == other.datos &&
      estado == other.estado &&
      observadaEn == other.observadaEn;

  @override
  int get hashCode => Object.hash(publicId, datos, estado, observadaEn);
}

class MensajeChatServidor {
  const MensajeChatServidor({
    required this.publicId,
    required this.clientPublicId,
    required this.parcelaPublicId,
    required this.texto,
    required this.enviadoEn,
    required this.remitenteUsuarioId,
    required this.remitenteTrabajadorId,
    required this.remitenteNombre,
    this.observacion,
  });

  final String publicId;
  final String clientPublicId;
  final String parcelaPublicId;
  final String texto;
  final DateTime enviadoEn;
  final String remitenteUsuarioId;
  final String? remitenteTrabajadorId;
  final String remitenteNombre;
  final ObservacionChatServidor? observacion;

  (String, String) get identidad => (remitenteUsuarioId, clientPublicId);

  bool esDe(String cuenta) =>
      cuenta == remitenteUsuarioId || cuenta == remitenteTrabajadorId;

  static MensajeChatServidor? desdeJson(Object? datos, String parcela) {
    if (datos is! Map) return null;
    final tipo = datos['type'];
    if (tipo != 'TEXTO' && tipo != 'OBSERVACION') return null;
    final id = ContactoChat.normalizarId(datos['publicId']);
    final idCliente = ContactoChat.normalizarId(datos['clientPublicId']);
    final remitente = datos['sender'];
    final fecha = DateTime.tryParse(datos['sentAt']?.toString() ?? '');
    final observacion = tipo == 'OBSERVACION'
        ? ObservacionChatServidor.desdeJson(datos['observation'], parcela)
        : null;
    final texto = tipo == 'OBSERVACION'
        ? observacion?.datos.texto
        : datos['text'];
    if (id == null ||
        idCliente == null ||
        remitente is! Map ||
        fecha == null ||
        !fecha.isUtc ||
        texto is! String ||
        texto.trim().isEmpty ||
        texto.runes.length > MensajeChat.maximoCaracteres ||
        (datos.containsKey('parcelPublicId') &&
            ContactoChat.normalizarId(datos['parcelPublicId']) != parcela)) {
      return null;
    }
    final usuario = ContactoChat.desdeDatos(
      remitente['userPublicId'],
      remitente['fullName'],
    );
    if (usuario == null) return null;
    return MensajeChatServidor(
      publicId: id,
      clientPublicId: idCliente,
      parcelaPublicId: parcela,
      texto: texto,
      enviadoEn: fecha,
      remitenteUsuarioId: usuario.publicId,
      remitenteTrabajadorId: ContactoChat.normalizarId(
        remitente['workerPublicId'],
      ),
      remitenteNombre: usuario.nombre,
      observacion: observacion,
    );
  }

  Map<String, Object?> toJson() => {
    'publicId': publicId,
    'clientPublicId': clientPublicId,
    'parcelPublicId': parcelaPublicId,
    'type': observacion == null ? 'TEXTO' : 'OBSERVACION',
    'text': observacion == null ? texto : null,
    if (observacion case final registro?) 'observation': registro.toJson(),
    'sentAt': enviadoEn.toUtc().toIso8601String(),
    'sender': {
      'userPublicId': remitenteUsuarioId,
      'workerPublicId': remitenteTrabajadorId,
      'fullName': remitenteNombre,
    },
  };
}

class MensajeGrupoChat {
  const MensajeGrupoChat({required this.enviosCercanos, this.servidor});

  final List<MensajeChat> enviosCercanos;
  final MensajeChatServidor? servidor;

  String get clientPublicId =>
      servidor?.clientPublicId ?? enviosCercanos.first.clientPublicId;
  String get texto => servidor?.texto ?? enviosCercanos.first.texto;
  DateTime get creadoEn =>
      enviosCercanos.firstOrNull?.creadoEn ?? servidor!.enviadoEn;
  String get remitenteNombre =>
      servidor?.remitenteNombre ?? enviosCercanos.first.remitenteNombre;
  ObservacionCampo? get observacion => servidor == null
      ? enviosCercanos.firstOrNull?.observacion
      : servidor!.observacion?.datos;

  bool esPropio(String cuenta) =>
      servidor?.esDe(cuenta) ?? enviosCercanos.first.esPropio(cuenta);
}
