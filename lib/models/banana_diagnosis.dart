enum BananaDiagnosisLabel {
  cordana,
  pestalotiopsis,
  saludable,
  sigatoka,
  noConcluyente,
}

class BananaDiagnosisResult {
  const BananaDiagnosisResult({
    required this.label,
    required this.predictedLabel,
    required this.confidence,
    required this.probabilities,
    required this.modelVersion,
    required this.elapsed,
  });

  final BananaDiagnosisLabel label;
  final BananaDiagnosisLabel predictedLabel;
  final double confidence;
  final Map<BananaDiagnosisLabel, double> probabilities;
  final String modelVersion;
  final Duration elapsed;

  bool get isConclusive => label != BananaDiagnosisLabel.noConcluyente;

  String get title => switch (label) {
    BananaDiagnosisLabel.cordana => 'Posible Cordana',
    BananaDiagnosisLabel.pestalotiopsis => 'Posible Pestalotiopsis',
    BananaDiagnosisLabel.saludable => 'Hoja aparentemente saludable',
    BananaDiagnosisLabel.sigatoka => 'Posible Sigatoka',
    BananaDiagnosisLabel.noConcluyente => 'Resultado no concluyente',
  };

  String get description => switch (label) {
    BananaDiagnosisLabel.cordana =>
      'La imagen presenta patrones compatibles con Cordana.',
    BananaDiagnosisLabel.pestalotiopsis =>
      'La imagen presenta patrones compatibles con Pestalotiopsis.',
    BananaDiagnosisLabel.saludable =>
      'El modelo no encontró patrones claros de las enfermedades evaluadas.',
    BananaDiagnosisLabel.sigatoka =>
      'La imagen presenta patrones compatibles con Sigatoka.',
    BananaDiagnosisLabel.noConcluyente =>
      'La confianza no alcanzó el nivel mínimo. Toma otra fotografía de la zona afectada.',
  };
}
