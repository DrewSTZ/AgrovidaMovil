// ignore_for_file: invalid_use_of_protected_member

part of '../mapa_page.dart';

extension _MapaPanels on _MapaPageState {
  Widget _buildMapScopeFilter(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Material(
      color: colors.surface.withValues(alpha: 0.96),
      elevation: 5,
      shadowColor: Colors.black26,
      borderRadius: BorderRadius.circular(14),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.all(4),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            _MapScopeButton(
              label: 'Mías',
              selected: _mapScope == _MapScope.mias,
              onTap: () => setState(() {
                _mapScope = _MapScope.mias;
                if (_terrenoSeleccionado != null &&
                    !_esTerrenoPropio(_terrenoSeleccionado!)) {
                  _terrenoSeleccionado = null;
                }
              }),
            ),
            _MapScopeButton(
              label: 'Todas',
              selected: _mapScope == _MapScope.todas,
              onTap: () => setState(() => _mapScope = _MapScope.todas),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMapHeader(BuildContext context, int terrainCount) {
    final colors = Theme.of(context).colorScheme;
    return Material(
      color: colors.surface.withValues(alpha: 0.96),
      elevation: 5,
      shadowColor: Colors.black26,
      borderRadius: BorderRadius.circular(20),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
        child: Row(
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: colors.primaryContainer,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Icon(
                _dibujandoBorde
                    ? Icons.add_location_alt_outlined
                    : Icons.map_outlined,
                color: colors.primary,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 180),
                child: Column(
                  key: ValueKey(_dibujandoBorde),
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _dibujandoBorde
                          ? 'Marca cada esquina'
                          : 'Mapa de terrenos',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: _MapaPageState._colorTerreno,
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      _dibujandoBorde
                          ? 'Toca el mapa para formar el contorno'
                          : '$terrainCount terrenos registrados',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: colors.onSurfaceVariant,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildToolRail(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Material(
      color: colors.surface.withValues(alpha: 0.96),
      elevation: 5,
      shadowColor: Colors.black26,
      borderRadius: BorderRadius.circular(18),
      clipBehavior: Clip.antiAlias,
      child: SizedBox(
        width: 50,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton(
              tooltip: 'Vista general',
              onPressed: _mostrarVistaGeneral,
              icon: const Icon(Icons.center_focus_strong_rounded),
              color: colors.primary,
            ),
            Divider(height: 1, color: colors.outlineVariant),
            IconButton(
              tooltip: _sateliteActivo
                  ? 'Usar mapa estándar'
                  : 'Usar satélite con nombres',
              onPressed: _alternarCapa,
              icon: Icon(
                _sateliteActivo
                    ? Icons.map_outlined
                    : Icons.satellite_alt_outlined,
              ),
              color: colors.primary,
              style: _sateliteActivo
                  ? IconButton.styleFrom(
                      backgroundColor: colors.primaryContainer,
                    )
                  : null,
            ),
            Divider(height: 1, color: colors.outlineVariant),
            IconButton(
              tooltip: 'Mi ubicación',
              onPressed: _irAMiUbicacion,
              icon: const Icon(Icons.my_location_rounded),
              color: colors.primary,
              style: _ubicacionActual == null
                  ? null
                  : IconButton.styleFrom(
                      backgroundColor: colors.primaryContainer,
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMapBottomPanel(
    BuildContext context, {
    required List<Terreno> terrains,
    required Terreno? selectedTerrain,
  }) {
    if (_dibujandoBorde) {
      return KeyedSubtree(
        key: const ValueKey('drawing-panel'),
        child: LoteEditorPanel(
          puntos: _bordeBorrador.length,
          hectareas: _hectareasAproximadas(_bordeBorrador),
          perimetroMetros: _perimetroAproximado(_bordeBorrador),
          onUndo: _deshacerUltimoPunto,
          onCancel: _cancelarDibujoDeBorde,
          onSave: _guardarBordeComoTerreno,
        ),
      );
    }

    if (selectedTerrain != null) {
      return KeyedSubtree(
        key: ValueKey(
          'selected-${selectedTerrain.id}-${selectedTerrain.parcelaPublicId}',
        ),
        child: _buildSelectedTerrainPanel(context, selectedTerrain),
      );
    }

    final ownTerrains = terrains.where(_esTerrenoPropio).length;
    final colors = Theme.of(context).colorScheme;
    return Material(
      key: const ValueKey('overview-panel'),
      color: colors.surface.withValues(alpha: 0.97),
      elevation: 7,
      shadowColor: Colors.black26,
      borderRadius: BorderRadius.circular(22),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 15),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: colors.primaryContainer,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Icon(Icons.grid_view_rounded, color: colors.primary),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${terrains.length} terrenos visibles',
                        style: const TextStyle(
                          color: _MapaPageState._colorTerreno,
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '$ownTerrains tuyos · selecciona un marcador para ver detalles',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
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
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: widget.onOpenTerrains,
                    icon: const Icon(Icons.list_alt_rounded, size: 19),
                    label: const Text('Ver lista'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: FilledButton.icon(
                    onPressed: _iniciarDibujoDeBorde,
                    icon: const Icon(Icons.draw_outlined, size: 19),
                    label: const Text('Delimitar área'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSelectedTerrainPanel(BuildContext context, Terreno terrain) {
    final colors = Theme.of(context).colorScheme;
    final isMine = _esTerrenoPropio(terrain);
    final area = terrain.tieneLimite
        ? _hectareasAproximadas(
            terrain.limite
                .map((point) => LatLng(point.latitud, point.longitud))
                .toList(growable: false),
          )
        : null;
    final distance = _distanceToTerrain(terrain);
    return Material(
      color: colors.surface.withValues(alpha: 0.98),
      elevation: 8,
      shadowColor: Colors.black26,
      borderRadius: BorderRadius.circular(22),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 12, 15),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 46,
                  height: 46,
                  decoration: BoxDecoration(
                    color: colors.primaryContainer,
                    borderRadius: BorderRadius.circular(15),
                  ),
                  child: Icon(Icons.crop_square_rounded, color: colors.primary),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'PARCELA SELECCIONADA',
                        style: TextStyle(
                          color: colors.onSurfaceVariant,
                          fontSize: 10.5,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.5,
                        ),
                      ),
                      Text(
                        terrain.nombre,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: _MapaPageState._colorTerreno,
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: colors.primaryContainer.withValues(alpha: 0.58),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    isMine ? '✓ Activo' : 'Solo lectura',
                    style: TextStyle(
                      color: colors.primary,
                      fontSize: 10.5,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: _MapMetric(
                    label: 'Área',
                    value: area == null ? '—' : '${area.toStringAsFixed(2)} ha',
                  ),
                ),
                Expanded(
                  child: _MapMetric(label: 'Distancia', value: distance),
                ),
                Expanded(
                  child: _MapMetric(
                    label: 'Finca',
                    value: terrain.fincaNombre.trim().isEmpty
                        ? '—'
                        : terrain.fincaNombre,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: FilledButton.icon(
                    onPressed: () => _openRouteToTerrain(terrain),
                    icon: const Icon(Icons.near_me_outlined, size: 19),
                    label: const Text('Ver ruta'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => _openTerrainDetails(terrain),
                    child: const Text('Ver detalle'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  String _distanceToTerrain(Terreno terrain) {
    final current = _ubicacionActual;
    if (current == null) return '—';
    const distanceCalculator = Distance();
    final meters = distanceCalculator(
      current,
      LatLng(terrain.latitud, terrain.longitud),
    );
    if (meters < 1000) return '${meters.round()} m';
    return '${(meters / 1000).toStringAsFixed(1)} km';
  }
}

class _MapScopeButton extends StatelessWidget {
  const _MapScopeButton({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        decoration: BoxDecoration(
          color: selected ? colors.primary : Colors.transparent,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: selected ? colors.onPrimary : colors.onSurfaceVariant,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
    );
  }
}

class _MapMetric extends StatelessWidget {
  const _MapMetric({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      constraints: const BoxConstraints(minHeight: 50),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
      decoration: BoxDecoration(
        border: Border.all(color: colors.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(color: colors.onSurfaceVariant, fontSize: 10.5),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800),
          ),
        ],
      ),
    );
  }
}
