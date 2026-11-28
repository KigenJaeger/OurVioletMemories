import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:our_violet_memories/data/memory_database.dart';
import 'package:our_violet_memories/main.dart';
import 'package:our_violet_memories/models/memory_entry.dart';

const MethodChannel _nativeLegacyChannel =
    MethodChannel('com.love.violetmemories/legacy_prefs');

void main() {
  setUpAll(() {
    TestWidgetsFlutterBinding.ensureInitialized();
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  setUp(() {
    SharedPreferences.resetStatic();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_nativeLegacyChannel, null);
  });

  test('首次迁移：数据进 SQLite，旧 blob 删除并写标记', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      'records_json_v1':
          '[{"uuid":"legacy-1","date":"2023.03.27","title":"起点","details":""}]',
    });
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final MemoryDatabase database =
        await MemoryDatabase.open(path: inMemoryDatabasePath);
    addTearDown(database.close);

    await migrateLegacyPrefs(database, prefs);

    final MemoryEntry? migrated = await database.findById('legacy-1');
    expect(migrated, isNotNull);
    expect(migrated!.title, '起点');
    expect(prefs.getBool('legacy_prefs_migrated'), isTrue);
    expect(prefs.containsKey('records_json_v1'), isFalse);
  });

  test('已迁移的旧安装：下次启动会补齐数据并清掉残留 blob', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      'legacy_prefs_migrated': true,
      'records_json_v1':
          '[{"uuid":"legacy-1","date":"2023.03.27","title":"起点","details":""}]',
    });
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final MemoryDatabase database =
        await MemoryDatabase.open(path: inMemoryDatabasePath);
    addTearDown(database.close);

    await migrateLegacyPrefs(database, prefs);

    expect(prefs.containsKey('records_json_v1'), isFalse);
    // 即使标记为已迁移，也先合并一次再删，避免 DB 曾被旧备份恢复导致丢数据。
    expect(await database.countAll(), 1);
  });

  test('损坏的 Flutter 旧数据会保留，不标记迁移', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      'records_json_v1': 'not-json',
    });
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final MemoryDatabase database =
        await MemoryDatabase.open(path: inMemoryDatabasePath);
    addTearDown(database.close);

    await migrateLegacyPrefs(database, prefs);

    expect(prefs.containsKey('records_json_v1'), isTrue);
    expect(prefs.getBool('legacy_prefs_migrated'), isNull);
    expect(await database.countAll(), 0);
  });

  test('旧格式没有 updated_at 时不会覆盖新记录', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final MemoryDatabase database =
        await MemoryDatabase.open(path: inMemoryDatabasePath);
    addTearDown(database.close);
    await database.upsert(const MemoryEntry(
      uuid: 'same-uuid',
      date: '2024.01.01',
      title: '新记录',
      details: '',
      updatedAt: 200,
    ));

    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_nativeLegacyChannel,
            (MethodCall call) async {
      if (call.method == 'read') {
        // 原生旧版没有 updated_at 字段。
        return '[{"uuid":"same-uuid","date":"2023.01.01","title":"旧备份"}]';
      }
      if (call.method == 'clear') return true;
      return null;
    });

    await migrateLegacyPrefs(database, prefs);

    final MemoryEntry? loaded = await database.findById('same-uuid');
    expect(loaded, isNotNull);
    expect(loaded!.title, '新记录');
    expect(loaded.date, '2024.01.01');
  });

  test('原生清理失败后重试，不会覆盖用户编辑或复活删除', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final MemoryDatabase database =
        await MemoryDatabase.open(path: inMemoryDatabasePath);
    addTearDown(database.close);

    String? nativeRaw =
        '[{"uuid":"native-1","date":"2023.03.27","title":"原生","details":""}]';
    int clearCalls = 0;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_nativeLegacyChannel,
            (MethodCall call) async {
      switch (call.method) {
        case 'read':
          return nativeRaw;
        case 'clear':
          clearCalls += 1;
          return false; // 模拟磁盘写入失败，blob 保留
      }
      return null;
    });

    await migrateLegacyPrefs(database, prefs);
    expect(clearCalls, 1);
    expect((await database.findById('native-1'))?.title, '原生');

    // 用户随后编辑并删除这条记录。
    await database.upsert(const MemoryEntry(
      uuid: 'native-1',
      date: '2023.03.27',
      title: '编辑过',
      details: '',
      deleted: true,
      updatedAt: 300,
    ));

    // 下次启动再次尝试迁移；旧 blob 没有 updated_at，不能被当成新数据。
    await migrateLegacyPrefs(database, prefs);
    final MemoryEntry? loaded = await database.findById('native-1');
    expect(loaded, isNotNull);
    expect(loaded!.title, '编辑过');
    expect(loaded.deleted, isTrue);
  });

  test('原生 Android prefs 会合并并清空', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final MemoryDatabase database =
        await MemoryDatabase.open(path: inMemoryDatabasePath);
    addTearDown(database.close);

    String? nativeRaw =
        '[{"uuid":"native-1","date":"2023.03.27","title":"原生","details":""}]';
    int clearCalls = 0;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_nativeLegacyChannel,
            (MethodCall call) async {
      switch (call.method) {
        case 'read':
          return nativeRaw;
        case 'clear':
          clearCalls += 1;
          nativeRaw = null;
          return true;
      }
      return null;
    });

    await migrateLegacyPrefs(database, prefs);

    expect((await database.findById('native-1'))?.title, '原生');
    expect(clearCalls, 1);
    expect(nativeRaw, isNull);
  });

  test('原生旧数据不是合法 JSON 时保留，不清空', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final MemoryDatabase database =
        await MemoryDatabase.open(path: inMemoryDatabasePath);
    addTearDown(database.close);

    String? nativeRaw = 'not-json';
    int clearCalls = 0;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_nativeLegacyChannel,
            (MethodCall call) async {
      switch (call.method) {
        case 'read':
          return nativeRaw;
        case 'clear':
          clearCalls += 1;
          nativeRaw = null;
          return true;
      }
      return null;
    });

    await migrateLegacyPrefs(database, prefs);

    expect(clearCalls, 0);
    expect(nativeRaw, 'not-json');
    expect(await database.countAll(), 0);
  });
}
