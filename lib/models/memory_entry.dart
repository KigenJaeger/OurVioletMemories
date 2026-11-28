import 'dart:convert';
import 'dart:math' as math;

/// 私密记录的安全防护状态标记。
enum SafetyTag {
  none('none', '无标记'),
  protected('protected', '全程防护'),
  riskAlert('risk_alert', '需关注复盘'),
  verifiedSafe('verified_safe', '已确认安全');

  const SafetyTag(this.wire, this.label);

  /// JSON / 数据库中的实际取值，保持与旧备份文件一致。
  final String wire;

  /// 中文展示文案。
  final String label;

  bool get needsReview => this == SafetyTag.riskAlert;

  static SafetyTag fromWire(Object? value) {
    if (value is String) {
      final normalized = value.trim().toLowerCase();
      for (final tag in SafetyTag.values) {
        if (tag.wire == normalized || tag.name.toLowerCase() == normalized) {
          return tag;
        }
      }
      if (normalized == 'risk' ||
          normalized == 'alert' ||
          normalized == 'risk-alert') {
        return SafetyTag.riskAlert;
      }
      if (normalized == 'safe' ||
          normalized == 'verified' ||
          normalized == 'verified-safe') {
        return SafetyTag.verifiedSafe;
      }
      if (normalized == 'protect') {
        return SafetyTag.protected;
      }
    }
    return SafetyTag.none;
  }
}

/// 单条回忆记录。
///
/// 字段与旧版 Android 应用导出的 `OurVioletMemories_*.json` 完全兼容：
/// `uuid` 与 `id` 同时解析、`count` 与 `times` 冗余字段统一收口到 [times]，
/// 导出时两个字段都会写回，避免老版本解析失败。
class MemoryEntry {
  const MemoryEntry({
    required this.uuid,
    required this.date,
    required this.title,
    required this.details,
    this.times = 0,
    this.special = false,
    this.deleted = false,
    this.deletedAt,
    this.updatedAt = 0,
    this.location,
    this.safetyTag = SafetyTag.none,
    this.mediaIds = const <String>[],
    this.dateKeyOverride,
    this.parsedDateOverride,
  });

  final String uuid;

  /// 形如 `2023.03.27` 的日期字符串，保持原始写法以便无损导出。
  final String date;
  final String title;
  final String details;

  /// 亲密次数。历史数据里 `count` / `times` 冗余，统一读入这里。
  final int times;

  /// 里程碑（时间轴金色星标 + 鎏金描边）。
  final bool special;

  /// 软删除标记，为 true 时进入回收站。
  final bool deleted;
  final int? deletedAt;

  /// 毫秒时间戳，用于覆盖合并时判断新旧。
  final int updatedAt;

  /// 地点标签，如 `内乡`、`荆州·秋果酒店`。
  final String? location;

  final SafetyTag safetyTag;

  /// 关联的加密保险箱媒体 ID。
  final List<String> mediaIds;

  /// 预计算的 `yyyyMMdd`：数据库读取时来自 `date_key` 列，
  /// JSON 导入时由 [fromJson] 顺手算好，避免 getter 反复解析日期字符串。
  final int? dateKeyOverride;

  /// 与 [dateKeyOverride] 配套的已解析日期，避免 `parseDate` 再次分配。
  final DateTime? parsedDateOverride;

  /// `uuid` 的别名，保证旧代码里 `entry.id` 依旧可用。
  String get id => uuid;

  bool get isMilestone => special;
  bool get isRisk => safetyTag == SafetyTag.riskAlert;
  bool get hasMedia => mediaIds.isNotEmpty;

  DateTime get parsedDate =>
      parsedDateOverride ?? parseDate(date) ?? DateTime(1970);

  /// 用于数据库排序的 `yyyyMMdd` 整数。
  int get dateKey {
    final int? cached = dateKeyOverride;
    if (cached != null) return cached;
    final d = parsedDate;
    return d.year * 10000 + d.month * 100 + d.day;
  }

  /// 距今天数，未来日期返回负数。
  int get daysSince => DateTime.now().difference(parsedDate).inDays;

  int get anniversary {
    final now = DateTime.now();
    final start = parsedDate;
    var years = now.year - start.year;
    if (now.month < start.month ||
        (now.month == start.month && now.day < start.day)) {
      years -= 1;
    }
    return math.max(years, 0);
  }

  /// 空壳新增草稿：日期取今天，其它字段留白。
  factory MemoryEntry.draft({DateTime? now}) {
    final stamp = now ?? DateTime.now();
    return MemoryEntry(
      uuid: 'm_${stamp.microsecondsSinceEpoch}',
      date: formatDate(stamp),
      title: '',
      details: '',
      updatedAt: stamp.millisecondsSinceEpoch,
    );
  }

