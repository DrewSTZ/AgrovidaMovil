import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:image/image.dart' as img;
import 'package:tflite_flutter/tflite_flutter.dart';

import '../models/banana_diagnosis.dart';

abstract interface class BananaDiagnosisAnalyzer {
  Future<BananaDiagnosisResult> analyze(Uint8List bytes);

  void close();
}

class TfliteBananaDiagnosisService implements BananaDiagnosisAnalyzer {
  TfliteBananaDiagnosisService();

  static const modelAsset = 'assets/models/agrovida_banano_v2.tflite';
  static const modelVersion = 'agrovida-banano-yolov8n-cls-v2';
  static const confidenceThreshold = 0.95;
  static const imageSize = 224;
  static const classLabels = <BananaDiagnosisLabel>[
    BananaDiagnosisLabel.cordana,
    BananaDiagnosisLabel.pestalotiopsis,
    BananaDiagnosisLabel.saludable,
    BananaDiagnosisLabel.sigatoka,
  ];

  Interpreter? _interpreter;
  IsolateInterpreter? _isolateInterpreter;

  @override
  Future<BananaDiagnosisResult> analyze(Uint8List bytes) async {
    final stopwatch = Stopwatch()..start();
    final inputValues = await compute(prepareBananaImage, bytes);
    final interpreter = await _ensureInterpreter();
    final input = inputValues.reshape([1, 3, imageSize, imageSize]);
    final output = List<double>.filled(
      classLabels.length,
      0,
    ).reshape([1, classLabels.length]);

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
    if (!listEquals(inputShape, const [1, 3, imageSize, imageSize]) ||
        !listEquals(outputShape, const [1, 4])) {
      interpreter.close();
      throw StateError(
        'El modelo de diagnóstico no tiene las dimensiones esperadas.',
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
    if (scores.length != classLabels.length) {
      throw ArgumentError.value(
        scores,
        'scores',
        'Se esperaban cuatro clases.',
      );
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
  static BananaDiagnosisResult classifyProbabilities(
    List<double> probabilities, {
    Duration elapsed = Duration.zero,
  }) {
    if (probabilities.length != classLabels.length) {
      throw ArgumentError.value(
        probabilities,
        'probabilities',
        'Se esperaban cuatro probabilidades.',
      );
    }

    var bestIndex = 0;
    for (var index = 1; index < probabilities.length; index++) {
      if (probabilities[index] > probabilities[bestIndex]) {
        bestIndex = index;
      }
    }
    final predictedLabel = classLabels[bestIndex];
    final confidence = probabilities[bestIndex];
    final label = confidence >= confidenceThreshold
        ? predictedLabel
        : BananaDiagnosisLabel.noConcluyente;

    return BananaDiagnosisResult(
      label: label,
      predictedLabel: predictedLabel,
      confidence: confidence,
      probabilities: Map.unmodifiable({
        for (var index = 0; index < classLabels.length; index++)
          classLabels[index]: probabilities[index],
      }),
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

Float32List prepareBananaImage(Uint8List bytes) {
  final decoded = img.decodeImage(bytes);
  if (decoded == null) {
    throw const FormatException('No se pudo decodificar la fotografía.');
  }
  final oriented = img.bakeOrientation(decoded);
  final side = math.min(oriented.width, oriented.height);
  final cropped = img.copyCrop(
    oriented,
    x: (oriented.width - side) ~/ 2,
    y: (oriented.height - side) ~/ 2,
    width: side,
    height: side,
  );
  final resized = img.copyResize(
    cropped,
    width: TfliteBananaDiagnosisService.imageSize,
    height: TfliteBananaDiagnosisService.imageSize,
    interpolation: img.Interpolation.linear,
  );

  final planeSize =
      TfliteBananaDiagnosisService.imageSize *
      TfliteBananaDiagnosisService.imageSize;
  final values = Float32List(planeSize * 3);
  for (var y = 0; y < TfliteBananaDiagnosisService.imageSize; y++) {
    for (var x = 0; x < TfliteBananaDiagnosisService.imageSize; x++) {
      final pixel = resized.getPixel(x, y);
      final offset = (y * TfliteBananaDiagnosisService.imageSize) + x;
      values[offset] = pixel.r.toDouble() / 255;
      values[planeSize + offset] = pixel.g.toDouble() / 255;
      values[(2 * planeSize) + offset] = pixel.b.toDouble() / 255;
    }
  }
  return values;
}
