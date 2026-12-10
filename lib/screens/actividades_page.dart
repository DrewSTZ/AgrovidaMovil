import 'package:flutter/material.dart';

import '../data/actividad_repository.dart';
import '../data/auth_repository.dart';
import '../models/actividad.dart';
import '../models/actividad_catalogo.dart';
import '../models/actividad_remota.dart';
import '../models/borradores_campo.dart';
import '../models/terreno.dart';
import '../state/actividades_offline.dart';
import '../state/borradores_campo.dart';
import '../theme/agrovida_format.dart';
import '../theme/agrovida_motion.dart';
import '../widgets/actividad_form_dialog.dart';
import '../widgets/accion_envio_borrador.dart';
import '../widgets/agrovida_badge.dart';

part 'actividades/actividad_detalle.dart';
part 'actividades/actividad_borradores.dart';

class ActividadesPage extends StatefulWidget {
  const ActividadesPage({
    super.key,
    required this.usuario,
    required this.repository,
    this.cargarCatalogo,
    this.parcela,
    this.borradores,
    this.catalogoLocal,
    this.envioBorradoresDisponible = false,
  });

  final AuthenticatedUser usuario;
  final ActividadApiRepository repository;
  final Future<ActividadCatalogo> Function()? cargarCatalogo;
  final Terreno? parcela;
  final BorradoresCampo? borradores;
  final ActividadCatalogo Function()? catalogoLocal;
  final bool envioBorradoresDisponible;

  @override
  State<ActividadesPage> createState() => _ActividadesPageState();
}

class _ActividadesPageState extends State<ActividadesPage> {
  late Future<List<ActividadRemota>> _consulta;
  EstadoActividad? _filtro;
  bool _abriendoFormulario = false;
  String? _errorCatalogo;
  late final _offline = widget.repository is ActividadesOffline
      ? widget.repository as ActividadesOffline
      : null;

  @override
  void initState() {
    super.initState();
    _consulta = _consultarActividades();
    _offline?.addListener(_mostrarGuardadas);
    _offline?.abrir();
  }

  @override
  void dispose() {
    _offline?.removeListener(_mostrarGuardadas);
    _offline?.cerrar();
    super.dispose();
  }

  void _mostrarGuardadas() {
    if (!mounted) return;
    setState(() {
      _consulta = _consultarActividades();
    });
  }

  Future<List<ActividadRemota>> _consultarActividades() async {
    final usuario = widget.usuario;
    final parcelaId = widget.parcela?.parcelaPublicId.trim().toLowerCase();
    if (parcelaId == '') {
      throw const ActividadConsultaException(
        'La parcela debe estar registrada en el servidor.',
      );
    }
    if (!usuario.puedeCrearActividades && !usuario.puedeEjecutarActividades) {
      throw const ActividadConsultaException(
        'La sesión actual no tiene acceso a las actividades.',
      );
    }
    final actividades = await widget.repository.listar(
      workerPublicId: usuario.workerPublicId,
    );
    return actividades
        .where(
          (actividad) =>
              (parcelaId == null ||
                  actividad.parcelaPublicId.toLowerCase() == parcelaId) &&
              (usuario.esAdministrador ||
                  actividad.asignadaA(usuario.workerPublicId)),
        )
        .toList(growable: false);
  }

