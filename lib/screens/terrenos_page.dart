import 'package:flutter/material.dart';

import '../data/auth_repository.dart';
import '../models/terreno.dart';
import '../models/trabajador_asignable.dart';
import '../state/borradores_campo.dart';
import '../state/terreno_creation.dart';
import '../state/terreno_store.dart';
import '../theme/agrovida_theme.dart';
import '../widgets/agrovida_badge.dart';
import '../widgets/app_section_header.dart';
import '../widgets/parcel_shape_thumbnail.dart';
import '../widgets/terreno_form_dialog.dart';
import 'terreno_detalle_page.dart';
import 'terrenos/edicion_parcela_dialog.dart';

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
    this.onOpenActivities,
    this.borradores,
    this.onOpenDrafts,
    this.publicarEdicion,
    this.cargarAsignables,
    this.onAgregarPersonal,
  });

  final TerrenoStore terrenoStore;
  final AuthenticatedUser authenticatedUser;
  final ValueChanged<Terreno> onShowOnMap;
  final VoidCallback? onStartDelimitation;
  final VoidCallback? onOpenAccount;
  final TerrenoCreator? onCreateTerreno;
  final TerrenoUpdater? onUpdateTerreno;
  final TerrenoDeleter? onDeleteTerreno;
  final ValueChanged<Terreno>? onOpenActivities;
  final BorradoresCampo? borradores;
  final VoidCallback? onOpenDrafts;
  final PublicarEdicionTerreno? publicarEdicion;
  final CargarTrabajadoresAsignables? cargarAsignables;
  final AgregarPersonalTerreno? onAgregarPersonal;

  @override
  State<TerrenosPage> createState() => _TerrenosPageState();
}

class _TerrenosPageState extends State<TerrenosPage> {
  String _query = '';
  _TerrenoScope _scope = _TerrenoScope.todos;

  bool get _puedeAdministrar =>
      widget.authenticatedUser.puedeAdministrarTerrenos;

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
                  onRefresh: store.refrescar,
                  child: CustomScrollView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    slivers: [
                      SliverPadding(
                        padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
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
                              if (_puedeAdministrar) ...[
                                const SizedBox(height: 12),
                                _TerrainScopeTabs(
                                  scope: _scope,
                                  onChanged: (scope) =>
                                      setState(() => _scope = scope),
                                ),
                              ],
                              if (_puedeAdministrar &&
                                  widget.borradores != null &&
                                  widget.onOpenDrafts != null)
                                ListenableBuilder(
                                  listenable: widget.borradores!,
                                  builder: (context, _) {
                                    final cantidad =
                                        widget.borradores!.terrenos.length;
                                    return Align(
                                      alignment: Alignment.centerLeft,
                                      child: TextButton.icon(
                                        onPressed: widget.onOpenDrafts,
                                        icon: const Icon(
                                          Icons.edit_note_outlined,
                                        ),
                                        label: Text('Borradores ($cantidad)'),
                                      ),
                                    );
                                  },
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
                            onAction: store.refrescar,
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
                          padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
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
                                    canManage:
                                        _puedeAdministrar && _isMine(terreno),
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
          if (_puedeAdministrar && widget.onStartDelimitation != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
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
    if (widget.authenticatedUser.workerPublicId.trim().isEmpty) {
      return 'Vuelve a iniciar sesión';
    }
    if (_query.isNotEmpty) return 'No encontramos coincidencias';
    if (!_puedeAdministrar) return 'Aún no tienes parcelas asignadas';
    if (_scope == _TerrenoScope.mios) return 'Aún no has registrado terrenos';
    return 'Todavía no hay terrenos';
  }

  String get _emptyDescription {
    if (widget.authenticatedUser.workerPublicId.trim().isEmpty) {
      return 'Necesitamos identificar tu cuenta para consultar tus parcelas.';
    }
    if (_query.isNotEmpty) {
      return 'Prueba con otro nombre de terreno o propietario.';
    }
    if (!_puedeAdministrar) {
      return 'Aquí aparecerán las parcelas asignadas a tu cuenta.';
    }
    if (_scope == _TerrenoScope.mios) {
      return 'Los terrenos que registres con esta cuenta aparecerán aquí.';
    }
    return 'Delimita el primer terreno directamente sobre el mapa.';
  }

  List<Terreno> _filteredTerrenos(List<Terreno> source) {
    final query = _normalize(_query);
    final result = source.where((terrain) {
      if (!_puedeAdministrar &&
          !terrain.visiblePara(
            widget.authenticatedUser.workerPublicId,
            esAdministrador: false,
          )) {
        return false;
      }
      if (_scope == _TerrenoScope.mios && !_isMine(terrain)) {
        return false;
      }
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

  bool _isMine(Terreno terrain) =>
      widget.authenticatedUser.tieneParcelaAsignada(terrain.trabajadorPublicId);

  Future<void> _openTerreno(Terreno terreno) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (routeContext) => ListenableBuilder(
          listenable: widget.terrenoStore,
          builder: (context, _) {
            final actual =
                widget.terrenoStore.terrenos
                    .where((item) => item.id == terreno.id)
                    .firstOrNull ??
                terreno;
            return TerrenoDetallePage(
              terreno: actual,
              authenticatedUser: widget.authenticatedUser,
              cargarAsignables: widget.cargarAsignables,
              onAgregarPersonal: widget.onAgregarPersonal,
              onRefreshTerreno: widget.terrenoStore.refrescar,
              onOpenActivities: widget.onOpenActivities == null
                  ? null
                  : () => widget.onOpenActivities?.call(actual),
              onEdit: _puedeAdministrar && _isMine(actual)
                  ? () => _editTerreno(actual, dialogContext: routeContext)
                  : null,
            );
          },
        ),
      ),
    );
  }

  Future<void> _editTerreno(
    Terreno terreno, {
    BuildContext? dialogContext,
  }) async {
    if (!_puedeAdministrar || !_isMine(terreno)) return;
    if (terreno.parcelaPublicId.isNotEmpty &&
        widget.borradores != null &&
        widget.publicarEdicion != null) {
      await mostrarEdicionParcela(
        dialogContext ?? context,
        terreno: terreno,
        borradores: widget.borradores!,
        publicar: widget.publicarEdicion!,
      );
      return;
    }
    final updated = await showTerrenoFormDialog(
      dialogContext ?? context,
      terreno: terreno,
      propietariosExistentes: widget.terrenoStore.terrenos
          .map((item) => item.propietario)
          .toList(),
    );
    if (updated == null ||
        !mounted ||
        !_puedeAdministrar ||
        !_isMine(terreno)) {
      return;
    }
    try {
      final updater = widget.onUpdateTerreno;
      final result = updater == null
          ? await _actualizarSoloEnTelefono(updated.terreno)
          : await updater(updated.terreno);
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
    await widget.terrenoStore.actualizar(terreno);
    return const TerrenoUpdateResult(
      isSuccess: true,
      message: 'Terreno actualizado.',
    );
  }

  Future<void> _deleteTerreno(Terreno terreno) async {
    if (!_puedeAdministrar || !_isMine(terreno)) return;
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
    if (confirmed != true ||
        !mounted ||
        terreno.id == null ||
        !_puedeAdministrar ||
        !_isMine(terreno)) {
      return;
    }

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
