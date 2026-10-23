import 'package:flutter/material.dart';

import '../data/auth_repository.dart';
import '../state/terreno_store.dart';

class CuentaPage extends StatelessWidget {
  const CuentaPage({
    super.key,
    required this.user,
    required this.terrenoStore,
    required this.onOpenSection,
    required this.onLogout,
  });

  final AuthenticatedUser user;
  final TerrenoStore terrenoStore;
  final ValueChanged<int> onOpenSection;
  final Future<void> Function() onLogout;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        title: const Text('Mi cuenta'),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Divider(
            height: 1,
            color: Theme.of(context).colorScheme.outlineVariant,
          ),
        ),
      ),
      body: SafeArea(
        top: false,
        bottom: false,
        child: AnimatedBuilder(
          animation: terrenoStore,
          builder: (context, _) => ListView(
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 28),
            children: [
              _ProfileCard(user: user),
              const SizedBox(height: 14),
              _AccountDetailsCard(
                store: terrenoStore,
                onOpenTerrains: () => _openSection(context, 1),
                onChangePassword: () => _showPasswordNotice(context),
              ),
              const SizedBox(height: 14),
              Text(
                'Solo usted puede ver los terrenos y diagnósticos asociados a su cuenta.',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 16),
              OutlinedButton.icon(
                onPressed: () => _confirmLogout(context),
                style: OutlinedButton.styleFrom(
                  foregroundColor: Theme.of(context).colorScheme.error,
                  side: BorderSide(color: Theme.of(context).colorScheme.error),
                ),
                icon: const Icon(Icons.logout_rounded),
                label: const Text('Cerrar sesión'),
              ),
            ],
          ),
        ),
      ),
      bottomNavigationBar: _AccountNavigationBar(
        onDestinationSelected: (index) => _openSection(context, index),
      ),
    );
  }

  void _openSection(BuildContext context, int index) {
    Navigator.of(context).pop();
    onOpenSection(index);
  }

  void _showPasswordNotice(BuildContext context) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        const SnackBar(
          content: Text(
            'El cambio de contraseña estará disponible cuando el servicio de seguridad esté habilitado.',
          ),
        ),
      );
  }

  Future<void> _confirmLogout(BuildContext context) async {
    final shouldLogout = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        icon: const Icon(Icons.logout_rounded),
        title: const Text('Cerrar sesión'),
        content: Text('¿Deseas cerrar la sesión de ${user.displayName}?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Cerrar sesión'),
          ),
        ],
      ),
    );

    if (shouldLogout != true || !context.mounted) return;
    final logout = onLogout;
    Navigator.of(context).pop();
    await logout();
  }
}

class _ProfileCard extends StatelessWidget {
  const _ProfileCard({required this.user});

  final AuthenticatedUser user;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: colors.outlineVariant),
      ),
      child: Row(
        children: [
          CircleAvatar(
            radius: 27,
            backgroundColor: colors.primary,
            foregroundColor: colors.onPrimary,
            child: Text(
              user.initials,
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  user.displayName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                if (user.accountIdentifier.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    user.accountIdentifier,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                ],
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: colors.secondaryContainer,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.verified_user_outlined,
                        color: colors.secondary,
                        size: 14,
                      ),
                      const SizedBox(width: 5),
                      Text(
                        'Sesión activa',
                        style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          color: colors.secondary,
                          fontWeight: FontWeight.w800,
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
    );
  }
}

class _AccountDetailsCard extends StatelessWidget {
  const _AccountDetailsCard({
    required this.store,
    required this.onOpenTerrains,
    required this.onChangePassword,
  });

  final TerrenoStore store;
  final VoidCallback onOpenTerrains;
  final VoidCallback onChangePassword;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: colors.outlineVariant),
      ),
      child: Column(
        children: [
          _AccountRow(
            icon: store.sincronizando
                ? Icons.sync_rounded
                : Icons.sync_outlined,
            title: 'Última sincronización',
            trailingText: _syncLabel(store),
          ),
          Divider(height: 1, color: colors.outlineVariant),
          _AccountRow(
            icon: Icons.layers_outlined,
            title: 'Mis terrenos',
            trailingText: '${store.terrenos.length}',
            onTap: onOpenTerrains,
          ),
          Divider(height: 1, color: colors.outlineVariant),
          _AccountRow(
            icon: Icons.shield_outlined,
            title: 'Cambiar contraseña',
            showChevron: true,
            onTap: onChangePassword,
          ),
        ],
      ),
    );
  }

  String _syncLabel(TerrenoStore store) {
    if (store.sincronizando) return 'Ahora';
    final syncedAt = store.lastSyncedAt;
    if (syncedAt == null) {
      return store.syncMessage == null ? 'Pendiente' : 'Sin conexión';
    }

    final difference = DateTime.now().difference(syncedAt);
    if (difference.inMinutes < 1) return 'Ahora';
    if (difference.inMinutes < 60) return 'Hace ${difference.inMinutes} min';
    if (difference.inHours < 24) return 'Hace ${difference.inHours} h';
    return 'Hace ${difference.inDays} d';
  }
}

class _AccountRow extends StatelessWidget {
  const _AccountRow({
    required this.icon,
    required this.title,
    this.trailingText,
    this.showChevron = false,
    this.onTap,
  });

  final IconData icon;
  final String title;
  final String? trailingText;
  final bool showChevron;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
        child: Row(
          children: [
            Icon(icon, color: colors.primary, size: 21),
            const SizedBox(width: 13),
            Expanded(
              child: Text(
                title,
                style: Theme.of(
                  context,
                ).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w800),
              ),
            ),
            if (trailingText != null)
              Text(
                trailingText!,
                style: Theme.of(
                  context,
                ).textTheme.bodySmall?.copyWith(color: colors.onSurfaceVariant),
              ),
            if (showChevron)
              Icon(Icons.chevron_right_rounded, color: colors.onSurfaceVariant),
          ],
        ),
      ),
    );
  }
}

class _AccountNavigationBar extends StatelessWidget {
  const _AccountNavigationBar({required this.onDestinationSelected});

  final ValueChanged<int> onDestinationSelected;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    const destinations = [
      (Icons.home_outlined, 'Inicio'),
      (Icons.layers_outlined, 'Terrenos'),
      (Icons.map_outlined, 'Mapa'),
      (Icons.document_scanner_outlined, 'Diagnóstico'),
    ];

    return SafeArea(
      top: false,
      child: Container(
        height: 70,
        decoration: BoxDecoration(
          color: colors.surface,
          border: Border(top: BorderSide(color: colors.outlineVariant)),
        ),
        child: Row(
          children: [
            for (var index = 0; index < destinations.length; index++)
              Expanded(
                child: InkWell(
                  onTap: () => onDestinationSelected(index),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        destinations[index].$1,
                        color: colors.onSurfaceVariant,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        destinations[index].$2,
                        style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          color: colors.onSurfaceVariant,
                          fontSize: 11,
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
}
