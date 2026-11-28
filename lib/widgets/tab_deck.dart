import 'package:material_ui/material_ui.dart';

import '../theme/monet_theme.dart';
import '../theme/motion.dart';

/// 三个 Tab 的横向切换容器。
///
/// 用 `PageView` + 永不响应用户手势，配合弹簧曲线做 [animateToPage]，
/// 既有 iOS 式的横向滑动，又能保留每个页面的滚动位置与状态。
class TabDeck extends StatelessWidget {
  const TabDeck({
    super.key,
    required this.controller,
    required this.index,
    required this.children,
  });

  final PageController controller;
  final int index;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return PageView(
      controller: controller,
      physics: const NeverScrollableScrollPhysics(),
      allowImplicitScrolling: true,
      children: <Widget>[
        for (final Widget child in children) _KeepAlivePage(child: child),
      ],
    );
  }
}

/// PageView 默认会销毁离屏页面；包一层 keep-alive，防止切 Tab 丢滚动位置。
class _KeepAlivePage extends StatefulWidget {
  const _KeepAlivePage({required this.child});

  final Widget child;

  @override
  State<_KeepAlivePage> createState() => _KeepAlivePageState();
}

class _KeepAlivePageState extends State<_KeepAlivePage>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return widget.child;
  }
}

/// 淡入 + 轻微上浮 + 弹簧缩放，用于切换 Tab 或页面内容出现。
class SpringFade extends StatelessWidget {
  const SpringFade({
    super.key,
    required this.child,
    this.duration = MonetMotion.tab,
    this.beginOffset = const Offset(0, 0.012),
    this.beginScale = 0.985,
  });

  final Widget child;
  final Duration duration;
  final Offset beginOffset;
  final double beginScale;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0, end: 1),
      duration: duration,
      curve: MonetMotion.standard,
      builder: (BuildContext context, double t, Widget? child) {
        return Opacity(
          opacity: t.clamp(0, 1),
          child: Transform.translate(
            offset: Offset(
              beginOffset.dx * (1 - t) * 40,
              beginOffset.dy * (1 - t) * 400,
            ),
            child: Transform.scale(
              scale: beginScale + (1 - beginScale) * t,
              child: child,
            ),
          ),
        );
      },
      child: child,
    );
  }
}

/// 数字滚动：从小到大弹到目标值，用于相恋天数与统计。
class CountUp extends StatelessWidget {
  const CountUp({
    super.key,
    required this.value,
    required this.style,
    this.duration = const Duration(milliseconds: 650),
    this.suffix = '',
  });

  final int value;
  final TextStyle style;
  final Duration duration;
  final String suffix;

  @override
  Widget build(BuildContext context) {
    final bool reduceMotion =
        MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    final double target = value < 0 ? 0 : value.toDouble();
    if (reduceMotion) {
      return Text('${_group(target.round())}$suffix', style: style);
    }
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0, end: target),
      duration: duration,
      curve: Curves.easeOutCubic,
      builder: (BuildContext context, double v, _) {
        final int shown = v.isNaN ? 0 : v.clamp(0, target).round();
        return Text('${_group(shown)}$suffix', style: style);
      },
    );
  }

  static String _group(int n) {
    final String raw = n.toString();
    if (n < 1000) return raw;
    final StringBuffer buffer = StringBuffer();
    for (int i = 0; i < raw.length; i++) {
      if (i > 0 && (raw.length - i) % 3 == 0) buffer.write(',');
      buffer.write(raw[i]);
    }
    return buffer.toString();
  }
}

/// 呼吸光晕：选中态的 Continuous 微动效，让界面不死板。
class BreathingGlow extends StatefulWidget {
  const BreathingGlow({
    super.key,
    required this.child,
    required this.color,
    this.radius = 18,
    this.intensity = 0.30,
  });

  final Widget child;
  final Color color;
  final double radius;
  final double intensity;

  @override
  State<BreathingGlow> createState() => _BreathingGlowState();
}

class _BreathingGlowState extends State<BreathingGlow>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2400),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (BuildContext context, Widget? child) {
        final double t = Curves.easeInOut.transform(_controller.value);
        return DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(widget.radius),
            boxShadow: <BoxShadow>[
              BoxShadow(
                color: widget.color.withValues(
                  alpha: widget.intensity * (0.45 + 0.55 * t),
                ),
                blurRadius: 16 + 10 * t,
                spreadRadius: -4 + 2 * t,
              ),
            ],
          ),
          child: child,
        );
      },
      child: widget.child,
    );
  }
}

/// 一个极细的顶部渐变分隔（用于滚动时柔和收边）。
class SoftDivider extends StatelessWidget {
  const SoftDivider({super.key, this.height = 1});

  final double height;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: height,
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: <Color>[
            Color(0x00C4A7FF),
            Color(0x33C4A7FF),
            Color(0x00C4A7FF),
          ],
        ),
      ),
    );
  }
}

/// 统一的骨架占位（颜色比画布略亮，带呼吸）。
class SkeletonBar extends StatefulWidget {
  const SkeletonBar({
    super.key,
    required this.width,
    this.height = 12,
    this.radius = 6,
  });

  final double width;
  final double height;
  final double radius;

  @override
  State<SkeletonBar> createState() => _SkeletonBarState();
}

class _SkeletonBarState extends State<SkeletonBar>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1400),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (BuildContext context, _) {
        final double t = Curves.easeInOut.transform(_controller.value);
        return Container(
          width: widget.width,
          height: widget.height,
          decoration: BoxDecoration(
            color: Color.lerp(context.monet.card, context.monet.capsule, t),
            borderRadius: BorderRadius.circular(widget.radius),
          ),
        );
      },
    );
  }
}

