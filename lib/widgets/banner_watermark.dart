import 'package:material_ui/material_ui.dart';

import '../theme/monet_theme.dart';

/// 看板右上角的极淡「双心 + 星芒」水印。
///
/// 只负责提亮层次与情绪，不做主体信息：透明度控制在 0.10 以内，
/// 永远 `IgnorePointer`，不会干扰任何点击。
class BannerWatermark extends StatelessWidget {
  const BannerWatermark({
    super.key,
    this.color,
    this.opacity = 0.10,
    this.scale = 1,
  });

  /// 为空时跟随当前主题的莫奈紫（浅色为鸢尾紫、深色为雾紫）。
  final Color? color;
  final double opacity;
  final double scale;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: CustomPaint(
        painter: _WatermarkPainter(
          color: color ?? context.monet.primary,
          opacity: opacity,
          scale: scale,
        ),
        child: const SizedBox.expand(),
      ),
    );
  }
}

class _WatermarkPainter extends CustomPainter {
  const _WatermarkPainter({
    required this.color,
    required this.opacity,
    required this.scale,
  });

  final Color color;
  final double opacity;
  final double scale;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 0 || size.height <= 0) return;

    final Offset anchor = Offset(size.width - 46 * scale, 62 * scale);

    // 大心：极淡填充，负责整块「亮面」。
    final Path big = _heartPath(anchor, 116 * scale);
    canvas.drawPath(
      big,
      Paint()
        ..style = PaintingStyle.fill
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: <Color>[
            color.withValues(alpha: opacity * 0.85),
            color.withValues(alpha: opacity * 0.12),
          ],
        ).createShader(big.getBounds()),
    );

    // 小心：描边，错位叠在大心左下方，形成「双心」。
    final Path small =
        _heartPath(anchor.translate(-50 * scale, 26 * scale), 68 * scale);
    canvas.drawPath(
      small,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4
        ..color = color.withValues(alpha: opacity * 1.5),
    );

    _sparkle(canvas, anchor.translate(-104 * scale, -22 * scale), 9 * scale,
        opacity * 2.0);
    _sparkle(canvas, anchor.translate(44 * scale, 78 * scale), 5.5 * scale,
        opacity * 1.7);
    _sparkle(canvas, anchor.translate(-14 * scale, -46 * scale), 4 * scale,
        opacity * 1.3);
  }

  /// 以 center 为中心、宽高为 size 的心形。
  Path _heartPath(Offset center, double size) {
    final double w = size;
    final double h = size;
    return Path()
      ..moveTo(center.dx, center.dy + h * 0.42)
      ..cubicTo(
        center.dx - w * 0.64,
        center.dy + h * 0.02,
        center.dx - w * 0.34,
        center.dy - h * 0.44,
        center.dx,
        center.dy - h * 0.14,
      )
      ..cubicTo(
        center.dx + w * 0.34,
        center.dy - h * 0.44,
        center.dx + w * 0.64,
        center.dy + h * 0.02,
        center.dx,
        center.dy + h * 0.42,
      )
      ..close();
  }

  /// 四角星芒（菱形 + 内凹曲线）。
  void _sparkle(Canvas canvas, Offset center, double radius, double alpha) {
    if (radius <= 0) return;
    final double r = radius;
    final double k = r * 0.18;
    final Path path = Path()
      ..moveTo(center.dx, center.dy - r)
      ..quadraticBezierTo(
          center.dx + k, center.dy - k, center.dx + r, center.dy)
      ..quadraticBezierTo(
          center.dx + k, center.dy + k, center.dx, center.dy + r)
      ..quadraticBezierTo(
          center.dx - k, center.dy + k, center.dx - r, center.dy)
      ..quadraticBezierTo(
          center.dx - k, center.dy - k, center.dx, center.dy - r)
      ..close();
    canvas.drawPath(
      path,
      Paint()..color = color.withValues(alpha: alpha.clamp(0.0, 1.0)),
    );
  }

  @override
  bool shouldRepaint(covariant _WatermarkPainter oldDelegate) =>
      oldDelegate.color != color ||
      oldDelegate.opacity != opacity ||
      oldDelegate.scale != scale;
}

