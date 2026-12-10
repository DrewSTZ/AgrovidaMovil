import 'dart:io';
import 'dart:typed_data';

import 'package:agrovida_movil/data/terreno_repository.dart';
import 'package:agrovida_movil/models/banana_diagnosis.dart';
import 'package:agrovida_movil/models/banana_leaf_validation.dart';
import 'package:agrovida_movil/models/terreno.dart';
import 'package:agrovida_movil/screens/diagnostico_page.dart';
import 'package:agrovida_movil/services/banana_diagnosis_service.dart';
import 'package:agrovida_movil/services/banana_leaf_validator.dart';
import 'package:agrovida_movil/services/image_quality_analyzer.dart';
import 'package:agrovida_movil/state/terreno_store.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';

void main() {
  testWidgets('presenta captura, galería y guía de calidad', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: DiagnosticoPage())),
    );

    expect(find.text('Diagnóstico'), findsOneWidget);
    expect(find.text('PASO 1 DE 3 · PARCELA'), findsOneWidget);
    expect(find.text('Lote del diagnóstico'), findsOneWidget);
    expect(
      find.text(
        'No hay parcelas sincronizadas. Registra una parcela para poder asociar el diagnóstico.',
      ),
      findsOneWidget,
    );
    expect(find.text('Seleccione primero una parcela'), findsOneWidget);
    expect(find.text('Tomar fotografía'), findsOneWidget);
    expect(find.text('Galería'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('Antes de tomarla'), 300);
    expect(find.text('Antes de tomarla'), findsOneWidget);
    expect(find.text('Módulo en preparación'), findsNothing);
    final cameraButton = tester.widget<FilledButton>(
      find.byKey(const ValueKey('diagnosis-camera-button')),
    );
    expect(cameraButton.onPressed, isNull);
    expect(tester.takeException(), isNull);
  });

  testWidgets('permite elegir el lote antes de iniciar el diagnóstico', (
    tester,
  ) async {
    final store = TerrenoStore(_MemoryTerrenoRepository());
    addTearDown(store.dispose);
    await store.configurarTrabajador(workerPublicId: 'trabajador-carlos');
    await store.crear(
      Terreno(
        parcelaPublicId: 'parcela-lote-se',
        trabajadorPublicId: 'trabajador-carlos',
        nombre: 'Lote SE',
        propietario: 'Carlos',
        latitud: 14.63,
        longitud: -90.51,
        creadoEn: DateTime(2026, 10, 18),
      ),
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: DiagnosticoPage(terrenoStore: store)),
      ),
    );
    await tester.pumpAndSettle();

    var cameraButton = tester.widget<FilledButton>(
      find.byKey(const ValueKey('diagnosis-camera-button')),
    );
    expect(cameraButton.onPressed, isNull);

    final selector = find.byKey(const ValueKey('diagnosis-parcel-null'));
    await tester.ensureVisible(selector);
    await tester.tap(selector);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Lote SE · Carlos').last);
    await tester.pumpAndSettle();

    expect(find.text('Lote SE · Carlos'), findsOneWidget);
    cameraButton = tester.widget<FilledButton>(
      find.byKey(const ValueKey('diagnosis-camera-button')),
    );
    expect(cameraButton.onPressed, isNotNull);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'ofrece análisis alternativo cuando la hoja no supera la validación',
    (tester) async {
      final image = File('assets/branding/agrovida_logo.png').absolute;
      final imageBytes = image.readAsBytesSync();

      final store = TerrenoStore(_MemoryTerrenoRepository());
      addTearDown(store.dispose);
      await store.configurarTrabajador(workerPublicId: 'trabajador-carlos');
      await store.crear(
        Terreno(
          parcelaPublicId: 'parcela-fallback',
          trabajadorPublicId: 'trabajador-carlos',
          nombre: 'Lote Norte',
          propietario: 'Carlos',
          latitud: 14.63,
          longitud: -90.51,
          creadoEn: DateTime(2026, 10, 24),
        ),
      );
      final picker = _SingleImagePicker(_MemoryXFile(image.path, imageBytes));
      final qualityAnalyzer = _AcceptedQualityAnalyzer();
      final leafValidator = _RejectedLeafValidator();
      final analyzer = _FallbackDiagnosisAnalyzer();

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: DiagnosticoPage(
              terrenoStore: store,
              imagePicker: picker,
              qualityAnalyzer: qualityAnalyzer,
              leafValidator: leafValidator,
              diagnosisAnalyzer: analyzer,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('diagnosis-parcel-null')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Lote Norte · Carlos').last);
      await tester.pumpAndSettle();
      final galleryButton = find.byKey(
        const ValueKey('diagnosis-gallery-button'),
      );
      await tester.drag(find.byType(ListView), const Offset(0, -220));
      await tester.pumpAndSettle();
      await tester.tap(galleryButton);
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 300)),
      );
      await tester.pump();
      await tester.drag(find.byType(ListView), const Offset(0, -520));
      await tester.pumpAndSettle();

      final visibleText = tester
          .widgetList<Text>(find.byType(Text))
          .map((widget) => widget.data)
          .whereType<String>()
          .join(' | ');
      expect(picker.calls, 1, reason: visibleText);
      expect(qualityAnalyzer.calls, 1, reason: visibleText);
      expect(leafValidator.calls, 1, reason: visibleText);
      expect(
        find.text('No se detectó una hoja de banano'),
        findsOneWidget,
        reason: visibleText,
      );
      expect(
        find.byKey(const ValueKey('diagnosis-fallback-button')),
        findsOneWidget,
      );
      expect(analyzer.calls, 0);

      final fallbackButton = find.byKey(
        const ValueKey('diagnosis-fallback-button'),
      );
      await tester.drag(find.byType(ListView), const Offset(0, -240));
      await tester.pumpAndSettle();
      await tester.tap(fallbackButton);
      await tester.pumpAndSettle();
      expect(find.text('¿Es una hoja de banano?'), findsOneWidget);
      await tester.tap(
        find.byKey(const ValueKey('diagnosis-fallback-confirm-button')),
      );
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)),
      );
      await tester.pump();

      expect(analyzer.calls, 1);
      expect(find.text('Revisión necesaria'), findsOneWidget);
      expect(find.text('Coincidencia orientativa: Sigatoka'), findsOneWidget);
      expect(find.byKey(const ValueKey('diagnosis-save-card')), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );
}

