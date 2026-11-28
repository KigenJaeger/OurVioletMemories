# Flutter 液态玻璃空壳重构 Implementation Plan

> **For Claude:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan task-by-task.

**Goal:** 把原 Android 单文件日记 App（`app/src/main/java/com/love/violetmemories/MainActivity.java`）重构为 Flutter 应用：iOS 液态玻璃视觉 + 弹簧/弹性动画 + 空壳（零预置日记），数据格式严格对齐用户提供的 JSON。

**Architecture:** 纯 Flutter（MaterialApp 外壳 + CustomScrollView 页面），`lib/` 下按 `models / services / theme / widgets / screens` 分层。数据模型 `Memory` 以用户 JSON 字段为唯一契约；`StorageService` 用 SharedPreferences 存 JSON 数组并支持软删除；视觉层用 `BackdropFilter` 模糊 + 半透明渐变 + 高光描边模拟液态玻璃，动画层用 `SpringSimulation` 与 `Curves.elasticOut` 做按压/入场/转场弹性。

**Tech Stack:** Flutter 3.x / Dart 3.4+，`shared_preferences`、`file_picker`、`path_provider`、`flutter_lints`。

---

## Constraints（必须遵守）

1. **空壳**：不得写入任何日记内容、示例记录、`defaultRecords()`。首次启动列表为空，只显示「续写新篇章」入口和空状态引导。
2. **数据格式契约**（来自用户提供的 JSON，不可增删改字段名）：
   `uuid(String) / id(String) / date(String "yyyy.MM.dd") / title(String) / details(String) / count(int) / times(int) / special(bool) / deleted(bool) / updated_at(int 毫秒时间戳)`。
3. **删除是软删除**：置 `deleted=true`，不物理移除（与给定格式一致）。
4. **本地环境限制**：当前机器未安装 `flutter` / `dart`（`flutter --version` 与 `dart --version` 均报 “not recognized”），无法在本会话内执行编译/分析/测试。所有验证命令供用户在已安装 Flutter 的机器执行；本会话只做静态检查（grep / 文件核对）。
5. 保留原 Android 目录作为历史参考，但 Flutter 工程根目录现在就是仓库根；平台运行目录由 `flutter create .` 生成（见 Task 5）。

## Current state（本计划制定前已完成，勿重做）

| 文件 | 作用 |
| --- | --- |
| `pubspec.yaml` | Flutter 依赖与 SDK 约束 |
| `analysis_options.yaml` | flutter_lints 规则 |
| `.gitignore` | Flutter 忽略项 |
| `lib/models/memory.dart` | `Memory` 模型 + JSON 序列化 + 日期/天数工具 |
| `lib/services/storage_service.dart` | SharedPreferences 存储、upsert、软删除、导入导出 |
| `lib/theme/glass_theme.dart` | 紫罗兰配色与 `ThemeData` |
| `lib/theme/spring.dart` | `SpringSimulator`、`springRoute`（弹簧转场） |
| `lib/widgets/glass.dart` | `LiquidBackground`、`GlassPanel`、`GlassButton`、`GlassPill` |
| `lib/widgets/spring_in.dart` | `SpringIn` 列表错峰弹簧入场 |
| `lib/screens/home_screen.dart` | 首页（含 header、卡片列表、添加、导入导出、内联 SpringIn **待去重**） |
| `lib/screens/detail_screen.dart` | 详情页（含统计、编辑、删除确认） |

---

## Task 1: 去除 `SpringIn` 重复定义

**Files:**
- Modify: `lib/screens/home_screen.dart`（删除文件末尾内联的 `SpringIn` / `_SpringInState` 类，改为 import）
- Modify: `lib/screens/detail_screen.dart`（补充 import）

**Step 1: 修改 `lib/screens/home_screen.dart` 的 import 区**

在 `import '../widgets/glass.dart';` 之后新增：

```dart
import '../widgets/spring_in.dart';
```

**Step 2: 删除 `lib/screens/home_screen.dart` 文件末尾从 `/// 逐个弹出的弹簧入场动画（带错峰延迟）。` 开始到文件结束的整个 `class SpringIn` 与 `class _SpringInState` 定义**（已迁移到 `lib/widgets/spring_in.dart`，避免两处定义冲突）。

**Step 3: 修改 `lib/screens/detail_screen.dart` 的 import 区**

