import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:agrovida_movil/data/chat_cercano_transport.dart';
import 'package:agrovida_movil/data/chat_local_repository.dart';
import 'package:agrovida_movil/models/chat_local.dart';
import 'package:agrovida_movil/models/observacion_campo.dart';
import 'package:agrovida_movil/state/chat_cercano.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  setUp(() => FlutterSecureStorage.setMockInitialValues({}));

  test(
    'permite abrir ajustes tras el rechazo y reintentar al volver',
    () async {
      final telefono = _Telefono();
      final chat = ChatCercano(
        cuenta: const ContactoChat(
          publicId: 'd64bfccd-d5d7-4fc1-96a9-0eac7d56370a',
          nombre: 'Elena',
        ),
        contacto: const ContactoChat(
          publicId: '10d016a6-a6f5-4cad-97a1-fea690b635de',
          nombre: 'Lucía',
        ),
        historial: [],
        repository: ChatLocalRepository(),
        transport: telefono,
      );
      addTearDown(() async {
        await chat.detener();
        chat.dispose();
        await telefono.eventosLocales.close();
      });

      telefono.falloInicio = PlatformException(
        code: 'permisos',
        message: 'Permite Ubicación mientras usas AgroVida.',
      );
      await chat.iniciar();
      expect(chat.estado, EstadoChatCercano.inactivo);
      expect(chat.requierePermisos, isTrue);
      expect(chat.aviso, contains('Ubicación'));

      telefono.falloInicio = null;
      await chat.iniciar();
      expect(chat.estado, EstadoChatCercano.buscando);
      expect(chat.requierePermisos, isFalse);
    },
  );

  test(
    'el texto y la observación conservan un recibo por integrante',
    () async {
      final temporal = await Directory.systemTemp.createTemp('agrovida_grupo_');
      addTearDown(() => temporal.delete(recursive: true));
      const parcela = '9925f808-4185-4163-9175-9738c93508bd';
      final repo = ChatLocalRepository(
        parcelaPublicId: parcela,
        directorio: () async => temporal,
      );
      const autora = ContactoChat(
        publicId: 'd64bfccd-d5d7-4fc1-96a9-0eac7d56370a',
        nombre: 'Elena',
      );
      const contactoA = ContactoChat(
        publicId: '10d016a6-a6f5-4cad-97a1-fea690b635de',
        nombre: 'Lucía',
      );
      const contactoB = ContactoChat(
        publicId: 'b98f8751-6aa7-49d9-a3c5-25fc6d70e3bc',
        nombre: 'Carlos',
      );
      final envios = await repo.guardarGrupo(
        cuentaPublicId: autora.publicId,
        destinatarios: const [contactoA, contactoB, contactoA],
        texto: 'Mañana revisamos este lote.',
      );
      expect(envios, hasLength(2));
      expect(
        envios.map((mensaje) => mensaje.clientPublicId).toSet(),
        hasLength(1),
      );
      const observacion = ObservacionCampo(
        parcelaPublicId: parcela,
        titulo: 'Hojas con manchas',
        texto: 'Hay hojas con manchas en el sector norte.',
        categoria: CategoriaObservacionCampo.sanidad,
        requiereAtencion: true,
      );
      final observaciones = await repo.guardarObservacion(
        cuentaPublicId: autora.publicId,
        destinatarios: const [contactoA, contactoB],
        observacion: observacion,
      );
      expect(
        observaciones.map((mensaje) => mensaje.clientPublicId).toSet(),
        hasLength(1),
      );
      expect(
        (await repo.listarGrupo(
          autora.publicId,
        )).where((mensaje) => mensaje.observacion != null),
        hasLength(1),
      );
      expect(
        (await repo.pendientesServidor(
          autora.publicId,
        )).map((mensaje) => mensaje.clientPublicId),
        [envios.first.clientPublicId, observaciones.first.clientPublicId],
      );
      expect(
        MensajeChat.desdeJson(
          observaciones.first.toJson(),
          parcelaPublicId: contactoA.publicId,
        ),
        isNull,
      );

      Future<void> conectar(ContactoChat contacto) async {
        final telefonoA = _Telefono();
        final telefonoB = _Telefono();
        final historial = (await repo.listar(autora.publicId)).singleWhere(
          (conversacion) => conversacion.contacto.publicId == contacto.publicId,
        );
        final chatA = ChatCercano(
          cuenta: autora,
          contacto: contacto,
          historial: historial.mensajes,
          repository: repo,
          transport: telefonoA,
        );
        final chatB = ChatCercano(
          cuenta: contacto,
          contacto: autora,
          historial: [],
          repository: repo,
          transport: telefonoB,
        );
        try {
          await _enlazar(chatA, chatB, telefonoA, telefonoB);
          expect(telefonoA.modo, ModoChatCercano.recibir);
          expect(telefonoB.modo, ModoChatCercano.buscar);
          await _esperar(() => chatA.codigo != null && chatB.codigo != null);
          await chatA.verificar(true);
          await chatB.verificar(true);
          await _esperar(
            () => chatA.mensajes.every((mensaje) => mensaje.entregado),
          );
        } finally {
          await chatA.detener();
          await chatB.detener();
          chatA.dispose();
          chatB.dispose();
          await telefonoA.eventosLocales.close();
          await telefonoB.eventosLocales.close();
        }
      }

      await conectar(contactoA);
      final entregas = await repo.listar(autora.publicId);
      expect(
        entregas
            .singleWhere((item) => item.contacto.publicId == contactoA.publicId)
            .mensajes
            .every((mensaje) => mensaje.entregado),
        isTrue,
      );
      expect(
        entregas
            .singleWhere((item) => item.contacto.publicId == contactoB.publicId)
            .mensajes
            .any((mensaje) => mensaje.entregado),
        isFalse,
      );
      await conectar(contactoB);
      expect(
        (await repo.listar(
          autora.publicId,
        )).every((item) => item.mensajes.every((mensaje) => mensaje.entregado)),
        isTrue,
      );
      expect(
        (await repo.listar(
          contactoA.publicId,
        )).single.mensajes.first.clientPublicId,
        envios.first.clientPublicId,
      );
      expect(
        (await repo.listar(contactoB.publicId)).single.mensajes.first.texto,
        'Mañana revisamos este lote.',
      );
      final recibido = (await repo.listarGrupo(contactoB.publicId)).singleWhere(
        (mensaje) =>
            mensaje.clientPublicId == observaciones.first.clientPublicId,
      );
      expect(recibido.observacion, observacion);
      expect(await repo.pendientesServidor(contactoB.publicId), isEmpty);
      expect(
        await ChatLocalRepository(
          directorio: () async => temporal,
        ).listar(autora.publicId),
        isEmpty,
      );
    },
  );

  test(
    'guarda en el receptor antes de confirmar y evita duplicar al reintentar',
    () async {
      final temporal = await Directory.systemTemp.createTemp(
        'agrovida_cercano_',
      );
      addTearDown(() => temporal.delete(recursive: true));
      final repo = ChatLocalRepository(directorio: () async => temporal);
      const andree = ContactoChat(
        publicId: 'd64bfccd-d5d7-4fc1-96a9-0eac7d56370a',
        nombre: 'Andree',
      );
      const lucia = ContactoChat(
        publicId: '10d016a6-a6f5-4cad-97a1-fea690b635de',
        nombre: 'Lucía',
      );
      final telefonoA = _Telefono();
      final telefonoB = _Telefono();
      telefonoB.retenerDatosCifrados = true;
      final chatA = ChatCercano(
        cuenta: andree,
        contacto: lucia,
        historial: [],
        repository: repo,
        transport: telefonoA,
      );
      final chatB = ChatCercano(
        cuenta: lucia,
        contacto: andree,
        historial: [],
        repository: repo,
        transport: telefonoB,
      );
      addTearDown(() async {
        await chatA.detener();
        await chatB.detener();
        chatA.dispose();
        chatB.dispose();
        await telefonoA.eventosLocales.close();
        await telefonoB.eventosLocales.close();
      });

      await chatA.guardar('Revisa el lote norte.');
      await _enlazar(chatA, chatB, telefonoA, telefonoB);
      await _esperar(() => chatA.codigo == '4091' && chatB.codigo == '4091');
      expect(telefonoA.enviados, isEmpty);
      expect(telefonoB.enviados, isEmpty);
      await chatA.verificar(true);
      expect(telefonoA.enviados, isEmpty);
      expect(chatA.estado, EstadoChatCercano.conectando);
      await chatB.verificar(true);
      await _esperar(() => telefonoB.enviados.isNotEmpty);

      final historialB = (await repo.listar(lucia.publicId)).single;
      expect(historialB.contacto.nombre, 'Andree');
      expect(historialB.mensajes.single.texto, 'Revisa el lote norte.');
      expect(chatA.mensajes.single.entregado, isFalse);
      expect(chatB.mensajes.single.esPropio(lucia.publicId), isFalse);

      // Si se pierde el recibo, el mismo mensaje puede volver a llegar.
      telefonoB.emitir('datos', {'datos': telefonoA.enviados.single});
      await _esperar(() => telefonoB.enviados.length == 2);
      expect(chatB.mensajes, hasLength(1));
      telefonoA.emitir('datos', {'datos': telefonoB.enviados.last});
      await _esperar(() => chatA.mensajes.single.entregado);

      final reabierto = ChatLocalRepository(directorio: () async => temporal);
      expect(
        (await reabierto.listar(
          andree.publicId,
        )).single.mensajes.single.entregado,
        isTrue,
      );
      expect(
        (await reabierto.listar(lucia.publicId)).single.mensajes,
        hasLength(1),
      );
    },
  );

  test('reconecta automáticamente tras verificar ambos teléfonos', () async {
    const cuentaA = ContactoChat(
      publicId: 'd64bfccd-d5d7-4fc1-96a9-0eac7d56370a',
      nombre: 'Andree',
    );
    const cuentaB = ContactoChat(
      publicId: '10d016a6-a6f5-4cad-97a1-fea690b635de',
      nombre: 'Lucía',
    );
    final telefonoA = _Telefono();
    final telefonoB = _Telefono();
    final chatA = ChatCercano(
      cuenta: cuentaA,
      contacto: cuentaB,
      historial: [],
      repository: ChatLocalRepository(),
      transport: telefonoA,
    );
    final chatB = ChatCercano(
      cuenta: cuentaB,
      contacto: cuentaA,
      historial: [],
      repository: ChatLocalRepository(),
      transport: telefonoB,
    );
    addTearDown(() async {
      await chatA.detener();
      await chatB.detener();
      chatA.dispose();
      chatB.dispose();
      await telefonoA.eventosLocales.close();
      await telefonoB.eventosLocales.close();
    });

    bool pideCodigo() => chatA.codigo == '4091' && chatB.codigo == '4091';
    bool conectados() =>
        chatA.estado == EstadoChatCercano.conectado &&
        chatB.estado == EstadoChatCercano.conectado;

    await _enlazar(chatA, chatB, telefonoA, telefonoB);
    await _esperar(pideCodigo);
    await chatA.verificar(true);
    await chatB.verificar(true);
    await _esperar(conectados);

    await chatA.detener();
    await chatB.detener();
    final estados = <EstadoChatCercano>[];
    chatA.addListener(() => estados.add(chatA.estado));
    chatB.addListener(() => estados.add(chatB.estado));
    await _enlazar(chatA, chatB, telefonoA, telefonoB);
    await _esperar(conectados);
    expect(estados, isNot(contains(EstadoChatCercano.verificar)));

    // Un teléfono reemplazado no puede probar que posee la clave guardada.
    await const FlutterSecureStorage().delete(
      key: 'chat_cercano_v2:${cuentaB.publicId}:${cuentaA.publicId}',
    );
    await chatA.detener();
    await chatB.detener();
    await _enlazar(chatA, chatB, telefonoA, telefonoB);
    await _esperar(pideCodigo);
    expect(conectados(), isFalse);
  });
}

