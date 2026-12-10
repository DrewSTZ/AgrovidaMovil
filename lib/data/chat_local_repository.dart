import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as path;
import 'package:path_provider/path_provider.dart';
import 'package:uuid/uuid.dart';

import '../models/chat_local.dart';
import '../models/chat_parcela.dart';
import '../models/observacion_campo.dart';

typedef _HistorialGuardado = ({
  List<MensajeChat> cercanos,
  Map<(String, String), MensajeChatServidor> servidor,
});

class ChatLocalRepository {
  ChatLocalRepository({
    Future<Directory> Function()? directorio,
    String? parcelaPublicId,
  }) : parcelaPublicId = parcelaPublicId == null
           ? null
           : ContactoChat.normalizarId(parcelaPublicId) ??
                 (throw ArgumentError(
                   'La parcela debe tener un identificador válido.',
                 )),
       _directorio = directorio ?? getApplicationSupportDirectory;

  static final instance = ChatLocalRepository();

  final String? parcelaPublicId;
  final Future<Directory> Function() _directorio;
  Future<void> _ultimaEscritura = Future.value();

  Future<List<ConversacionLocal>> listar(String cuentaPublicId) async {
    final cuenta = _validarCuenta(cuentaPublicId);
    await _ultimaEscritura;
    final conversaciones = <String, List<MensajeChat>>{};
    for (final mensaje in (await _leer(cuenta)).cercanos) {
      final id = mensaje.contactoPara(cuenta).publicId;
      final anteriores = conversaciones.remove(id) ?? [];
      conversaciones[id] = anteriores..add(mensaje);
    }
    return List.unmodifiable(
      conversaciones.values.toList().reversed.map(
        (mensajes) => ConversacionLocal(
          contacto: mensajes.last.contactoPara(cuenta),
          mensajes: List.unmodifiable(mensajes),
        ),
      ),
    );
  }

  Future<List<MensajeGrupoChat>> listarGrupo(String cuentaPublicId) async {
    final cuenta = _validarCuenta(cuentaPublicId);
    await _ultimaEscritura;
    final historial = await _leer(cuenta);
    final cercanos = <(String, String), List<MensajeChat>>{};
    for (final mensaje in historial.cercanos) {
      (cercanos[(mensaje.remitentePublicId, mensaje.clientPublicId)] ??= [])
          .add(mensaje);
    }

    final mensajes = <MensajeGrupoChat>[];
    for (final remoto in historial.servidor.values) {
      final local = [
        ...?cercanos.remove(remoto.identidad),
        if (remoto.remitenteTrabajadorId case final trabajador?)
          ...?cercanos.remove((trabajador, remoto.clientPublicId)),
      ];
      mensajes.add(MensajeGrupoChat(enviosCercanos: local, servidor: remoto));
    }
    mensajes.addAll(
      cercanos.values.map((envios) => MensajeGrupoChat(enviosCercanos: envios)),
    );
    return mensajes..sort((a, b) {
      final fecha = a.creadoEn.compareTo(b.creadoEn);
      return fecha != 0 ? fecha : a.clientPublicId.compareTo(b.clientPublicId);
    });
  }

  Future<List<MensajeChat>> pendientesServidor(String cuentaPublicId) async {
    final cuenta = _validarCuenta(cuentaPublicId);
    await _ultimaEscritura;
    final historial = await _leer(cuenta);
    final registrados = {
      for (final remoto in historial.servidor.values)
        if (remoto.esDe(cuenta)) remoto.clientPublicId,
    };
    return [
      for (final mensaje in historial.cercanos)
        if (mensaje.esPropio(cuenta) && registrados.add(mensaje.clientPublicId))
          mensaje,
    ];
  }

  Future<bool> guardarServidor(
    String cuentaPublicId,
    Iterable<MensajeChatServidor> mensajes,
  ) {
    final cuenta = _validarCuenta(cuentaPublicId);
    final parcela = parcelaPublicId;
    if (parcela == null) throw StateError('Falta el grupo de la parcela.');
    return _escribir(() async {
      final existentes = (await _leer(cuenta)).servidor;
      final nuevos = <Map<String, Object?>>[];
      for (final mensaje in mensajes) {
        if (mensaje.parcelaPublicId != parcela) {
          throw const FormatException('El mensaje pertenece a otra parcela.');
        }
        final anterior = existentes[mensaje.identidad];
        if (anterior != null &&
            (anterior.publicId != mensaje.publicId ||
                anterior.observacion?.publicId !=
                    mensaje.observacion?.publicId ||
                anterior.observacion == mensaje.observacion)) {
          continue;
        }
        existentes[mensaje.identidad] = mensaje;
        nuevos.add(mensaje.toJson());
      }
      if (nuevos.isEmpty) return false;
      await _agregar(cuenta, {'servidor': nuevos});
      return true;
    });
  }