在 `import '../widgets/glass.dart';` 之后新增：

```dart
import '../widgets/spring_in.dart';
```

**Step 4: 静态验证（本会话可执行）**

Run: `grep -R "class SpringIn" lib/`（Windows PowerShell: `Select-String -Path lib\**\*.dart -Pattern "class SpringIn"`）
Expected: 仅 `lib/widgets/spring_in.dart` 命中一次。

**Step 5: Commit**

```bash
git add lib/screens/home_screen.dart lib/screens/detail_screen.dart lib/widgets/spring_in.dart
git commit -m "refactor: deduplicate SpringIn widget"
```

---

## Task 2: 创建编辑/新增页 `lib/screens/editor_screen.dart`

**Files:**
- Create: `lib/screens/editor_screen.dart`

**Step 1: 写入完整实现**

```dart
import 'package:flutter/material.dart';

import '../models/memory.dart';
import '../services/storage_service.dart';
import '../theme/glass_theme.dart';
import '../widgets/glass.dart';
import '../widgets/spring_in.dart';

class EditorScreen extends StatefulWidget {
  final StorageService storage;
  final Memory? item;

  const EditorScreen({super.key, required this.storage, this.item});

  @override
  State<EditorScreen> createState() => _EditorScreenState();
}

class _EditorScreenState extends State<EditorScreen> {
  late final TextEditingController _date;
  late final TextEditingController _title;
  late final TextEditingController _count;
  late final TextEditingController _times;
  late final TextEditingController _details;
  late bool _special;
  bool _saving = false;

  bool get _editing => widget.item != null;

  @override
  void initState() {
    super.initState();
    final Memory? m = widget.item;
    _date = TextEditingController(text: m?.date ?? Memory.formatDate(DateTime.now()));
    _title = TextEditingController(text: m?.title ?? '');
    _count = TextEditingController(text: (m?.count ?? 0).toString());
    _times = TextEditingController(text: (m?.times ?? 0).toString());
    _details = TextEditingController(text: m?.details ?? '');
    _special = m?.special ?? false;
  }

  @override
  void dispose() {
    _date.dispose();
    _title.dispose();
    _count.dispose();
    _times.dispose();
    _details.dispose();
    super.dispose();
  }

  void _toast(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        backgroundColor: GlassColors.violetDeep.withOpacity(0.9),
      ),
    );
  }

  Future<void> _save() async {
    final String date = _date.text.trim();
    final String title = _title.text.trim();
    final String details = _details.text.trim();
    if (date.isEmpty || title.isEmpty || details.isEmpty) {
      _toast('日期、标题、内容都要填写');
      return;
    }
    if (Memory.parseDate(date) == null) {
      _toast('日期格式应为 2026.05.20');
      return;
    }
    setState(() => _saving = true);
    final Memory base = widget.item ?? Memory.draft();
    final Memory updated = base.copyWith(
      date: date,
      title: title,
      details: details,
      count: int.tryParse(_count.text.trim()) ?? 0,
      times: int.tryParse(_times.text.trim()) ?? 0,
      special: _special,
      deleted: false,
      updatedAt: DateTime.now().millisecondsSinceEpoch,
    );
    await widget.storage.upsert(updated);
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final double bottom = MediaQuery.of(context).padding.bottom;
    return Scaffold(
      extendBodyBehindAppBar: true,
      backgroundColor: Colors.transparent,
      body: LiquidBackground(
        child: SafeArea(
          bottom: false,
          child: CustomScrollView(
            physics: const BouncingScrollPhysics(),
            slivers: <Widget>[
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 18, 20, 8),
                  child: Row(
                    children: <Widget>[
                      GlassButton(
                        label: '返回',
                        icon: Icons.chevron_left_rounded,
                        color: GlassColors.violetDeep,
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                        onPressed: () => Navigator.pop(context),
                      ),
                      const SizedBox(width: 12),
                      Text(
                        _editing ? '修改记忆' : '新增回忆',
                        style: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w700,
                          color: GlassColors.ink,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              _field('日期', _date, hint: '例如 2026.05.20', index: 1),
              _field('标题', _title, hint: '给这一天起个名字', index: 2),
              _field('相拥次数', _count, hint: '0', index: 3, type: TextInputType.number),
              _field('次数（times）', _times, hint: '0', index: 4, type: TextInputType.number),
              _field('内容', _details, hint: '写下这段回忆', index: 5, maxLines: 6),
              SliverToBoxAdapter(
                child: SpringIn(
                  index: 6,
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(20, 18, 20, bottom + 36),
                    child: GlassPanel(
                      radius: 18,
                      blur: 10,
                      fill: GlassColors.glassStrong,
                      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
                      child: Row(
                        children: <Widget>[
                          const Text('纪念日', style: TextStyle(color: GlassColors.ink, fontWeight: FontWeight.w600)),
                          const Spacer(),
                          Switch(
                            value: _special,
                            activeColor: GlassColors.violet,
                            onChanged: (bool v) => setState(() => _special = v),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              SliverToBoxAdapter(
                child: SpringIn(
                  index: 7,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 18, 20, 0),
                    child: GlassButton(
                      label: _saving ? '保存中…' : (_editing ? '保存修改' : '保存记忆'),
                      icon: Icons.check_rounded,
                      filled: true,
                      onPressed: _saving ? () {} : _save,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _field(
    String label,
    TextEditingController controller, {
    required int index,
    String hint = '',
    int maxLines = 1,
    TextInputType type = TextInputType.text,
  }) {
    return SliverToBoxAdapter(
      child: SpringIn(
        index: index,
        child: GlassPanel(
          radius: 20,
          margin: const EdgeInsets.fromLTRB(20, 14, 20, 0),
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                label,
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: GlassColors.muted,
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: controller,
                hintText: hint,
                maxLines: maxLines,
                keyboardType: type,
                style: const TextStyle(fontSize: 15, color: GlassColors.ink),
                decoration: const InputDecoration(
                  hintStyle: TextStyle(color: GlassColors.muted),
                  border: InputBorder.none,
                  isDense: true,
                  contentPadding: EdgeInsets.zero,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
```

