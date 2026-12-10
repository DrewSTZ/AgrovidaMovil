import 'package:flutter/material.dart';

import '../data/auth_repository.dart';
import '../models/actividad.dart';
import '../models/actividad_remota.dart';
import '../models/terreno.dart';
import '../state/actividades_offline.dart';
import '../state/diagnosticos_offline.dart';
import '../state/terreno_store.dart';
import '../theme/agrovida_format.dart';
import '../theme/agrovida_motion.dart';
import '../widgets/agrovida_badge.dart';
import '../widgets/app_section_header.dart';
import '../widgets/parcel_shape_thumbnail.dart';
import 'cuenta_page.dart';

part 'inicio/inicio_overview.dart';
part 'inicio/inicio_tracking.dart';

class InicioPage extends StatelessWidget {
  const InicioPage({
    super.key,
    required this.terrenoStore,
    required this.onOpenSection,
    required this.authenticatedUser,
    required this.onLogout,
    this.actividades,
    this.diagnosticos,
    this.onOpenActivities,
    this.onOpenAccount,
  });

  final TerrenoStore terrenoStore;
  final ValueChanged<int> onOpenSection;
  final AuthenticatedUser authenticatedUser;
  final Future<void> Function() onLogout;
  final ActividadesOffline? actividades;
  final DiagnosticosOffline? diagnosticos;
  final VoidCallback? onOpenActivities;
  final VoidCallback? onOpenAccount;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final abrirActividades = onOpenActivities;
    return Column(
      children: [
        AppSectionHeader(
          title: 'AgroVida',
          accountTooltip: 'Sesión conectada',
          user: authenticatedUser,
          onOpenAccount: onOpenAccount ?? () => _openAccount(context),
        ),
        Expanded(
          child: ListenableBuilder(
            listenable: Listenable.merge([
              terrenoStore,
              actividades,
              diagnosticos,
            ]),
            builder: (context, _) {
              final terrenos = terrenoStore.terrenos.toList()
                ..sort((a, b) => b.creadoEn.compareTo(a.creadoEn));
              final actividadesGuardadas =
                  actividades?.guardadas ?? const <ActividadRemota>[];
              final enProceso = actividadesGuardadas.where(
                (item) => item.estado == EstadoActividad.enProceso,
              );
              final actividad =
                  enProceso.firstOrNull ??
                  actividadesGuardadas
                      .where((item) => item.estado == EstadoActividad.asignada)
                      .firstOrNull;
              final areas = terrenos
                  .map((terreno) => terreno.areaHectareas)
                  .nonNulls;
              final area = areas.isEmpty ? null : areas.reduce((a, b) => a + b);
              return ListView(
                padding: const EdgeInsets.fromLTRB(16, 20, 16, 32),
                children: [
                  AgroVidaEntrance(
                    child: _Saludo(
                      user: authenticatedUser,
                      finca: terrenos.firstOrNull?.fincaNombre,
                    ),
                  ),
                  const SizedBox(height: 16),
                  _FieldOverviewCard(
                    terrenos: terrenos.length,
                    area: area,
                    actividades: actividades?.tieneListadoGuardado == true
                        ? actividadesGuardadas.length
                        : null,
                    enProceso: enProceso.length,
                    diagnosticos: diagnosticos?.guardados.length,
                  ),
                  const SizedBox(height: 24),
                  const _SectionTitle(title: 'Seguimiento'),
                  const SizedBox(height: 10),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: 10,
                    children: [
                      if (abrirActividades != null)
                        Expanded(
                          child: _TrackingCard(
                            icon: Icons.assignment_outlined,
                            title: 'Actividades',
                            subtitle: authenticatedUser.puedeCrearActividades
                                ? 'Todas las parcelas'
                                : 'Mis actividades',
                            onTap: abrirActividades,
                          ),
                        ),
                      Expanded(
                        child: _TrackingCard(
                          icon: Icons.document_scanner_outlined,
                          title: 'Nuevo diagnóstico',
                          subtitle: 'Analizar una hoja',
                          primary: true,
                          onTap: () => onOpenSection(3),
                        ),
                      ),
                    ],
                  ),
                  if (actividad != null && abrirActividades != null) ...[
                    const SizedBox(height: 24),
                    _SectionTitle(
                      title: 'Actividades del campo',
                      action: abrirActividades,
                    ),
                    const SizedBox(height: 8),
                    _ActividadReciente(
                      actividad: actividad,
                      onTap: abrirActividades,
                    ),
                  ],
                  const SizedBox(height: 24),
                  _SectionTitle(
                    title: 'Terrenos recientes',
                    action: () => onOpenSection(1),
                  ),
                  const SizedBox(height: 8),
                  if (terrenos.isEmpty)
                    Card(
                      child: ListTile(
                        leading: Icon(
                          Icons.landscape_outlined,
                          color: theme.colorScheme.primary,
                        ),
                        title: const Text('Aún no hay terrenos'),
                        trailing: const Icon(Icons.chevron_right_rounded),
                        onTap: () => onOpenSection(1),
                      ),
                    )
                  else
                    for (final terreno in terrenos.take(2))
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: _TerrenoReciente(
                          terreno: terreno,
                          onTap: () => onOpenSection(1),
                        ),
                      ),
                ],
              );
            },
          ),
        ),
      ],
    );
  }

  void _openAccount(BuildContext context) {
    Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => CuentaPage(
          user: authenticatedUser,
          terrenoStore: terrenoStore,
          onOpenSection: onOpenSection,
          onLogout: onLogout,
        ),
      ),
    );
  }
}
