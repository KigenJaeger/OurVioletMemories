import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:material_ui/material_ui.dart';

/// 一套完整的莫奈色阶。
///
/// 两套皮肤共享同一组成员名；作为 [ThemeExtension] 注册进 [ThemeData] 后，
/// MaterialApp 的 themeAnimation 会在两套色阶之间逐帧插值。
class MonetPalette extends ThemeExtension<MonetPalette> {
  const MonetPalette({
    required this.brightness,
    required this.canvas,
    required this.canvasTop,
    required this.canvasBottom,
    required this.card,
    required this.cardHigh,
    required this.cardBorder,
    required this.capsule,
    required this.onCapsule,
    required this.primary,
    required this.onPrimary,
    required this.tertiary,
    required this.ink,
    required this.muted,
    required this.faint,
    required this.danger,
    required this.safe,
    required this.highlight,
    required this.milestoneCard,
    required this.banner,
    required this.primaryGradient,
    required this.glassTint,
    required this.glassBorder,
    required this.cityGradients,
    required this.heat,
    required this.cardShadow,
    required this.canvasGlow,
    required this.watermarkOpacity,
    required this.lightStatusBarIcons,
  });

  final Brightness brightness;

  /// 底层画布。
  final Color canvas;

  /// 画布纵向渐变的起止色（给背景一点空气感）。
  final Color canvasTop;
  final Color canvasBottom;

  /// 一级卡片材质。
  final Color card;
  final Color cardHigh;

  /// 卡片 1px 亮边（深色主题里透明，即「无边框」）。
  final Color cardBorder;

  /// 二级胶囊 / 标签底色。
  final Color capsule;

  /// 胶囊上的文字色。
  final Color onCapsule;

  /// 主强调色（按钮、激活 Tab、热力图高亮点）。
  final Color primary;
  final Color onPrimary;

  /// 里程碑：暖琥珀金。
  final Color tertiary;

  final Color ink;
  final Color muted;
  final Color faint;
  final Color danger;
  final Color safe;

  /// 搜索命中词的底色。
  final Color highlight;

  /// 里程碑卡片的底色（浅色主题里带一点暖香槟）。
  final Color milestoneCard;

  final LinearGradient banner;
  final LinearGradient primaryGradient;

  /// 磨砂玻璃（Dock / 顶栏）的底色与描边。
  final Color glassTint;
  final Color glassBorder;

  final List<LinearGradient> cityGradients;

  /// 热力点阵分级色（0 → 4）。
  final List<Color> heat;

  final List<BoxShadow> cardShadow;

  /// 画布上的两团极淡光雾。
  final List<Color> canvasGlow;

  /// Hero 看板水印的透明度。
  final double watermarkOpacity;

  /// 状态栏图标是否用浅色（深色主题 → true）。
  final bool lightStatusBarIcons;

  bool get isDark => brightness == Brightness.dark;

  /// 主色光晕，用于悬浮按钮。
  List<BoxShadow> get primaryGlow => <BoxShadow>[
        BoxShadow(
          color: primary.withValues(alpha: isDark ? 0.42 : 0.30),
          blurRadius: 26,
          spreadRadius: -6,
          offset: const Offset(0, 10),
        ),
      ];

  /// 里程碑左侧竖条的微光。
  List<BoxShadow> get milestoneGlow => <BoxShadow>[
        BoxShadow(
          color: tertiary.withValues(alpha: 0.45),
          blurRadius: 12,
          spreadRadius: -1,
        ),
      ];

