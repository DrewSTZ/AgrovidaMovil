import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:path/path.dart' as path;
import 'package:path_provider/path_provider.dart';
import 'package:uuid/uuid.dart';

import '../models/banana_diagnosis.dart';
import '../models/banana_leaf_validation.dart';
import 'diagnostico_repository.dart';

enum EstadoDiagnosticoLocal {
  pendiente('Pendiente de sincronizar'),
  enviando('Guardando en el servidor…'),
  porConfirmar('Resultado del envío por confirmar'),
  rechazado('Envío rechazado'),
  sincronizado('Sincronizado');

  const EstadoDiagnosticoLocal(this.etiqueta);
  final String etiqueta;
}

class DiagnosticoGuardado {
  const DiagnosticoGuardado({
    required this.upload,
    this.estado = EstadoDiagnosticoLocal.pendiente,
    this.detalle,
    this.fotoPublicId = '',
    this.diagnosticoPublicId = '',
  });

  final DiagnosticoUpload upload;
  final EstadoDiagnosticoLocal estado;
  final String? detalle;
  final String fotoPublicId;
  final String diagnosticoPublicId;

  String get id => upload.clientPublicId;

  DiagnosticoGuardado conEstado(
    EstadoDiagnosticoLocal estado, {
    DiagnosticoApiResult? resultado,
    String? detalle,
  }) => DiagnosticoGuardado(
    upload: upload,
    estado: estado,
    detalle: detalle ?? resultado?.message,
    fotoPublicId: resultado?.fotoPublicId ?? fotoPublicId,
    diagnosticoPublicId: resultado?.diagnosticoPublicId ?? diagnosticoPublicId,
  );
}

class DiagnosticosLocal {
  DiagnosticosLocal({
    required String usuarioPublicId,
    required String trabajadorPublicId,
    Future<Directory> Function()? directorio,
  }) : _trabajador = trabajadorPublicId.trim().toLowerCase(),
       _clave = sha256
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

  final String _trabajador;
  final String _clave;
  final Future<Directory> Function() _directorio;
  static final _uuid = RegExp(
    r'^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$',
  );

  Future<List<DiagnosticoGuardado>> leer() async {
    final carpeta = await _carpeta();
    if (!await carpeta.exists()) return [];
    final guardados = <DiagnosticoGuardado>[];
    await for (final entrada in carpeta.list(followLinks: false)) {
      final id = path.basename(entrada.path);
      if (entrada is! Directory || !_uuid.hasMatch(id)) continue;
      final manifiesto = File(path.join(entrada.path, 'diagnostico.json'));
      if (!await manifiesto.exists()) continue;
      try {
        final datos = _mapa(jsonDecode(await manifiesto.readAsString()));
        final guardado = _desdeJson(datos, id, path.join(entrada.path, 'foto'));
        if (_esTitular(guardado.upload)) guardados.add(guardado);
      } on FormatException {
        continue;
      }
    }
    return guardados
      ..sort((a, b) => b.upload.capturedAt.compareTo(a.upload.capturedAt));
  }

  Future<DiagnosticoGuardado> crear(DiagnosticoUpload original) async {
    if (!_esTitular(original)) {
      throw ArgumentError('El diagnóstico pertenece a otra cuenta.');
    }
    final id = const Uuid().v4();
    final carpeta = Directory(path.join((await _carpeta()).path, id));
    await carpeta.create(recursive: true);
    final foto = File(path.join(carpeta.path, 'foto'));
    final guardado = DiagnosticoGuardado(
      upload: DiagnosticoUpload(
        workerPublicId: original.workerPublicId,
        parcelaPublicId: original.parcelaPublicId,
        parcelaNombre: original.parcelaNombre,
        cicloPublicId: original.cicloPublicId,
        imagePath: foto.path,
        imageName: original.imageName,
        origin: original.origin,
        capturedAt: original.capturedAt,
        diagnosis: original.diagnosis,
        leafValidation: original.leafValidation,
        confidenceThreshold: original.confidenceThreshold,
        clientPublicId: id,
      ),
    );
    try {
      await File(original.imagePath).copy(foto.path);
      final abierta = await foto.open(mode: FileMode.append);
      try {
        await abierta.flush();
      } finally {
        await abierta.close();
      }
      await actualizar(guardado);
      return guardado;
    } on Exception {
      if (await foto.exists()) await foto.delete();
      rethrow;
    }
  }

  Future<void> actualizar(DiagnosticoGuardado guardado) async {
    if (!_uuid.hasMatch(guardado.id) || !_esTitular(guardado.upload)) {
      throw ArgumentError('El diagnóstico pertenece a otra cuenta.');
    }
    final manifiesto = File(
      path.join((await _carpeta()).path, guardado.id, 'diagnostico.json'),
    );
    final temporal = File('${manifiesto.path}.${const Uuid().v4()}.tmp');
    try {
      await temporal.writeAsString(jsonEncode(_toJson(guardado)), flush: true);
      await temporal.rename(manifiesto.path);
    } finally {
      if (await temporal.exists()) await temporal.delete();
    }
  }

