import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as path;
import 'package:path_provider/path_provider.dart';
import 'package:uuid/uuid.dart';

import '../models/borradores_campo.dart';
import '../models/terreno.dart';
import '../models/trabajador_asignable.dart';

class BorradoresCampo extends ChangeNotifier {
  BorradoresCampo({
    required String usuarioId,
    required String trabajadorId,
    Future<Directory> Function()? directorio,
  }) : _archivo = (directorio ?? getApplicationSupportDirectory)().then((raiz) {
         final cuenta = jsonEncode([
           usuarioId.trim().toLowerCase(),
           trabajadorId.trim().toLowerCase(),
         ]);
         final clave = sha256.convert(utf8.encode(cuenta));
         return File(path.join(raiz.path, 'borradores-campo', '$clave.json'));
       }) {
    listo = _leer();
  }

  final Future<File> _archivo;
  late final Future<void> listo;
  Future<void> _ultimoGuardado = Future.value();
  Map<String, BorradorTerreno> _terrenos = {};
  Map<String, BorradorActividad> _actividades = {};
  Map<String, EnvioBorrador> _envios = {};
  bool _cerrado = false;
  bool _cargando = true;
  String? _error;

  bool get cargando => _cargando;
  String? get error => _error;

  List<BorradorTerreno> get terrenos =>
      _terrenos.values.toList().reversed.toList(growable: false);
  List<BorradorActividad> get actividades =>
      _actividades.values.toList().reversed.toList(growable: false);

  EnvioBorrador? envio(String id) => _envios[id];
  bool editable(String id) => _envios[id]?.estado.permiteEditar ?? true;

  List<String> get pendientes => [
    for (final id in _envios.keys)
      if (_envios[id]!.estado == EstadoEnvioBorrador.pendiente) id,
  ];

  Future<void> programar(String id) =>
      _escribir((terrenos, actividades, envios) {
        _verificarEdicion(id, envios);
        final completo =
            terrenos[id]?.completo ?? actividades[id]?.datos.completo ?? false;
        if (!completo) {
          throw StateError('Completa el borrador antes de programarlo.');
        }
        envios[id] = const EnvioBorrador(EstadoEnvioBorrador.pendiente);
      });

  Future<void> volverABorrador(String id) => _escribir((_, _, envios) {
    if (envios[id]?.estado == EstadoEnvioBorrador.enviando) {
      throw StateError('El envío ya está en curso.');
    }
    envios.remove(id);
  });

  Future<({BorradorTerreno? terreno, BorradorActividad? actividad})?>
  prepararEnvio(String id) async {
    ({BorradorTerreno? terreno, BorradorActividad? actividad})? envio;
    await _escribir((terrenos, actividades, envios) {
      if (envios[id]?.estado != EstadoEnvioBorrador.pendiente) return;
      envio = (terreno: terrenos[id], actividad: actividades[id]);
      envios[id] = const EnvioBorrador(EstadoEnvioBorrador.enviando);
    });
    return envio;
  }

  Future<void> terminarEnvio(String id, EnvioBorrador? resultado) =>
      _escribir((terrenos, actividades, envios) {
        if (envios[id]?.estado != EstadoEnvioBorrador.enviando) return;
        if (resultado == null) {
          terrenos.remove(id);
          actividades.remove(id);
          envios.remove(id);
        } else {
          envios[id] = resultado;
        }
      });

  void _verificarEdicion(String id, Map<String, EnvioBorrador> envios) {
    if (envios[id]?.estado.permiteEditar == false) {
      throw StateError('Revisa o pausa el envío antes de editar el borrador.');
    }
  }

  BorradorTerreno? edicionTerreno(String parcelaPublicId) =>
      _buscarEdicion(_terrenos.values, parcelaPublicId.trim().toLowerCase());

  Future<void> guardarEdicionTerreno({
    required Terreno original,
    required Terreno cambios,
  }) {
    final parcelaId = original.parcelaPublicId.trim().toLowerCase();
    if (parcelaId.isEmpty ||
        cambios.parcelaPublicId.trim().toLowerCase() != parcelaId) {
      throw ArgumentError(
        'La edición debe corresponder a una parcela registrada.',
      );
    }
    return _escribir((terrenos, _, _) {
      final anterior = _buscarEdicion(terrenos.values, parcelaId);
      final base = anterior?.original ?? original;
      final id = anterior?.id ?? const Uuid().v4();
      terrenos[id] = BorradorTerreno(
        id: id,
        original: base,
        terreno: base.copyWith(
          nombre: cambios.nombre,
          descripcion: cambios.descripcion,
        ),
        asignados: const [],
      );
    });
  }

