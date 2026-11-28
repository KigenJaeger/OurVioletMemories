import 'package:material_ui/material_ui.dart';

import '../theme/monet_theme.dart';
import '../theme/motion.dart';
import 'pressable.dart';

/// 极简莫奈卡片：无边框，纯靠色阶凸起。
///
/// `milestone == true` 时只在最左侧画一道 3px 的香槟金竖条微光，
/// 绝不做整圈金框。
class MonetCard extends StatelessWidget {
  const MonetCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(18),
    this.margin,
    this.radius = Monet.radius,
    this.milestone = false,
    this.color,
    this.onTap,
    this.onLongPress,
    this.glow = false,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final EdgeInsetsGeometry? margin;
  final double radius;
  final bool milestone;
  final Color? color;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final bool glow;

  @override
  Widget build(BuildContext context) {
    final BorderRadius borderRadius = BorderRadius.circular(radius);
    // 浅色主题：高透白玻璃 + 1px 半透明白亮边 + 紫调弥散投影（轻悬浮）；
    // 深色主题：无边框，仅靠色阶凸起。
    final Color surfaceColor =
        color ?? (milestone ? context.monet.milestoneCard : context.monet.card);
    final Widget clip = ClipRRect(
      borderRadius: borderRadius,
      child: Material(
        color: Colors.transparent,
        child: Ink(
          decoration: BoxDecoration(
            color: surfaceColor,
            borderRadius: borderRadius,
            border: context.monet.isDark
                ? null
                : Border.all(color: context.monet.cardBorder, width: 1),
          ),
          child: Stack(
            children: <Widget>[
              if (glow)
                Positioned(
                  top: -40,
                  right: -30,
                  child: Container(
                    width: 140,
                    height: 140,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: context.monet.primary.withValues(alpha: 0.06),
                    ),
                  ),
                ),
              // 点击水波 / 高亮。
              // 注意两点：
              // 1. 只有真正带手势时才铺这层，否则它会吞掉卡片内部
              //    TextField / 按钮的点击（编辑页文字曾因此完全无法输入）。
              // 2. 必须排在内容层**下方**，才不影响卡片内部可交互控件
              //    （例如右上角次数徽章 +1）。
              if (onTap != null || onLongPress != null)
                Positioned.fill(
                  child: Material(
                    color: Colors.transparent,
                    child: InkWell(
                      onTap: onTap,
                      onLongPress: onLongPress,
                      borderRadius: borderRadius,
                      splashColor: context.monet.primary.withValues(alpha: 0.07),
                      highlightColor: context.monet.primary.withValues(alpha: 0.04),
                    ),
                  ),
                ),
              Padding(
                padding: EdgeInsets.only(left: milestone ? 15 : 0),
                child: Padding(padding: padding, child: child),
              ),
              // 里程碑：3px 香槟金竖条 + 微光，从中间悄悄展开。
              if (milestone)
                Positioned(
                  left: 0,
                  top: 16,
                  bottom: 16,
                  child: TweenAnimationBuilder<double>(
                    tween: Tween<double>(begin: 0, end: 1),
                    duration: const Duration(milliseconds: 520),
                    curve: MonetMotion.standard,
                    builder: (BuildContext context, double t, _) => Container(
                      width: 3,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(999),
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: <Color>[
                            context.monet.tertiary.withValues(alpha: t),
                            context.monet.tertiary.withValues(alpha: 0.4 * t),
                          ],
                        ),
                        boxShadow: <BoxShadow>[
                          BoxShadow(
                            color: context.monet.tertiary.withValues(alpha: 0.45 * t),
                            blurRadius: 12,
                            spreadRadius: -1,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );

    final Widget surface = DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: borderRadius,
        boxShadow: context.monet.cardShadow,
      ),
      child: clip,
    );

    return Padding(
      padding: margin ?? EdgeInsets.zero,
      child: onTap == null && onLongPress == null
          ? surface
          : PressableScale(
              onTap: onTap,
              onLongPress: onLongPress,
              scale: 0.975,
              haptic: false,
              child: surface,
            ),
    );
  }
}

/// 二级胶囊：筛选标签、次数徽章、状态标签。
class MonetPill extends StatelessWidget {
  const MonetPill({
    super.key,
    required this.label,
    this.icon,
    this.selected = false,
    this.onTap,
    this.color,
    this.background,
    this.padding = const EdgeInsets.symmetric(horizontal: 13, vertical: 7),
    this.fontSize = 12,
    this.bold = false,
  });

  final String label;
  final IconData? icon;
  final bool selected;
  final VoidCallback? onTap;
  final Color? color;
  final Color? background;
  final EdgeInsetsGeometry padding;
  final double fontSize;
  final bool bold;

  @override
  Widget build(BuildContext context) {
    final Color fg = color ??
        (selected
            ? context.monet.primary
            : (context.monet.isDark ? context.monet.muted : context.monet.onCapsule));
    final Color bg = background ??
        (selected ? context.monet.primary.withValues(alpha: 0.16) : context.monet.capsule);
    final Widget content = AnimatedContainer(
      duration: MonetMotion.base,
      curve: MonetMotion.standard,
      padding: padding,
      decoration:
          BoxDecoration(color: bg, borderRadius: BorderRadius.circular(999)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          if (icon != null) ...<Widget>[
            Icon(icon, size: fontSize + 1, color: fg),
            const SizedBox(width: 4),
          ],
          Text(
            label,
            style: TextStyle(
              fontSize: fontSize,
              color: fg,
              fontWeight: bold || selected ? FontWeight.w700 : FontWeight.w500,
              letterSpacing: 0.2,
            ),
          ),
        ],
      ),
    );
    if (onTap == null) return content;
    return PressableScale(
      scale: 0.93,
      haptic: false,
      onTap: onTap,
      child: content,
    );
  }
}

/// 主按钮：通栏莫奈紫渐变。
class MonetPrimaryButton extends StatelessWidget {
  const MonetPrimaryButton({
    super.key,
    required this.label,
    this.icon,
    this.onPressed,
    this.busy = false,
    this.height = 48,
  });

  final String label;
  final IconData? icon;
  final VoidCallback? onPressed;
  final bool busy;
  final double height;

  @override
  Widget build(BuildContext context) {
    final bool enabled = onPressed != null && !busy;
    final Widget body = AnimatedContainer(
      duration: MonetMotion.base,
      curve: MonetMotion.standard,
      height: height,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        gradient: context.monet.primaryGradient,
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: context.monet.primary.withValues(alpha: 0.28),
            blurRadius: 20,
            spreadRadius: -8,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: <Widget>[
          if (busy)
            SizedBox(
              width: 15,
              height: 15,
              child: CircularProgressIndicator(
                strokeWidth: 1.8,
                valueColor: AlwaysStoppedAnimation<Color>(context.monet.onPrimary),
              ),
            )
          else if (icon != null)
            Icon(icon, size: 17, color: context.monet.onPrimary),
          if (busy || icon != null) const SizedBox(width: 8),
          AnimatedSwitcher(
            duration: MonetMotion.micro,
            child: Text(
              label,
              key: ValueKey<String>(label),
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w700,
                color: context.monet.onPrimary,
                letterSpacing: 0.2,
              ),
            ),
          ),
        ],
      ),
    );

    return AnimatedOpacity(
      duration: MonetMotion.micro,
      opacity: enabled ? 1 : 0.6,
      child: PressableScale(
        scale: 0.97,
        haptic: false,
        onTap: enabled ? onPressed : null,
        child: body,
      ),
    );
  }
}

/// 轻量行按钮（半透明胶囊）。
class MonetCapsuleButton extends StatelessWidget {
  const MonetCapsuleButton({
    super.key,
    required this.label,
    this.icon,
    this.onPressed,
    this.expand = true,
  });

  final String label;
  final IconData? icon;
  final VoidCallback? onPressed;
  final bool expand;

  @override
  Widget build(BuildContext context) {
    final Widget button = PressableScale(
      scale: 0.96,
      haptic: false,
      onTap: onPressed,
      child: Container(
        height: 42,
        alignment: Alignment.center,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        decoration: BoxDecoration(
          color: context.monet.capsule,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            if (icon != null) ...<Widget>[
              Icon(icon, size: 16, color: context.monet.primary),
              const SizedBox(width: 6),
            ],
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: context.monet.ink,
                ),
              ),
            ),
          ],
        ),
      ),
    );
    return expand ? Expanded(child: button) : button;
  }
}

