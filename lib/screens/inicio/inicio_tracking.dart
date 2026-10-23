part of '../inicio_page.dart';

class _TrackingCard extends StatelessWidget {
  const _TrackingCard({
    required this.icon,
    required this.eyebrow,
    required this.title,
    required this.onTap,
    this.warmAccent = false,
  });

  final IconData icon;
  final String eyebrow;
  final String title;
  final VoidCallback onTap;
  final bool warmAccent;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final accent = warmAccent ? const Color(0xFFB45A2A) : colorScheme.primary;
    final background = warmAccent
        ? const Color(0xFFF8E8DD)
        : colorScheme.primaryContainer;

    return Material(
      color: colorScheme.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: colorScheme.outlineVariant),
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 125),
          child: Padding(
            padding: const EdgeInsets.all(13),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 34,
                  height: 34,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: background,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(icon, color: accent, size: 19),
                ),
                const SizedBox(height: 10),
                Text(
                  eyebrow,
                  style: TextStyle(
                    color: colorScheme.onSurfaceVariant,
                    fontSize: 11,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 13,
                    height: 1.2,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _RecentActivity extends StatelessWidget {
  const _RecentActivity({
    required this.store,
    required this.onOpenTerrains,
    required this.onOpenMap,
  });

  final TerrenoStore store;
  final VoidCallback onOpenTerrains;
  final VoidCallback onOpenMap;

  @override
  Widget build(BuildContext context) {
    final latestTerrain = _latestTerrain(store.terrenos);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Theme.of(context).colorScheme.outlineVariant),
      ),
      child: Column(
        children: [
          if (latestTerrain != null)
            _ActivityRow(
              icon: latestTerrain.tieneLimite
                  ? Icons.map_outlined
                  : Icons.location_on_outlined,
              title: latestTerrain.tieneLimite
                  ? 'Terreno delimitado'
                  : 'Terreno registrado',
              subtitle: latestTerrain.nombre,
              trailing: _relativeDate(latestTerrain.creadoEn),
              onTap: onOpenTerrains,
            )
          else
            _ActivityRow(
              icon: Icons.landscape_outlined,
              title: 'Aún no hay actividad de terrenos',
              subtitle: 'Registra tu primera parcela desde el mapa.',
              trailing: 'Nuevo',
              onTap: onOpenMap,
            ),
          Divider(
            height: 1,
            color: Theme.of(context).colorScheme.outlineVariant,
          ),
          _ActivityRow(
            icon: Icons.my_location_rounded,
            title: 'Mapa y delimitación disponibles',
            subtitle: 'Ubica o revisa los límites de tus terrenos.',
            trailing: 'Abrir',
            onTap: onOpenMap,
          ),
        ],
      ),
    );
  }
}

class _ActivityRow extends StatelessWidget {
  const _ActivityRow({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.trailing,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final String trailing;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 13),
        child: Row(
          children: [
            Icon(icon, color: colorScheme.primary, size: 21),
            const SizedBox(width: 11),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: colorScheme.onSurfaceVariant,
                      fontSize: 11,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Text(
              trailing,
              style: TextStyle(
                color: colorScheme.onSurfaceVariant,
                fontSize: 10,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(width: 2),
            Icon(
              Icons.chevron_right_rounded,
              color: colorScheme.onSurfaceVariant,
              size: 19,
            ),
          ],
        ),
      ),
    );
  }
}
