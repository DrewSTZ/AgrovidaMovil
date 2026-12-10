import 'package:agrovida_movil/models/terreno.dart';
import 'package:agrovida_movil/widgets/terreno_form_dialog.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('guarda un borrador con contorno y propietario pendiente', (
    tester,
  ) async {
    TerrenoFormResult? borrador;
    await _openForm(
      tester,
      owners: [],
      onSaved: (_) {},
      guardarBorrador: (formulario) async => borrador = formulario,
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Nombre del terreno'),
      'Parcela de campo',
    );
    await tester.tap(find.text('Guardar borrador'));
    await tester.pumpAndSettle();
    expect(borrador?.esBorrador, isTrue);
    expect(borrador?.terreno.nombre, 'Parcela de campo');
    expect(borrador?.terreno.propietario, '');
    expect(borrador?.terreno.limite, _boundary);
    expect(find.text('Nuevo terreno'), findsNothing);
  });

  testWidgets('elige un propietario existente sin duplicar nombres', (
    tester,
  ) async {
    Terreno? saved;
    await _openForm(
      tester,
      owners: ['Ana Pérez', '  ana   pérez ', 'Luis'],
      onSaved: (terreno) => saved = terreno,
    );
    await _fillTerrainNames(tester);

    await tester.tap(find.byKey(const ValueKey('owner-existing-selector')));
    await tester.pumpAndSettle();
    expect(find.text('Ana Pérez').hitTestable(), findsOneWidget);
    await tester.tap(find.text('Ana Pérez').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Crear terreno'));
    await tester.pumpAndSettle();

    expect(saved?.propietario, 'Ana Pérez');
    expect(saved?.nombre, 'Lote norte');
    expect(saved?.limite.length, 3);
    expect(tester.takeException(), isNull);
  });

  testWidgets('agrega un propietario nuevo y valida su nombre', (tester) async {
    Terreno? saved;
    await _openForm(
      tester,
      owners: ['Ana Pérez'],
      onSaved: (terreno) => saved = terreno,
    );
    await _fillTerrainNames(tester);

    await tester.tap(find.byKey(const ValueKey('owner-existing-selector')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Agregar nuevo propietario').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Crear terreno'));
    await tester.pumpAndSettle();
    expect(saved, isNull);
    expect(find.text('Este campo es obligatorio.'), findsOneWidget);

    await tester.enterText(
      find.byKey(const ValueKey('owner-new-name')),
      '  María   López  ',
    );
    await tester.tap(find.text('Crear terreno'));
    await tester.pumpAndSettle();

    expect(saved?.propietario, 'María López');
    expect(tester.takeException(), isNull);
  });

  testWidgets('al editar conserva identidad, trabajador y contorno', (
    tester,
  ) async {
    final original = Terreno(
      id: 7,
      parcelaPublicId: 'parcela-uuid',
      trabajadorPublicId: 'worker-uuid',
      nombre: 'Lote norte',
      fincaNombre: 'El Paraíso',
      propietario: 'Ana Pérez',
      latitud: 14.6,
      longitud: -90.5,
      creadoEn: DateTime(2026, 10, 1),
      limite: _boundary,
    );
    Terreno? saved;
    await _openForm(
      tester,
      original: original,
      owners: ['Ana Pérez', 'Luis'],
      onSaved: (terreno) => saved = terreno,
    );
    await tester.tap(find.byKey(const ValueKey('owner-existing-selector')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Luis').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Guardar cambios'));
    await tester.pumpAndSettle();

    expect(saved?.propietario, 'Luis');
    expect(saved?.id, original.id);
    expect(saved?.parcelaPublicId, original.parcelaPublicId);
    expect(saved?.trabajadorPublicId, original.trabajadorPublicId);
    expect(saved?.creadoEn, original.creadoEn);
    expect(saved?.limite, original.limite);
    expect(tester.takeException(), isNull);
  });
}

const _boundary = [
  PuntoBorde(latitud: 14.6, longitud: -90.5),
  PuntoBorde(latitud: 14.601, longitud: -90.5),
  PuntoBorde(latitud: 14.6, longitud: -90.501),
];

Future<void> _openForm(
  WidgetTester tester, {
  Terreno? original,
  GuardarBorradorTerreno? guardarBorrador,
  required List<String> owners,
  required ValueChanged<Terreno?> onSaved,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(700, 1100);
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      home: Builder(
        builder: (context) => Scaffold(
          body: TextButton(
            onPressed: () async {
              final result = await showTerrenoFormDialog(
                context,
                terreno: original,
                latitud: 14.6,
                longitud: -90.5,
                limite: _boundary,
                propietariosExistentes: owners,
                guardarBorrador: guardarBorrador,
              );
              onSaved(result?.terreno);
            },
            child: const Text('Abrir formulario'),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('Abrir formulario'));
  await tester.pumpAndSettle();
}

Future<void> _fillTerrainNames(WidgetTester tester) async {
  await tester.enterText(
    find.widgetWithText(TextFormField, 'Nombre de la finca'),
    'El Paraíso',
  );
  await tester.enterText(
    find.widgetWithText(TextFormField, 'Nombre del terreno'),
    'Lote norte',
  );
}
