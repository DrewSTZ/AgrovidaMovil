import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:tflite_flutter/tflite_flutter.dart';

import '../models/banana_leaf_validation.dart';
import 'banana_diagnosis_service.dart';

abstract interface class BananaLeafValidator {
  Future<BananaLeafValidationResult> validate(Uint8List bytes);

  void close();
}

class TfliteBananaLeafValidator implements BananaLeafValidator {
  TfliteBananaLeafValidator();

  static const modelAsset = 'assets/models/agrovida_banana_leaf_gate_v1.tflite';
  static const modelVersion = 'agrovida-banana-leaf-gate-v1';
  static const bananaThreshold = 0.90;

  Interpreter? _interpreter;
  IsolateInterpreter? _isolateInterpreter;

  @override
  Future<BananaLeafValidationResult> validate(Uint8List bytes) async {
    final stopwatch = Stopwatch()..start();
    final inputValues = await compute(prepareBananaImage, bytes);
    final interpreter = await _ensureInterpreter();
    final input = inputValues.reshape([
      1,
      3,
      TfliteBananaDiagnosisService.imageSize,
      TfliteBananaDiagnosisService.imageSize,
    ]);
    final output = List<double>.filled(2, 0).reshape([1, 2]);
    await interpreter.run(input, output);
    final rawScores = (output.first as List<Object?>)
        .map((value) => (value! as num).toDouble())
        .toList(growable: false);
    final probabilities = normalizeScores(rawScores);
    stopwatch.stop();
    return classifyProbabilities(probabilities, elapsed: stopwatch.elapsed);
  }

  Future<IsolateInterpreter> _ensureInterpreter() async {
    final current = _isolateInterpreter;
    if (current != null) return current;

    final options = InterpreterOptions()..threads = 2;
    final interpreter = await Interpreter.fromAsset(
      modelAsset,
      options: options,
    );
    final inputShape = interpreter.getInputTensor(0).shape;
    final outputShape = interpreter.getOutputTensor(0).shape;
    if (!listEquals(inputShape, const [1, 3, 224, 224]) ||
        !listEquals(outputShape, const [1, 2])) {
      interpreter.close();
      throw StateError(
        'El modelo de validación no tiene las dimensiones esperadas.',
      );
    }

    final isolate = await IsolateInterpreter.create(
      address: interpreter.address,
    );
    _interpreter = interpreter;
    _isolateInterpreter = isolate;
    return isolate;
  }

  @visibleForTesting
  static List<double> normalizeScores(List<double> scores) {
    if (scores.length != 2) {
      throw ArgumentError.value(scores, 'scores', 'Se esperaban dos clases.');
    }
    final sum = scores.fold<double>(0, (total, value) => total + value);
    final alreadyProbabilities =
        scores.every((value) => value >= 0 && value <= 1) &&
        (sum - 1).abs() < 0.01;
    if (alreadyProbabilities) return List.unmodifiable(scores);

    final largest = scores.reduce(math.max);
    final exponentials = scores
        .map((value) => math.exp(value - largest))
        .toList(growable: false);
    final exponentialSum = exponentials.fold<double>(
      0,
      (total, value) => total + value,
    );
    return List.unmodifiable(
      exponentials.map((value) => value / exponentialSum),
    );
  }

  @visibleForTesting
  static BananaLeafValidationResult classifyProbabilities(
    List<double> probabilities, {
    Duration elapsed = Duration.zero,
  }) {
    if (probabilities.length != 2) {
      throw ArgumentError.value(
        probabilities,
        'probabilities',
        'Se esperaban dos probabilidades.',
      );
    }
    final bananaProbability = probabilities[0];
    return BananaLeafValidationResult(
      isBananaLeaf: bananaProbability >= bananaThreshold,
      bananaProbability: bananaProbability,
      invalidProbability: probabilities[1],
      threshold: bananaThreshold,
      modelVersion: modelVersion,
      elapsed: elapsed,
    );
  }

  @override
  void close() {
    _isolateInterpreter?.close();
    _isolateInterpreter = null;
    _interpreter?.close();
    _interpreter = null;
  }
}
