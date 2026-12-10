import 'package:flutter/material.dart';

import '../theme/agrovida_motion.dart';
import '../theme/agrovida_theme.dart';

enum AgroVidaBadgeTone { brand, success, warning, neutral, error }

class AgroVidaBadge extends StatelessWidget {
  const AgroVidaBadge({
    super.key,
    required this.label,
    this.icon,
    this.tone = AgroVidaBadgeTone.brand,
  });

  final String label;
  final IconData? icon;
  final AgroVidaBadgeTone tone;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final (foreground, background) = switch (tone) {
      AgroVidaBadgeTone.brand => (
        theme.colorScheme.onPrimaryContainer,
        theme.colorScheme.primaryContainer,
      ),
      AgroVidaBadgeTone.success => (
        AgroVidaColors.success,
        AgroVidaColors.successBackground,
      ),
      AgroVidaBadgeTone.warning => (
        AgroVidaColors.warning,
        AgroVidaColors.warningBackground,
      ),
      AgroVidaBadgeTone.neutral => (
        AgroVidaColors.offline,
        AgroVidaColors.offlineBackground,
      ),
      AgroVidaBadgeTone.error => (
        theme.colorScheme.onErrorContainer,
        theme.colorScheme.errorContainer,
      ),
    };
    return AnimatedContainer(
      duration: AgroVidaMotion.duration(context, AgroVidaMotion.state),
      curve: Curves.easeOut,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: ShapeDecoration(
        color: background,
        shape: const StadiumBorder(),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 14, color: foreground),
            const SizedBox(width: 5),
          ],
          Flexible(
            child: Text(
              label,
              style: theme.textTheme.labelSmall?.copyWith(color: foreground),
            ),
          ),
        ],
      ),
    );
  }
}
