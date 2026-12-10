import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as path;
import 'package:path_provider/path_provider.dart';
import 'package:uuid/uuid.dart';

import '../models/chat_local.dart';

class ContactosChatLocal {
  ContactosChatLocal({Future<Directory> Function()? directorio})
    : _directorio = directorio ?? getApplicationSupportDirectory;

  static final instance = ContactosChatLocal();

  final Future<Directory> Function() _directorio;

  Future<List<ContactoChat>?> leer({
    required String cuentaPublicId,
    required String rol,
  }) async {
    final archivo = await _archivo(cuentaPublicId, rol);
    if (archivo == null || !await archivo.exists()) return null;
    final filas = jsonDecode(await archivo.readAsString());
    if (filas is! List) return null;
    return filas.whereType<Map>().map(_contacto).nonNulls.toList();
  }

  Future<bool> guardarDirectorio(Map<String, Object?> respuesta) async {
    final worker = respuesta['worker'];
    if (worker is! Map) return false;
    final cuenta = ContactoChat.normalizarId(worker['userPublicId']);
    final rol = worker['role']?.toString().trim().toLowerCase();
    if (cuenta == null || rol == null) return false;

    final filas = respuesta.containsKey('contactosChat')
        ? respuesta['contactosChat']
        : rol == 'administrador'
        ? respuesta['empleados']
        : null;
    if (filas is! List) return false;

    final contactos = <String, ContactoChat>{};
    for (final fila in filas.whereType<Map>()) {
      final contacto = _contacto(fila);
      if (contacto != null && contacto.publicId != cuenta) {
        contactos[contacto.publicId] = contacto;
      }
    }
    final ordenados = contactos.values.toList()
      ..sort(
        (a, b) => a.nombre.toLowerCase().compareTo(b.nombre.toLowerCase()),
      );
    final archivo = await _archivo(cuenta, rol);
    if (archivo == null) return false;
    await archivo.parent.create(recursive: true);
    final temporal = File('${archivo.path}.${const Uuid().v4()}.tmp');
    try {
      await temporal.writeAsString(
        jsonEncode([
          for (final contacto in ordenados)
            {'userPublicId': contacto.publicId, 'fullName': contacto.nombre},
        ]),
        flush: true,
      );
      await temporal.rename(archivo.path);
    } finally {
      if (await temporal.exists()) await temporal.delete();
    }
    return true;
  }

  Future<File?> _archivo(String cuentaPublicId, String rol) async {
    final cuenta = ContactoChat.normalizarId(cuentaPublicId);
    final claveRol = rol.trim().toLowerCase();
    if (cuenta == null ||
        !const {
          'administrador',
          'supervisor',
          'trabajador',
        }.contains(claveRol)) {
      return null;
    }
    final directorio = await _directorio();
    return File(
      path.join(directorio.path, 'mensajes', '$cuenta.$claveRol.json'),
    );
  }

  static ContactoChat? _contacto(Map fila) =>
      ContactoChat.desdeDatos(fila['userPublicId'], fila['fullName']);
}
