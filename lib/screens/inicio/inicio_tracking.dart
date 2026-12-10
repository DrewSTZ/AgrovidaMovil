part of '../inicio_page.dart';

class _TrackingCard extends StatelessWidget {
  const _TrackingCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.primary = false,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final bool primary;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final foreground = primary ? colors.onPrimary : colors.primary;
    return Card(
      color: primary ? colors.primary : colors.surface,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 6,
            children: [
              Icon(icon, color: foreground, size: 23),
              Text(
                title,
                style: theme.textTheme.titleSmall?.copyWith(color: foreground),
              ),
              Text(
                subtitle,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: primary ? colors.onPrimary : colors.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ActividadReciente extends StatelessWidget {
  const _ActividadReciente({required this.actividad, required this.onTap});

  final ActividadRemota actividad;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Card(
    clipBehavior: Clip.antiAlias,
    child: ListTile(
      onTap: onTap,
      contentPadding: const EdgeInsets.all(12),
      title: Text(
        actividad.titulo,
        style: Theme.of(context).textTheme.titleMedium,
      ),
      subtitle: Padding(
        padding: const EdgeInsets.only(top: 6),
        child: Wrap(
          spacing: 8,
          runSpacing: 6,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            AgroVidaBadge(
              label: actividad.estado.label,
              tone: AgroVidaBadgeTone.warning,
            ),
            if (actividad.parcelaNombre.isNotEmpty)
              Text(actividad.parcelaNombre),
          ],
        ),
      ),
      trailing: const Icon(Icons.chevron_right_rounded),
    ),
  );
}

class _TerrenoReciente extends StatelessWidget {
  const _TerrenoReciente({required this.terreno, required this.onTap});

  final Terreno terreno;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final area = terreno.areaHectareas;
    final info = [
      if (area != null) '${area.toStringAsFixed(2)} ha',
      if (terreno.fincaNombre.isNotEmpty) terreno.fincaNombre,
    ].join(' · ');
    return Card(
      clipBehavior: Clip.antiAlias,
      child: ListTile(
        onTap: onTap,
        leading: ParcelShapeThumbnail(points: terreno.limite, size: 42),
        title: Text(
          terreno.nombre,
          style: Theme.of(context).textTheme.titleSmall,
        ),
        subtitle: info.isEmpty ? null : Text(info),
        trailing: const Icon(Icons.chevron_right_rounded),
      ),
    );
  }
}
