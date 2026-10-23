import 'package:agrovida_movil/models/actividad.dart';
import 'package:agrovida_movil/widgets/actividad_form_dialog.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('solicita únicamente los datos del JSON de actividades', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(393, 852);
    addTearDown(tester.view.reset);
    ActividadFormResult? result;

    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: FilledButton(
                onPressed: () async {
                  result = await showActividadFormDialog(
                    context,
                    parcelaNombre: 'Lote norte',
                    defaultResponsablePublicId: 'responsable-uuid',
                  );
                },
                child: const Text('Abrir'),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Abrir'));
    await tester.pumpAndSettle();
    expect(find.text('Parcela vinculada'), findsOneWidget);
    expect(find.text('Lote norte'), findsOneWidget);
    expect(find.text('Título'), findsOneWidget);
    expect(find.text('Tipo de actividad'), findsOneWidget);
    expect(find.text('Prioridad'), findsOneWidget);
    expect(find.text('ID público del responsable'), findsOneWidget);
    expect(find.text('Descripción'), findsOneWidget);
    expect(find.text('Fotografía de evidencia (opcional)'), findsNothing);
    expect(find.text('Pendiente'), findsNothing);
    expect(find.text('Realizada'), findsNothing);

    await tester.enterText(
      find.widgetWithText(TextFormField, 'Título'),
      'Riego de parcela norte',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Descripción'),
      'Aplicar riego durante 30 minutos',
    );
    await tester.tap(find.text('Crear actividad'));
    await tester.pumpAndSettle();

    expect(result, isNotNull);
    expect(result!.responsablePublicId, 'responsable-uuid');
    expect(result!.tipo, 'RIEGO');
    expect(result!.titulo, 'Riego de parcela norte');
    expect(result!.prioridad, PrioridadActividad.media);
    expect(result!.descripcion, 'Aplicar riego durante 30 minutos');
  });
}
