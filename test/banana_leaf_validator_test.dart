import 'package:agrovida_movil/services/banana_leaf_validator.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('acepta una hoja de banano cuando supera el umbral', () {
    final result = TfliteBananaLeafValidator.classifyProbabilities(const [
      0.96,
      0.04,
    ]);

    expect(result.isBananaLeaf, isTrue);
    expect(result.bananaProbability, 0.96);
    expect(result.threshold, 0.90);
  });

  test('rechaza una imagen aunque el modelo vea cierta semejanza', () {
    final result = TfliteBananaLeafValidator.classifyProbabilities(const [
      0.89,
      0.11,
    ]);

    expect(result.isBananaLeaf, isFalse);
  });

  test('normaliza logits del filtro con softmax', () {
    final values = TfliteBananaLeafValidator.normalizeScores(const [2, 0]);

    expect(
      values.fold<double>(0, (sum, value) => sum + value),
      closeTo(1, 1e-9),
    );
    expect(values.first, greaterThan(values.last));
  });
}
