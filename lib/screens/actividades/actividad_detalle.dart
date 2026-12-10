part of '../actividades_page.dart';

class _ActividadDetallePage extends StatefulWidget {
  const _ActividadDetallePage({
    required this.actividad,
    required this.usuario,
    required this.repository,
  });

  final ActividadRemota actividad;
  final AuthenticatedUser usuario;
  final ActividadApiRepository repository;

  @override
  State<_ActividadDetallePage> createState() => _ActividadDetallePageState();
}

class _ActividadDetallePageState extends State<_ActividadDetallePage> {
  bool _guardando = false;
  String? _error;
  late final _offline = widget.repository is ActividadesOffline
      ? widget.repository as ActividadesOffline
      : null;

  ActividadRemota? get _actividad => _offline == null
      ? widget.actividad
      : _offline.actividad(widget.actividad.publicId);

  ActividadAccion? get _accion =>
      _offline?.error(widget.actividad.publicId) != null
      ? null
      : _actividad?.accionDisponible(
          puedeAdministrar: widget.usuario.puedeCrearActividades,
          puedeEjecutar: widget.usuario.puedeEjecutarActividades,
          workerPublicId: widget.usuario.workerPublicId,
        );

  @override
  void initState() {
    super.initState();
    _offline?.addListener(_actualizarDetalle);
  }

  @override
  void dispose() {
    _offline?.removeListener(_actualizarDetalle);
    super.dispose();
  }

  void _actualizarDetalle() {
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final actividad = _actividad;
    if (actividad == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Detalle de actividad')),
        body: const Center(
          child: Text('La actividad ya no está disponible para esta cuenta.'),
        ),
      );
    }
    final accion = _accion;
    final theme = Theme.of(context);
    return PopScope(
      canPop: !_guardando,
      child: Scaffold(
        appBar: AppBar(title: const Text('Detalle de actividad')),
        body: SafeArea(
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  _ActividadEstado(estado: actividad.estado),
                  _PrioridadActividad(prioridad: actividad.prioridad),
                ],
              ),
              if (_offline?.pendiente(actividad.publicId) == true)
                const Padding(
                  padding: EdgeInsets.only(top: 8),
                  child: Text('Pendiente de sincronizar'),
                ),
              const SizedBox(height: 12),
              Text(actividad.titulo, style: theme.textTheme.headlineSmall),
              if (actividad.descripcion.isNotEmpty) ...[
                const SizedBox(height: 8),
                Text(actividad.descripcion),
              ],
              const SizedBox(height: 16),
              if (actividad.estado != EstadoActividad.cancelada) ...[
                _ProgresoActividad(estado: actividad.estado),
                const SizedBox(height: 16),
              ],
              Card(
                child: Column(
                  children: [
                    if (actividad.parcelaNombre.isNotEmpty)
                      _dato('Parcela', actividad.parcelaNombre),
                    if (actividad.responsableNombre.isNotEmpty)
                      _dato('Responsable', actividad.responsableNombre),
                    if (actividad.cicloNombre.isNotEmpty)
                      _dato('Ciclo de cultivo', actividad.cicloNombre),
                    if (actividad.tipo.isNotEmpty)
                      _dato('Tipo', nombreTipoActividad(actividad.tipo)),
                    _dato('Prioridad', actividad.prioridad.label),
                    if (actividad.fechaProgramada case final DateTime fecha)
                      _dato(
                        'Fecha programada',
                        AgroVidaFormat.fechaYHora(fecha),
                      ),
                    if (actividad.fechaInicio case final DateTime fecha)
                      _dato('Inicio', AgroVidaFormat.fechaYHora(fecha)),
                    if (actividad.fechaFinalizacion case final DateTime fecha)
                      _dato('Finalización', AgroVidaFormat.fechaYHora(fecha)),
                  ],
                ),
              ),
              if (_error case final String error)
                Padding(
                  padding: const EdgeInsets.all(12),
                  child: Text(
                    error,
                    style: TextStyle(color: theme.colorScheme.error),
                  ),
                ),
              if (_offline?.error(actividad.publicId) case final error?)
                _ActividadAviso(
                  texto: error,
                  onRetry: () =>
                      _offline?.sincronizar(reintentarRechazados: true),
                ),
            ],
          ),
        ),
        bottomNavigationBar: accion == null
            ? null
            : SafeArea(
                minimum: const EdgeInsets.all(16),
                child: FilledButton.icon(
                  onPressed: _guardando ? null : _cambiarEstado,
                  style: accion == ActividadAccion.cancelar
                      ? FilledButton.styleFrom(
                          backgroundColor: theme.colorScheme.error,
                          foregroundColor: theme.colorScheme.onError,
                        )
                      : null,
                  icon: Icon(switch (accion) {
                    ActividadAccion.iniciar => Icons.play_arrow_rounded,
                    ActividadAccion.completar => Icons.check_rounded,
                    ActividadAccion.cancelar => Icons.cancel_outlined,
                  }),
                  label: Text(_guardando ? 'Actualizando…' : accion.label),
                ),
              ),
      ),
    );
  }

  Widget _dato(String etiqueta, String valor) =>
      ListTile(dense: true, title: Text(etiqueta), subtitle: Text(valor));

  Future<void> _cambiarEstado() async {
    final accion = _accion;
    if (accion == null || _guardando) return;
    if (accion == ActividadAccion.cancelar) {
      final confirmar = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('¿Cancelar esta actividad?'),
          content: Text(widget.actividad.titulo),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Volver'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Confirmar cancelación'),
            ),
          ],
        ),
      );
      if (!mounted || confirmar != true || _guardando) return;
    }
    setState(() {
      _guardando = true;
      _error = null;
    });

    try {
      final resultado = await widget.repository.cambiarEstado(
        workerPublicId: widget.usuario.workerPublicId,
        actividadPublicId: widget.actividad.publicId,
        accion: accion,
      );
      if (!mounted) return;
      if (!resultado.isSuccess) {
        setState(() => _error = resultado.message);
        return;
      }
      Navigator.pop(context, resultado);
    } on ActividadConsultaException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } on Exception {
      if (mounted) {
        setState(
          () => _error = 'No se pudo cambiar el estado. Inténtalo de nuevo.',
        );
      }
    } finally {
      if (mounted) setState(() => _guardando = false);
    }
  }
}

