part of '../diagnostico_page.dart';

class _QualityChecksSummary extends StatelessWidget {
  const _QualityChecksSummary({required this.result});

  final ImageQualityResult result;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      key: const ValueKey('diagnosis-quality-result'),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 10,
          children: [
            Text('Revisión de fotografía', style: theme.textTheme.titleMedium),
            const AgroVidaBadge(
              label: 'Foto aprobada',
              icon: Icons.check_circle_outline_rounded,
              tone: AgroVidaBadgeTone.success,
            ),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _QualityChip(
                  label: 'Iluminación',
                  isValid: result.hasGoodLighting,
                ),
                _QualityChip(label: 'Nitidez', isValid: result.isSharp),
                _QualityChip(
                  label: 'Encuadre',
                  isValid: result.hasUsableFraming,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _QualityResultCard extends StatelessWidget {
  const _QualityResultCard({required this.result});

  final ImageQualityResult result;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final accepted = result.isAcceptable;
    final tone = accepted ? colors.primary : colors.error;
    final background = accepted
        ? colors.primaryContainer.withValues(alpha: 0.55)
        : colors.errorContainer.withValues(alpha: 0.65);

    return Container(
      key: const ValueKey('diagnosis-quality-result'),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                accepted
                    ? Icons.check_circle_rounded
                    : Icons.photo_camera_back_outlined,
                color: tone,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      accepted
                          ? 'Foto aprobada'
                          : 'Necesitamos otra fotografía',
                      style: TextStyle(
                        color: tone,
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    if (!accepted) ...[
                      const SizedBox(height: 4),
                      Text(
                        _recommendation(result.issues),
                        style: TextStyle(
                          color: colors.onErrorContainer,
                          height: 1.35,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
          if (!accepted) ...[
            const SizedBox(height: 15),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                if (!result.hasGoodLighting)
                  const _QualityChip(label: 'Iluminación', isValid: false),
                if (!result.isSharp)
                  const _QualityChip(label: 'Nitidez', isValid: false),
                if (!result.hasEnoughContrast)
                  const _QualityChip(label: 'Contraste', isValid: false),
                if (!result.hasEnoughResolution)
                  const _QualityChip(label: 'Resolución', isValid: false),
                if (!result.hasUsableFraming)
                  const _QualityChip(label: 'Encuadre', isValid: false),
              ],
            ),
          ],
        ],
      ),
    );
  }

  String _recommendation(Set<ImageQualityIssue> issues) {
    final recommendations = <String>[];
    if (issues.contains(ImageQualityIssue.tooDark)) {
      recommendations.add('busca un lugar con más luz');
    }
    if (issues.contains(ImageQualityIssue.tooBright)) {
      recommendations.add('evita el sol directo o el flash');
    }
    if (issues.contains(ImageQualityIssue.blurry)) {
      recommendations.add('mantén el teléfono firme y enfoca la hoja');
    }
    if (issues.contains(ImageQualityIssue.lowContrast)) {
      recommendations.add('acércate y usa un fondo que se distinga de la hoja');
    }
    if (issues.contains(ImageQualityIssue.tooSmall)) {
      recommendations.add('usa una imagen de mayor resolución');
    }
    if (issues.contains(ImageQualityIssue.extremeAspectRatio)) {
      recommendations.add('encuadra la hoja completa en una foto normal');
    }
    return '${recommendations.join(', ')}.';
  }
}

class _LeafValidationCard extends StatelessWidget {
  const _LeafValidationCard({
    required this.result,
    required this.fallbackCompleted,
    required this.isAnalyzing,
    required this.onTryFallback,
  });

  final BananaLeafValidationResult result;
  final bool fallbackCompleted;
  final bool isAnalyzing;
  final VoidCallback? onTryFallback;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final accepted = result.isBananaLeaf;
    final tone = accepted ? colors.primary : colors.error;
    final percentage = (result.bananaProbability * 100).toStringAsFixed(1);

    return Container(
      key: const ValueKey('banana-leaf-validation-result'),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: accepted
            ? colors.primaryContainer.withValues(alpha: 0.34)
            : colors.errorContainer.withValues(alpha: 0.55),
        border: Border.all(color: tone.withValues(alpha: 0.20)),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: tone.withValues(alpha: 0.10),
              shape: BoxShape.circle,
            ),
            child: Icon(
              accepted ? Icons.eco_rounded : Icons.no_photography_outlined,
              color: tone,
              size: 24,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  accepted
                      ? 'Hoja de banano validada'
                      : 'No se detectó una hoja de banano',
                  style: TextStyle(
                    color: tone,
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  accepted
                      ? 'Validación local aprobada ($percentage%).'
                      : 'Toma otra fotografía donde una hoja de banano ocupe la mayor parte de la imagen.',
                  style: TextStyle(
                    color: colors.onSurfaceVariant,
                    fontSize: 12.5,
                    height: 1.35,
                  ),
                ),
                if (!accepted) ...[
                  const SizedBox(height: 9),
                  Text(
                    'Coincidencia con hoja de banano: $percentage% · mínimo ${(result.threshold * 100).toStringAsFixed(0)}%',
                    style: TextStyle(
                      color: colors.onSurfaceVariant,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 12),
                  if (fallbackCompleted)
                    Row(
                      children: [
                        Icon(
                          Icons.info_outline_rounded,
                          size: 17,
                          color: colors.tertiary,
                        ),
                        const SizedBox(width: 7),
                        Expanded(
                          child: Text(
                            'Se realizó un análisis alternativo. Revisa el resultado orientativo.',
                            style: TextStyle(
                              color: colors.onSurfaceVariant,
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    )
                  else
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        key: const ValueKey('diagnosis-fallback-button'),
                        onPressed: isAnalyzing ? null : onTryFallback,
                        icon: isAnalyzing
                            ? const SizedBox.square(
                                dimension: 17,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Icon(Icons.manage_search_rounded),
                        label: const Text('Probar análisis alternativo'),
                      ),
                    ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
