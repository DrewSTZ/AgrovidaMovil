import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../data/actividad_repository.dart';
import '../data/auth_repository.dart';
import '../models/terreno.dart';
import '../state/terreno_creation.dart';
import '../state/terreno_store.dart';
import '../widgets/app_section_header.dart';
import '../widgets/parcel_shape_thumbnail.dart';
import '../widgets/terreno_form_dialog.dart';
import 'terreno_detalle_page.dart';

part 'terrenos/terrenos_message_state.dart';
part 'terrenos/terrain_list_card.dart';
part 'terrenos/terrain_owner_header.dart';

enum _TerrenoScope { todos, mios }

class TerrenosPage extends StatefulWidget {
  const TerrenosPage({
    super.key,
    required this.terrenoStore,
    required this.authenticatedUser,
    required this.onShowOnMap,
    this.onStartDelimitation,
    this.onOpenAccount,
    this.onCreateTerreno,
    this.onUpdateTerreno,
    this.onDeleteTerreno,
    this.actividadApiRepository,
  });

  final TerrenoStore terrenoStore;
  final AuthenticatedUser authenticatedUser;
  final ValueChanged<Terreno> onShowOnMap;
  final VoidCallback? onStartDelimitation;
  final VoidCallback? onOpenAccount;
  final TerrenoCreator? onCreateTerreno;
  final TerrenoUpdater? onUpdateTerreno;
  final TerrenoDeleter? onDeleteTerreno;
  final ActividadApiRepository? actividadApiRepository;

  @override
  State<TerrenosPage> createState() => _TerrenosPageState();
}

