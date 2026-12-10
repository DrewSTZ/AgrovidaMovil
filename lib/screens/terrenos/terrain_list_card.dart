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
    final area = terrain.areaHectareas;
    final farm = terrain.fincaNombre.trim();
    final asignados = terrain.trabajadoresAsignados?.length;
    final subtitle = [
      if (area != null) '${area.toStringAsFixed(2)} ha',
      if (farm.isNotEmpty) farm,
      if (area == null && farm.isEmpty) 'Área sin delimitar',
    ].join(' · ');
    return Material(
      color: colors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AgroVidaTheme.cardRadius),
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
                    if (asignados != null)
                      Text(
                        switch (asignados) {
                          0 => 'Sin personal asignado',
                          1 => '1 persona asignada',
                          _ => '$asignados personas asignadas',
                        },
                        style: TextStyle(
                          color: colors.onSurfaceVariant,
                          fontSize: 12,
                        ),
                      ),
                    const SizedBox(height: 5),
                    if (terrain.tieneCicloActivo case final activo?)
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
              PopupMenuButton<_TerrainMenuAction>(
                tooltip: 'Opciones del terreno',
                icon: const Icon(Icons.more_horiz_rounded),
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
}
