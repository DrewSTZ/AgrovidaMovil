part of '../terrenos_page.dart';

class _TerrainOwnerHeader extends StatelessWidget {
  const _TerrainOwnerHeader({
    required this.owner,
    required this.count,
    required this.first,
  });

  final String owner;
  final int count;
  final bool first;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final displayName = owner.trim().replaceAll(RegExp(r'\s+'), ' ');
    return Padding(
      padding: EdgeInsets.fromLTRB(2, first ? 2 : 14, 2, 10),
      child: Row(
        children: [
          Icon(Icons.person_outline_rounded, size: 20, color: colors.primary),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              displayName.isEmpty ? 'Sin propietario asignado' : displayName,
              style: Theme.of(context).textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w800,
                color: colors.onSurface,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Text(
            '$count ${count == 1 ? 'terreno' : 'terrenos'}',
            style: Theme.of(
              context,
            ).textTheme.labelMedium?.copyWith(color: colors.onSurfaceVariant),
          ),
        ],
      ),
    );
  }
}
