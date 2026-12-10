import 'dart:async';
import 'dart:io';

import 'package:agrovida_movil/data/chat_cercano_transport.dart';
import 'package:agrovida_movil/data/chat_local_repository.dart';
import 'package:agrovida_movil/models/chat_local.dart';
import 'package:agrovida_movil/state/chat_grupo_cercano.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'un toque enlaza a varios integrantes y conserva recibos por cuenta',
    () async {
      FlutterSecureStorage.setMockInitialValues({});
      final temporal = await Directory.systemTemp.createTemp('agrovida_cerca_');
      addTearDown(() => temporal.delete(recursive: true));
      const parcela = '9925f808-4185-4163-9175-9738c93508bd';
      const integrantes = [
        ContactoChat(
          publicId: 'd64bfccd-d5d7-4fc1-96a9-0eac7d56370a',
          nombre: 'Andree',
        ),
        ContactoChat(
          publicId: '10d016a6-a6f5-4cad-97a1-fea690b635de',
          nombre: 'Carlos',
        ),
        ContactoChat(
          publicId: 'b98f8751-6aa7-49d9-a3c5-25fc6d70e3bc',
          nombre: 'Juan',
        ),
      ];
      final repo = ChatLocalRepository(
        parcelaPublicId: parcela,
        directorio: () async => temporal,
      );

      final telefonos = [
        for (final cuenta in integrantes) _TelefonoGrupo(cuenta.nombre),
      ];
      final chats = [
        for (var i = 0; i < integrantes.length; i++)
          ChatGrupoCercano(
            cuenta: integrantes[i],
            parcelaPublicId: parcela,
            integrantes: integrantes,
            repository: repo,
            transport: telefonos[i],
          ),
      ];
      addTearDown(() async {
        for (final chat in chats) {
          await chat.detener();
          chat.dispose();
        }
        for (final telefono in telefonos) {
          await telefono.controlador.close();
        }
      });
      final [andree, carlos, juan] = telefonos;
      final [grupoAndree, grupoCarlos, grupoJuan] = chats;
      await Future.wait(chats.map((chat) => chat.iniciar()));
      expect(
        andree.integrantes,
        unorderedEquals([carlos.etiqueta, juan.etiqueta]),
      );
      expect(
        carlos.integrantes,
        unorderedEquals([andree.etiqueta, juan.etiqueta]),
      );

      andree.emitir('verificar', 'otra parcela', 'intruso', '9264');
      await _esperar(() => andree.cerrados.contains('otra parcela'));
      expect(grupoAndree.porVerificar, isNull);

      andree.enlazar(carlos, '4091');
      andree.enlazar(juan, '9476');
      await _esperar(
        () =>
            andree.aceptados.length == 2 &&
            carlos.aceptados.contains(andree.id) &&
            juan.aceptados.contains(andree.id),
      );
      andree.conectar(carlos);
      andree.conectar(juan);
      await _esperar(
        () =>
            grupoAndree.porVerificar != null &&
            grupoCarlos.porVerificar?.codigo == '4091' &&
            grupoJuan.porVerificar?.codigo == '9476',
      );
      await grupoCarlos.porVerificar!.verificar(true);
      await grupoJuan.porVerificar!.verificar(true);
      final primero = grupoAndree.porVerificar!;
      await primero.verificar(true);
      await _esperar(
        () =>
            grupoAndree.porVerificar != null &&
            grupoAndree.porVerificar != primero,
      );
      await grupoAndree.porVerificar!.verificar(true);
      await _esperar(
        () =>
            grupoAndree.conectados == 2 &&
            grupoCarlos.conectados == 1 &&
            grupoJuan.conectados == 1,
      );

      final mensajes = await repo.guardarGrupo(
        cuentaPublicId: integrantes.first.publicId,
        destinatarios: integrantes.skip(1).toList(),
        texto: 'Prueba de entrega cercana en el grupo.',
      );
      grupoAndree.agregarPendientes(mensajes);
      await _esperar(() async {
        final enviados = await repo.listarGrupo(integrantes.first.publicId);
        return enviados.single.enviosCercanos.every((envio) => envio.entregado);
      });
      for (final miembro in integrantes.skip(1)) {
        final recibidos = await repo.listarGrupo(miembro.publicId);
        expect(recibidos.single.clientPublicId, mensajes.first.clientPublicId);
      }

      andree.emitir('desconectado', carlos.id);
      await _esperar(() => grupoAndree.conectados == 1);
      expect(grupoAndree.activo, isTrue);
      expect(grupoJuan.conectados, 1);
    },
  );
}

Future<void> _esperar(FutureOr<bool> Function() listo) async {
  final limite = DateTime.now().add(const Duration(seconds: 4));
  while (!await listo()) {
    expect(
      DateTime.now().isBefore(limite),
      isTrue,
      reason: 'No terminó el enlace.',
    );
    await Future<void>.delayed(const Duration(milliseconds: 5));
  }
}

class _TelefonoGrupo implements ChatGrupoCercanoTransport {
  _TelefonoGrupo(this.id);

  final String id;
  final controlador = StreamController<Map<Object?, Object?>>.broadcast();
  final otros = <String, _TelefonoGrupo>{};
  final aceptados = <String>{};
  final cerrados = <String>{};
  late String sesion;
  late String etiqueta;
  late List<String> integrantes;

  @override
  Stream<Map<Object?, Object?>> get eventos => controlador.stream;

  @override
  Future<void> iniciarGrupo(
    String sesion,
    String etiqueta,
    List<String> integrantes,
  ) async {
    this.sesion = sesion;
    this.etiqueta = etiqueta;
    this.integrantes = integrantes;
  }

  @override
  Future<void> verificarEnlace(
    String sesion,
    String endpoint,
    bool aceptar,
  ) async {
    if (aceptar) aceptados.add(endpoint);
  }

  @override
  Future<void> enviarEnlace(
    String sesion,
    String endpoint,
    Uint8List datos,
  ) async {
    otros[endpoint]!.controlador.add({
      'sesion': otros[endpoint]!.sesion,
      'endpoint': id,
      'tipo': 'datos',
      'datos': datos,
    });
  }

  @override
  Future<void> cerrarEnlace(String sesion, String endpoint) async {
    cerrados.add(endpoint);
  }

  @override
  Future<void> detener(String sesion) async {}

  void enlazar(_TelefonoGrupo otro, String codigo) {
    otros[otro.id] = otro;
    otro.otros[id] = this;
    emitir('verificar', otro.id, otro.etiqueta, codigo);
    otro.emitir('verificar', id, etiqueta, codigo);
  }

  void conectar(_TelefonoGrupo otro) {
    emitir('conectado', otro.id);
    otro.emitir('conectado', id);
  }

  void emitir(
    String tipo,
    String endpoint, [
    String? etiqueta,
    String? codigo,
  ]) {
    controlador.add({
      'sesion': sesion,
      'tipo': tipo,
      'endpoint': endpoint,
      'etiqueta': etiqueta,
      'codigo': codigo,
    });
  }
}
