import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:our_violet_memories/data/memory_database.dart';
import 'package:our_violet_memories/data/memory_repository.dart';
import 'package:our_violet_memories/main.dart';
import 'package:our_violet_memories/models/memory_entry.dart';
import 'package:our_violet_memories/state/memory_providers.dart';
import 'package:our_violet_memories/theme/monet_theme.dart';

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  testWidgets('空壳启动：显示标题与空时光轴，没有预置日记', (WidgetTester tester) async {
    final MemoryDatabase? database = await tester.runAsync(
      () => MemoryDatabase.open(path: inMemoryDatabasePath),
    );
    expect(database, isNotNull);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          memoryDatabaseProvider.overrideWithValue(database!),
        ],
        child: const VioletApp(),
      ),
    );
    // 背景极光动画是无限循环的，不能用 pumpAndSettle。
    await tester.pump(const Duration(milliseconds: 300));
    // 让 SQLite 的真实异步查询有机会跑完。
    for (int i = 0; i < 3; i++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 60)));
      await tester.pump(const Duration(milliseconds: 200));
    }

    expect(find.text('Our Violet Memories'), findsOneWidget);
    expect(find.text('这里还很安静'), findsOneWidget);

    final int? count = await tester.runAsync(() => database.countAll());
    expect(count, 0);
  });

  testWidgets('三个 Tab 可切换，备份页展示 Telegram 配置区', (WidgetTester tester) async {
    // 360dp 是主流窄屏，顺手当成布局溢出回归检查。
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    final MemoryDatabase? database = await tester.runAsync(
      () => MemoryDatabase.open(path: inMemoryDatabasePath),
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          memoryDatabaseProvider.overrideWithValue(database!),
        ],
        child: const VioletApp(),
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));
    for (int i = 0; i < 3; i++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 60)));
      await tester.pump(const Duration(milliseconds: 200));
    }

    expect(find.text('主界面'), findsOneWidget);
    expect(find.text('走过的轨迹'), findsOneWidget);
    expect(find.text('备份'), findsWidgets);

    await tester.tap(find.text('备份').last);
    await tester.pump(const Duration(milliseconds: 400));
    await tester
        .runAsync(() => Future<void>.delayed(const Duration(milliseconds: 80)));
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('导入 JSON 合并'), findsOneWidget);
    expect(find.text('导出本地文件'), findsOneWidget);
    expect(find.text('回收站'), findsOneWidget);
  });

  testWidgets('新增记录：输入框能真正点进去并输入文字', (WidgetTester tester) async {
    // 真实手机尺寸，避免底部弹窗在 800x600 的默认画布上被挤出可视区。
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    final MemoryDatabase? database = await tester.runAsync(
      () => MemoryDatabase.open(path: inMemoryDatabasePath),
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          memoryDatabaseProvider.overrideWithValue(database!),
        ],
        child: const VioletApp(),
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));
    for (int i = 0; i < 3; i++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 60)));
      await tester.pump(const Duration(milliseconds: 200));
    }

    // 右下角 FAB → 新建编辑页（空状态里也有一个加号图标，取最后一个）。
    await tester.tap(find.byIcon(Icons.add_rounded).last);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 800));

    final Finder titleField = find.byType(TextField).first;
    expect(titleField, findsOneWidget);
    await tester.ensureVisible(titleField);
    await tester.pump(const Duration(milliseconds: 200));

    // 关键回归点：真的用手指点一次输入框。
    // 卡片若铺了覆盖全卡的 InkWell，这里的点击会被吞掉，
    // 输入框拿不到焦点，testTextInput.enterText 会直接失败。
    await tester.tap(titleField);
    await tester.pump(const Duration(milliseconds: 200));
    tester.testTextInput.enterText('今天很温柔');
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.text('今天很温柔'), findsOneWidget);

    final Finder save = find.text('保存这段回忆');
    await tester.ensureVisible(save);
    await tester.pump(const Duration(milliseconds: 200));
    await tester.tap(save);
    await tester.pump(const Duration(milliseconds: 400));
    for (int i = 0; i < 3; i++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 60)));
      await tester.pump(const Duration(milliseconds: 200));
    }
    // 轻提示自带 3 秒计时器，推进假时钟把它走完，避免残留 Timer。
    await tester.pump(const Duration(seconds: 5));

    final int? count = await tester.runAsync(() => database.countAll());
    expect(count, 1);
    expect(find.text('今天很温柔'), findsWidgets);
  });

  testWidgets('编辑守门：未保存草稿关闭前确认，可继续编辑或丢弃', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    final MemoryDatabase? database = await tester.runAsync(
      () => MemoryDatabase.open(path: inMemoryDatabasePath),
    );
    expect(database, isNotNull);
    final int? before = await tester.runAsync(() => database!.countAll());

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          memoryDatabaseProvider.overrideWithValue(database!),
        ],
        child: const VioletApp(),
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));
    for (int i = 0; i < 3; i++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 60)));
      await tester.pump(const Duration(milliseconds: 200));
    }

    await tester.tap(find.byIcon(Icons.add_rounded).last);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 800));

    final Finder titleField = find.byType(TextField).first;
    await tester.ensureVisible(titleField);
    await tester.tap(titleField);
    await tester.pump(const Duration(milliseconds: 200));
    tester.testTextInput.enterText('未保存的草稿');
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.text('未保存的草稿'), findsOneWidget);

    // 系统返回 / 点击遮罩走 Navigator.maybePop，也应被 PopScope 拦住。
    final BuildContext sheetContext = tester.element(find.text('新的回忆'));
    await Navigator.of(sheetContext).maybePop();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('放弃未保存的内容？'), findsOneWidget);

    await tester.tap(find.text('继续编辑'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('放弃未保存的内容？'), findsNothing);
    expect(find.text('未保存的草稿'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.close_rounded));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('放弃未保存的内容？'), findsOneWidget);

    await tester.tap(find.text('丢弃'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('新的回忆'), findsNothing);

    final int? count = await tester.runAsync(() => database.countAll());
    expect(count, before);
  });

  testWidgets('编辑器：次数非法时阻止保存并保留草稿', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    final MemoryDatabase? database = await tester.runAsync(
      () => MemoryDatabase.open(path: inMemoryDatabasePath),
    );
    expect(database, isNotNull);
    final int? before = await tester.runAsync(() => database!.countAll());

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          memoryDatabaseProvider.overrideWithValue(database!),
        ],
        child: const VioletApp(),
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));
    for (int i = 0; i < 3; i++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 60)));
      await tester.pump(const Duration(milliseconds: 200));
    }

    await tester.tap(find.byIcon(Icons.add_rounded).last);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 800));

    final Finder titleField = find.byType(TextField).first;
    await tester.ensureVisible(titleField);
    await tester.tap(titleField);
    await tester.pump(const Duration(milliseconds: 200));
    tester.testTextInput.enterText('次数测试');

    final Finder timesField = find.byType(TextField).at(3);
    await tester.ensureVisible(timesField);
    await tester.tap(timesField);
    await tester.pump(const Duration(milliseconds: 200));
    tester.testTextInput.enterText('abc');
    await tester.pump(const Duration(milliseconds: 200));

    final Finder save = find.text('保存这段回忆');
    await tester.ensureVisible(save);
    await tester.pump(const Duration(milliseconds: 200));
    await tester.tap(save);
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.text('次数需要填写非负整数'), findsOneWidget);
    expect(find.text('新的回忆'), findsOneWidget);

    final int? count = await tester.runAsync(() => database.countAll());
    expect(count, before);
  });

  testWidgets('主界面：年份分隔 / 里程碑星标 / 次数徽章 +1 / 搜索高亮', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    final MemoryDatabase? database = await tester.runAsync(
      () => MemoryDatabase.open(path: inMemoryDatabasePath),
    );
    expect(database, isNotNull);

    await tester.runAsync(() async {
      final MemoryRepository repo = MemoryRepository(database!);
      await repo.save(
        MemoryEntry.fromJson(<String, Object?>{
          'uuid': 'seed-2025',
          'date': '2025.12.31',
          'title': '跨年烟火',
          'details': '在荆州江边看烟火',
          'count': 2,
          'special': true,
        }),
      );
      await repo.save(
        MemoryEntry.fromJson(<String, Object?>{
          'uuid': 'seed-2026',
          'date': '2026.01.02',
          'title': '清晨的粥',
          'details': '武汉热干面很香',
          'times': 1,
        }),
      );
    });

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          memoryDatabaseProvider.overrideWithValue(database!),
        ],
        child: const VioletApp(),
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));
    for (int i = 0; i < 3; i++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 60)));
      await tester.pump(const Duration(milliseconds: 200));
    }

    // 点分隔格式（历史备份的写法）也能被识别：看板不能停留在「没有相聚记录」。
    expect(find.text('还没有相聚记录，写下第一段吧'), findsNothing);
    // 跨年处插入年份分隔，两张卡片分属不同年份。
    expect(find.text('2026'), findsOneWidget);
    expect(find.text('2025'), findsOneWidget);
    // 里程碑卡片日期旁的金色 ✦。
    expect(find.text('✦'), findsOneWidget);

    // 次数徽章点击 +1（同时验证卡片内容仍可点击）。
    expect(find.text('×2'), findsOneWidget);
    await tester.tap(find.text('×2'));
    await tester.pump();
    for (int i = 0; i < 3; i++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 60)));
      await tester.pump(const Duration(milliseconds: 200));
    }
    expect(find.text('×3'), findsOneWidget);
    await tester.pump(const Duration(seconds: 5));

    // 搜索命中词用当前主题的 highlight 铺底高亮。
    await tester.tap(find.byIcon(Icons.search_rounded).first);
    await tester.pump(const Duration(milliseconds: 400));
    await tester.enterText(find.byType(TextField).first, '烟火');
    await tester.pump(const Duration(milliseconds: 300));
    for (int i = 0; i < 3; i++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 60)));
      await tester.pump(const Duration(milliseconds: 200));
    }

    final bool highlighted =
        tester.widgetList<RichText>(find.byType(RichText)).any(
      (RichText rich) {
        bool hit = false;
        rich.text.visitChildren((InlineSpan span) {
          if (span.style?.backgroundColor == Monet.light.highlight) {
            hit = true;
          }
          return !hit;
        });
        return hit;
      },
    );
    expect(highlighted, isTrue);
  });
  testWidgets('主题切换：备份页一键在浅色莫奈与深色紫夜之间切换并持久化', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    addTearDown(
        () => SharedPreferences.setMockInitialValues(<String, Object>{}));

    final MemoryDatabase? database = await tester.runAsync(
      () => MemoryDatabase.open(path: inMemoryDatabasePath),
    );
    expect(database, isNotNull);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          memoryDatabaseProvider.overrideWithValue(database!),
        ],
        child: const VioletApp(),
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));
    for (int i = 0; i < 3; i++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 60)));
      await tester.pump(const Duration(milliseconds: 200));
    }

    // 默认是全新的「浅色莫奈紫」。
    MonetPalette palette = Theme.of(tester.element(find.byType(Scaffold).first))
        .extension<MonetPalette>()!;
    expect(palette.isDark, isFalse);
    expect(palette.canvas, const Color(0xFFF6F3FC));

    // 切到备份页，右上角是日 / 夜开关。
    await tester.tap(find.text('备份').last);
    await tester.pump(const Duration(milliseconds: 400));
    await tester
        .runAsync(() => Future<void>.delayed(const Duration(milliseconds: 80)));
    // PageView 的 animateToPage 结束后还会有一小段 driven activity，
    // 期间 Scrollable 会 IgnorePointer，所以要多推几秒再点。
    await tester.pump(const Duration(seconds: 3));
    expect(find.byIcon(Icons.dark_mode_rounded), findsOneWidget);

    // 真的点一下那个月亮按钮（不是直接调 notifier），顺便验证它可点。
    await tester.tap(find.byIcon(Icons.dark_mode_rounded));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    await tester
        .runAsync(() => Future<void>.delayed(const Duration(milliseconds: 60)));

    palette = Theme.of(tester.element(find.byType(Scaffold).first))
        .extension<MonetPalette>()!;
    expect(palette.isDark, isTrue);
    expect(palette.canvas, const Color(0xFF110D1C));
    expect(find.byIcon(Icons.light_mode_rounded), findsOneWidget);

    final SharedPreferences prefs = await SharedPreferences.getInstance();
    expect(prefs.getBool('theme_dark'), isTrue);
  });
}
