part of '../inicio_page.dart';

class _FieldOverviewCard extends StatelessWidget {
  const _FieldOverviewCard({required this.store});

  final TerrenoStore store;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final terrains = store.terrenos;
    final boundedCount = terrains
        .where((terrain) => terrain.tieneLimite)
        .length;
    final status = store.cargando
        ? 'Actualizando'
        : store.error != null
        ? 'Atención'
        : 'Al día';

    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: colorScheme.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: colorScheme.outlineVariant),
      ),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 15, 16, 8),
            child: Row(
              children: [
                Icon(Icons.monitor_heart_outlined, color: colorScheme.primary),
                const SizedBox(width: 9),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Vista general',
                        style: TextStyle(
                          color: colorScheme.onSurface,
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      SizedBox(height: 2),
                      Text(
                        'Datos disponibles en este dispositivo',
                        style: TextStyle(
                          color: colorScheme.onSurfaceVariant,
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                ),
                Icon(
                  store.error == null
                      ? Icons.check_circle_outline_rounded
                      : Icons.error_outline_rounded,
                  color: store.error == null
                      ? colorScheme.secondary
                      : colorScheme.error,
                  size: 18,
                ),
                const SizedBox(width: 5),
                Text(
                  status,
                  style: TextStyle(
                    color: colorScheme.onSurfaceVariant,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 10, 4, 17),
            child: Row(
              children: [
                Expanded(
                  child: _OverviewMetric(
                    value: '${terrains.length}',
                    label: 'Terrenos\nregistrados',
                  ),
                ),
                _MetricDivider(color: colorScheme.outlineVariant),
                Expanded(
                  child: _OverviewMetric(
                    value: '$boundedCount',
                    label: 'Terrenos\ndelimitados',
                  ),
                ),
                _MetricDivider(color: colorScheme.outlineVariant),
                const Expanded(
                  child: _OverviewMetric(
                    value: 'GPS',
                    label: 'Disponible\nen el mapa',
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _OverviewMetric extends StatelessWidget {
  const _OverviewMetric({required this.value, required this.label});

  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 220),
            child: Text(
              value,
              key: ValueKey(value),
              style: TextStyle(
                color: Theme.of(context).colorScheme.primary,
                fontSize: 21,
                height: 1,
                fontWeight: FontWeight.w900,
              ),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            label,
            style: TextStyle(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
              fontSize: 11,
              height: 1.2,
            ),
          ),
        ],
      ),
    );
  }
}

class _MetricDivider extends StatelessWidget {
  const _MetricDivider({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(width: 1, height: 43, color: color);
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle({required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    return Text(
      title,
      style: Theme.of(
        context,
      ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
    );
  }
}