class _TerrenosPageState extends State<TerrenosPage> {
  String _query = '';
  _TerrenoScope _scope = _TerrenoScope.mios;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      bottom: false,
      child: Column(
        children: [
          AppSectionHeader(
            title: 'Terrenos',
            user: widget.authenticatedUser,
            onOpenAccount: widget.onOpenAccount ?? () {},
          ),
          Expanded(
            child: AnimatedBuilder(
              animation: widget.terrenoStore,
              builder: (context, _) {
                final store = widget.terrenoStore;
                final allTerrains = store.terrenos;
                final visibleTerrains = _filteredTerrenos(allTerrains);
                final ownerCounts = <String, int>{};
                for (final terrain in visibleTerrains) {
                  final ownerKey = _normalize(terrain.propietario);
                  ownerCounts.update(
                    ownerKey,
                    (count) => count + 1,
                    ifAbsent: () => 1,
                  );
                }
                return RefreshIndicator(
                  onRefresh: store.cargar,
                  child: CustomScrollView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    slivers: [
                      SliverPadding(
                        padding: const EdgeInsets.fromLTRB(20, 18, 20, 12),
                        sliver: SliverToBoxAdapter(
                          child: Column(
                            children: [
                              TextField(
                                onChanged: (value) =>
                                    setState(() => _query = value),
                                decoration: const InputDecoration(
                                  hintText: 'Buscar terreno',
                                  prefixIcon: Icon(Icons.search_rounded),
                                ),
                              ),
                              const SizedBox(height: 12),
                              _TerrainScopeTabs(
                                scope: _scope,
                                onChanged: (scope) =>
                                    setState(() => _scope = scope),
                              ),
                            ],
                          ),
                        ),
                      ),
                      if (store.cargando && store.terrenos.isEmpty)
                        const SliverFillRemaining(
                          child: Center(child: CircularProgressIndicator()),
                        )
                      else if (store.error != null)
                        SliverFillRemaining(
                          child: _MessageState(
                            icon: Icons.cloud_off_outlined,
                            title: store.error!,
                            actionLabel: 'Reintentar',
                            onAction: store.cargar,
                          ),
                        )
                      else if (visibleTerrains.isEmpty)
                        SliverFillRemaining(
                          hasScrollBody: false,
                          child: _MessageState(
                            icon: _query.isNotEmpty
                                ? Icons.search_off_rounded
                                : Icons.grid_view_outlined,
                            title: _emptyTitle,
                            description: _emptyDescription,
                          ),
                        )
                      else
                        SliverPadding(
                          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
                          sliver: SliverList.separated(
                            itemCount: visibleTerrains.length,
                            separatorBuilder: (_, _) =>
                                const SizedBox(height: 10),
                            itemBuilder: (context, index) {
                              final terreno = visibleTerrains[index];
                              final ownerKey = _normalize(terreno.propietario);
                              final startsGroup =
                                  index == 0 ||
                                  ownerKey !=
                                      _normalize(
                                        visibleTerrains[index - 1].propietario,
                                      );
                              return Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  if (startsGroup)
                                    _TerrainOwnerHeader(
                                      owner: terreno.propietario,
                                      count: ownerCounts[ownerKey]!,
                                      first: index == 0,
                                    ),
                                  _TerrainListCard(
                                    terrain: terreno,
                                    canManage: _isMine(terreno),
                                    onOpen: () => _openTerreno(terreno),
                                    onShowOnMap: () =>
                                        widget.onShowOnMap(terreno),
                                    onEdit: () => _editTerreno(terreno),
                                    onDelete: () => _deleteTerreno(terreno),
                                  ),
                                ],
                              );
                            },
                          ),
                        ),
                    ],
                  ),
                );
              },
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 14),
            child: SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                key: const ValueKey('start-terrain-delimitation'),
                onPressed: widget.onStartDelimitation,
                icon: const Icon(Icons.add_rounded),
                label: const Text('Nuevo terreno'),
              ),
            ),
          ),
        ],
      ),
    );
  }

  String get _emptyTitle {
    if (_query.isNotEmpty) return 'No encontramos coincidencias';
    if (_scope == _TerrenoScope.mios) return 'Aún no has registrado terrenos';
    return 'Todavía no hay terrenos';
  }

  String get _emptyDescription {
    if (_query.isNotEmpty) {
      return 'Prueba con otro nombre de terreno o propietario.';
    }
    if (_scope == _TerrenoScope.mios) {
      return 'Los terrenos que registres con esta cuenta aparecerán aquí.';
    }
    return 'Delimita el primer terreno directamente sobre el mapa.';
  }

  List<Terreno> _filteredTerrenos(List<Terreno> source) {
    final query = _normalize(_query);
    final result = source.where((terrain) {
      if (_scope == _TerrenoScope.mios && !_isMine(terrain)) return false;
      return query.isEmpty ||
          _normalize(terrain.nombre).contains(query) ||
          _normalize(terrain.propietario).contains(query);
    }).toList();

    result.sort((a, b) {
      final ownerComparison = _normalize(
        a.propietario,
      ).compareTo(_normalize(b.propietario));
      if (ownerComparison != 0) return ownerComparison;
      return b.creadoEn.compareTo(a.creadoEn);
    });
    return result;
  }

  bool _isMine(Terreno terrain) {
    final terrainOwnerKey = _normalize(terrain.trabajadorPublicId);
    final sessionOwnerKey = _sessionOwnerKey;

    if (terrainOwnerKey.isNotEmpty && sessionOwnerKey.isNotEmpty) {
      return terrainOwnerKey == sessionOwnerKey;
    }
    if (terrainOwnerKey.isNotEmpty) return false;

    // Compatibilidad temporal para terrenos creados antes de guardar el ID.
    final owner = _normalize(terrain.propietario);
    return _legacyOwnerAliases.contains(owner);
  }

  String get _sessionOwnerKey {
    final user = widget.authenticatedUser;
    for (final value in [
      user.workerPublicId,
      user.publicId,
      user.accountIdentifier,
    ]) {
      final normalized = _normalize(value);
      if (normalized.isNotEmpty) return normalized;
    }
    return '';
  }

  Set<String> get _legacyOwnerAliases {
    final user = widget.authenticatedUser;
    final emailName = user.email.contains('@')
        ? user.email.split('@').first
        : '';
    return {
      user.displayName,
      user.names,
      user.username,
      emailName,
    }.map(_normalize).where((value) => value.isNotEmpty).toSet();
  }

  Future<void> _openTerreno(Terreno terreno) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (context) => TerrenoDetallePage(
          terreno: terreno,
          authenticatedUser: widget.authenticatedUser,
          actividadApiRepository: widget.actividadApiRepository,
        ),
      ),
    );
  }

  Future<void> _editTerreno(Terreno terreno) async {
    if (!_isMine(terreno)) return;
    final updated = await showTerrenoFormDialog(
      context,
      terreno: terreno,
      propietariosExistentes: widget.terrenoStore.terrenos
          .map((item) => item.propietario)
          .toList(),
    );
    if (updated == null || !mounted) return;
    try {
      final updater = widget.onUpdateTerreno;
      final result = updater == null
          ? await _actualizarSoloEnTelefono(updated)
          : await updater(updated);
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(result.message)));
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No se pudo actualizar la parcela.')),
      );
    }
  }

  Future<TerrenoUpdateResult> _actualizarSoloEnTelefono(Terreno terreno) async {
    final withOwner = terreno.trabajadorPublicId.isEmpty
        ? terreno.copyWith(trabajadorPublicId: _sessionOwnerKey)
        : terreno;
    await widget.terrenoStore.actualizar(withOwner);
    return const TerrenoUpdateResult(
      isSuccess: true,
      message: 'Terreno actualizado.',
    );
  }

  Future<void> _deleteTerreno(Terreno terreno) async {
    if (!_isMine(terreno)) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Eliminar terreno'),
        content: Text('¿Deseas eliminar “${terreno.nombre}”?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancelar'),
          ),
          FilledButton.tonal(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Eliminar'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted || terreno.id == null) return;

    try {
      final deleter = widget.onDeleteTerreno;
      final result = deleter == null
          ? await _eliminarSoloDelTelefono(terreno)
          : await deleter(terreno);
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(result.message)));
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No se pudo eliminar la parcela.')),
      );
    }
  }

  Future<TerrenoDeletionResult> _eliminarSoloDelTelefono(
    Terreno terreno,
  ) async {
    await widget.terrenoStore.eliminar(terreno.id!);
    return const TerrenoDeletionResult(
      isSuccess: true,
      message: 'Terreno eliminado.',
    );
  }
}

class _TerrainScopeTabs extends StatelessWidget {
  const _TerrainScopeTabs({required this.scope, required this.onChanged});

  final _TerrenoScope scope;
  final ValueChanged<_TerrenoScope> onChanged;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: colors.outlineVariant)),
      ),
      child: Row(
        children: [
          Expanded(
            child: _TerrainScopeButton(
              label: 'Mis terrenos',
              selected: scope == _TerrenoScope.mios,
              onTap: () => onChanged(_TerrenoScope.mios),
            ),
          ),
          Expanded(
            child: _TerrainScopeButton(
              label: 'Todos',
              selected: scope == _TerrenoScope.todos,
              onTap: () => onChanged(_TerrenoScope.todos),
            ),
          ),
        ],
      ),
    );
  }
}

class _TerrainScopeButton extends StatelessWidget {
  const _TerrainScopeButton({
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
      child: Container(
        height: 48,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          border: selected
              ? Border(bottom: BorderSide(color: colors.primary, width: 3))
              : null,
        ),
        child: Text(
          label,
          style: TextStyle(
            color: selected ? colors.primary : colors.onSurfaceVariant,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
    );
  }
}
