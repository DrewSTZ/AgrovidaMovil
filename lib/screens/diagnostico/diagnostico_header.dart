part of '../diagnostico_page.dart';

class _DiagnosisProgress extends StatelessWidget {
  const _DiagnosisProgress({required this.currentStep});

  final int currentStep;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    const labels = ['PARCELA', 'FOTOGRAFÍA DE LA HOJA', 'RESULTADO'];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            for (var index = 0; index < labels.length; index++) ...[
              Expanded(
                child: AnimatedContainer(
                  duration: AgroVidaMotion.duration(
                    context,
                    AgroVidaMotion.state,
                  ),
                  height: 4,
                  decoration: BoxDecoration(
                    color: currentStep >= index + 1
                        ? colors.primary
                        : colors.outlineVariant,
                    borderRadius: BorderRadius.circular(20),
                  ),
                ),
              ),
              if (index < labels.length - 1) const SizedBox(width: 6),
            ],
          ],
        ),
        const SizedBox(height: 10),
        Text(
          'PASO $currentStep DE 3 · ${labels[currentStep - 1]}',
          style: TextStyle(
            color: colors.onSurfaceVariant,
            fontSize: 11,
            fontWeight: FontWeight.w800,
            letterSpacing: 0.45,
          ),
        ),
      ],
    );
  }
}