**Step 2: 静态核对**

Run: `Select-String -Path lib\screens\editor_screen.dart -Pattern "uuid|updated_at|deleted|special|times"`
Expected: 所有字段都通过 `copyWith` / `Memory.draft()` 落盘，无硬编码日记文本。

**Step 3: Commit**

```bash
git add lib/screens/editor_screen.dart
git commit -m "feat: add liquid-glass memory editor with spring entrance"
```

---

## Task 3: 创建应用入口 `lib/main.dart`

**Files:**
- Create: `lib/main.dart`

**Step 1: 写入完整实现**

```dart
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'screens/home_screen.dart';
import 'services/storage_service.dart';
import 'theme/glass_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final StorageService storage = await StorageService.create();

  await SystemChrome.setPreferredOrientations(<DeviceOrientation>[
    DeviceOrientation.portraitUp,
    DeviceOrientation.portraitDown,
  ]);
  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: Brightness.dark,
    systemNavigationBarColor: Colors.transparent,
    systemNavigationBarIconBrightness: Brightness.dark,
  ));

  runApp(VioletApp(storage: storage));
}

class VioletApp extends StatelessWidget {
  final StorageService storage;

  const VioletApp({super.key, required this.storage});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Our Violet Memories',
      debugShowCheckedModeBanner: false,
      theme: GlassTheme.light,
      home: HomeScreen(storage: storage),
    );
  }
}
```

**Step 2: Commit**

```bash
git add lib/main.dart
git commit -m "feat: wire flutter app entry with glass theme"
```

---

## Task 4: 添加模型单元测试

**Files:**
- Create: `test/memory_test.dart`

**Step 1: 写测试（先失败）**

```dart
import 'package:flutter_test/flutter_test.dart';
import 'package:our_violet_memories/models/memory.dart';

void main() {
  test('JSON round-trip preserves every field of the given format', () {
    const Memory m = Memory(
      uuid: 'legacy-101',
      id: 'legacy-101',
      date: '2023.03.27',
      title: '相恋之始',
      details: '在内乡高中的校园里，我们正式确定了情侣关系。',
      count: 0,
      times: 0,
      special: true,
      deleted: false,
      updatedAt: 1790569662000,
    );

    final Map<String, dynamic> json = m.toJson();
    expect(json.keys, containsAll(<String>[
      'uuid', 'id', 'date', 'title', 'details',
      'count', 'times', 'special', 'deleted', 'updated_at',
    ]));

    final Memory back = Memory.fromJson(json);
    expect(back.uuid, 'legacy-101');
    expect(back.date, '2023.03.27');
    expect(back.special, isTrue);
    expect(back.deleted, isFalse);
    expect(back.updatedAt, 1790569662000);
  });

  test('listFromJson parses an array and soft-delete flag is respected', () {
    const String raw = '[{"uuid":"a","id":"a","date":"2026.01.01",'
        '"title":"t","details":"d","count":1,"times":1,'
        '"special":false,"deleted":true,"updated_at":1}]';
    final List<Memory> list = Memory.listFromJson(raw);
    expect(list, hasLength(1));
    expect(list.single.deleted, isTrue);
  });

  test('parseDate rejects malformed input', () {
    expect(Memory.parseDate('2026.05.20'), isNotNull);
    expect(Memory.parseDate('not-a-date'), isNull);
  });
}
```

