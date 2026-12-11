import 'dart:io';

import 'package:flutter/material.dart';

import '../data/actividad_repository.dart';
import '../data/auth_repository.dart';
import '../data/observacion_repository.dart';
import '../models/actividad.dart';
import '../models/asignado_parcela.dart';
import '../models/observacion.dart';
import '../models/terreno.dart';
import '../models/trabajador_asignable.dart';
import '../state/actividad_store.dart';
import '../state/observacion_store.dart';
import '../state/terreno_creation.dart';
import '../theme/agrovida_motion.dart';
import '../theme/agrovida_theme.dart';
import '../widgets/agrovida_badge.dart';
import '../widgets/parcel_shape_thumbnail.dart';
import '../widgets/trabajadores_asignables_dialog.dart';

part 'terreno_detalle/terreno_summary.dart';
part 'terreno_detalle/terreno_equipo.dart';
part 'terreno_detalle/observacion_card.dart';
part 'terreno_detalle/actividad_card.dart';
part 'terreno_detalle/terreno_empty_states.dart';

class TerrenoDetallePage extends StatefulWidget {
  const TerrenoDetallePage({
    super.key,
    required this.terreno,
    this.authenticatedUser,
    this.onOpenActivities,
    this.onEdit,
    this.cargarAsignables,
    this.onAgregarPersonal,
    this.onRefreshTerreno,
  });

  final Terreno terreno;
  final AuthenticatedUser? authenticatedUser;
  final VoidCallback? onOpenActivities;
  final VoidCallback? onEdit;
  final CargarTrabajadoresAsignables? cargarAsignables;
  final AgregarPersonalTerreno? onAgregarPersonal;
  final Future<void> Function()? onRefreshTerreno;

  @override
  State<TerrenoDetallePage> createState() => _TerrenoDetallePageState();
}

class _TerrenoDetallePageState extends State<TerrenoDetallePage> {
  late final ObservacionStore _store;
  late final ActividadStore _actividadStore;

  bool get _puedeCrearObservaciones =>
      widget.authenticatedUser?.puedeCrearObservaciones == true;

  List<Actividad> get _actividadesVisibles {
    final user = widget.authenticatedUser;
    final workerId = user?.workerPublicId.trim().toLowerCase() ?? '';
    if (workerId.isEmpty) return const [];
    final actividades = _actividadStore.actividades;
    if (user!.puedeCrearActividades) return actividades;
    return actividades
        .where((actividad) {
          final responsable = actividad.responsablePublicId
              .trim()
              .toLowerCase();
          return responsable == workerId;
        })
        .toList(growable: false);
  }

  @override
  void initState() {
    super.initState();
    _store = ObservacionStore(
      SqliteObservacionRepository.instance,
      terrenoId: widget.terreno.id!,
    )..cargar();
    _actividadStore = ActividadStore(
      SqliteActividadRepository.instance,
      terrenoId: widget.terreno.id!,
    )..cargar();
  }

