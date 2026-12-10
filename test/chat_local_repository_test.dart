import 'dart:io';

import 'package:agrovida_movil/data/chat_local_repository.dart';
import 'package:agrovida_movil/models/chat_local.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as path;

void main() {
  const cuentaA = 'd64bfccd-d5d7-4fc1-96a9-0eac7d56370a';
  const cuentaB = '10d016a6-a6f5-4cad-97a1-fea690b635de';
  const contacto = ContactoChat(publicId: cuentaB, nombre: 'Lucía Pérez');

  test('el código comparte el identificador y el nombre de la cuenta', () {
    final recuperado = ContactoChat.desdeCodigo(contacto.codigo);
    expect(recuperado?.publicId, cuentaB);
    expect(recuperado?.nombre, 'Lucía Pérez');
    expect(ContactoChat.desdeCodigo('código inválido'), isNull);
  });

  test('recupera la cola después de reabrir y la separa por cuenta', () async {
    final directorio = await Directory.systemTemp.createTemp('agrovida_chat_');
    addTearDown(() => directorio.delete(recursive: true));
    final repo = ChatLocalRepository(directorio: () async => directorio);
    final envios = await Future.wait([
      repo.guardar(
        cuentaPublicId: cuentaA,
        destinatario: contacto,
        texto: 'Revisa el lote norte.',
      ),
      repo.guardar(
        cuentaPublicId: cuentaA,
        destinatario: contacto,
        texto: '  Necesita riego.  ',
      ),
    ]);
    expect(envios.first.clientPublicId, isNot(envios.last.clientPublicId));

    final reabierto = ChatLocalRepository(directorio: () async => directorio);
    final historial = (await reabierto.listar(cuentaA)).single;
    expect(historial.contacto.nombre, 'Lucía Pérez');
    expect(historial.mensajes.map((mensaje) => mensaje.texto), [
      'Revisa el lote norte.',
      'Necesita riego.',
    ]);
    expect(
      historial.mensajes.map((mensaje) => mensaje.clientPublicId),
      envios.map((mensaje) => mensaje.clientPublicId),
    );
    expect(await reabierto.listar(cuentaB), isEmpty);
  });

  test(
    'conserva los mensajes válidos alrededor de un registro incompleto',
    () async {
      final directorio = await Directory.systemTemp.createTemp(
        'agrovida_chat_',
      );
      addTearDown(() => directorio.delete(recursive: true));
      final repo = ChatLocalRepository(directorio: () async => directorio);
      await repo.guardar(
        cuentaPublicId: cuentaA,
        destinatario: contacto,
        texto: 'Antes',
      );
      final archivo = File(
        path.join(directorio.path, 'mensajes', '$cuentaA.jsonl'),
      );
      await archivo.writeAsString(
        '{"texto":"Incompleto',
        mode: FileMode.append,
      );
      await repo.guardar(
        cuentaPublicId: cuentaA,
        destinatario: contacto,
        texto: 'Después',
      );

      final historial = (await repo.listar(cuentaA)).single;
      expect(historial.mensajes.map((mensaje) => mensaje.texto), [
        'Antes',
        'Después',
      ]);
    },
  );
}
