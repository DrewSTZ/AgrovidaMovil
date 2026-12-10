part of '../inicio_page.dart';

class _Saludo extends StatelessWidget {
  const _Saludo({required this.user, required this.finca});

  final AuthenticatedUser user;
  final String? finca;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final fecha = AgroVidaFormat.fecha(DateTime.now());
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 8,
      children: [
        Text(
          [if (finca?.isNotEmpty == true) finca!, fecha].join(' · '),
          style: theme.textTheme.labelMedium?.copyWith(
            color: theme.colorScheme.primary,
          ),
        ),
        Text('Hola, ${user.displayName}', style: theme.textTheme.displaySmall),
        Wrap(
          spacing: 8,
          runSpacing: 4,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text('Resumen de tu campo', style: theme.textTheme.bodyMedium),
            if (user.role.trim().isNotEmpty)
              AgroVidaBadge(label: user.role, icon: Icons.badge_outlined),
          ],
        ),
      ],
    );
  }
}

class _FieldOverviewCard extends StatelessWidget {
  const _FieldOverviewCard({
    required this.terrenos,
    required this.area,
    required this.actividades,
    required this.enProceso,
    required this.diagnosticos,
  });

  final int terrenos;
  final double? area;
  final int? actividades;
  final int enProceso;
  final int? diagnosticos;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final cards = [
        _OverviewMetric(
          icon: Icons.landscape_outlined,
          value: '$terrenos',
          title: 'Parcelas',
          detail: area == null ? null : '${area!.toStringAsFixed(1)} ha',
        ),
        _OverviewMetric(
          icon: Icons.assignment_outlined,
          value: actividades?.toString() ?? '—',
          title: 'Actividades',
          detail: actividades == null ? null : '$enProceso en proceso',
        ),
        _OverviewMetric(
          icon: Icons.document_scanner_outlined,
          value: diagnosticos?.toString() ?? '—',
          title: 'Diagnósticos',
          detail: diagnosticos == null ? null : 'Guardados',
        ),
      ];
      if (constraints.maxWidth < 315 ||
          MediaQuery.textScalerOf(context).scale(13) > 19) {
        return Column(
          spacing: 8,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: cards,
        );
      }
      return IntrinsicHeight(
        child: Row(
          spacing: 8,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [for (final card in cards) Expanded(child: card)],
        ),
      );
    },
  );
}

class _OverviewMetric extends StatelessWidget {
  const _OverviewMetric({
    required this.icon,
    required this.value,
    required this.title,
    this.detail,
  });

  final IconData icon;
  final String value;
  final String title;
  final String? detail;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 5,
          children: [
            Icon(icon, size: 20, color: theme.colorScheme.primary),
            Text(title, style: theme.textTheme.labelSmall),
            AnimatedSwitcher(
              duration: AgroVidaMotion.duration(context, AgroVidaMotion.state),
              child: Text(
                value,
                key: ValueKey(value),
                style: theme.textTheme.headlineSmall?.copyWith(
                  color: theme.colorScheme.primary,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
            if (detail != null)
              Text(
                detail!,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle({required this.title, this.action});

  final String title;
  final VoidCallback? action;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(
        child: Text(title, style: Theme.of(context).textTheme.titleMedium),
      ),
      if (action != null)
        TextButton(onPressed: action, child: const Text('Ver más')),
    ],
  );
}
