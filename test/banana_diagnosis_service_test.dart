import 'package:agrovida_movil/models/banana_diagnosis.dart';
import 'package:agrovida_movil/services/banana_diagnosis_service.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('acepta un resultado cuando alcanza el umbral de confianza', () {
    final result = TfliteBananaDiagnosisService.classifyProbabilities(const [
      0.02,
      0.00,
      0.97,
      0.01,
    ]);

    expect(result.label, BananaDiagnosisLabel.saludable);
    expect(result.isConclusive, isTrue);
    expect(result.confidence, 0.97);
  });

  test('marca como no concluyente un resultado bajo el umbral', () {
    final result = TfliteBananaDiagnosisService.classifyProbabilities(const [
      0.90,
      0.00,
      0.06,
      0.04,
    ]);

    expect(result.label, BananaDiagnosisLabel.noConcluyente);
    expect(result.predictedLabel, BananaDiagnosisLabel.cordana);
    expect(result.isConclusive, isFalse);
  });

  test('reconoce Pestalotiopsis cuando supera el umbral', () {
    final result = TfliteBananaDiagnosisService.classifyProbabilities(const [
      0.01,
      0.97,
      0.01,
      0.01,
    ]);

    expect(result.label, BananaDiagnosisLabel.pestalotiopsis);
    expect(result.predictedLabel, BananaDiagnosisLabel.pestalotiopsis);
    expect(result.title, 'Posible Pestalotiopsis');
  });

  test(
    'normaliza logits con softmax cuando el modelo no entrega porcentajes',
    () {
      final values = TfliteBananaDiagnosisService.normalizeScores(const [
        2,
        1,
        -1,
        0,
      ]);

      expect(
        values.fold<double>(0, (sum, value) => sum + value),
        closeTo(1, 1e-9),
      );
      expect(values.first, greaterThan(values[1]));
      expect(values[1], greaterThan(values.last));
    },
  );

  test('empaqueta el modelo TFLite v2 como asset', () async {
    final model = await rootBundle.load(
      TfliteBananaDiagnosisService.modelAsset,
    );

    expect(TfliteBananaDiagnosisService.modelVersion, endsWith('-v2'));
    expect(TfliteBananaDiagnosisService.classLabels, hasLength(4));
    expect(model.lengthInBytes, greaterThan(5 * 1024 * 1024));
  });
}