  Future<void> _actualizar() async {
    await _offline?.sincronizar(reintentarRechazados: true);
    if (!mounted) return;
    final consulta = _consultarActividades();
    setState(() {
      _consulta = consulta;
    });
    try {
      await consulta;
    } on Exception {
      // FutureBuilder muestra el error y permite reintentar.
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final admin = widget.usuario.puedeCrearActividades;
    final parcela = widget.parcela;
    final pendientes = _offline?.cantidadPendientes ?? 0;
    final aviso = _offline?.aviso;

    return Scaffold(
      appBar: AppBar(title: const Text('Actividades')),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: _actualizar,
          child: FutureBuilder<List<ActividadRemota>>(
            future: _consulta,
            builder: (context, snapshot) {
              final actividades = snapshot.data ?? const <ActividadRemota>[];
              final visibles = actividades
                  .where(
                    (actividad) =>
                        _filtro == null || actividad.estado == _filtro,
                  )
                  .toList(growable: false);
              return ListView.builder(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
                itemCount: 1 + visibles.length,
                itemBuilder: (context, index) {
                  if (index != 0) {
                    final actividad = visibles[index - 1];
                    return _ActividadListaCard(
                      key: ValueKey(actividad.publicId),
                      actividad: actividad,
                      onTap: () => _verDetalle(actividad),
                      pendiente:
                          _offline?.pendiente(actividad.publicId) ?? false,
                      error: _offline?.error(actividad.publicId),
                    );
                  }
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    spacing: 12,
                    children: [
                      Text(
                        parcela?.nombre ??
                            (admin ? 'Todas las parcelas' : 'Mis actividades'),
                        style: theme.textTheme.headlineSmall,
                      ),
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          spacing: 8,
                          children: [
                            ChoiceChip(
                              selected: _filtro == null,
                              label: const Text('Todas'),
                              onSelected: (_) => setState(() => _filtro = null),
                            ),
                            for (final (estado, etiqueta) in const [
                              (EstadoActividad.asignada, 'Asignadas'),
                              (EstadoActividad.enProceso, 'En curso'),
                              (EstadoActividad.completada, 'Completadas'),
                              (EstadoActividad.pendiente, 'Pendientes'),
                              (EstadoActividad.cancelada, 'Canceladas'),
                            ])
                              ChoiceChip(
                                selected: _filtro == estado,
                                label: Text(etiqueta),
                                onSelected: (_) =>
                                    setState(() => _filtro = estado),
                              ),
                          ],
                        ),
                      ),
                      if (_errorCatalogo case final String error)
                        _ActividadAviso(texto: error),
                      if (admin && widget.borradores != null)
                        _listaBorradores(),
                      if (pendientes > 0)
                        Align(
                          alignment: Alignment.centerLeft,
                          child: AgroVidaBadge(
                            label: pendientes == 1
                                ? '1 cambio pendiente de sincronizar'
                                : '$pendientes cambios pendientes de sincronizar',
                            icon: Icons.cloud_upload_outlined,
                            tone: AgroVidaBadgeTone.warning,
                          ),
                        ),
                      if (aviso != null && snapshot.hasData)
                        _ActividadAviso(texto: aviso, onRetry: _actualizar),
                      if (snapshot.connectionState == ConnectionState.waiting)
                        const LinearProgressIndicator()
                      else if (snapshot.hasError)
                        _ActividadAviso(
                          texto: switch (snapshot.error) {
                            ActividadConsultaException(:final message) =>
                              message,
                            _ => 'No se pudieron consultar las actividades.',
                          },
                          onRetry: _actualizar,
                        )
                      else if (visibles.isEmpty)
                        _ActividadAviso(
                          texto: _filtro != null
                              ? 'No hay actividades con este estado.'
                              : admin
                              ? 'Todavía no hay actividades registradas.'
                              : 'Todavía no tienes actividades asignadas.',
                        ),
                    ],
                  );
                },
              );
            },
          ),
        ),
      ),
      floatingActionButton:
          admin && (parcela == null || parcela.parcelaPublicId.isNotEmpty)
          ? FloatingActionButton.extended(
              onPressed: _abriendoFormulario ? null : _crearActividad,
              icon: const Icon(Icons.add_rounded),
              label: Text(
                _abriendoFormulario ? 'Cargando…' : 'Nueva actividad',
              ),
            )
          : null,
    );
  }

  Future<void> _verDetalle(ActividadRemota actividad) async {
    final resultado = await Navigator.of(context).push<ActividadApiResult>(
      MaterialPageRoute(
        builder: (_) => _ActividadDetallePage(
          actividad: actividad,
          usuario: widget.usuario,
          repository: widget.repository,
        ),
      ),
    );
    if (!mounted || resultado == null) return;
    _mostrarConfirmacion(resultado.message);
    if (_offline == null) await _actualizar();
  }

  void _mostrarConfirmacion(String mensaje) => ScaffoldMessenger.of(
    context,
  ).showSnackBar(SnackBar(content: Text(mensaje)));
}

class _ActividadListaCard extends StatelessWidget {
  const _ActividadListaCard({
    super.key,
    required this.actividad,
    required this.onTap,
    required this.pendiente,
    this.error,
  });

  final ActividadRemota actividad;
  final VoidCallback onTap;
  final bool pendiente;
  final String? error;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final fecha = actividad.fechaProgramada;
    return Card(
      margin: const EdgeInsets.only(top: 12),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            spacing: 8,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  _ActividadEstado(estado: actividad.estado),
                  _PrioridadActividad(prioridad: actividad.prioridad),
                ],
              ),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      actividad.titulo,
                      style: theme.textTheme.titleMedium,
                    ),
                  ),
                  const Icon(Icons.chevron_right_rounded),
                ],
              ),
              Text(
                [
                  actividad.parcelaNombre,
                  actividad.cicloNombre,
                  nombreTipoActividad(actividad.tipo),
                ].where((dato) => dato.isNotEmpty).join(' · '),
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              if (actividad.responsableNombre.isNotEmpty)
                Text(
                  actividad.responsableNombre,
                  style: theme.textTheme.bodySmall,
                ),
              if (fecha != null)
                Text(
                  AgroVidaFormat.fechaYHora(fecha),
                  style: theme.textTheme.labelMedium,
                ),
              if (error case final mensaje?)
                Text(mensaje, style: TextStyle(color: theme.colorScheme.error))
              else if (pendiente)
                const AgroVidaBadge(
                  label: 'Pendiente de sincronizar',
                  tone: AgroVidaBadgeTone.warning,
                  icon: Icons.cloud_upload_outlined,
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PrioridadActividad extends StatelessWidget {
  const _PrioridadActividad({required this.prioridad});

  final PrioridadActividad prioridad;

  @override
  Widget build(BuildContext context) => AgroVidaBadge(
    label: 'Prioridad ${prioridad.label.toLowerCase()}',
    icon: Icons.flag_outlined,
    tone: switch (prioridad) {
      PrioridadActividad.alta ||
      PrioridadActividad.critica => AgroVidaBadgeTone.error,
      PrioridadActividad.media => AgroVidaBadgeTone.warning,
      PrioridadActividad.baja => AgroVidaBadgeTone.neutral,
    },
  );
}

class _ActividadAviso extends StatelessWidget {
  const _ActividadAviso({required this.texto, this.onRetry});

  final String texto;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(18),
      child: Column(
        children: [
          Text(texto, textAlign: TextAlign.center),
          if (onRetry != null)
            TextButton(onPressed: onRetry, child: const Text('Reintentar')),
        ],
      ),
    ),
  );
}
