import 'package:flutter/physics.dart';
import 'package:flutter/widgets.dart';

import 'motion.dart';

/// 弹簧参数：刚度 / 阻尼 / 质量。用于按钮按压、卡片弹出等弹性反馈。
class SpringSimulator {
  final double stiffness;
  final double damping;
  final double mass;

  const SpringSimulator({
    this.stiffness = 210,
    this.damping = 18,
    this.mass = 1,
  });

  SpringDescription get description =>
      SpringDescription(stiffness: stiffness, damping: damping, mass: mass);

  SpringSimulation simulation({
    required double from,
    required double to,
    double velocity = 0,
  }) {
    return SpringSimulation(description, from, to, velocity);
  }

  /// 用弹簧驱动一个 AnimationController 从 from 弹到 to。
  void drive(
    AnimationController controller, {
    required double from,
    required double to,
    double velocity = 0,
  }) {
    controller
      ..stop()
      ..value = from;
    controller.animateWith(simulation(from: from, to: to, velocity: velocity));
  }
}

const SpringSimulator springSoft = SpringSimulator(stiffness: 180, damping: 16);
const SpringSimulator springSnappy =
    SpringSimulator(stiffness: 320, damping: 22);

/// 带弹性曲线的页面路由：横向推入 + 背景轻微缩放 + 渐变淡入。
///
/// 位移动画使用单调缓动，避免页面越过目标位置后再回弹。
Route<T> springRoute<T>(Widget page) {
  return PageRouteBuilder<T>(
    pageBuilder: (_, __, ___) => page,
    transitionDuration: MonetMotion.page,
    reverseTransitionDuration: const Duration(milliseconds: 300),
    transitionsBuilder: (
      BuildContext context,
      Animation<double> animation,
      Animation<double> secondary,
      Widget child,
    ) {
      final Animation<double> enter = CurvedAnimation(
        parent: animation,
        curve: Curves.easeOutCubic,
        reverseCurve: Curves.easeInCubic,
      );
      final Animation<double> fade = CurvedAnimation(
        parent: animation,
        curve: const Interval(0.0, 0.5, curve: Curves.easeOut),
      );
      // 新页面从右侧 6% 推入，旧页面同时向左后退并轻微缩小。
      final Animation<Offset> slideIn = Tween<Offset>(
        begin: const Offset(0.06, 0),
        end: Offset.zero,
      ).animate(enter);
      final Animation<double> pushBack = Tween<double>(
        begin: 1,
        end: 0.965,
      ).animate(CurvedAnimation(
        parent: secondary,
        curve: const Interval(0.0, 1.0, curve: Curves.easeOutCubic),
        reverseCurve: Curves.easeOutCubic,
      ));

      return SlideTransition(
        position: slideIn,
        child: FadeTransition(
          opacity: fade,
          child: ScaleTransition(scale: pushBack, child: child),
        ),
      );
    },
  );
}

/// 从底部弹起的路由（用于全屏详情），带背景模糊遮罩。
Route<T> sheetRoute<T>(
  Widget page, {
  Color barrierColor = const Color(0x667C4DFF),
}) {
  return PageRouteBuilder<T>(
    opaque: false,
    barrierColor: barrierColor,
    barrierDismissible: true,
    transitionDuration: MonetMotion.sheetIn,
    reverseTransitionDuration: MonetMotion.sheetOut,
    pageBuilder: (_, __, ___) => page,
    transitionsBuilder: (
      BuildContext context,
      Animation<double> animation,
      Animation<double> secondary,
      Widget child,
    ) {
      final Animation<double> curve = CurvedAnimation(
        parent: animation,
        curve: Curves.easeOutCubic,
        reverseCurve: Curves.easeInCubic,
      );
      return SlideTransition(
        position: Tween<Offset>(
          begin: const Offset(0, 0.14),
          end: Offset.zero,
        ).animate(curve),
        child: FadeTransition(
          opacity: CurvedAnimation(
            parent: animation,
            curve: const Interval(0.0, 0.5, curve: Curves.easeOut),
          ),
          child: ScaleTransition(
            scale: Tween<double>(begin: 0.98, end: 1).animate(curve),
            child: child,
          ),
        ),
      );
    },
  );
}