class _ActividadEstado extends StatelessWidget {
  const _ActividadEstado({required this.estado});

  final EstadoActividad estado;

  @override
  Widget build(BuildContext context) => AgroVidaBadge(
    label: estado.label,
    tone: switch (estado) {
      EstadoActividad.asignada => AgroVidaBadgeTone.brand,
      EstadoActividad.enProceso => AgroVidaBadgeTone.warning,
      EstadoActividad.completada => AgroVidaBadgeTone.success,
      EstadoActividad.cancelada => AgroVidaBadgeTone.error,
      _ => AgroVidaBadgeTone.neutral,
    },
  );
}

class _ProgresoActividad extends StatelessWidget {
  const _ProgresoActividad({required this.estado});

  final EstadoActividad estado;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final avance = switch (estado) {
      EstadoActividad.asignada => 1,
      EstadoActividad.enProceso => 2,
      EstadoActividad.completada => 3,
      _ => 0,
    };
    return Card(
      color: theme.colorScheme.surfaceContainerLow,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            for (final (i, text) in [
              'Asignación',
              'En curso',
              'Finalización',
            ].indexed)
              Expanded(
                child: Column(
                  spacing: 7,
                  children: [
                    AnimatedContainer(
                      height: 4,
                      margin: const EdgeInsets.symmetric(horizontal: 3),
                      duration: AgroVidaMotion.duration(
                        context,
                        AgroVidaMotion.state,
                      ),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(4),
                        color: i < avance
                            ? theme.colorScheme.primary
                            : theme.colorScheme.outlineVariant,
                      ),
                    ),
                    Text(
                      text,
                      textAlign: TextAlign.center,
                      style: theme.textTheme.labelSmall,
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}
