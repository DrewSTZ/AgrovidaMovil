import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:path/path.dart' as path;
import 'package:path_provider/path_provider.dart';
import 'package:uuid/uuid.dart';

import '../models/actividad_remota.dart';

class CambioActividadPendiente {
  const CambioActividadPendiente({
    required this.id,
    required this.actividadId,
    required this.accion,
    this.error,
  });

  final String id;
  final String actividadId;
  final ActividadAccion accion;
  final String? error;

  CambioActividadPendiente rechazado(String mensaje) =>
      CambioActividadPendiente(
        id: id,
        actividadId: actividadId,
        accion: accion,
        error: mensaje,
      );

  Map<String, Object?> toJson() => {
    'id': id,
    'actividadId': actividadId,
    'accion': accion.name,
    if (error != null) 'error': error,
  };

  factory CambioActividadPendiente.fromJson(Map<String, Object?> datos) {
    final id = datos['id'];
    final actividadId = datos['actividadId'];
    final accion = ActividadAccion.values
        .where((accion) => accion.name == datos['accion'])
        .firstOrNull;
    final error = datos['error'];
    if (id is! String ||
        id.isEmpty ||
        actividadId is! String ||
        actividadId.isEmpty ||
        accion == null ||
        (error != null && error is! String)) {
      throw const FormatException('Cambio guardado inválido.');
    }
    return CambioActividadPendiente(
      id: id,
      actividadId: actividadId,
      accion: accion,
      error: error as String?,
    );
  }
}

class ActividadesGuardadas {
  const ActividadesGuardadas({
    this.actividades = const [],
    this.pendientes = const [],
    this.descargadas = false,
  });

  final List<ActividadRemota> actividades;
  final List<CambioActividadPendiente> pendientes;
  final bool descargadas;

  ActividadesGuardadas copyWith({
    List<ActividadRemota>? actividades,
    List<CambioActividadPendiente>? pendientes,
    bool? descargadas,
  }) => ActividadesGuardadas(
    actividades: actividades ?? this.actividades,
    pendientes: pendientes ?? this.pendientes,
    descargadas: descargadas ?? this.descargadas,
  );
}

class ActividadesLocal {
  ActividadesLocal({
    required String usuarioPublicId,
    required String trabajadorPublicId,
    Future<Directory> Function()? directorio,
  }) : _clave = sha256
           .convert(
             utf8.encode(
               jsonEncode([
                 usuarioPublicId.trim().toLowerCase(),
                 trabajadorPublicId.trim().toLowerCase(),
               ]),
             ),
           )
           .toString(),
       _directorio = directorio ?? getApplicationSupportDirectory;

  final String _clave;
  final Future<Directory> Function() _directorio;

  Future<ActividadesGuardadas> leer() async {
    final archivo = await _archivo();
    if (!await archivo.exists()) return const ActividadesGuardadas();
    final datos = jsonDecode(await archivo.readAsString());
    if (datos is! Map ||
        datos['actividades'] is! List ||
        datos['pendientes'] is! List) {
      throw const FormatException('Copia de actividades inválida.');
    }
    return ActividadesGuardadas(
      actividades: (datos['actividades'] as List)
          .map((fila) => ActividadRemota.fromJson(_fila(fila)))
          .toList(),
      pendientes: (datos['pendientes'] as List)
          .map((fila) => CambioActividadPendiente.fromJson(_fila(fila)))
          .toList(),
      descargadas: datos['descargadas'] == true,
    );
  }

  Future<void> guardar(ActividadesGuardadas datos) async {
    final archivo = await _archivo();
    await archivo.parent.create(recursive: true);
    final temporal = File('${archivo.path}.${const Uuid().v4()}.tmp');
    try {
      await temporal.writeAsString(
        jsonEncode({
          'actividades': [
            for (final actividad in datos.actividades) actividad.toJson(),
          ],
          'pendientes': [
            for (final cambio in datos.pendientes) cambio.toJson(),
          ],
          'descargadas': datos.descargadas,
        }),
        flush: true,
      );
      await temporal.rename(archivo.path);
    } finally {
      if (await temporal.exists()) await temporal.delete();
    }
  }

  Future<File> _archivo() async => File(
    path.join((await _directorio()).path, 'actividades', '$_clave.json'),
  );

  static Map<String, Object?> _fila(Object? fila) {
    if (fila is Map<String, Object?>) return fila;
    throw const FormatException('Registro de actividades inválido.');
  }
}