class _SingleImagePicker extends ImagePicker {
  _SingleImagePicker(this.file);

  final XFile file;
  int calls = 0;

  @override
  Future<XFile?> pickImage({
    required ImageSource source,
    double? maxWidth,
    double? maxHeight,
    int? imageQuality,
    CameraDevice preferredCameraDevice = CameraDevice.rear,
    bool requestFullMetadata = true,
  }) async {
    calls++;
    return file;
  }
}

class _MemoryXFile extends XFile {
  _MemoryXFile(super.path, this.bytes);

  final Uint8List bytes;

  @override
  Future<Uint8List> readAsBytes() async => bytes;
}

class _AcceptedQualityAnalyzer extends ImageQualityAnalyzer {
  int calls = 0;

  @override
  Future<ImageQualityResult> analyze(Uint8List bytes) async {
    calls++;
    return const ImageQualityResult(
      issues: {},
      averageLuminance: 130,
      contrast: 45,
      laplacianVariance: 90,
      width: 768,
      height: 1024,
    );
  }
}

class _RejectedLeafValidator implements BananaLeafValidator {
  int calls = 0;

  @override
  Future<BananaLeafValidationResult> validate(Uint8List bytes) async {
    calls++;
    return const BananaLeafValidationResult(
      isBananaLeaf: false,
      bananaProbability: 0.087,
      invalidProbability: 0.913,
      threshold: 0.90,
      modelVersion: 'gate-v1',
      elapsed: Duration(milliseconds: 20),
    );
  }

  @override
  void close() {}
}

class _FallbackDiagnosisAnalyzer implements BananaDiagnosisAnalyzer {
  int calls = 0;

  @override
  Future<BananaDiagnosisResult> analyze(Uint8List bytes) async {
    calls++;
    return const BananaDiagnosisResult(
      label: BananaDiagnosisLabel.sigatoka,
      predictedLabel: BananaDiagnosisLabel.sigatoka,
      confidence: 0.986,
      probabilities: {
        BananaDiagnosisLabel.cordana: 0.005,
        BananaDiagnosisLabel.pestalotiopsis: 0.004,
        BananaDiagnosisLabel.saludable: 0.005,
        BananaDiagnosisLabel.sigatoka: 0.986,
      },
      modelVersion: 'diagnostico-v2',
      elapsed: Duration(milliseconds: 40),
    );
  }

  @override
  void close() {}
}

class _MemoryTerrenoRepository implements TerrenoRepository {
  final List<Terreno> _items = [];
  int _nextId = 1;

  @override
  Future<void> actualizar(Terreno terreno) async {
    final index = _items.indexWhere((item) => item.id == terreno.id);
    _items[index] = terreno;
  }

  @override
  Future<Terreno> crear(Terreno terreno) async {
    final created = terreno.copyWith(id: _nextId++);
    _items.add(created);
    return created;
  }

  @override
  Future<void> eliminar(int id) async {
    _items.removeWhere((item) => item.id == id);
  }

  @override
  Future<List<Terreno>> obtenerTodos() async => List.of(_items);
}
