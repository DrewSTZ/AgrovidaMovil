import 'package:flutter/material.dart';

import '../data/auth_repository.dart';
import '../models/terreno.dart';
import '../state/terreno_store.dart';
import 'cuenta_page.dart';

part 'inicio/inicio_header.dart';
part 'inicio/inicio_overview.dart';
part 'inicio/inicio_tracking.dart';
part 'inicio/inicio_transition.dart';

class InicioPage extends StatefulWidget {
  const InicioPage({
    super.key,
    required this.terrenoStore,
    required this.onOpenSection,
    required this.authenticatedUser,
    required this.onLogout,
  });

  final TerrenoStore terrenoStore;
  final ValueChanged<int> onOpenSection;
  final AuthenticatedUser authenticatedUser;
  final Future<void> Function() onLogout;

  @override
  State<InicioPage> createState() => _InicioPageState();
}

class _InicioPageState extends State<InicioPage>
    with SingleTickerProviderStateMixin {
  late final AnimationController _entranceController;

  @override
  void initState() {
    super.initState();
    _entranceController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 760),
    )..forward();
  }

  @override
  void dispose() {
    _entranceController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return SafeArea(
      bottom: false,
      child: ColoredBox(
        color: colorScheme.surface,
        child: ListView(
          padding: const EdgeInsets.only(bottom: 28),
          children: [
            _EntranceTransition(
              animation: CurvedAnimation(
                parent: _entranceController,
                curve: const Interval(0, 0.55, curve: Curves.easeOutCubic),
              ),
              verticalOffset: 10,
              child: _ProfessionalHeader(
                user: widget.authenticatedUser,
                onOpenAccount: _openAccount,
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 22, 20, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _EntranceTransition(
                    animation: CurvedAnimation(
                      parent: _entranceController,
                      curve: const Interval(
                        0.12,
                        0.58,
                        curve: Curves.easeOutCubic,
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _formattedDate(DateTime.now()).toUpperCase(),
                          style: Theme.of(context).textTheme.labelSmall
                              ?.copyWith(
                                color: colorScheme.primary,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 0.7,
                              ),
                        ),
                        const SizedBox(height: 7),
                        Text(
                          'Buenos días,\n${_firstName(widget.authenticatedUser.displayName)}',
                          style: Theme.of(context).textTheme.headlineSmall
                              ?.copyWith(
                                fontWeight: FontWeight.w800,
                                letterSpacing: -0.4,
                              ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Resumen de tu campo',
                          style: Theme.of(context).textTheme.bodyMedium
                              ?.copyWith(
                                color: colorScheme.onSurfaceVariant,
                                fontWeight: FontWeight.w700,
                              ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  _EntranceTransition(
                    animation: CurvedAnimation(
                      parent: _entranceController,
                      curve: const Interval(
                        0.22,
                        0.68,
                        curve: Curves.easeOutCubic,
                      ),
                    ),
                    child: AnimatedBuilder(
                      animation: widget.terrenoStore,
                      builder: (context, _) =>
                          _FieldOverviewCard(store: widget.terrenoStore),
                    ),
                  ),
                  const SizedBox(height: 22),
                  _EntranceTransition(
                    animation: CurvedAnimation(
                      parent: _entranceController,
                      curve: const Interval(
                        0.32,
                        0.78,
                        curve: Curves.easeOutCubic,
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const _SectionTitle(title: 'Seguimiento'),
                        const SizedBox(height: 10),
                        AnimatedBuilder(
                          animation: widget.terrenoStore,
                          builder: (context, _) {
                            final latestTerrain = _latestTerrain(
                              widget.terrenoStore.terrenos,
                            );

                            return Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(
                                  child: _TrackingCard(
                                    icon: Icons.document_scanner_outlined,
                                    eyebrow: 'Diagnóstico local',
                                    title: 'Listo para analizar una hoja',
                                    warmAccent: true,
                                    onTap: () => widget.onOpenSection(3),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: _TrackingCard(
                                    icon: Icons.landscape_outlined,
                                    eyebrow: 'Terreno reciente',
                                    title:
                                        latestTerrain?.nombre ??
                                        'Aún no hay terrenos',
                                    onTap: () => widget.onOpenSection(1),
                                  ),
                                ),
                              ],
                            );
                          },
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 22),
                  _EntranceTransition(
                    animation: CurvedAnimation(
                      parent: _entranceController,
                      curve: const Interval(
                        0.44,
                        0.9,
                        curve: Curves.easeOutCubic,
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const _SectionTitle(title: 'Actividad reciente'),
                        const SizedBox(height: 6),
                        AnimatedBuilder(
                          animation: widget.terrenoStore,
                          builder: (context, _) => _RecentActivity(
                            store: widget.terrenoStore,
                            onOpenTerrains: () => widget.onOpenSection(1),
                            onOpenMap: () => widget.onOpenSection(2),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _openAccount() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (context) => CuentaPage(
          user: widget.authenticatedUser,
          terrenoStore: widget.terrenoStore,
          onOpenSection: widget.onOpenSection,
          onLogout: widget.onLogout,
        ),
      ),
    );
  }
}