  @override
  void dispose() {
    _store.dispose();
    _actividadStore.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final usuario = widget.authenticatedUser;
    final puedeAgregar =
        usuario != null &&
        usuario.puedeAdministrarTerrenos &&
        usuario.tieneParcelaAsignada(widget.terreno.trabajadorPublicId) &&
        widget.terreno.parcelaPublicId.trim().isNotEmpty;
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.terreno.nombre),
        actions: [
          if (widget.onEdit case final editar?)
            TextButton.icon(
              onPressed: editar,
              icon: const Icon(Icons.edit_outlined, size: 18),
              label: const Text('Editar'),
            ),
        ],
      ),
      body: SafeArea(
        child: AnimatedBuilder(
          animation: Listenable.merge([_store, _actividadStore]),
          builder: (context, _) {
            final actividades = _actividadesVisibles;
            return RefreshIndicator(
              onRefresh: () async {
                await Future.wait([
                  _store.cargar(),
                  _actividadStore.cargar(),
                  if (widget.onRefreshTerreno case final actualizar?)
                    actualizar(),
                ]);
              },
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 100),
                children: [
                  AgroVidaEntrance(
                    child: _TerrenoSummary(terreno: widget.terreno),
                  ),
                  const SizedBox(height: 24),
                  _TerrenoEquipo(
                    terreno: widget.terreno,
                    cargarAsignables: puedeAgregar
                        ? widget.cargarAsignables
                        : null,
                    agregarPersonal: puedeAgregar
                        ? widget.onAgregarPersonal
                        : null,
                  ),
                  const SizedBox(height: 24),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Actividades',
                          style: Theme.of(context).textTheme.titleLarge
                              ?.copyWith(fontWeight: FontWeight.w800),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  if (widget.onOpenActivities != null)
                    OutlinedButton.icon(
                      onPressed: widget.onOpenActivities,
                      icon: const Icon(Icons.assignment_outlined),
                      label: const Text('Ver actividades de esta parcela'),
                    ),
                  if (actividades.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    const Text('Registros guardados en este teléfono'),
                    for (final actividad in actividades)
                      _ActividadCard(actividad: actividad),
                  ],
                  const SizedBox(height: 24),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Observaciones',
                          style: Theme.of(context).textTheme.titleLarge
                              ?.copyWith(fontWeight: FontWeight.w800),
                        ),
                      ),
                      Text('${_store.observaciones.length} registros'),
                      if (_puedeCrearObservaciones)
                        IconButton(
                          tooltip: 'Nueva observación',
                          onPressed: _showObservationDialog,
                          icon: const Icon(Icons.add_comment_outlined),
                        ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  if (_store.cargando && _store.observaciones.isEmpty)
                    const Padding(
                      padding: EdgeInsets.all(32),
                      child: Center(child: CircularProgressIndicator()),
                    )
                  else if (_store.error != null)
                    _ObservacionEmpty(
                      icon: Icons.error_outline,
                      message: _store.error!,
                      actionLabel: 'Reintentar',
                      onAction: _store.cargar,
                    )
                  else if (_store.observaciones.isEmpty)
                    _ObservacionEmpty(
                      icon: Icons.notes_outlined,
                      message:
                          'Todavía no hay observaciones para este terreno.',
                      actionLabel: _puedeCrearObservaciones
                          ? 'Agregar la primera'
                          : null,
                      onAction: _puedeCrearObservaciones
                          ? _showObservationDialog
                          : null,
                    )
                  else
                    for (final observacion in _store.observaciones)
                      _ObservacionCard(
                        observacion: observacion,
                        onEdit: () => _showObservationDialog(observacion),
                        onDelete: () => _deleteObservation(observacion),
                      ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  Future<void> _showObservationDialog([Observacion? observacion]) async {
    if (observacion == null && !_puedeCrearObservaciones) return;
    final controller = TextEditingController(text: observacion?.texto ?? '');
    final formKey = GlobalKey<FormState>();
    final text = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(
          observacion == null ? 'Nueva observación' : 'Editar observación',
        ),
        content: Form(
          key: formKey,
          child: TextFormField(
            controller: controller,
            autofocus: true,
            minLines: 3,
            maxLines: 6,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(
              labelText: '¿Qué observaste en el terreno?',
              alignLabelWithHint: true,
            ),
            validator: (value) {
              if (value == null || value.trim().isEmpty) {
                return 'Escribe una observación.';
              }
              return null;
            },
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () {
              if (formKey.currentState!.validate()) {
                Navigator.pop(dialogContext, controller.text.trim());
              }
            },
            child: const Text('Guardar'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (text == null ||
        !mounted ||
        (observacion == null && !_puedeCrearObservaciones)) {
      return;
    }

    await _runAction(
      () => observacion == null
          ? _store.crear(text)
          : _store.actualizar(observacion, text),
      successMessage: observacion == null
          ? 'Observación guardada.'
          : 'Observación actualizada.',
    );
  }

  Future<void> _deleteObservation(Observacion observacion) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Eliminar observación'),
        content: const Text('¿Deseas eliminar este registro?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancelar'),
          ),
          FilledButton.tonal(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Eliminar'),
          ),
        ],
      ),
    );
    if (confirmed != true || observacion.id == null) return;
    await _runAction(
      () => _store.eliminar(observacion.id!),
      successMessage: 'Observación eliminada.',
    );
  }

  Future<void> _runAction(
    Future<void> Function() action, {
    required String successMessage,
  }) async {
    try {
      await action();
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(successMessage)));
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No se pudo completar la operación.')),
      );
    }
  }
}
