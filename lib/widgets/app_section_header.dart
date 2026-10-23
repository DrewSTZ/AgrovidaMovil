import 'package:flutter/material.dart';

import '../data/auth_repository.dart';

class AppSectionHeader extends StatelessWidget {
  const AppSectionHeader({
    super.key,
    required this.title,
    required this.user,
    required this.onOpenAccount,
  });

  final String title;
  final AuthenticatedUser user;
  final VoidCallback onOpenAccount;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      height: 64,
      padding: const EdgeInsets.symmetric(horizontal: 20),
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
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.25,
              ),
            ),
          ),
          Tooltip(
            message: 'Abrir mi cuenta',
            child: Semantics(
              button: true,
              label: 'Abrir mi cuenta de ${user.displayName}',
              child: InkWell(
                onTap: onOpenAccount,
                customBorder: const CircleBorder(),
                child: Container(
                  width: 38,
                  height: 38,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: colors.primary,
                    shape: BoxShape.circle,
                  ),
                  child: Text(
                    user.initials,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 13,
                      fontWeight: FontWeight.w900,
                    ),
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
