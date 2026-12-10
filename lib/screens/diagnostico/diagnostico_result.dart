part of '../diagnostico_page.dart';

class _DiagnosisResultCard extends StatelessWidget {
  const _DiagnosisResultCard({required this.result, this.isFallback = false});

  final BananaDiagnosisResult result;
  final bool isFallback;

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
            borderRadius: BorderRadius.circular(AgroVidaTheme.cardRadius),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: AgroVidaBadge(
                        label: isFallback
                            ? 'Revisión necesaria'
                            : isInconclusive
                            ? 'No concluyente'
                            : isHealthy
                            ? 'Sin alerta'
                            : 'Requiere atención',
                        icon: isInconclusive
                            ? Icons.help_outline_rounded
                            : isHealthy
                            ? Icons.check_circle_outline_rounded
                            : Icons.warning_amber_rounded,
                        tone: isInconclusive || isFallback
                            ? AgroVidaBadgeTone.warning
                            : isHealthy
                            ? AgroVidaBadgeTone.success
                            : AgroVidaBadgeTone.error,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    '${(confidence * 100).toStringAsFixed(1)}%',
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontFamily: AgroVidaTheme.codeFont,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                isFallback
                    ? 'Coincidencia orientativa: ${_label(result.predictedLabel)}'
                    : result.title,
                style: const TextStyle(
                  fontSize: 19,
                  fontWeight: FontWeight.w900,
                  letterSpacing: -0.25,
                ),
              ),
              const SizedBox(height: 7),
              ClipRRect(
                borderRadius: BorderRadius.circular(20),
                child: TweenAnimationBuilder<double>(
                  tween: Tween(begin: 0, end: confidence),
                  duration: AgroVidaMotion.duration(
                    context,
                    AgroVidaMotion.enter,
                  ),
                  curve: AgroVidaMotion.curve,
                  builder: (context, value, _) => LinearProgressIndicator(
                    value: value,
                    minHeight: 8,
                    color: tone,
                    backgroundColor: tone.withValues(alpha: 0.12),
                    semanticsLabel: 'Confianza',
                    semanticsValue: '${(confidence * 100).round()} %',
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Text(
                isFallback
                    ? 'La validación automática no confirmó la hoja de banano. '
                          'Esta coincidencia se muestra como apoyo y necesita '
                          'revisión en campo antes de considerarse un diagnóstico.'
                    : result.description,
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
                  isFallback
                      ? 'Confirma la especie y toma otra fotografía más cercana antes de aplicar un tratamiento.'
                      : _recommendation(result.label),
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        Material(
          color: colors.surface,
          shape: RoundedRectangleBorder(
            side: BorderSide(color: colors.outlineVariant),
            borderRadius: BorderRadius.circular(14),
          ),
          clipBehavior: Clip.antiAlias,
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

  String _label(BananaDiagnosisLabel label) => switch (label) {
    BananaDiagnosisLabel.cordana => 'Cordana',
    BananaDiagnosisLabel.pestalotiopsis => 'Pestalotiopsis',
    BananaDiagnosisLabel.saludable => 'hoja saludable',
    BananaDiagnosisLabel.sigatoka => 'Sigatoka',
    BananaDiagnosisLabel.noConcluyente => 'sin coincidencia clara',
  };

  String _recommendation(BananaDiagnosisLabel label) => switch (label) {
    BananaDiagnosisLabel.saludable =>
      'Mantenga el monitoreo periódico de la parcela.',
    BananaDiagnosisLabel.noConcluyente =>
      'Tome otra fotografía más cercana de la zona afectada.',
    _ =>
      'Revise la hoja en campo y confirme el resultado antes de aplicar un tratamiento.',
  };
}