  Future<MensajeChat> guardar({
    required String cuentaPublicId,
    required ContactoChat destinatario,
    required String texto,
  }) async {
    final cuenta = _validarCuenta(cuentaPublicId);
    final pendiente = MensajeChat(
      clientPublicId: const Uuid().v4(),
      remitentePublicId: cuenta,
      destinatario: _validarDestino(cuenta, destinatario),
      texto: _validarTexto(texto),
      creadoEn: DateTime.now().toUtc(),
    );
    return _escribir(() async {
      await _agregar(cuenta, pendiente.toJson());
      return pendiente;
    });
  }

  Future<List<MensajeChat>> guardarGrupo({
    required String cuentaPublicId,
    required Iterable<ContactoChat> destinatarios,
    required String texto,
  }) => _guardarGrupo(
    cuentaPublicId: cuentaPublicId,
    destinatarios: destinatarios,
    texto: texto,
  );

  Future<List<MensajeChat>> guardarObservacion({
    required String cuentaPublicId,
    required Iterable<ContactoChat> destinatarios,
    required ObservacionCampo observacion,
  }) {
    final parcela = parcelaPublicId;
    final validada = parcela == null
        ? null
        : ObservacionCampo.desdeJson(observacion.toJson(), parcela);
    if (validada == null) {
      throw ArgumentError('Revisa los datos de la observación.');
    }
    return _guardarGrupo(
      cuentaPublicId: cuentaPublicId,
      destinatarios: destinatarios,
      texto: validada.texto,
      observacion: validada,
    );
  }

  Future<List<MensajeChat>> _guardarGrupo({
    required String cuentaPublicId,
    required Iterable<ContactoChat> destinatarios,
    required String texto,
    ObservacionCampo? observacion,
  }) {
    if (parcelaPublicId == null) {
      throw StateError('Falta el grupo de la parcela.');
    }
    final cuenta = _validarCuenta(cuentaPublicId);
    final mensaje = _validarTexto(texto);
    final contactos = <String, ContactoChat>{};
    for (final destino in destinatarios) {
      final contacto = _validarDestino(cuenta, destino);
      contactos[contacto.publicId] = contacto;
    }
    if (contactos.isEmpty) {
      throw ArgumentError('El grupo todavía no tiene otros integrantes.');
    }

    final id = const Uuid().v4();
    final fecha = DateTime.now().toUtc();
    final pendientes = [
      for (final contacto in contactos.values)
        MensajeChat(
          clientPublicId: id,
          remitentePublicId: cuenta,
          destinatario: contacto,
          texto: mensaje,
          creadoEn: fecha,
          observacion: observacion,
        ),
    ];
    return _escribir(() async {
      await _agregarEnvios(cuenta, pendientes, observacion);
      return pendientes;
    });
  }

  Future<MensajeChat> guardarRecibido({
    required ContactoChat cuenta,
    required ContactoChat contacto,
    required MensajeChat mensaje,
  }) async {
    final id = _validarCuenta(cuenta.publicId);
    if (mensaje.destinatario.publicId != id ||
        mensaje.remitentePublicId != contacto.publicId ||
        mensaje.esPropio(id) ||
        (mensaje.observacion != null &&
            mensaje.observacion!.parcelaPublicId != parcelaPublicId)) {
      throw ArgumentError('El mensaje pertenece a otra conversación.');
    }
    return _escribir(() async {
      final historial = (await _leer(id)).cercanos;
      final anterior = historial
          .where(
            (item) =>
                item.clientPublicId == mensaje.clientPublicId &&
                item.remitentePublicId == contacto.publicId,
          )
          .firstOrNull;
      if (anterior != null) {
        if (anterior.texto != mensaje.texto ||
            anterior.observacion != mensaje.observacion) {
          throw const FormatException(
            'El identificador ya pertenece a otro mensaje.',
          );
        }
        return anterior;
      }
      final recibido = MensajeChat(
        clientPublicId: mensaje.clientPublicId,
        remitentePublicId: contacto.publicId,
        remitenteNombre: contacto.nombre,
        destinatario: cuenta,
        texto: mensaje.texto,
        creadoEn: mensaje.creadoEn,
        observacion: mensaje.observacion,
      );
      if (recibido.observacion case final observacion?) {
        await _agregarEnvios(id, [recibido], observacion);
      } else {
        await _agregar(id, recibido.toJson());
      }
      return recibido;
    });
  }

  Future<void> confirmarEntrega({
    required String cuentaPublicId,
    required String contactoPublicId,
    required String clientPublicId,
  }) {
    final cuenta = _validarCuenta(cuentaPublicId);
    return _escribir(() async {
      final historial = (await _leer(cuenta)).cercanos;
      final mensaje = historial
          .where(
            (item) =>
                item.esPropio(cuenta) &&
                item.destinatario.publicId == contactoPublicId &&
                item.clientPublicId == clientPublicId,
          )
          .firstOrNull;
      if (mensaje != null && !mensaje.entregado) {
        await _agregar(cuenta, {
          'recibo': clientPublicId,
          'destinatario': contactoPublicId,
        });
      }
    });
  }

