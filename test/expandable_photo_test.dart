import 'dart:convert';

import 'package:agrovida_movil/widgets/expandable_photo.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('abre la foto completa con zoom y permite volver al diagnóstico', (
    tester,
  ) async {
    final image = MemoryImage(
      base64Decode(
        'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+aA0cAAAAASUVORK5CYII=',
      ),
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: ExpandablePhoto(image: image)),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(
      find.descendant(
        of: find.byType(ExpandablePhoto),
        matching: find.byType(InkWell),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Fotografía del diagnóstico'), findsOneWidget);
    expect(find.byType(InteractiveViewer), findsOneWidget);
    final fullImage = tester.widget<Image>(
      find.descendant(
        of: find.byType(InteractiveViewer),
        matching: find.byType(Image),
      ),
    );
    expect(fullImage.image, same(image));
    expect(fullImage.fit, BoxFit.contain);

    await tester.tap(find.byTooltip('Cerrar fotografía'));
    await tester.pumpAndSettle();
    expect(find.text('Ver completa'), findsOneWidget);
    expect(find.byType(InteractiveViewer), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
