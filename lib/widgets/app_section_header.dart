import 'package:flutter/material.dart';

import '../data/auth_repository.dart';
import '../theme/agrovida_theme.dart';
import 'agrovida_badge.dart';

class AgroVidaWorkspaceStatus extends InheritedWidget {
  const AgroVidaWorkspaceStatus({
    super.key,
    required this.pendientes,
    required this.onOpenOffline,
    required super.child,
  });

  final int pendientes;
  final VoidCallback onOpenOffline;

  static AgroVidaWorkspaceStatus? of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<AgroVidaWorkspaceStatus>();

  @override
  bool updateShouldNotify(AgroVidaWorkspaceStatus oldWidget) =>
      pendientes != oldWidget.pendientes ||
      onOpenOffline != oldWidget.onOpenOffline;
}

class AgroVidaPendingButton extends StatelessWidget {
  const AgroVidaPendingButton({super.key});

  @override
  Widget build(BuildContext context) {
    final status = AgroVidaWorkspaceStatus.of(context);
    if (status == null || status.pendientes == 0) {
      return const SizedBox.shrink();
    }
    final label = '${status.pendientes} pendientes';
    return TextButton(
      onPressed: status.onOpenOffline,
      style: TextButton.styleFrom(
        padding: const EdgeInsets.symmetric(horizontal: 4),
      ),
      child: Tooltip(
        message: label,
        child: AgroVidaBadge(
          label:
              MediaQuery.sizeOf(context).width < 360 ||
                  MediaQuery.textScalerOf(context).scale(12) > 16
              ? status.pendientes.toString()
              : label,
          icon: Icons.cloud_upload_outlined,
          tone: AgroVidaBadgeTone.warning,
        ),
      ),
    );
  }
}

class AppSectionHeader extends StatelessWidget {
  const AppSectionHeader({
    super.key,
    required this.title,
    required this.user,
    required this.onOpenAccount,
    this.accountTooltip = 'Abrir mi cuenta',
  });

  final String title;
  final AuthenticatedUser user;
  final VoidCallback onOpenAccount;
  final String accountTooltip;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      constraints: const BoxConstraints(minHeight: 56),
      padding: const EdgeInsets.symmetric(horizontal: AgroVidaTheme.pageMargin),
      decoration: BoxDecoration(
        color: colors.surface,
        border: Border(bottom: BorderSide(color: colors.outlineVariant)),
      ),
      child: Row(
        children: [
          Image.asset(
            'assets/branding/agrovida_logo.png',
            width: 36,
            height: 36,
            filterQuality: FilterQuality.high,
            semanticLabel: 'Logo de AgroVida',
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.titleLarge,
            ),
          ),
          const AgroVidaPendingButton(),
          Tooltip(
            message: accountTooltip,
            child: Semantics(
              button: true,
              label: 'Abrir mi cuenta de ${user.displayName}',
              child: IconButton(
                onPressed: onOpenAccount,
                padding: const EdgeInsets.all(5),
                icon: CircleAvatar(
                  radius: 17,
                  backgroundColor: colors.primaryContainer,
                  foregroundColor: colors.onPrimaryContainer,
                  child: Text(
                    user.initials,
                    style: Theme.of(context).textTheme.labelMedium,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
