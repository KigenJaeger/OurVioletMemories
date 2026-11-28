import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app/app_shell.dart';
import 'core/app_constants.dart';
import 'data/json_backup.dart';
import 'data/memory_database.dart';
import 'models/memory_entry.dart';
import 'state/memory_providers.dart';
import 'state/theme_providers.dart';
import 'theme/monet_theme.dart';
import 'theme/motion.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await SystemChrome.setPreferredOrientations(<DeviceOrientation>[
    DeviceOrientation.portraitUp,
  ]);

  final SharedPreferences prefs = await SharedPreferences.getInstance();
  final bool startDark = prefs.getBool(themeDarkPrefsKey) ?? false;
  SystemChrome.setSystemUIOverlayStyle(_overlayStyle(startDark));

  final MemoryDatabase database = await MemoryDatabase.open();
  await migrateLegacyPrefs(database, prefs);

  runApp(
    ProviderScope(
      overrides: [
        memoryDatabaseProvider.overrideWithValue(database),
        themeModeProvider
            .overrideWith(() => ThemeModeNotifier(startDark: startDark)),
      ],
      child: const VioletApp(),
    ),
  );
}

SystemUiOverlayStyle _overlayStyle(bool dark) {
  return SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: dark ? Brightness.light : Brightness.dark,
    statusBarBrightness: dark ? Brightness.dark : Brightness.light,
    systemNavigationBarColor: Colors.transparent,
    systemNavigationBarIconBrightness:
        dark ? Brightness.light : Brightness.dark,
    systemNavigationBarContrastEnforced: false,
  );
}

/// 旧版原生 Android 应用把它自己的 SharedPreferences 文件（`violet_memories`）
/// 里的 `records_json_v1` 留给新版读取。Flutter 的 shared_preferences 使用
/// 另一个文件（`FlutterSharedPreferences` + `flutter.` 前缀），所以必须走
/// 平台通道访问原生命名空间。
const MethodChannel _legacyNativeChannel =
    MethodChannel('com.love.violetmemories/legacy_prefs');

/// 记录“这份旧 blob 已经合并过”。清理失败时用它避免下次启动重复导入，
/// 防止已删除或已修改的记录被旧数据重新覆盖。
const String _legacyNativeImportedKey = 'legacy_native_imported';
const String _legacyFlutterImportedKey = 'legacy_prefs_imported';

/// 迁移旧数据：先处理原生 Android 的 prefs，再处理 Flutter 的 prefs。
///
/// 两个来源都可能存在；合并时按 `updated_at` 取新，不会用旧备份覆盖新记录。
/// 只有成功写入 SQLite 后才删除旧数据；JSON 解析失败则保留，等待人工处理。
Future<void> migrateLegacyPrefs(
    MemoryDatabase database, SharedPreferences prefs) async {
  try {
    await _migrateNativeLegacy(database, prefs);
  } catch (error) {
    debugPrint('[migration] 原生旧数据迁移失败：$error');
  }
  try {
    await _migrateFlutterLegacy(database, prefs);
  } catch (error) {
    debugPrint('[migration] 旧数据迁移失败：$error');
  }
}

