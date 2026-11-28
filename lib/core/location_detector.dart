import 'dart:collection';

import '../models/memory_entry.dart';

/// 从日记里自动识别地点，并聚合成城市足迹。
///
/// 旧备份没有 `location` 字段，标题与正文里却写着「内乡县衙」「武汉之旅」
/// 「荆州秋果酒店」，所以这里优先用显式标签，其次在文本里扫地名。
class LocationDetector {
  const LocationDetector._();

  /// 地名表：按字长倒序匹配，避免「南阳市」被「南阳」截断后残留字符。
  static const List<String> places = <String>[
    '内乡',
    '西峡',
    '淅川',
    '镇平',
    '唐河',
    '新野',
    '邓州',
    '方城',
    '社旗',
    '南召',
    '南阳',
    '郑州',
    '洛阳',
    '开封',
    '信阳',
    '驻马店',
    '平顶山',
    '新乡',
    '焦作',
    '安阳',
    '许昌',
    '漯河',
    '三门峡',
    '商丘',
    '周口',
    '濮阳',
    '鹤壁',
    '济源',
    '武汉',
    '荆州',
    '襄阳',
    '宜昌',
    '十堰',
    '黄冈',
    '孝感',
    '荆门',
    '咸宁',
    '长沙',
    '株洲',
    '湘潭',
    '岳阳',
    '常德',
    '衡阳',
    '西安',
    '成都',
    '重庆',
    '杭州',
    '苏州',
    '南京',
    '北京',
    '上海',
    '广州',
    '深圳',
    '青岛',
    '厦门',
    '天津',
    '昆明',
    '大理',
    '丽江',
    '拉萨',
    '三亚',
  ];

  /// 常见「市 / 县 / 区」后缀，用于兜底抽取。
  static final RegExp _suffix = RegExp(r'([\u4e00-\u9fa5]{2,4})(?:市|县|区)');

  /// 按字长倒序匹配，避免「南阳市」被「南阳」截断后残留字符。
  /// 只排序一次；原实现是 getter，每识别一条记录都要复制并重排 61 个地名。
  static final List<String> _sortedByLength = List<String>.of(places)
    ..sort((String a, String b) => b.length.compareTo(a.length));

  /// 站点 / 场景词，识别出来后不能当作地点。
  static const List<String> _noise = <String>[
    '城市便捷',
    '城市便携',
    '酒店',
    '高铁',
    '车站',
    '县衙',
    '高中',
    '大学',
    '影院',
  ];

  /// 识别一条记录的地点：显式标签 > 地名表 > 「XX市/县/区」兜底。
  static String? detect(MemoryEntry entry) {
    final String? explicit = entry.location?.trim();
    if (explicit != null && explicit.isNotEmpty) {
      // 「荆州·秋果酒店」这类标签，取城市段。
      final String head = explicit.split(RegExp(r'[·・\-—/]')).first.trim();
      return head.isEmpty ? explicit : head;
    }

    final String text = '${entry.title} ${entry.details}';
    for (final String place in _sortedByLength) {
      if (text.contains(place)) return place;
    }

    for (final RegExpMatch match in _suffix.allMatches(text)) {
      final String candidate = match.group(1) ?? '';
      if (candidate.isEmpty) continue;
      if (_noise.any(candidate.contains)) continue;
      return candidate;
    }
    return null;
  }

  /// 把记录按识别出的城市分组，按相聚次数从多到少排序。
  static List<Footprint> aggregate(List<MemoryEntry> entries) {
    final Map<String, Footprint> map = <String, Footprint>{};
    for (final MemoryEntry entry in entries) {
      if (entry.deleted) continue;
      final String city = detect(entry) ?? '未标注';
      final Footprint footprint = map[city] ?? Footprint(city: city);
      footprint.add(entry);
      map[city] = footprint;
    }
    final List<Footprint> list = map.values.toList(growable: false)
      ..sort((Footprint a, Footprint b) {
        final int byVisits = b.visits.compareTo(a.visits);
        if (byVisits != 0) return byVisits;
        return b.lastDate.compareTo(a.lastDate);
      });
    return list;
  }
}

/// 一座城市的足迹汇总。
class Footprint {
  Footprint({required this.city});

  final String city;
  final List<MemoryEntry> _entries = <MemoryEntry>[];

  /// 只读视图。外部直接 add 会绕过极值缓存，所以不暴露可变列表。
  late final List<MemoryEntry> entries =
      UnmodifiableListView<MemoryEntry>(_entries);
  int visits = 0;
  int times = 0;

  /// 覆盖到的不同日期数（同一天多条只算一次相聚日）。
  final Set<int> _days = <int>{};

  DateTime? _firstDate;
  DateTime? _lastDate;
  int _lastUpdatedAt = -1;
  String _highlight = '';

  void add(MemoryEntry entry) {
    _entries.add(entry);
    visits += 1;
    times += entry.times;
    _days.add(entry.dateKey);

    // 聚合时顺手维护极值与代表标题，避免 getter 每次再遍历/排序整组记录。
    final DateTime date = entry.parsedDate;
    if (_firstDate == null || date.isBefore(_firstDate!)) {
      _firstDate = date;
    }
    if (_lastDate == null ||
        date.isAfter(_lastDate!) ||
        // 同一天多条记录时按 updatedAt 取最新，避免依赖不稳定的排序结果。
        (date == _lastDate && entry.updatedAt > _lastUpdatedAt)) {
      _lastDate = date;
      _lastUpdatedAt = entry.updatedAt;
      _highlight = entry.title;
    }
  }

  int get days => _days.length;

  DateTime get firstDate => _firstDate ?? _entries.first.parsedDate;

  DateTime get lastDate => _lastDate ?? _entries.first.parsedDate;

  /// 代表记忆：最后一次相聚的标题。
  String get highlight => _highlight;
}