  factory MemoryEntry.fromJson(Map<String, dynamic> json) {
    final uuid = _asString(json['uuid']) ??
        _asString(json['id']) ??
        'm_${DateTime.now().microsecondsSinceEpoch}';
    final String dateText =
        _asDateString(json['date']) ?? formatDate(DateTime.now());
    final DateTime? parsed = parseDate(dateText);
    return MemoryEntry(
      uuid: uuid,
      date: dateText,
      parsedDateOverride: parsed,
      dateKeyOverride: parsed == null
          ? null
          : parsed.year * 10000 + parsed.month * 100 + parsed.day,
      title: _asString(json['title']) ?? '',
      details: _asString(json['details']) ?? '',
      times: _asInt(json['times']) ?? _asInt(json['count']) ?? 0,
      special: _asBool(json['special']),
      deleted: _asBool(json['deleted']),
      deletedAt: _asInt(json['deleted_at']),
      // 旧格式（例如原生 Android 版）没有 updated_at。按 0 处理，让它在
      // 合并时永远落后于本地记录，避免重试迁移时覆盖用户后来的编辑。
      updatedAt: _asInt(json['updated_at']) ?? _asInt(json['updatedAt']) ?? 0,
      location: _asString(json['location']),
      safetyTag: SafetyTag.fromWire(json['safety_tag'] ?? json['safetyTag']),
      mediaIds: _asStringList(json['media_ids'] ?? json['mediaIds']),
    );
  }

