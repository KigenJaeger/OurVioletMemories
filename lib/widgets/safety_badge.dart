import 'package:material_ui/material_ui.dart';

import '../models/memory_entry.dart';
import '../theme/monet_theme.dart';
import 'monet_card.dart';

/// 防护状态色板。
class SafetyVisuals {
  const SafetyVisuals(this.color, this.icon);

  final Color color;
  final IconData icon;

  static SafetyVisuals of(MonetPalette palette, SafetyTag tag) {
    switch (tag) {
      case SafetyTag.none:
        return SafetyVisuals(
          palette.muted,
          Icons.remove_circle_outline_rounded,
        );
      case SafetyTag.protected:
        return SafetyVisuals(palette.primary, Icons.shield_rounded);
      case SafetyTag.riskAlert:
        return SafetyVisuals(palette.danger, Icons.error_outline_rounded);
      case SafetyTag.verifiedSafe:
        return SafetyVisuals(palette.safe, Icons.verified_rounded);
    }
  }
}

/// 防护状态小徽标，`none` 时默认不渲染。
class SafetyBadge extends StatelessWidget {
  const SafetyBadge({
    super.key,
    required this.tag,
    this.showNone = false,
    this.fontSize = 11,
  });

  final SafetyTag tag;
  final bool showNone;
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    if (tag == SafetyTag.none && !showNone) return const SizedBox.shrink();
    final SafetyVisuals visual = SafetyVisuals.of(context.monet, tag);
    return MonetPill(
      label: tag.label,
      icon: visual.icon,
      color: visual.color,
      background: visual.color.withValues(alpha: 0.12),
      padding:
          EdgeInsets.symmetric(horizontal: fontSize, vertical: fontSize * 0.5),
      fontSize: fontSize,
    );
  }
}
