# Our Violet Memories (Flutter)

暗夜紫绒毛玻璃（Dark Velvet Glassmorphism）风格的私人情侣记忆应用。
首次启动没有任何预置日记；数据保存在本机 SQLite，可通过 JSON 导入 / 导出，或推送到自建 Telegram 机器人。

## 功能

- **时光轴**：相恋天数看板、回忆篇数 / 累计亲密次数 / 足迹地点统计；「全部 / ★ 里程碑 / 地点」胶囊筛选与全文搜索；左侧渐变时间线 + 金色星标节点；里程碑卡片为鎏金描边外发光。
- **足迹与健康看板**：月度亲密 / 见面柱状图、按地点折叠的相聚轨迹、`risk_alert` 记录一键转为 `verified_safe` 并记录复盘备注。
- **备份与云端同步**：Telegram Bot Token / Chat ID 配置、`getMe` 连通性测试、一键 `sendDocument` 推送 `OurVioletMemories_YYYYMMDD_HHmmss.json`、开关式自动静默备份（8 秒防抖）、本地 JSON 导入（按 uuid + `updated_at` 合并前先预览新增/更新条数）、导出到文件或系统分享、回收站恢复 / 彻底删除。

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
    "updated_at": 1790569662000,
    "location": "内乡",
    "safety_tag": "none",
    "media_ids": []
  }
]
```

- 反序列化时 `id` / `uuid` 互为兜底，`times = json['times'] ?? json['count'] ?? 0`；导出时同时写出 `count` 与 `times`，保证老版本可解析。
- `deleted=true` 为软删除，不进入时间轴，只在回收站可见；导出默认包含软删除条目。
- 扩展字段均可缺省：`location`（地点标签）、`safety_tag`（`none` / `protected` / `risk_alert` / `verified_safe`）、`media_ids`。

## Telegram 备份

1. 在 Telegram 找 `@BotFather` 发 `/newbot`，拿到 `123456789:AAH…` 形式的 Bot Token。
2. 找 `@userinfobot` 发一条消息，拿到自己的 Chat ID；推送到频道则填 `-100` 开头的频道 ID，并把机器人加为管理员。
3. 先给机器人发一条消息（否则它无权私聊你），再在「备份」Tab 点「测试连接」。

## 运行

```bash
flutter pub get
flutter run
```

## 检查

```bash
flutter analyze
flutter test
flutter build apk --release --target-platform android-arm64 --split-per-abi
```

> 本机构建备注：`pubspec.yaml` 里的 `dependency_overrides: sqflite_android: 2.4.0` 不可删除
> （本机 android-36 platform 由 android-34 复制而来，2.4.6 依赖的 `Locale.of` / `BAKLAVA` 符号不存在）。