  /// 导出格式：同时写 `uuid`/`id`、`count`/`times`，旧版本仍可解析。
  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'uuid': uuid,
      'id': uuid,
      'date': date,
      'title': title,
      'details': details,
      'count': times,
      'times': times,
      'special': special,
      'deleted': deleted,
      'updated_at': updatedAt,
      'location': location,
      'safety_tag': safetyTag.wire,
      'media_ids': List<String>.of(mediaIds),
      if (deletedAt != null) 'deleted_at': deletedAt,
    };
  }

  static const Object _unset = Object();

  MemoryEntry copyWith({
    String? uuid,
    String? date,
    String? title,
    String? details,
    int? times,
    bool? special,
    bool? deleted,
    Object? deletedAt = _unset,
    int? updatedAt,
    Object? location = _unset,
    SafetyTag? safetyTag,
    List<String>? mediaIds,
  }) {
    return MemoryEntry(
      uuid: uuid ?? this.uuid,
      date: date ?? this.date,
      title: title ?? this.title,
      details: details ?? this.details,
      times: times ?? this.times,
      special: special ?? this.special,
      deleted: deleted ?? this.deleted,
      deletedAt:
          identical(deletedAt, _unset) ? this.deletedAt : deletedAt as int?,
      updatedAt: updatedAt ?? this.updatedAt,
      location:
          identical(location, _unset) ? this.location : location as String?,
      safetyTag: safetyTag ?? this.safetyTag,
      mediaIds: mediaIds ?? this.mediaIds,
      // 日期变了就不能沿用旧的解析结果，否则 dateKey 会指向旧日期。
      dateKeyOverride: date == null ? dateKeyOverride : null,
      parsedDateOverride: date == null ? parsedDateOverride : null,
    );
  }

  /// 30 天回收站：超过保留期即视为可彻底清除。
  bool get isExpiredInTrash {
    if (!deleted) return false;
    final since = deletedAt ?? updatedAt;
    if (since <= 0) return false;
    return DateTime.now().millisecondsSinceEpoch - since >
        const Duration(days: 30).inMilliseconds;
  }

  @override
  String toString() =>
      'MemoryEntry($uuid, $date, $title, times=$times, special=$special, deleted=$deleted)';

  // ---------------------------------------------------------------- helpers

  static String formatDate(DateTime date) {
    final y = date.year.toString().padLeft(4, '0');
    final m = date.month.toString().padLeft(2, '0');
    final d = date.day.toString().padLeft(2, '0');
    return '$y.$m.$d';
  }

  static final RegExp _dateSeparator = RegExp(r'[.\-/\s]+');

  /// 日期字符串的解析缓存。日记里的日期重复度很高，缓存后每次 `dateKey`
  /// 只是一次 Map 查找；上限防止异常导入把缓存撑大。
  static final Map<String, DateTime> _parsedDateCache = <String, DateTime>{};
  static const int _parsedDateCacheLimit = 4096;

  /// 兼容 `2023.03.27`、`2023-3-27`、`2023/03/27`。
  static DateTime? parseDate(String? raw) {
    if (raw == null) return null;
    final String text = raw.trim();
    if (text.isEmpty) return null;

    final DateTime? cached = _parsedDateCache[text];
    if (cached != null) return cached;

    final DateTime? parsed = _parseDateUncached(text);
    if (parsed != null) {
      if (_parsedDateCache.length >= _parsedDateCacheLimit) {
        _parsedDateCache.clear();
      }
      _parsedDateCache[text] = parsed;
    }
    return parsed;
  }

  static DateTime? _parseDateUncached(String text) {
    // 绝大多数记录是 `yyyy.MM.dd`，走子串解析，避免 RegExp + split。
    if (text.length >= 10) {
      final int sep1 = text.codeUnitAt(4);
      final int sep2 = text.codeUnitAt(7);
      final bool isSeparator = sep1 == 0x2E || sep1 == 0x2D || sep1 == 0x2F;
      if (isSeparator && sep1 == sep2) {
        // 必须是四位纯数字年份；-999.12.31 这类带符号写法旧实现会拒绝。
        final bool fourDigitYear = _isFourDigitYear(text);
        final int? year =
            fourDigitYear ? int.tryParse(text.substring(0, 4)) : null;
        final int? month = int.tryParse(text.substring(5, 7));
        final int? day = int.tryParse(text.substring(8, 10));
        if (year != null &&
            month != null &&
            day != null &&
            _isValidDate(month, day) &&
            // 保持旧行为：第 10 位后如果是 T / 数字等非分隔字符，
            // 旧实现会把它们粘在“日”上导致解析失败，这里也回退慢路径。
            _hasCleanDateTail(text)) {
          return DateTime(year, month, day);
        }
      }
    }

    final List<String> parts = text.split(_dateSeparator);
    if (parts.length < 3) return null;
    final int? year = int.tryParse(parts[0]);
    final int? month = int.tryParse(parts[1]);
    final int? day = int.tryParse(parts[2]);
    if (year == null || month == null || day == null) return null;
    if (!_isValidDate(month, day)) return null;
    return DateTime(year, month, day);
  }

  static bool _isValidDate(int month, int day) =>
      month >= 1 && month <= 12 && day >= 1 && day <= 31;

  static bool _isFourDigitYear(String text) {
    for (int i = 0; i < 4; i++) {
      final int c = text.codeUnitAt(i);
      if (c < 0x30 || c > 0x39) return false;
    }
    return true;
  }

  /// 快速路径只认 `yyyy[./-]MM[./-]dd`，第 10 位之后必须已经结束，
  /// 或者是旧实现会当作分隔符的字符（`. - /` 或空白）。
  static bool _hasCleanDateTail(String text) {
    if (text.length == 10) return true;
    final int c = text.codeUnitAt(10);
    return c == 0x2E || // .
        c == 0x2D || // -
        c == 0x2F || // /
        c == 0x20 || // space
        c == 0x09 || // tab
        c == 0x0A || // LF
        c == 0x0D; // CR
  }

  /// 解析裸数组、`{"memories": [...]}` 或单个对象三种形态。
  static List<MemoryEntry> listFromJson(String raw) {
    final dynamic decoded = _decode(raw);
    final List<dynamic> items;
    if (decoded is List) {
      items = decoded;
    } else if (decoded is Map) {
      final dynamic nested =
          decoded['memories'] ?? decoded['records'] ?? decoded['data'];
      if (nested is List) {
        items = nested;
      } else {
        items = <dynamic>[decoded];
      }
    } else {
      items = const <dynamic>[];
    }

    final result = <MemoryEntry>[];
    for (final item in items) {
      if (item is Map) {
        result.add(MemoryEntry.fromJson(item.cast<String, dynamic>()));
      }
    }
    return result;
  }

  static String listToJson(List<MemoryEntry> entries, {bool pretty = true}) {
    final list = entries.map((e) => e.toJson()).toList(growable: false);
    return pretty
        ? const JsonEncoder.withIndent('  ').convert(list)
        : jsonEncode(list);
  }

  static dynamic _decode(String raw) {
    try {
      return jsonDecode(raw);
    } on FormatException {
      return null;
    }
  }

  static String? _asString(Object? value) {
    if (value == null) return null;
    if (value is String) {
      final trimmed = value.trim();
      return trimmed.isEmpty ? null : trimmed;
    }
    return value.toString();
  }

  static int? _asInt(Object? value) {
    if (value == null) return null;
    if (value is int) return value;
    if (value is num) return value.round();
    if (value is String) return int.tryParse(value.trim());
    return null;
  }

  static bool _asBool(Object? value) {
    if (value is bool) return value;
    if (value is num) return value != 0;
    if (value is String) {
      final v = value.trim().toLowerCase();
      return v == 'true' || v == '1' || v == 'yes';
    }
    return false;
  }

  static List<String> _asStringList(Object? value) {
    if (value is List) {
      return value
          .whereType<Object>()
          .map((e) => e.toString())
          .where((e) => e.isNotEmpty)
          .toList(growable: false);
    }
    if (value is String && value.trim().isNotEmpty) {
      return value
          .split(RegExp(r'[,\s]+'))
          .map((e) => e.trim())
          .where((e) => e.isNotEmpty)
          .toList(growable: false);
    }
    return const <String>[];
  }

  static String? _asDateString(Object? value) {
    if (value is num) {
      return formatDate(DateTime.fromMillisecondsSinceEpoch(value.toInt()));
    }
    if (value is String) {
      final parsed = parseDate(value);
      if (parsed != null) return value.trim();
    }
    return null;
  }
}