  bool _esTitular(DiagnosticoUpload upload) =>
      _trabajador.isNotEmpty &&
      upload.workerPublicId.trim().toLowerCase() == _trabajador;

  Future<Directory> _carpeta() async =>
      Directory(path.join((await _directorio()).path, 'diagnosticos', _clave));

  static Map<String, Object?> _toJson(DiagnosticoGuardado guardado) {
    final upload = guardado.upload;
    final diagnostico = upload.diagnosis;
    final hoja = upload.leafValidation;
    return {
      'estado': guardado.estado.name,
      'detalle': guardado.detalle,
      'fotoPublicId': guardado.fotoPublicId,
      'diagnosticoPublicId': guardado.diagnosticoPublicId,
      'workerPublicId': upload.workerPublicId,
      'parcelaPublicId': upload.parcelaPublicId,
      'parcelaNombre': upload.parcelaNombre,
      'cicloPublicId': upload.cicloPublicId,
      'imageName': upload.imageName,
      'origen': upload.origin,
      'capturedAt': upload.capturedAt.toIso8601String(),
      'umbral': upload.confidenceThreshold,
      'diagnostico': {
        'etiqueta': diagnostico.label.name,
        'prediccion': diagnostico.predictedLabel.name,
        'confianza': diagnostico.confidence,
        'probabilidades': {
          for (final dato in diagnostico.probabilities.entries)
            dato.key.name: dato.value,
        },
        'modelo': diagnostico.modelVersion,
        'milisegundos': diagnostico.elapsed.inMilliseconds,
      },
      'validacion': {
        'esBanano': hoja.isBananaLeaf,
        'probabilidad': hoja.bananaProbability,
        'invalida': hoja.invalidProbability,
        'umbral': hoja.threshold,
        'modelo': hoja.modelVersion,
        'milisegundos': hoja.elapsed.inMilliseconds,
      },
    };
  }

  static DiagnosticoGuardado _desdeJson(
    Map<String, Object?> datos,
    String id,
    String foto,
  ) {
    try {
      final diagnostico = _mapa(datos['diagnostico']);
      final hoja = _mapa(datos['validacion']);
      final probabilidades = _mapa(diagnostico['probabilidades']);
      return DiagnosticoGuardado(
        estado: EstadoDiagnosticoLocal.values.byName(datos['estado'] as String),
        detalle: datos['detalle'] as String?,
        fotoPublicId: datos['fotoPublicId'] as String,
        diagnosticoPublicId: datos['diagnosticoPublicId'] as String,
        upload: DiagnosticoUpload(
          clientPublicId: id,
          workerPublicId: datos['workerPublicId'] as String,
          parcelaPublicId: datos['parcelaPublicId'] as String,
          parcelaNombre: datos['parcelaNombre'] as String,
          cicloPublicId: datos['cicloPublicId'] as String?,
          imagePath: foto,
          imageName: datos['imageName'] as String,
          origin: datos['origen'] as String,
          capturedAt: DateTime.parse(datos['capturedAt'] as String),
          confidenceThreshold: (datos['umbral'] as num).toDouble(),
          diagnosis: BananaDiagnosisResult(
            label: BananaDiagnosisLabel.values.byName(
              diagnostico['etiqueta'] as String,
            ),
            predictedLabel: BananaDiagnosisLabel.values.byName(
              diagnostico['prediccion'] as String,
            ),
            confidence: (diagnostico['confianza'] as num).toDouble(),
            probabilities: {
              for (final dato in probabilidades.entries)
                BananaDiagnosisLabel.values.byName(dato.key):
                    (dato.value as num).toDouble(),
            },
            modelVersion: diagnostico['modelo'] as String,
            elapsed: Duration(milliseconds: diagnostico['milisegundos'] as int),
          ),
          leafValidation: BananaLeafValidationResult(
            isBananaLeaf: hoja['esBanano'] as bool,
            bananaProbability: (hoja['probabilidad'] as num).toDouble(),
            invalidProbability: (hoja['invalida'] as num).toDouble(),
            threshold: (hoja['umbral'] as num).toDouble(),
            modelVersion: hoja['modelo'] as String,
            elapsed: Duration(milliseconds: hoja['milisegundos'] as int),
          ),
        ),
      );
    } on TypeError {
      throw const FormatException('Diagnóstico guardado inválido.');
    } on ArgumentError {
      throw const FormatException('Diagnóstico guardado inválido.');
    }
  }

  static Map<String, Object?> _mapa(Object? datos) =>
      datos is Map<String, Object?>
      ? datos
      : (throw const FormatException('Diagnóstico guardado inválido.'));
}
