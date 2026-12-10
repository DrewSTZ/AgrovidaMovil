import 'package:agrovida_movil/data/actividad_repository.dart';
import 'package:agrovida_movil/models/actividad.dart';
import 'package:agrovida_movil/models/actividad_catalogo.dart';
import 'package:agrovida_movil/models/borradores_campo.dart';
import 'package:agrovida_movil/models/trabajador_asignable.dart';
import 'package:agrovida_movil/widgets/actividad_form_dialog.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets(
    'retoma un borrador sin catálogo y guarda sus datos sin enviarlo',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(393, 1000);
      addTearDown(tester.view.reset);
      DatosBorradorActividad? guardado;
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: FilledButton(
                onPressed: () => showActividadFormDialog(
                  context,
                  catalogo: const ActividadCatalogo(
                    parcelas: [],
                    empleados: [],
                  ),
                  guardar: (_) async =>
                      throw StateError('No debe enviar un borrador'),
                  puedeRegistrar: false,
                  borrador: const DatosBorradorActividad(
                    titulo: 'Inspección',
                    parcelaId: 'parcela',
                    responsableId: 'responsable',
                    cicloId: 'ciclo',
                  ),
                  guardarBorrador: (datos) async => guardado = datos,
                ),
                child: const Text('Abrir'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Abrir'));
      await tester.pumpAndSettle();
      expect(find.text('Crear actividad'), findsNothing);
      final titulo = find.widgetWithText(TextFormField, 'Título *');
      await tester.ensureVisible(titulo);
      await tester.enterText(titulo, 'Inspección en el lote norte');
      await tester.tap(find.text('Guardar borrador'));
      await tester.pumpAndSettle();
      expect(guardado?.titulo, 'Inspección en el lote norte');
      expect(guardado?.parcelaId, 'parcela');
      expect(guardado?.responsableId, 'responsable');
      expect(guardado?.cicloId, 'ciclo');
      expect(guardado?.fecha, isNull);
      expect(find.text('Borrador de actividad'), findsNothing);
    },
  );

  testWidgets('elige parcela, responsable asignado y datos de la actividad', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(393, 1000);
    addTearDown(tester.view.reset);
    Actividad? enviada;
    const catalogo = ActividadCatalogo(
      parcelas: [
        ParcelaActividad(
          publicId: 'norte',
          nombre: 'Lote norte',
          responsablesPublicIds: {'carlos'},
          ciclos: [CicloActividad(publicId: 'banano', nombre: 'Banano 2026')],
        ),
        ParcelaActividad(
          publicId: 'sur',
          nombre: 'Lote sur',
          responsablesPublicIds: {'maria'},
          ciclos: [
            CicloActividad(publicId: 'banano-sur', nombre: 'Banano 2027'),
          ],
        ),
      ],
      empleados: [
        TrabajadorAsignable(
          publicId: 'carlos',
          nombre: 'Carlos',
          correo: '',
          rol: 'Trabajador',
        ),
        TrabajadorAsignable(
          publicId: 'maria',
          nombre: 'María',
          correo: '',
          rol: 'Supervisor',
        ),
      ],
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: FilledButton(
              onPressed: () => showActividadFormDialog(
                context,
                catalogo: catalogo,
                guardar: (actividad) async {
                  enviada = actividad;
                  return const ActividadApiResult(
                    isSuccess: true,
                    message: 'Creada',
                  );
                },
              ),
              child: const Text('Abrir'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Abrir'));
    await tester.pumpAndSettle();
    expect(find.text('Primero selecciona una parcela.'), findsOneWidget);

    Future<void> seleccionar(String etiqueta, String opcion) async {
      final campo = find.ancestor(
        of: find.text(etiqueta),
        matching: find.byWidgetPredicate(
          (widget) => widget is DropdownButtonFormField,
        ),
      );
      await tester.tap(campo);
      await tester.pumpAndSettle();
      await tester.tap(find.text(opcion).last);
      await tester.pumpAndSettle();
    }

    await seleccionar('Parcela *', 'Lote norte');
    await seleccionar('Ciclo de cultivo', 'Banano 2026');
    await seleccionar('Parcela *', 'Lote sur');
    expect(find.text('Banano 2026'), findsNothing);
    await seleccionar('Ciclo de cultivo', 'Banano 2027');
    await seleccionar('Parcela *', 'Lote norte');
    expect(find.text('Banano 2027'), findsNothing);
    await tester.tap(find.text('Responsable *'));
    await tester.pumpAndSettle();
    expect(find.text('María · Supervisor'), findsNothing);
    await tester.tap(find.text('Carlos · Trabajador').last);
    await tester.pumpAndSettle();
    await seleccionar('Ciclo de cultivo', 'Banano 2026');
    await seleccionar('Tipo de actividad *', 'Monitoreo');
    await seleccionar('Prioridad *', 'Crítica');
    await tester.tap(find.text('Selecciona fecha y hora'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Título *'),
      'Recorrido',
    );
    await tester.tap(find.text('Crear actividad'));
    await tester.pumpAndSettle();

    expect(enviada?.parcelaPublicId, 'norte');
    expect(enviada?.responsablePublicId, 'carlos');
    expect(enviada?.cicloPublicId, 'banano');
    expect(enviada?.tipo, 'MONITOREO');
    expect(enviada?.prioridad, PrioridadActividad.critica);
    expect(enviada?.titulo, 'Recorrido');
  });
}
