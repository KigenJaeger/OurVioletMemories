import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:our_violet_memories/theme/monet_theme.dart';

void main() {
  test('MonetPalette 作为 ThemeExtension 注册在主题中', () {
    expect(MonetTheme.light.extension<MonetPalette>(), same(Monet.light));
    expect(MonetTheme.dark.extension<MonetPalette>(), same(Monet.dark));
    expect(MonetTheme.light.extension<MonetPalette>()!.isDark, isFalse);
    expect(MonetTheme.dark.extension<MonetPalette>()!.isDark, isTrue);
  });

  test('主题动画会在浅色与深色色阶之间插值', () {
    final MonetPalette mid = ThemeData.lerp(
      MonetTheme.light,
      MonetTheme.dark,
      0.5,
    ).extension<MonetPalette>()!;

    expect(
      mid.primary,
      Color.lerp(Monet.light.primary, Monet.dark.primary, 0.5),
    );
    expect(mid.canvas, Color.lerp(Monet.light.canvas, Monet.dark.canvas, 0.5));
    expect(mid.primary, isNot(Monet.light.primary));
    expect(mid.primary, isNot(Monet.dark.primary));
    expect(mid.heat.length, Monet.light.heat.length);
    expect(mid.heat.first,
        Color.lerp(Monet.light.heat.first, Monet.dark.heat.first, 0.5));
    expect(mid.cityGradients.length, Monet.light.cityGradients.length);
    expect(mid.primaryGradient.colors.length,
        Monet.light.primaryGradient.colors.length);
  });

  test('插值端点在 0 与 1 时保持原色阶', () {
    expect(Monet.light.lerp(Monet.dark, 0).primary, Monet.light.primary);
    expect(Monet.light.lerp(Monet.dark, 1).primary, Monet.dark.primary);
  });

  test('色板数组长度不一致时保留较长一侧，不静默截断', () {
    final MonetPalette shortPalette = Monet.light.copyWith(
      heat: Monet.light.heat.sublist(0, 3),
    );
    final MonetPalette longPalette = Monet.dark.copyWith(
      heat: <Color>[...Monet.dark.heat, const Color(0xFF000000)],
    );

    final MonetPalette forward = shortPalette.lerp(longPalette, 0.5);
    expect(forward.heat.length, longPalette.heat.length);
    expect(forward.heat.last, const Color(0xFF000000));

    final MonetPalette backward = longPalette.lerp(shortPalette, 0.5);
    expect(backward.heat.length, longPalette.heat.length);
    expect(backward.heat.last, const Color(0xFF000000));
  });
}