  Future<_HistorialGuardado> _leer(String cuenta) async {
    final archivo = await _archivo(cuenta);
    final servidor = <(String, String), MensajeChatServidor>{};
    if (!await archivo.exists()) {
      return (cercanos: const <MensajeChat>[], servidor: servidor);
    }
    final contenido = utf8.decode(
      await archivo.readAsBytes(),
      allowMalformed: true,
    );
    final mensajes = <String, MensajeChat>{};
    for (final linea in const LineSplitter().convert(contenido)) {
      if (linea.isEmpty) continue;
      final Object? datos;
      try {
        datos = jsonDecode(linea);
      } on FormatException {
        // Una escritura interrumpida no invalida los demás mensajes.
        continue;
      }
      if (parcelaPublicId case final parcela?) {
        final remotos = datos is Map ? datos['servidor'] : null;
        if (remotos is List) {
          for (final fila in remotos) {
            final mensaje = MensajeChatServidor.desdeJson(fila, parcela);
            if (mensaje != null) servidor[mensaje.identidad] = mensaje;
          }
          continue;
        }
      }
      if (datos is Map && datos['recibo'] is String) {
        final destino = datos['destinatario'];
        final llave = _llave(
          cuenta,
          datos['recibo'] as String,
          destino is String ? destino : '',
        );
        final mensaje = mensajes[llave];
        if (mensaje != null) mensajes[llave] = mensaje.conEntrega();
        continue;
      }
      final envios = datos is Map ? datos['envios'] : null;
      final parcela = parcelaPublicId;
      final observacion = envios is List && datos is Map && parcela != null
          ? ObservacionCampo.desdeJson(datos['observacion'], parcela)
          : null;
      for (final fila in envios is List ? envios : [datos]) {
        final mensaje = MensajeChat.desdeJson(
          fila,
          parcelaPublicId: parcela,
          observacionGuardada: observacion,
        );
        if (mensaje != null &&
            (mensaje.esPropio(cuenta) ||
                mensaje.destinatario.publicId == cuenta)) {
          mensajes.putIfAbsent(
            _llave(
              mensaje.remitentePublicId,
              mensaje.clientPublicId,
              mensaje.destinatario.publicId,
            ),
            () => mensaje,
          );
        }
      }
    }
    return (
      cercanos: mensajes.values.toList(growable: false),
      servidor: servidor,
    );
  }

  String _llave(String remitente, String mensaje, String destino) =>
      parcelaPublicId == null
      ? '$remitente:$mensaje'
      : '$remitente:$mensaje:$destino';

  Future<T> _escribir<T>(Future<T> Function() operacion) {
    final escritura = _ultimaEscritura.then((_) => operacion());
    _ultimaEscritura = escritura.then<void>((_) {}, onError: (Object _) {});
    return escritura;
  }

  Future<void> _agregar(String cuenta, Map<String, Object?> datos) async {
    final archivo = await _archivo(cuenta);
    await archivo.parent.create(recursive: true);
    await archivo.writeAsString(
      '\n${jsonEncode(datos)}\n',
      mode: FileMode.append,
      flush: true,
    );
  }

  Future<void> _agregarEnvios(
    String cuenta,
    List<MensajeChat> envios,
    ObservacionCampo? observacion,
  ) {
    return _agregar(cuenta, {
      if (observacion != null) 'observacion': observacion.toJson(),
      'envios': [
        for (final mensaje in envios) mensaje.toJson(incluirObservacion: false),
      ],
    });
  }

  String _validarCuenta(String cuentaPublicId) =>
      ContactoChat.normalizarId(cuentaPublicId) ??
      (throw ArgumentError('Inicia sesión para acceder a tus mensajes.'));

  ContactoChat _validarDestino(String cuenta, ContactoChat destino) {
    final contacto = ContactoChat.desdeDatos(destino.publicId, destino.nombre);
    if (contacto == null || contacto.publicId == cuenta) {
      throw ArgumentError('Selecciona otra cuenta de AgroVida.');
    }
    return contacto;
  }

  String _validarTexto(String texto) {
    final mensaje = texto.trim();
    if (mensaje.isEmpty ||
        mensaje.runes.length > MensajeChat.maximoCaracteres) {
      throw ArgumentError(
        'Escribe un mensaje de hasta ${MensajeChat.maximoCaracteres} caracteres.',
      );
    }
    return mensaje;
  }

  Future<File> _archivo(String cuenta) async {
    final directorio = await _directorio();
    final parcela = parcelaPublicId;
    return File(
      parcela == null
          ? path.join(directorio.path, 'mensajes', '$cuenta.jsonl')
          : path.join(
              directorio.path,
              'mensajes',
              'parcelas',
              '$cuenta.$parcela.jsonl',
            ),
    );
  }
}