  @override
  MonetPalette copyWith({
    Brightness? brightness,
    Color? canvas,
    Color? canvasTop,
    Color? canvasBottom,
    Color? card,
    Color? cardHigh,
    Color? cardBorder,
    Color? capsule,
    Color? onCapsule,
    Color? primary,
    Color? onPrimary,
    Color? tertiary,
    Color? ink,
    Color? muted,
    Color? faint,
    Color? danger,
    Color? safe,
    Color? highlight,
    Color? milestoneCard,
    LinearGradient? banner,
    LinearGradient? primaryGradient,
    Color? glassTint,
    Color? glassBorder,
    List<LinearGradient>? cityGradients,
    List<Color>? heat,
    List<BoxShadow>? cardShadow,
    List<Color>? canvasGlow,
    double? watermarkOpacity,
    bool? lightStatusBarIcons,
  }) {
    return MonetPalette(
      brightness: brightness ?? this.brightness,
      canvas: canvas ?? this.canvas,
      canvasTop: canvasTop ?? this.canvasTop,
      canvasBottom: canvasBottom ?? this.canvasBottom,
      card: card ?? this.card,
      cardHigh: cardHigh ?? this.cardHigh,
      cardBorder: cardBorder ?? this.cardBorder,
      capsule: capsule ?? this.capsule,
      onCapsule: onCapsule ?? this.onCapsule,
      primary: primary ?? this.primary,
      onPrimary: onPrimary ?? this.onPrimary,
      tertiary: tertiary ?? this.tertiary,
      ink: ink ?? this.ink,
      muted: muted ?? this.muted,
      faint: faint ?? this.faint,
      danger: danger ?? this.danger,
      safe: safe ?? this.safe,
      highlight: highlight ?? this.highlight,
      milestoneCard: milestoneCard ?? this.milestoneCard,
      banner: banner ?? this.banner,
      primaryGradient: primaryGradient ?? this.primaryGradient,
      glassTint: glassTint ?? this.glassTint,
      glassBorder: glassBorder ?? this.glassBorder,
      cityGradients: cityGradients ?? this.cityGradients,
      heat: heat ?? this.heat,
      cardShadow: cardShadow ?? this.cardShadow,
      canvasGlow: canvasGlow ?? this.canvasGlow,
      watermarkOpacity: watermarkOpacity ?? this.watermarkOpacity,
      lightStatusBarIcons: lightStatusBarIcons ?? this.lightStatusBarIcons,
    );
  }

  @override
  MonetPalette lerp(covariant MonetPalette? other, double t) {
    if (other == null) return this;
    return MonetPalette(
      brightness: t < 0.5 ? brightness : other.brightness,
      canvas: Color.lerp(canvas, other.canvas, t)!,
      canvasTop: Color.lerp(canvasTop, other.canvasTop, t)!,
      canvasBottom: Color.lerp(canvasBottom, other.canvasBottom, t)!,
      card: Color.lerp(card, other.card, t)!,
      cardHigh: Color.lerp(cardHigh, other.cardHigh, t)!,
      cardBorder: Color.lerp(cardBorder, other.cardBorder, t)!,
      capsule: Color.lerp(capsule, other.capsule, t)!,
      onCapsule: Color.lerp(onCapsule, other.onCapsule, t)!,
      primary: Color.lerp(primary, other.primary, t)!,
      onPrimary: Color.lerp(onPrimary, other.onPrimary, t)!,
      tertiary: Color.lerp(tertiary, other.tertiary, t)!,
      ink: Color.lerp(ink, other.ink, t)!,
      muted: Color.lerp(muted, other.muted, t)!,
      faint: Color.lerp(faint, other.faint, t)!,
      danger: Color.lerp(danger, other.danger, t)!,
      safe: Color.lerp(safe, other.safe, t)!,
      highlight: Color.lerp(highlight, other.highlight, t)!,
      milestoneCard: Color.lerp(milestoneCard, other.milestoneCard, t)!,
      banner: LinearGradient.lerp(banner, other.banner, t)!,
      primaryGradient:
          LinearGradient.lerp(primaryGradient, other.primaryGradient, t)!,
      glassTint: Color.lerp(glassTint, other.glassTint, t)!,
      glassBorder: Color.lerp(glassBorder, other.glassBorder, t)!,
      cityGradients: _lerpList<LinearGradient>(
        cityGradients,
        other.cityGradients,
        t,
        (LinearGradient a, LinearGradient b, double t) =>
            LinearGradient.lerp(a, b, t)!,
      ),
      heat: _lerpList<Color>(
        heat,
        other.heat,
        t,
        (Color a, Color b, double amount) => Color.lerp(a, b, amount)!,
      ),
      cardShadow: _lerpList<BoxShadow>(
        cardShadow,
        other.cardShadow,
        t,
        (BoxShadow a, BoxShadow b, double t) => BoxShadow.lerp(a, b, t)!,
      ),
      canvasGlow: _lerpList<Color>(
        canvasGlow,
        other.canvasGlow,
        t,
        (Color a, Color b, double amount) => Color.lerp(a, b, amount)!,
      ),
      watermarkOpacity:
          watermarkOpacity + (other.watermarkOpacity - watermarkOpacity) * t,
      lightStatusBarIcons:
          t < 0.5 ? lightStatusBarIcons : other.lightStatusBarIcons,
    );
  }

