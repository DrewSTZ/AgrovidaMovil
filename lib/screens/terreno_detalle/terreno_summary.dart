part of '../terreno_detalle_page.dart';

class _TerrenoSummary extends StatelessWidget {
  const _TerrenoSummary({required this.terreno});

  final Terreno terreno;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final area = terreno.areaHectareas;
    return Card(
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ColoredBox(
            color: colors.surfaceContainerLow,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                spacing: 14,
                children: [
                  ParcelShapeThumbnail(points: terreno.limite, size: 62),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: 5,
                      children: [
                        Text(
                          terreno.nombre,
                          style: theme.textTheme.headlineSmall,
                        ),
                        if (terreno.fincaNombre.isNotEmpty)
                          Text(terreno.fincaNombre),
                        if (terreno.tieneCicloActivo case final activo?)
                          AgroVidaBadge(
                            label: activo ? 'Ciclo activo' : 'Sin ciclo activo',
                            icon: activo ? Icons.eco_outlined : null,
                            tone: activo
                                ? AgroVidaBadgeTone.success
                                : AgroVidaBadgeTone.neutral,
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 12,
              children: [
                Row(
                  spacing: 16,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: _DatoParcela(
                        label: 'Área total',
                        value: area == null
                            ? 'Sin delimitar'
                            : '${area.toStringAsFixed(2)} ha',
                      ),
                    ),
                    Expanded(
                      child: _DatoParcela(
                        label: 'Propietario',
                        value: terreno.propietario.isEmpty
                            ? 'Sin registrar'
                            : terreno.propietario,
                      ),
                    ),
                  ],
                ),
                Text(
                  '${terreno.latitud.toStringAsFixed(6)}, ${terreno.longitud.toStringAsFixed(6)}',
                  style: theme.textTheme.bodySmall?.copyWith(
                    fontFamily: AgroVidaTheme.codeFont,
                    color: colors.onSurfaceVariant,
                  ),
                ),
                if (terreno.descripcion.isNotEmpty) Text(terreno.descripcion),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _DatoParcela extends StatelessWidget {
  const _DatoParcela({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 3,
      children: [
        Text(
          label,
          style: theme.textTheme.labelMedium?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        Text(value, style: theme.textTheme.titleSmall),
      ],
    );
  }
}