**Step 2: 在用户机器运行测试**

Run: `flutter test test/memory_test.dart`
Expected: PASS（3 tests）。若提示包名不匹配，确认 `pubspec.yaml` 的 `name: our_violet_memories` 与 import 一致。

**Step 3: Commit**

```bash
git add test/memory_test.dart
git commit -m "test: cover Memory JSON contract"
```

---

## Task 5: 生成平台运行目录（android / ios）

**Files:**
- Generate: `android/` 与 `ios/`（Flutter 标准脚手架）

**Step 1: 用 Flutter 生成平台目录（不覆盖 `lib/`）**

Run（在用户机器、仓库根目录）:

```bash
flutter create . --project-name our_violet_memories --platforms android,ios
```

该命令只补齐 `android/`、`ios/` 与 `.metadata`，保留现有 `lib/`、`pubspec.yaml`。

**Step 2: 校验生成的 Android 入口包名**

Run: `Select-String -Path android\app\src\main\AndroidManifest.xml -Pattern "package|applicationId"`
Expected: applicationId 为 `com.love.violetmemories`（如需一致，手动改 `android/app/build.gradle` 的 `applicationId` 与 namespace）。

**Step 3: Commit**

```bash
git add android ios .metadata
git commit -m "chore: scaffold flutter android/ios runners"
```

---

## Task 6: 更新 README 为 Flutter 说明

**Files:**
- Modify: `README.md`

**Step 1: 用以下内容整体替换**

```markdown
# Our Violet Memories (Flutter)

iOS 液态玻璃风格的「空壳」情侣纪念日应用：弹簧/弹性动画、毛玻璃卡片、错峰入场与转场。
首次启动没有任何预置日记；通过「导入记忆」载入符合下述格式的 JSON。

## 数据格式

```json
[
  {
    "uuid": "legacy-101",
    "id": "legacy-101",
    "date": "2023.03.27",
    "title": "相恋之始",
    "details": "...",
    "count": 0,
    "times": 0,
    "special": true,
    "deleted": false,
    "updated_at": 1790569662000
  }
]
```

`deleted=true` 表示软删除，不会出现在列表中。

## 运行

```bash
flutter pub get
flutter run
```

## 检查

```bash
flutter analyze
flutter test
flutter build apk --release
```
```

**Step 2: Commit**

```bash
git add README.md
git commit -m "docs: rewrite README for flutter shell"
```

---

## Task 7: 端到端验收（用户机器）

**Step 1:** `flutter pub get`
Expected: 依赖解析成功，无版本冲突。

**Step 2:** `flutter analyze`
Expected: `No issues found!`。若有 lint 提示，按 `analysis_options.yaml` 逐条修正（优先修 `unused_import`、`prefer_const_constructors`）。

**Step 3:** `flutter test`
Expected: 全部通过。

**Step 4:** `flutter run` 手动验收清单
- 首页无预置卡片，仅 header + 「续写新篇章」+ 导出/导入。
- 卡片/按钮入场与按压有弹性回弹，页面转场有轻微过冲。
- 背景有缓慢漂浮光斑；卡片有毛玻璃模糊与高光描边。
- 新增 → 填写 → 保存后卡片以弹簧动画出现；详情页统计天数/周年。
- 删除后卡片消失（软删除，导出 JSON 中 `deleted=true`）。
- 导出的 JSON 字段与上文契约完全一致；重新导入可还原。

**Step 5:** 最终 commit

```bash
git add -A
git commit -m "feat: complete flutter liquid-glass shell refactor"
```