  static List<T> _lerpList<T>(
    List<T> a,
    List<T> b,
    double t,
    T Function(T a, T b, double t) lerp,
  ) {
    // 两套色板理论上等长；即使未来出现偏差，也保留较长一侧，
    // 避免 ThemeExtension 插值时静默丢掉颜色项。
    final int length = a.length > b.length ? a.length : b.length;
    return List<T>.generate(
      length,
      (int index) {
        final bool hasA = index < a.length;
        final bool hasB = index < b.length;
        if (hasA && hasB) return lerp(a[index], b[index], t);
        return hasA ? a[index] : b[index];
      },
      growable: false,
    );
  }
}

/// Telegram 风格「莫奈紫」：浅色晨雾（默认）与深色紫夜双模。
///
/// 分层原则：靠明度区分层级，不靠重边框。
class Monet {
  const Monet._();

  /// 浅色「Violet Mist Monet」：通透、轻盈、浪漫。
  static const MonetPalette light = MonetPalette(
    brightness: Brightness.light,
    canvas: Color(0xFFF6F3FC),
    canvasTop: Color(0xFFFBF9FF),
    canvasBottom: Color(0xFFF0EBFA),
    card: Color(0xEBFFFFFF),
    cardHigh: Color(0xFFFFFFFF),
    cardBorder: Color(0x99FFFFFF),
    capsule: Color(0xFFEDE7FA),
    onCapsule: Color(0xFF5E35B1),
    primary: Color(0xFF7C4DFF),
    onPrimary: Color(0xFFFFFFFF),
    tertiary: Color(0xFFE59A24),
    ink: Color(0xFF1E1633),
    muted: Color(0xFF5D5375),
    faint: Color(0xFF746A8F),
    danger: Color(0xFFD1425F),
    safe: Color(0xFF0E9488),
    highlight: Color(0x337C4DFF),
    milestoneCard: Color(0xFFFFFDF7),
    banner: LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: <Color>[Color(0xFFE9DFFF), Color(0xFFF5EEFF)],
    ),
    primaryGradient: LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: <Color>[Color(0xFF7C4DFF), Color(0xFF9D7BFF)],
    ),
    glassTint: Color(0xD9FFFFFF),
    glassBorder: Color(0x99FFFFFF),
    cityGradients: <LinearGradient>[
      LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: <Color>[Color(0xFFE9DFFF), Color(0xFFF4EEFF)],
      ),
      LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: <Color>[Color(0xFFE3E9FF), Color(0xFFF1F3FF)],
      ),
      LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: <Color>[Color(0xFFF3E4F6), Color(0xFFFBF0FA)],
      ),
      LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: <Color>[Color(0xFFE5F1F6), Color(0xFFF1F8FB)],
      ),
      LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: <Color>[Color(0xFFF1E7DC), Color(0xFFFBF3EA)],
      ),
    ],
    heat: <Color>[
      Color(0xFFEFEBF8),
      Color(0xFFD1C4E9),
      Color(0xFFB39DDB),
      Color(0xFF8C6BE0),
      Color(0xFF651FFF),
    ],
    cardShadow: <BoxShadow>[
      BoxShadow(
        color: Color(0x126B46C1),
        blurRadius: 20,
        offset: Offset(0, 8),
      ),
    ],
    canvasGlow: <Color>[Color(0xFFB79BFF), Color(0xFFD9C4FF)],
    watermarkOpacity: 0.16,
    lightStatusBarIcons: false,
  );

  /// 深色「莫奈紫夜」：原来的夜间隔层。
  static const MonetPalette dark = MonetPalette(
    brightness: Brightness.dark,
    canvas: Color(0xFF110D1C),
    canvasTop: Color(0xFF161029),
    canvasBottom: Color(0xFF0C0916),
    card: Color(0xFF1B152C),
    cardHigh: Color(0xFF221A38),
    cardBorder: Color(0x00000000),
    capsule: Color(0xFF271F3E),
    onCapsule: Color(0xFFC4A7FF),
    primary: Color(0xFFC4A7FF),
    onPrimary: Color(0xFF281456),
    tertiary: Color(0xFFF5C77E),
    ink: Color(0xFFF1EBFA),
    muted: Color(0xFF9C90B8),
    faint: Color(0xFF8B80A6),
    danger: Color(0xFFFF7A90),
    safe: Color(0xFF6FE3C2),
    highlight: Color(0x40C4A7FF),
    milestoneCard: Color(0xFF1B152C),
    banner: LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: <Color>[Color(0xFF281B46), Color(0xFF18122B)],
    ),
    primaryGradient: LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: <Color>[Color(0xFFD9C4FF), Color(0xFFB491FF)],
    ),
    glassTint: Color(0x9E1B152C),
    glassBorder: Color(0x24FFFFFF),
    cityGradients: <LinearGradient>[
      LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: <Color>[Color(0xFF33235C), Color(0xFF1E1733)],
      ),
      LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: <Color>[Color(0xFF2C2A5E), Color(0xFF1A1730)],
      ),
      LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: <Color>[Color(0xFF3B2350), Color(0xFF1D1530)],
      ),
      LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: <Color>[Color(0xFF25305C), Color(0xFF171A2E)],
      ),
      LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: <Color>[Color(0xFF35271F), Color(0xFF1C1512)],
      ),
    ],
    heat: <Color>[
      Color(0xFF241C39),
      Color(0xFF4B3475),
      Color(0xFF7A5FBF),
      Color(0xFFA98BF0),
      Color(0xFFD2BDFF),
    ],
    cardShadow: <BoxShadow>[
      BoxShadow(
        color: Color(0x5905030C),
        blurRadius: 18,
        offset: Offset(0, 8),
      ),
    ],
    canvasGlow: <Color>[Color(0xFFC4A7FF), Color(0xFF7C5CFF)],
    watermarkOpacity: 0.11,
    lightStatusBarIcons: true,
  );

  /// 卡片圆角。
  static const double radius = 20;

  /// 卡片间距。
  static const double gap = 14;
}