  BorradorTerreno? _buscarEdicion(
    Iterable<BorradorTerreno> terrenos,
    String parcelaId,
  ) => terrenos
      .where(
        (borrador) =>
            borrador.original?.parcelaPublicId.trim().toLowerCase() ==
            parcelaId,
      )
      .firstOrNull;

  Future<void> guardarTerreno({
    String? id,
    required Terreno terreno,
    required List<TrabajadorAsignable> asignados,
  }) {
    final clave = id ?? const Uuid().v4();
    return _escribir((terrenos, _, envios) {
      _verificarEdicion(clave, envios);
      envios.remove(clave);
      terrenos[clave] = BorradorTerreno(
        id: clave,
        terreno: terreno,
        asignados: List.unmodifiable(asignados),
      );
    });
  }

  Future<void> guardarActividad(DatosBorradorActividad datos, {String? id}) {
    final clave = id ?? const Uuid().v4();
    return _escribir((_, actividades, envios) {
      _verificarEdicion(clave, envios);
      envios.remove(clave);
      actividades[clave] = BorradorActividad(id: clave, datos: datos);
    });
  }

  Future<void> eliminarTerreno(String id) => _escribir((terrenos, _, envios) {
    _verificarEdicion(id, envios);
    envios.remove(id);
    terrenos.remove(id);
  });

  Future<void> eliminarActividad(String id) =>
      _escribir((_, actividades, envios) {
        _verificarEdicion(id, envios);
        envios.remove(id);
        actividades.remove(id);
      });

  Future<void> _leer() async {
    try {
      final archivo = await _archivo;
      if (!await archivo.exists()) return;
      final datos = jsonDecode(await archivo.readAsString()) as Map;
      final parcelas = (datos['terrenos'] as List).map(
        (fila) =>
            BorradorTerreno.fromJson(Map<String, Object?>.from(fila as Map)),
      );
      final actividades = (datos['actividades'] as List).map(
        (fila) =>
            BorradorActividad.fromJson(Map<String, Object?>.from(fila as Map)),
      );
      final terrenosPorId = {
        for (final terreno in parcelas) terreno.id: terreno,
      };
      final actividadesPorId = {
        for (final actividad in actividades) actividad.id: actividad,
      };
      _terrenos = terrenosPorId;
      _actividades = actividadesPorId;
      final envios = datos['envios'] as Map?;
      _envios = {
        for (final id in {..._terrenos.keys, ..._actividades.keys})
          if (envios?[id] case final Map envio)
            id: EnvioBorrador.fromJson(envio),
      };
    } catch (_) {
      _error = 'No se pudieron abrir los borradores guardados.';
    } finally {
      _cargando = false;
      if (!_cerrado) notifyListeners();
    }
  }

  Future<void> _escribir(
    void Function(
      Map<String, BorradorTerreno>,
      Map<String, BorradorActividad>,
      Map<String, EnvioBorrador>,
    )
    cambiar,
  ) {
    final guardado = _ultimoGuardado.then((_) async {
      await listo;
      if (_cerrado || _error != null) {
        throw StateError(_error ?? 'La cuenta cambió.');
      }
      final terrenos = Map.of(_terrenos);
      final actividades = Map.of(_actividades);
      final envios = Map.of(_envios);
      cambiar(terrenos, actividades, envios);
      final archivo = await _archivo;
      await archivo.parent.create(recursive: true);
      final temporal = File('${archivo.path}.${const Uuid().v4()}.tmp');
      try {
        await temporal.writeAsString(
          jsonEncode({
            'terrenos': terrenos.values.toList(),
            'actividades': actividades.values.toList(),
            'envios': envios,
          }),
          flush: true,
        );
        if (_cerrado) throw StateError('La cuenta cambió.');
        await temporal.rename(archivo.path);
      } finally {
        if (await temporal.exists()) await temporal.delete();
      }
      _terrenos = terrenos;
      _actividades = actividades;
      _envios = envios;
      if (!_cerrado) notifyListeners();
    });
    _ultimoGuardado = guardado.then<void>(
      (_) {},
      onError: (Object _, StackTrace _) {},
    );
    return guardado;
  }

  @override
  void dispose() {
    _cerrado = true;
    super.dispose();
  }
}
