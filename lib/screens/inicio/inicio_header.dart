part of '../inicio_page.dart';

class _ProfessionalHeader extends StatelessWidget {
  const _ProfessionalHeader({required this.user, required this.onOpenAccount});

  final AuthenticatedUser user;
  final VoidCallback onOpenAccount;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final primary = colorScheme.primary;

    return Container(
      padding: const EdgeInsets.fromLTRB(20, 10, 16, 10),
      decoration: BoxDecoration(
        color: colorScheme.surface,
        border: Border(bottom: BorderSide(color: colorScheme.outlineVariant)),
      ),
      child: Row(
        children: [
          Image.asset(
            'assets/branding/agrovida_logo.png',
            width: 42,
            height: 42,
            filterQuality: FilterQuality.high,
            semanticLabel: 'Logo de AgroVida',
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'AgroVida',
                  style: TextStyle(
                    color: colorScheme.onSurface,
                    fontSize: 20,
                    height: 1,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.4,
                  ),
                ),
                SizedBox(height: 5),
                Text(
                  'Agricultura de precisión',
                  style: TextStyle(
                    color: colorScheme.onSurfaceVariant,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
          Tooltip(
            message: 'Sesión conectada',
            child: Semantics(
              button: true,
              label: 'Abrir mi cuenta de ${user.displayName}',
              child: InkWell(
                onTap: onOpenAccount,
                customBorder: const CircleBorder(),
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Container(
                      width: 42,
                      height: 42,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: primary,
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: colorScheme.primaryContainer,
                          width: 1.5,
                        ),
                      ),
                      child: Text(
                        user.initials,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 14,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                    const Positioned(
                      right: 0,
                      bottom: 1,
                      child: _ConnectedDot(),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ConnectedDot extends StatelessWidget {
  const _ConnectedDot();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 11,
      height: 11,
      decoration: BoxDecoration(
        color: const Color(0xFF80E3A5),
        shape: BoxShape.circle,
        border: Border.all(
          color: Theme.of(context).colorScheme.primary,
          width: 2,
        ),
      ),
    );
  }
}
