import 'package:material_ui/material_ui.dart';

import '../theme/motion.dart';

/// 逐个弹出的弹簧入场动画（带错峰延迟），用于卡片列表。
///
/// 用 [springEnter]（阻尼弹簧）代替 elasticOut：
/// 卡片只会有一次很轻微的上浮过冲，滚动长列表时不会显得"抖动"。
class SpringIn extends StatefulWidget {
  final int index;
  final Widget child;

  /// 每项之间的错峰延迟。
  final int staggerMs;

  /// 最多错峰到第几项（防止长列表末尾等太久）。
  final int maxStaggerIndex;

  const SpringIn({
    super.key,
    required this.index,
    required this.child,
    this.staggerMs = 55,
    this.maxStaggerIndex = 8,
  });

  @override
  State<SpringIn> createState() => _SpringInState();
}

class _SpringInState extends State<SpringIn>
    with SingleTickerProviderStateMixin {
  /// 弹簧本体时长（不含错峰延迟）。
  static const int _springMs = 620;

  late final int _delayMs =
      widget.index.clamp(0, widget.maxStaggerIndex) * widget.staggerMs;
  late final int _totalMs = _springMs + _delayMs;
  late final double _start = _delayMs / _totalMs;

  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: Duration(milliseconds: _totalMs),
  );

  late final Animation<double> _spring = CurvedAnimation(
    parent: _controller,
    // 用 Interval 把错峰延迟编码进曲线，而不是 Future.delayed：
    // 这样不需要 Timer，测试里 pumpAndSettle 能一次性跑完，
    // 也不会在页面提前销毁时留下未完成的回调。
    curve: Interval(_start, 1, curve: springEnter),
  );

  late final Animation<double> _fade = CurvedAnimation(
    parent: _controller,
    curve: Interval(
      _start,
      _start + (1 - _start) * 0.55,
      curve: Curves.easeOut,
    ),
  );

  @override
  void initState() {
    super.initState();
    _controller.forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.maybeOf(context)?.disableAnimations ?? false) {
      return widget.child;
    }
    return AnimatedBuilder(
      animation: _spring,
      builder: (BuildContext context, Widget? child) {
        final double t = _spring.value;
        return Opacity(
          opacity: _fade.value.clamp(0, 1),
          child: Transform.translate(
            offset: Offset(0, 14 * (1 - t)),
            child: Transform.scale(
              // 从 0.97 弹到 1，过冲会略微超过 1。
              scale: 0.97 + 0.03 * t,
              child: child,
            ),
          ),
        );
      },
      child: widget.child,
    );
  }
}
