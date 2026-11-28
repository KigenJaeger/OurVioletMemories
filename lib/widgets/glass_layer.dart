import 'dart:ui' show ImageFilter;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/monet_theme.dart';
import '../theme/motion.dart';

/// 高斯模糊层：**只允许**用在顶部滚动栏、底部悬浮 Dock、底部弹窗。
class GlassLayer extends StatelessWidget {
  const GlassLayer({
    super.key,
    required this.child,
    this.sigma = 18,
    this.color,
    this.borderRadius,
    this.border = false,
    this.padding,
  });

  final Widget child;
  final double sigma;
  final Color? color;
  final BorderRadius? borderRadius;
  final bool border;
  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) {
    final Widget content = Container(
      padding: padding,
      decoration: BoxDecoration(
        color: color ?? context.monet.glassTint,
        borderRadius: borderRadius,
        border: border
            ? Border.all(
                color: context.monet.glassBorder, width: context.monet.isDark ? 0.5 : 1)
            : null,
      ),
      child: child,
    );

    final Widget blurred = ClipRRect(
      borderRadius: borderRadius ?? BorderRadius.zero,
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: sigma, sigmaY: sigma),
        child: content,
      ),
    );
    return blurred;
  }
}

/// 底部悬浮毛玻璃胶囊 Dock。
class FloatingDock extends StatelessWidget {
  const FloatingDock({
    super.key,
    required this.index,
    required this.onSelect,
    required this.items,
  });

  final int index;
  final ValueChanged<int> onSelect;
  final List<DockItem> items;

  @override
  Widget build(BuildContext context) {
    final double bottom = MediaQuery.paddingOf(context).bottom;
    return Padding(
      padding: EdgeInsets.only(
          left: 16, right: 16, bottom: bottom > 0 ? bottom + 4 : 16),
      child: GlassLayer(
        sigma: 22,
        borderRadius: BorderRadius.circular(999),
        border: true,
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
        child: LayoutBuilder(
          builder: (BuildContext context, BoxConstraints constraints) {
            final double slot =
                constraints.maxWidth / (items.isEmpty ? 1 : items.length);
            return SizedBox(
              height: 44,
              child: Stack(
                children: <Widget>[
                  // 胶囊宽度与下方等宽 Tab 严格对齐。
                  if (items.isNotEmpty)
                    AnimatedPositioned(
                      duration: MonetMotion.base,
                      curve: MonetMotion.standard,
                      left: index * slot + 6,
                      top: 0,
                      width: slot - 12,
                      height: 44,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: context.monet.isDark
                              ? context.monet.primary.withValues(alpha: 0.14)
                              : context.monet.capsule,
                          borderRadius: BorderRadius.circular(999),
                        ),
                      ),
                    ),
                  Row(
                    children: <Widget>[
                      for (int i = 0; i < items.length; i++)
                        Expanded(
                          child: _DockTab(
                            item: items[i],
                            selected: index == i,
                            onTap: () {
                              HapticFeedback.lightImpact();
                              onSelect(i);
                            },
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

class DockItem {
  const DockItem(
      {required this.icon, required this.activeIcon, required this.label});

  final IconData icon;
  final IconData activeIcon;
  final String label;
}

class _DockTab extends StatelessWidget {
  const _DockTab(
      {required this.item, required this.selected, required this.onTap});

  final DockItem item;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: SizedBox(
        height: 44,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: <Widget>[
            AnimatedScale(
              scale: selected ? 1.08 : 1,
              duration: MonetMotion.base,
              curve: MonetMotion.standard,
              child: Icon(
                selected ? item.activeIcon : item.icon,
                size: 21,
                color: selected ? context.monet.primary : context.monet.muted,
              ),
            ),
            const SizedBox(height: 2),
            // 标签只用透明度 + 高度渐变，避免布局跳动。
            AnimatedSize(
              duration: MonetMotion.base,
              curve: MonetMotion.standard,
              child: AnimatedOpacity(
                duration: MonetMotion.micro,
                opacity: selected ? 1 : 0.75,
                child: Text(
                  item.label,
                  style: TextStyle(
                    fontSize: selected ? 10 : 9.5,
                    letterSpacing: 0.3,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                    color: selected ? context.monet.primary : context.monet.muted,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