/// 组件内统一通过 `context.monet` 读取当前色阶。
extension MonetContext on BuildContext {
  MonetPalette get monet {
    final ThemeData theme = Theme.of(this);
    return theme.extension<MonetPalette>() ??
        (theme.brightness == Brightness.dark ? Monet.dark : Monet.light);
  }
}

/// 统一主题与排版工具。
class MonetTheme {
  const MonetTheme._();

  /// 数字排版：等宽数字（tabular figures），越大越稳。
  static TextStyle numeric(
    BuildContext context, {
    double size = 28,
    FontWeight weight = FontWeight.w700,
    Color? color,
    double letterSpacing = -0.4,
  }) {
    return TextStyle(
      fontSize: size,
      fontWeight: weight,
      color: color ?? context.monet.ink,
      letterSpacing: letterSpacing,
      height: 1.1,
      fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
    );
  }

  /// 浅色「莫奈晨曦」。
  static ThemeData get light => _build(Monet.light);

  /// 深色「莫奈紫夜」。
  static ThemeData get dark => _build(Monet.dark);

  static ThemeData _build(MonetPalette p) {
    final bool dark = p.brightness == Brightness.dark;

    final ColorScheme scheme = ColorScheme(
      brightness: p.brightness,
      primary: p.primary,
      onPrimary: p.onPrimary,
      primaryContainer: p.capsule,
      onPrimaryContainer: p.onCapsule,
      secondary: dark ? const Color(0xFFB491FF) : const Color(0xFF9D7BFF),
      onSecondary: p.onPrimary,
      tertiary: p.tertiary,
      onTertiary: dark ? const Color(0xFF2A1B00) : Colors.white,
      surface: p.canvas,
      onSurface: p.ink,
      surfaceContainerHighest: p.capsule,
      error: p.danger,
      onError: dark ? const Color(0xFF2A0A12) : Colors.white,
    );

    final TextTheme base = dark
        ? Typography.material2021(platform: TargetPlatform.iOS).white
        : Typography.material2021(platform: TargetPlatform.iOS).black;
    final TextTheme text = base.apply(
      bodyColor: p.ink,
      displayColor: p.ink,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: p.brightness,
      colorScheme: scheme,
      scaffoldBackgroundColor: p.canvas,
      canvasColor: p.canvas,
      splashFactory: InkSparkle.splashFactory,
      textTheme: text.copyWith(
        headlineSmall: text.headlineSmall?.copyWith(
          fontSize: 21,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.1,
        ),
        titleMedium: text.titleMedium
            ?.copyWith(fontSize: 17, fontWeight: FontWeight.w700),
        titleSmall: text.titleSmall
            ?.copyWith(fontSize: 15, fontWeight: FontWeight.w600),
        bodyMedium: text.bodyMedium?.copyWith(fontSize: 14, height: 1.5),
        bodySmall: text.bodySmall?.copyWith(fontSize: 12, color: p.muted),
        labelSmall: text.labelSmall?.copyWith(
          fontSize: 11,
          color: p.muted,
          letterSpacing: 0.6,
        ),
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        foregroundColor: p.ink,
      ),
      dividerTheme: DividerThemeData(
        color: p.capsule.withValues(alpha: dark ? 0.6 : 1),
        thickness: 1,
        space: 1,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: p.capsule,
        isDense: true,
        hintStyle: TextStyle(color: p.faint, fontSize: 13.5),
        labelStyle: TextStyle(color: p.muted, fontSize: 13),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide.none,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide:
              BorderSide(color: p.primary.withValues(alpha: 0.55), width: 1),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: p.card,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(Monet.radius)),
        titleTextStyle: TextStyle(
          fontSize: 16,
          fontWeight: FontWeight.w700,
          color: p.ink,
        ),
        contentTextStyle: TextStyle(fontSize: 13, height: 1.7, color: p.muted),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        modalBackgroundColor: Colors.transparent,
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: dark ? p.capsule : const Color(0xFF2A1E4A),
        contentTextStyle:
            const TextStyle(color: Color(0xFFF6F3FC), fontSize: 12.5),
        actionTextColor: Color(dark ? 0xFFC4A7FF : 0xFFD9C4FF),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        insetPadding: const EdgeInsets.fromLTRB(18, 0, 18, 96),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: p.primary,
          foregroundColor: p.onPrimary,
          textStyle:
              const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 13),
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: p.primary,
          side: BorderSide(color: p.primary.withValues(alpha: 0.35)),
          textStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: p.primary,
          textStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
        ),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((Set<WidgetState> states) {
          if (states.contains(WidgetState.selected)) return p.onPrimary;
          return p.faint;
        }),
        trackColor: WidgetStateProperty.resolveWith((Set<WidgetState> states) {
          if (states.contains(WidgetState.selected)) return p.primary;
          return p.capsule;
        }),
      ),
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: <TargetPlatform, PageTransitionsBuilder>{
          TargetPlatform.android: CupertinoPageTransitionsBuilder(),
          TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
        },
      ),
      extensions: <ThemeExtension<dynamic>>[p],
    );
  }
}
