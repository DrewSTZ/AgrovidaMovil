part of '../diagnostico_page.dart';

class _DiagnosisSaveCard extends StatelessWidget {
  const _DiagnosisSaveCard({
    required this.selectedTerreno,
    required this.isUploading,
    required this.uploadSucceeded,
    required this.message,
    required this.guardadoLocal,
    required this.onSave,
  });

  final Terreno? selectedTerreno;
  final bool isUploading;
  final bool uploadSucceeded;
  final String? message;
  final bool guardadoLocal;
  final VoidCallback onSave;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      key: const ValueKey('diagnosis-save-card'),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: colors.surface,
        border: Border.all(color: colors.outlineVariant),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: colors.primaryContainer,
                  shape: BoxShape.circle,
                ),
                child: Icon(Icons.cloud_upload_outlined, color: colors.primary),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Guardar diagnóstico',
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Relaciona la fotografía con una parcela registrada.',
                      style: TextStyle(
                        color: colors.onSurfaceVariant,
                        fontSize: 12.5,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(13),
            decoration: BoxDecoration(
              color: colors.primaryContainer.withValues(alpha: 0.45),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              children: [
                Icon(Icons.location_on_rounded, color: colors.primary),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        selectedTerreno?.nombre ?? 'Parcela no seleccionada',
                        style: const TextStyle(fontWeight: FontWeight.w800),
                      ),
                      if ((selectedTerreno?.propietario.trim() ?? '')
                          .isNotEmpty)
                        Text(
                          selectedTerreno!.propietario,
                          style: TextStyle(
                            color: colors.onSurfaceVariant,
                            fontSize: 12,
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          if (message != null && message!.trim().isNotEmpty) ...[
            const SizedBox(height: 12),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: uploadSucceeded
                    ? colors.primaryContainer.withValues(alpha: 0.55)
                    : colors.errorContainer.withValues(alpha: 0.65),
                borderRadius: BorderRadius.circular(13),
              ),
              child: Text(
                message!,
                style: TextStyle(
                  color: uploadSucceeded
                      ? colors.onPrimaryContainer
                      : colors.onErrorContainer,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
          const SizedBox(height: 14),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed:
                  selectedTerreno == null || isUploading || uploadSucceeded
                  ? null
                  : onSave,
              icon: isUploading
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : Icon(
                      uploadSucceeded
                          ? Icons.check_circle_rounded
                          : Icons.save_outlined,
                    ),
              label: Text(
                uploadSucceeded
                    ? 'Diagnóstico guardado'
                    : isUploading
                    ? 'Guardando…'
                    : selectedTerreno == null
                    ? 'Guardar diagnóstico'
                    : 'Guardar en ${selectedTerreno!.nombre}',
              ),
            ),
          ),
          const SizedBox(height: 10),
          Text(
            guardadoLocal
                ? 'La foto y el resultado quedan en este teléfono. AgroVida los sincroniza cuando vuelve la conexión.'
                : 'Al guardar, la fotografía y el resultado se enviarán al servidor.',
            style: TextStyle(
              color: colors.onSurfaceVariant,
              fontSize: 11.5,
              height: 1.3,
            ),
          ),
        ],
      ),
    );
  }
}

class _DiagnosisProbabilityBar extends StatelessWidget {
  const _DiagnosisProbabilityBar({
    required this.label,
    required this.value,
    required this.color,
    required this.isPrimary,
  });

  final String label;
  final double value;
  final Color color;
  final bool isPrimary;

  @override
  Widget build(BuildContext context) {
    final percentage = (value * 100).toStringAsFixed(1);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                label,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: isPrimary ? FontWeight.w800 : FontWeight.w600,
                ),
              ),
            ),
            const SizedBox(width: 10),
            Text(
              '$percentage%',
              style: TextStyle(
                color: color,
                fontSize: 12.5,
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
        ),
        const SizedBox(height: 5),
        ClipRRect(
          borderRadius: BorderRadius.circular(20),
          child: LinearProgressIndicator(
            value: value.clamp(0, 1),
            minHeight: 8,
            color: color,
            backgroundColor: color.withValues(alpha: 0.13),
          ),
        ),
      ],
    );
  }
}
