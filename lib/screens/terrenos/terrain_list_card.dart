part of '../terrenos_page.dart';

enum _TerrainMenuAction { map, edit, delete }

class _TerrainListCard extends StatelessWidget {
  const _TerrainListCard({
    required this.terrain,
    required this.canManage,
    required this.onOpen,
    required this.onShowOnMap,
    required this.onEdit,
    required this.onDelete,
  });

  final Terreno terrain;
  final bool canManage;
  final VoidCallback onOpen;
  final VoidCallback onShowOnMap;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final area = _areaHectares(terrain.limite);
    final farm = terrain.fincaNombre.trim();
    final subtitle = [
      if (area != null) '${area.toStringAsFixed(2)} ha',
      if (farm.isNotEmpty) farm,
      if (area == null && farm.isEmpty) 'Área sin delimitar',
    ].join(' · ');
    return Material(
      color: colors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: colors.outlineVariant),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onOpen,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 12, 4, 12),
          child: Row(
            children: [
              ParcelShapeThumbnail(points: terrain.limite),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      terrain.nombre,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: colors.onSurfaceVariant,
                        fontSize: 12,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: canManage
                            ? colors.primaryContainer.withValues(alpha: 0.58)
                            : colors.surfaceContainerHighest,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        canManage ? '✓ Activo' : 'Solo lectura',
                        style: TextStyle(
                          color: canManage
                              ? colors.primary
                              : colors.onSurfaceVariant,
                          fontSize: 10.5,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              PopupMenuButton<_TerrainMenuAction>(
                tooltip: 'Opciones del terreno',
                icon: const Icon(Icons.chevron_right_rounded),
                onSelected: (action) {
                  switch (action) {
                    case _TerrainMenuAction.map:
                      onShowOnMap();
                      return;
                    case _TerrainMenuAction.edit:
                      onEdit();
                      return;
                    case _TerrainMenuAction.delete:
                      onDelete();
                      return;
                  }
                },
                itemBuilder: (context) => [
                  const PopupMenuItem(
                    value: _TerrainMenuAction.map,
                    child: ListTile(
                      dense: true,
                      leading: Icon(Icons.map_outlined),
                      title: Text('Ver en mapa'),
                    ),
                  ),
                  if (canManage) ...[
                    const PopupMenuItem(
                      value: _TerrainMenuAction.edit,
                      child: ListTile(
                        dense: true,
                        leading: Icon(Icons.edit_outlined),
                        title: Text('Editar'),
                      ),
                    ),
                    const PopupMenuItem(
                      value: _TerrainMenuAction.delete,
                      child: ListTile(
                        dense: true,
                        leading: Icon(Icons.delete_outline_rounded),
                        title: Text('Eliminar'),
                      ),
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  static double? _areaHectares(List<PuntoBorde> points) {
    if (points.length < 3) return null;
    const earthRadius = 6371000.0;
    final reference = points.first;
    final latitudeCosine = math.cos(reference.latitud * math.pi / 180);
    var sum = 0.0;
    for (var index = 0; index < points.length; index++) {
      final current = points[index];
      final next = points[(index + 1) % points.length];
      final currentX =
          (current.longitud - reference.longitud) *
          math.pi /
          180 *
          earthRadius *
          latitudeCosine;
      final currentY =
          (current.latitud - reference.latitud) * math.pi / 180 * earthRadius;
      final nextX =
          (next.longitud - reference.longitud) *
          math.pi /
          180 *
          earthRadius *
          latitudeCosine;
      final nextY =
          (next.latitud - reference.latitud) * math.pi / 180 * earthRadius;
      sum += currentX * nextY - nextX * currentY;
    }
    return sum.abs() / 2 / 10000;
  }
}