Future<void> _enlazar(
  ChatCercano chatA,
  ChatCercano chatB,
  _Telefono telefonoA,
  _Telefono telefonoB,
) async {
  telefonoA.otro = telefonoB;
  telefonoB.otro = telefonoA;
  await chatA.iniciar();
  await chatB.iniciar();
  expect(telefonoA.etiqueta, telefonoB.etiqueta);
  telefonoA.emitir('verificar', {'codigo': '4091'});
  telefonoB.emitir('verificar', {'codigo': '4091'});
  await _esperar(() => telefonoA.aceptoEnlace && telefonoB.aceptoEnlace);
  telefonoA.emitir('conectado');
  telefonoB.emitir('conectado');
}

Future<void> _esperar(bool Function() listo) async {
  final limite = DateTime.now().add(const Duration(seconds: 3));
  while (!listo() && DateTime.now().isBefore(limite)) {
    await Future<void>.delayed(const Duration(milliseconds: 5));
  }
  expect(listo(), isTrue);
}

class _Telefono implements ChatCercanoTransport {
  final eventosLocales = StreamController<Map<Object?, Object?>>.broadcast();
  final enviados = <Uint8List>[];
  late _Telefono otro;
  late String sesion;
  late String etiqueta;
  late ModoChatCercano modo;
  bool aceptoEnlace = false;
  bool retenerDatosCifrados = false;
  PlatformException? falloInicio;

  @override
  Stream<Map<Object?, Object?>> get eventos => eventosLocales.stream;

  @override
  Future<void> iniciar(
    String sesion,
    String etiqueta,
    ModoChatCercano modo,
  ) async {
    if (falloInicio case final fallo?) throw fallo;
    this.sesion = sesion;
    this.etiqueta = etiqueta;
    this.modo = modo;
    aceptoEnlace = false;
  }

  @override
  Future<void> verificar(String sesion, bool aceptar) async {
    aceptoEnlace = aceptar;
  }

  @override
  Future<void> enviar(String sesion, Uint8List datos) async {
    final paquete = jsonDecode(utf8.decode(datos)) as Map;
    if (paquete['tipo'] == 'cifrado') {
      enviados.add(datos);
      if (retenerDatosCifrados) return;
    }
    otro.emitir('datos', {'datos': datos});
  }

  @override
  Future<void> detener(String sesion) async {}

  void emitir(String tipo, [Map<String, Object?> datos = const {}]) {
    eventosLocales.add({'sesion': sesion, 'tipo': tipo, ...datos});
  }
}
