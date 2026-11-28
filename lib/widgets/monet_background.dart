import 'package:material_ui/material_ui.dart';

import '../theme/monet_theme.dart';

/// 极简莫奈渐变画布：一层纵向渐变 + 两团极淡光雾，不使用全屏高斯模糊。
class MonetBackground extends StatelessWidget {
  const MonetBackground({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final MonetPalette palette = context.monet;
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: <Color>[
            palette.canvasTop,
            palette.canvas,
            palette.canvasBottom,
          ],
          stops: const <double>[0, 0.45, 1],
        ),
      ),
      child: Stack(
        children: <Widget>[
          Positioned(
            top: -120,
            left: -80,
            child: _Glow(
              color: palette.canvasGlow.first,
              size: 320,
              opacity: palette.isDark ? 0.10 : 0.16,
            ),
          ),
          Positioned(
            top: 220,
            right: -120,
            child: _Glow(
              color: palette.canvasGlow.last,
              size: 300,
              opacity: palette.isDark ? 0.08 : 0.14,
            ),
          ),
          child,
        ],
      ),
    );
  }
}

class _Glow extends StatelessWidget {
  const _Glow({required this.color, required this.size, required this.opacity});

  final Color color;
  final double size;
  final double opacity;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: RadialGradient(
            colors: <Color>[
              color.withValues(alpha: opacity),
              color.withValues(alpha: 0),
            ],
          ),
        ),
      ),
    );
  }
}
