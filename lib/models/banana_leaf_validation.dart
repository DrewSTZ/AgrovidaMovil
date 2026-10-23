class BananaLeafValidationResult {
  const BananaLeafValidationResult({
    required this.isBananaLeaf,
    required this.bananaProbability,
    required this.invalidProbability,
    required this.threshold,
    required this.modelVersion,
    required this.elapsed,
  });

  final bool isBananaLeaf;
  final double bananaProbability;
  final double invalidProbability;
  final double threshold;
  final String modelVersion;
  final Duration elapsed;
}
