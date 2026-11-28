import 'package:material_ui/material_ui.dart';

import '../models/heatmap_data.dart';
import '../theme/monet_theme.dart';

/// GitHub / Telegram 风格的「莫奈紫圆点热力矩阵」，不使用柱状图。
///
/// 列 = 周，行 = 周一…周日；横向可滑动，默认停在最右侧（最近的日子）。
class DotHeatmap extends StatelessWidget {
  const DotHeatmap({super.key, required this.data, this.cell = 13});

  final HeatmapData data;
  final double cell;

  @override
  Widget build(BuildContext context) {
    final double width = data.weeks.length * cell;
    final double height = cell * 7 + 18;

    return SizedBox(
      height: height,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        reverse: true,
        physics: const BouncingScrollPhysics(),
        child: CustomPaint(
          size: Size(width + 2, height),
          painter: _HeatPainter(data: data, cell: cell, palette: context.monet),
        ),
      ),
    );
  }
}

class _HeatPainter extends CustomPainter {
  _HeatPainter({
    required this.data,
    required this.cell,
    required this.palette,
  });

  final HeatmapData data;
  final double cell;

  /// 当前色阶：主题切换动画的每一帧都会带来新的调色板。
  final MonetPalette palette;

  @override
  void paint(Canvas canvas, Size size) {
    final Paint paint = Paint()..style = PaintingStyle.fill;
    final List<String> labels = data.monthLabels;
    double lastLabelX = -100;

    for (int w = 0; w < data.weeks.length; w++) {
      final double x = w * cell;
      final String label = w < labels.length ? labels[w] : '';
      if (label.isNotEmpty && x - lastLabelX >= 34) {
        final TextPainter tp = TextPainter(
          text: TextSpan(
            text: label,
            style: TextStyle(
              fontSize: 9,
              color: palette.faint,
              fontWeight: FontWeight.w600,
              letterSpacing: 0.2,
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        tp.paint(canvas, Offset(x, 0));
        lastLabelX = x;
      }

      for (int d = 0; d < 7; d++) {
        final HeatCell? cellData = data.weeks[w][d];
        if (cellData == null) continue;
        paint.color = palette.heat[cellData.level.clamp(0, 4)];
        final double top = 18 + d * cell;
        final RRect rect = RRect.fromRectAndRadius(
          Rect.fromLTWH(x, top, cell - 3.6, cell - 3.6),
          const Radius.circular(2.6),
        );
        canvas.drawRRect(rect, paint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _HeatPainter old) =>
      old.data != data || old.cell != cell || old.palette != palette;
}

/// 热力矩阵图例（少 → 多）。
class HeatmapLegend extends StatelessWidget {
  const HeatmapLegend({super.key});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Text('少', style: TextStyle(fontSize: 10, color: context.monet.faint)),
        const SizedBox(width: 6),
        for (int i = 0; i < context.monet.heat.length; i++)
          Padding(
            padding: const EdgeInsets.only(right: 4),
            child: Container(
              width: 9,
              height: 9,
              decoration: BoxDecoration(
                color: context.monet.heat[i],
                borderRadius: BorderRadius.circular(2.4),
              ),
            ),
          ),
        const SizedBox(width: 2),
        Text('多', style: TextStyle(fontSize: 10, color: context.monet.faint)),
      ],
    );
  }
}
