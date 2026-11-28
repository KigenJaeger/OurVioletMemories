import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// SharedPreferences 里保存「是否深色」的键。
const String themeDarkPrefsKey = 'theme_dark';

/// 日 / 夜主题：默认浅色莫奈晨曦，偏好写入本地。
final NotifierProvider<ThemeModeNotifier, ThemeMode> themeModeProvider =
    NotifierProvider<ThemeModeNotifier, ThemeMode>(ThemeModeNotifier.new);

class ThemeModeNotifier extends Notifier<ThemeMode> {
  ThemeModeNotifier({this.startDark = false});

  /// 启动时从本地读到的偏好（由 `main()` 注入）。
  final bool startDark;

  @override
  ThemeMode build() => startDark ? ThemeMode.dark : ThemeMode.light;

  bool get isDark => state == ThemeMode.dark;

  /// 一键在「浅色晨曦」与「深色紫夜」之间切换。
  Future<void> toggle() async {
    state = isDark ? ThemeMode.light : ThemeMode.dark;
    HapticFeedback.lightImpact();
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      await prefs.setBool(themeDarkPrefsKey, isDark);
    } catch (error) {
      debugPrint('[theme] 偏好保存失败：$error');
    }
  }
}
