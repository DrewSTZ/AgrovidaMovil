part of '../diagnostico_page.dart';

class _DiagnosisResultCard extends StatelessWidget {
  const _DiagnosisResultCard({required this.result});

  final BananaDiagnosisResult result;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final isHealthy = result.label == BananaDiagnosisLabel.saludable;
    final isInconclusive = !result.isConclusive;
    final tone = isInconclusive
        ? colors.tertiary
        : isHealthy
        ? colors.primary
        : colors.error;
    final confidence = result.confidence.clamp(0, 1).toDouble();

    return Column(
      key: const ValueKey('banana-diagnosis-result'),
      children: [
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: colors.surface,
            border: Border.all(color: colors.outlineVariant),
            borderRadius: BorderRadius.circular(14),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: tone.withValues(alpha: 0.11),
                      borderRadius: BorderRadius.circular(7),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          isInconclusive
                              ? Icons.help_outline_rounded
                              : isHealthy
                              ? Icons.check_circle_outline_rounded
                              : Icons.warning_amber_rounded,
                          color: tone,
                          size: 15,
                        ),
                        const SizedBox(width: 5),
                        Text(
                          isInconclusive
                              ? 'No concluyente'
                              : isHealthy
                              ? 'Sin alerta'
                              : 'Requiere atención',
                          style: TextStyle(
                            color: tone,
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Spacer(),
                  Text(
                    '${(confidence * 100).toStringAsFixed(1)}%',
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                result.title,
                style: const TextStyle(
                  fontSize: 19,
                  fontWeight: FontWeight.w900,
                  letterSpacing: -0.25,
                ),
              ),
              const SizedBox(height: 7),
              ClipRRect(
                borderRadius: BorderRadius.circular(20),
                child: LinearProgressIndicator(
                  value: confidence,
                  minHeight: 8,
                  color: tone,
                  backgroundColor: tone.withValues(alpha: 0.12),
                ),
              ),
              const SizedBox(height: 10),
              Text(
                result.description,
                style: TextStyle(
                  color: colors.onSurfaceVariant,
                  fontSize: 12.5,
                  height: 1.35,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: colors.surface,
            border: Border.all(color: colors.outlineVariant),
            borderRadius: BorderRadius.circular(14),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 28,
                height: 28,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: colors.primary,
                  borderRadius: BorderRadius.circular(7),
                ),
                child: const Text(
                  '1',
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  _recommendation(result.label),
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        Container(
          decoration: BoxDecoration(
            color: colors.surface,
            border: Border.all(color: colors.outlineVariant),
            borderRadius: BorderRadius.circular(14),
          ),
          child: ExpansionTile(
            tilePadding: const EdgeInsets.symmetric(horizontal: 14),
            childrenPadding: const EdgeInsets.fromLTRB(14, 0, 14, 16),
            title: const Text(
              'Ver comparación del modelo',
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800),
            ),
            children: [
              _DiagnosisProbabilityBar(
                label: 'Mancha foliar de Cordana',
                value: result.probabilities[BananaDiagnosisLabel.cordana] ?? 0,
                color: const Color(0xFFB45309),
                isPrimary:
                    result.predictedLabel == BananaDiagnosisLabel.cordana,
              ),
              const SizedBox(height: 10),
              _DiagnosisProbabilityBar(
                label: 'Pestalotiopsis',
                value:
                    result.probabilities[BananaDiagnosisLabel.pestalotiopsis] ??
                    0,
                color: const Color(0xFF7C3AED),
                isPrimary:
                    result.predictedLabel ==
                    BananaDiagnosisLabel.pestalotiopsis,
              ),
              const SizedBox(height: 10),
              _DiagnosisProbabilityBar(
                label: 'Sigatoka',
                value: result.probabilities[BananaDiagnosisLabel.sigatoka] ?? 0,
                color: const Color(0xFFB91C1C),
                isPrimary:
                    result.predictedLabel == BananaDiagnosisLabel.sigatoka,
              ),
              const SizedBox(height: 10),
              _DiagnosisProbabilityBar(
                label: 'Hoja saludable',
                value:
                    result.probabilities[BananaDiagnosisLabel.saludable] ?? 0,
                color: colors.primary,
                isPrimary:
                    result.predictedLabel == BananaDiagnosisLabel.saludable,
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(
              Icons.info_outline_rounded,
              size: 18,
              color: colors.onSurfaceVariant,
            ),
            const SizedBox(width: 7),
            Expanded(
              child: Text(
                'Resultado orientativo. Confirme en campo con un profesional agrícola.',
                style: TextStyle(
                  color: colors.onSurfaceVariant,
                  fontSize: 12,
                  height: 1.35,
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  String _recommendation(BananaDiagnosisLabel label) => switch (label) {
    BananaDiagnosisLabel.saludable =>
      'Mantenga el monitoreo periódico de la parcela.',
    BananaDiagnosisLabel.noConcluyente =>
      'Tome otra fotografía más cercana de la zona afectada.',
    _ =>
      'Revise la hoja en campo y confirme el resultado antes de aplicar un tratamiento.',
  };
}