Future<void> _migrateNativeLegacy(
    MemoryDatabase database, SharedPreferences prefs) async {
  String? raw;
  try {
    raw = await _legacyNativeChannel.invokeMethod<String>('read');
  } on MissingPluginException {
    // iOS / 桌面端没有旧版原生数据。
    return;
  } on PlatformException catch (error) {
    debugPrint('[migration] 读取原生旧数据失败：$error');
    return;
  }

  if (raw == null || raw.trim().isEmpty) {
    // blob 已清理或本来就不存在；重置标记，允许将来旧版再次写入时重新导入。
    if (prefs.getBool(_legacyNativeImportedKey) == true) {
      await prefs.remove(_legacyNativeImportedKey);
    }
    return;
  }
  if (!_isValidLegacyJson(raw)) {
    debugPrint('[migration] 原生旧数据不是合法 JSON，已保留原文件');
    return;
  }

  if (prefs.getBool(_legacyNativeImportedKey) != true) {
    await _mergeLegacyJournal(database, raw);
    await prefs.setBool(_legacyNativeImportedKey, true);
  }

  try {
    final bool cleared =
        await _legacyNativeChannel.invokeMethod<bool>('clear') ?? false;
    if (cleared) {
      await prefs.remove(_legacyNativeImportedKey);
    } else {
      // 清理失败：保留“已导入”标记，下次只重试清理，不再重复合并，
      // 避免把用户已经删除的记录重新插回来。
      debugPrint('[migration] 原生旧数据清理未成功，下次启动重试');
    }
  } on MissingPluginException {
    // 不应该发生：read 已经成功。
  } on PlatformException catch (error) {
    debugPrint('[migration] 清理原生旧数据失败：$error');
  }
}

Future<void> _migrateFlutterLegacy(
    MemoryDatabase database, SharedPreferences prefs) async {
  final bool alreadyMigrated = prefs.getBool('legacy_prefs_migrated') == true;
  final String? raw = prefs.getString(legacyPrefsKey);

  if (raw != null && raw.trim().isNotEmpty) {
    if (!_isValidLegacyJson(raw)) {
      debugPrint('[migration] 旧 SharedPreferences 数据不是合法 JSON，已保留');
      return;
    }
    if (prefs.getBool(_legacyFlutterImportedKey) != true) {
      await _mergeLegacyJournal(database, raw);
      await prefs.setBool(_legacyFlutterImportedKey, true);
    }
  }

  if (prefs.containsKey(legacyPrefsKey)) {
    final bool removed = await prefs.remove(legacyPrefsKey);
    if (removed) {
      await prefs.remove(_legacyFlutterImportedKey);
    } else {
      // 保留“已导入”标记，下次只重试删除，不再重复合并。
      debugPrint('[migration] 旧 SharedPreferences 清理未成功，下次启动重试');
    }
  } else if (prefs.getBool(_legacyFlutterImportedKey) == true) {
    await prefs.remove(_legacyFlutterImportedKey);
  }

  if (!alreadyMigrated) {
    await prefs.setBool('legacy_prefs_migrated', true);
  }
}

Future<void> _mergeLegacyJournal(MemoryDatabase database, String raw) async {
  final List<MemoryEntry> incoming = MemoryEntry.listFromJson(raw);
  if (incoming.isEmpty) return;

  final List<MemoryEntry> existing = await database.query(includeDeleted: true);
  final MergeOutcome outcome =
      mergeEntries(existing: existing, incoming: incoming);
  if (outcome.toWrite.isNotEmpty) {
    await database.upsertAll(outcome.toWrite);
  }
  debugPrint('[migration] 旧数据合并完成：新增 ${outcome.inserted} 条');
}

bool _isValidLegacyJson(String raw) {
  try {
    final Object? decoded = jsonDecode(raw);
    return decoded is List || decoded is Map;
  } on FormatException {
    return false;
  }
}

/// 应用根组件。
class VioletApp extends ConsumerWidget {
  const VioletApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ThemeMode mode = ref.watch(themeModeProvider);
    final bool dark = mode == ThemeMode.dark;

    return MaterialApp(
      title: AppConstants.appTitle,
      debugShowCheckedModeBanner: false,
      theme: MonetTheme.light,
      darkTheme: MonetTheme.dark,
      themeMode: mode,
      themeAnimationDuration: MonetMotion.page,
      themeAnimationCurve: MonetMotion.emphasized,
      builder: (BuildContext context, Widget? child) {
        return AnnotatedRegion<SystemUiOverlayStyle>(
          value: _overlayStyle(dark),
          child: MediaQuery.withClampedTextScaling(
            minScaleFactor: 1.0,
            maxScaleFactor: 1.25,
            child: child ?? const SizedBox.shrink(),
          ),
        );
      },
      home: const AppShell(),
    );
  }
}
