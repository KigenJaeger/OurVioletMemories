import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/monet_theme.dart';
import '../theme/spring.dart';

/// 带弹性缩放与轻触感反馈的可点击容器。
class PressableScale extends StatefulWidget {
  const PressableScale({
    super.key,
    required this.child,
    this.onTap,
    this.onLongPress,
    this.scale = 0.94,
    this.haptic = true,
    this.behavior = HitTestBehavior.opaque,
  });

  final Widget child;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final double scale;
  final bool haptic;
  final HitTestBehavior behavior;

  @override
  State<PressableScale> createState() => _PressableScaleState();
}

class _PressableScaleState extends State<PressableScale>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    lowerBound: 0.85,
    upperBound: 1,
    value: 1,
  );

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _down() {
    if (widget.onTap == null && widget.onLongPress == null) return;
    springSnappy.drive(_controller,
        from: _controller.value, to: 1 - (1 - widget.scale));
  }

  void _up() {
    if (widget.onTap == null && widget.onLongPress == null) return;
    springSoft.drive(_controller, from: _controller.value, to: 1);
  }

  void _handleTap() {
    if (widget.haptic) HapticFeedback.lightImpact();
    widget.onTap?.call();
  }

  void _handleLongPress() {
    if (widget.haptic) HapticFeedback.mediumImpact();
    widget.onLongPress?.call();
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: widget.behavior,
      onTapDown: (_) => _down(),
      onTapUp: (_) => _up(),
      onTapCancel: _up,
      onTap: widget.onTap != null ? _handleTap : null,
      onLongPress: widget.onLongPress != null ? _handleLongPress : null,
      child: ScaleTransition(scale: _controller, child: widget.child),
    );
  }
}

/// 圆形图标按钮（莫奈紫描边 / 选中态）。
class MonetIconButton extends StatelessWidget {
  const MonetIconButton({
    super.key,
    required this.icon,
    this.onPressed,
    this.tooltip,
    this.size = 44,
    this.iconSize = 18,
    this.active = false,
  });

  final IconData icon;
  final VoidCallback? onPressed;
  final String? tooltip;
  final double size;
  final double iconSize;
  final bool active;

  @override
  Widget build(BuildContext context) {
    final Widget button = PressableScale(
      scale: 0.9,
      onTap: onPressed,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOutCubic,
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: active ? context.monet.primary.withValues(alpha: 0.18) : context.monet.capsule,
        ),
        child: Icon(
          icon,
          size: iconSize,
          color: active ? context.monet.primary : context.monet.muted,
        ),
      ),
    );
    if (tooltip == null) return button;
    return Tooltip(message: tooltip!, child: button);
  }
}

