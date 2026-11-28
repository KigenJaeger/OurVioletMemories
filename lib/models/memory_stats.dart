import '../core/app_constants.dart';
import '../core/location_detector.dart';
import '../models/memory_entry.dart';

/// 首页横幅与「走过的轨迹」页所需的聚合结果。
class MemoryStats {
  const MemoryStats({
    required this.totalEntries,
    required this.totalTimes,
    required this.milestoneCount,
    required this.cityCount,
    required this.daysTogether,
    required this.monthsTogether,
    required this.monthly,
    required this.footprints,
  });

  final int totalEntries;
  final int totalTimes;
  final int milestoneCount;

  /// 识别出来的城市数量（不含「未标注」）。
  final int cityCount;

  /// 从相恋起点算起的自然天数。
  final int daysTogether;

  /// 从相恋起点算起的自然月数（跨年累加，不是「有记录的月份数」）。
  final int monthsTogether;

  /// 按 `YYYY.MM` 聚合：每月亲密次数与见面频次。
  final List<MonthBucket> monthly;

  /// 按城市聚合的足迹。
  final List<Footprint> footprints;

  /// `44 个月`（三年八个月）这类人类可读描述。
  String get spanLabel {
    final int years = monthsTogether ~/ 12;
    final int months = monthsTogether % 12;
    if (years == 0) return '$months 个月';
    if (months == 0) return '$years 年';
    return '$years 年 $months 个月';
  }

  static MemoryStats fromEntries(List<MemoryEntry> entries, {DateTime? now}) {
    final List<MemoryEntry> active =
        entries.where((MemoryEntry e) => !e.deleted).toList(growable: false);
    final Map<String, MonthBucket> months = <String, MonthBucket>{};
    int totalTimes = 0;
    int milestones = 0;

    for (final MemoryEntry entry in active) {
      totalTimes += entry.times;
      if (entry.special) milestones += 1;

      final DateTime date = entry.parsedDate;
      final String key =
          '${date.year}.${date.month.toString().padLeft(2, '0')}';
      final MonthBucket bucket = months[key] ?? MonthBucket(month: key);
      bucket.add(entry);
      months[key] = bucket;
    }

    final List<MonthBucket> monthList = months.values.toList(growable: false)
      ..sort((MonthBucket a, MonthBucket b) => a.month.compareTo(b.month));

    final List<Footprint> footprints = LocationDetector.aggregate(active);

    final DateTime today = now ?? DateTime.now();
    final int days = _daysBetween(loveStartDate, today);

    return MemoryStats(
      totalEntries: active.length,
      totalTimes: totalTimes,
      milestoneCount: milestones,
      cityCount: footprints.where((Footprint f) => f.city != '未标注').length,
      daysTogether: days < 0 ? 0 : days,
      monthsTogether: _monthsBetween(loveStartDate, today),
      monthly: monthList,
      footprints: footprints,
    );
  }

  /// 整天数差（只按日期，不看时分）。
  static int _daysBetween(DateTime from, DateTime to) {
    final DateTime a = DateTime(from.year, from.month, from.day);
    final DateTime b = DateTime(to.year, to.month, to.day);
    return b.difference(a).inDays;
  }

  /// 自然月差：跨年累加，不足一天按上月计。
  static int _monthsBetween(DateTime from, DateTime to) {
    int months = (to.year - from.year) * 12 + (to.month - from.month);
    if (to.day < from.day) months -= 1;
    return months < 0 ? 0 : months;
  }

  static const MemoryStats empty = MemoryStats(
    totalEntries: 0,
    totalTimes: 0,
    milestoneCount: 0,
    cityCount: 0,
    daysTogether: 0,
    monthsTogether: 0,
    monthly: <MonthBucket>[],
    footprints: <Footprint>[],
  );
}

/// 单月聚合。
class MonthBucket {
  MonthBucket({required this.month});

  /// 形如 `2026.09`。
  final String month;
  int times = 0;
  int visits = 0;
  final List<MemoryEntry> entries = <MemoryEntry>[];

  void add(MemoryEntry entry) {
    times += entry.times;
    visits += 1;
    entries.add(entry);
  }
}
