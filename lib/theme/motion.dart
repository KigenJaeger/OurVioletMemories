import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

/// 真实的阻尼弹簧曲线。
///
/// 用物理公式 `1 - e^(-damping·t)·cos(ω·t)` 直接算出每一帧的值，
/// 所以过冲（overshoot）与回落都是平滑连续的，而不是近似的手写关键帧。
/// 配合 `AnimatedSwitcher` / `AnimatedContainer` / `Route` 使用。
class SpringCurve extends Curve {
  const SpringCurve({
    this.damping = 7.2,
    this.frequency = 1.15,
    this.offset = 0,
  });

  /// 越大回弹越快停止（< 4 会抖个不停，> 10 几乎无过冲）。
  final double damping;

  /// 振荡频率：1.0 约一次轻微过冲，1.6 会有一次明显"弹一下"。
  final double frequency;

  /// 起始偏移，用于让曲线从 0 开始。
  final double offset;

  @override
  double transformInternal(double t) {
    if (t <= 0) return 0;
    if (t >= 1) return 1;
    final double omega = 2 * math.pi * frequency;
    final double value = 1 - math.exp(-damping * t) * math.cos(omega * t);
    // 归一化到 [0,1]，保留过冲。
    final double tail = 1 - math.exp(-damping) * math.cos(omega);
    return value / (tail == 0 ? 1 : tail);
  }
}

/// 轻柔的入场弹簧（列表错峰、卡片浮现）。
const SpringCurve springEnter = SpringCurve(damping: 6.4, frequency: 1.02);

/// 干脆的切换弹簧（Tab 切换、页面推入）。
const SpringCurve springSwitch = SpringCurve(damping: 8.6, frequency: 1.22);

/// 弹一下的强调弹簧（FAB、按钮按下回弹）。
const SpringCurve springPop = SpringCurve(damping: 5.6, frequency: 1.75);

/// 统一的动效时长与曲线。
class MonetMotion {
  const MonetMotion._();

  /// 微交互：图标变色、按压反馈。
  static const Duration micro = Duration(milliseconds: 150);

  /// 常规过渡：胶囊选中、开关、卡片底色。
  static const Duration base = Duration(milliseconds: 260);

  /// Tab 切换（含出入场）。
  static const Duration tab = Duration(milliseconds: 340);

  /// 页面推入 / 返回。
  static const Duration page = Duration(milliseconds: 420);

  /// 底部弹窗升起 / 收起。
  static const Duration sheetIn = Duration(milliseconds: 420);
  static const Duration sheetOut = Duration(milliseconds: 240);

  /// 通用缓动。
  static const Curve standard = Curves.easeOutCubic;
  static const Curve emphasized = Cubic(0.2, 0, 0, 1);
}

/// 按压时的弹性缩放常量（供 GestureDetector 类组件复用）。
const double kPressScale = 0.94;
