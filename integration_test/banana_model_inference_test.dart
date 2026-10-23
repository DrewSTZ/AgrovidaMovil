import 'dart:typed_data';

import 'package:agrovida_movil/services/banana_diagnosis_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:integration_test/integration_test.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('carga el modelo y ejecuta una inferencia en el dispositivo', (
    tester,
  ) async {
    final testImage = img.Image(width: 320, height: 320);
    for (final pixel in testImage) {
      final variation = (pixel.x + pixel.y) % 70;
      pixel
        ..r = 35 + variation
        ..g = 110 + variation
        ..b = 30 + (variation ~/ 2);
    }
    final bytes = Uint8List.fromList(img.encodeJpg(testImage, quality: 90));
    final service = TfliteBananaDiagnosisService();

    try {
      final result = await service.analyze(bytes);

      expect(result.confidence, inInclusiveRange(0, 1));
      expect(
        result.probabilities.keys,
        unorderedEquals(TfliteBananaDiagnosisService.classLabels),
      );
      expect(
        result.probabilities.values.fold<double>(
          0,
          (sum, value) => sum + value,
        ),
        closeTo(1, 0.01),
      );
    } finally {
      service.close();
    }
  });
}
