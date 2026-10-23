import 'package:agrovida_movil/data/terreno_repository.dart';
import 'package:agrovida_movil/models/terreno.dart';
import 'package:agrovida_movil/screens/diagnostico_page.dart';
import 'package:agrovida_movil/state/terreno_store.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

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
