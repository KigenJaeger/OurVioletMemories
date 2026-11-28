import 'dart:math' as math;

import 'memory_entry.dart';

/// 一天的亲密 / 相聚强度（0~4 级），用于莫奈紫圆点热力矩阵。
class HeatCell {
  const HeatCell({
    required this.day,
    required this.times,
    required this.visits,
  });

  final DateTime day;
  final int times;
  final int visits;

  /// 0 = 空，1..4 依次加深。
  int get level {
    if (visits == 0 && times == 0) return 0;
    if (times >= 3) return 4;
    if (times == 2) return 3;
    if (times == 1) return 2;
    // 只是见了一面（times == 0）。
    return 1;
  }

  bool get isEmpty => level == 0;
}

/// 把记录摊平成「按天」的矩阵，供 GitHub 风格的圆点热力图使用。
///
/// 列 = 周（从起点所在周的周一开始），行 = 周一…周日。
class HeatmapData {
  HeatmapData({
    required this.weeks,
    required this.start,
    required this.end,
    required this.maxTimes,
    required this.activeDays,
    required this.totalTimes,
  });

  /// 每一列 7 个格子（周一 → 周日），跨年也不会断。
  final List<List<HeatCell?>> weeks;

  final DateTime start;
  final DateTime end;
  final int maxTimes;
  final int activeDays;
  final int totalTimes;

  /// 展示的月份标签：每列对应的月份，用于绘制顶部「2026.09」标尺。
  List<String> get monthLabels {
    final List<String> labels = <String>[];
    int lastMonth = -1;
    for (final List<HeatCell?> week in weeks) {
      final DateTime? first = week
          .whereType<HeatCell>()
          .map((HeatCell c) => c.day)
          .fold<DateTime?>(null, (DateTime? acc, DateTime day) {
        if (acc == null) return day;
        return day.isBefore(acc) ? day : acc;
      });
      final DateTime? any = first ??
          week.fold<DateTime?>(
              null, (DateTime? acc, HeatCell? cell) => acc ?? cell?.day);
      if (any == null) {
        labels.add('');
        continue;
      }
      if (any.month != lastMonth) {
        labels.add('${any.year}.${any.month.toString().padLeft(2, '0')}');
        lastMonth = any.month;
      } else {
        labels.add('');
      }
    }
    return labels;
  }

  /// 两个本地日期之间的整天数；用 UTC 计算，避免夏令时造成的 ±1 小时误差。
  static int _calendarDays(DateTime from, DateTime to) {
    final DateTime a = DateTime.utc(from.year, from.month, from.day);
    final DateTime b = DateTime.utc(to.year, to.month, to.day);
    return b.difference(a).inDays;
  }

  static HeatmapData fromEntries(
    List<MemoryEntry> entries, {
    DateTime? now,
    // 最多画最近 10 年。正常日记远小于这个跨度；0000/0999 这类异常
    // 导入日期也不会再生成几十万个格子把 UI 卡死。
    int trailingWeeks = 520,
  }) {
    final List<MemoryEntry> active =
        entries.where((MemoryEntry e) => !e.deleted).toList(growable: false);

    final Map<int, HeatCell> byDay = <int, HeatCell>{};
    for (final MemoryEntry entry in active) {
      final DateTime date = entry.parsedDate;
      final int key = date.year * 10000 + date.month * 100 + date.day;
      final HeatCell? existing = byDay[key];
      final HeatCell cell = HeatCell(
        day: DateTime(date.year, date.month, date.day),
        times: (existing?.times ?? 0) + entry.times,
        visits: (existing?.visits ?? 0) + 1,
      );
      byDay[key] = cell;
    }

    final DateTime today = now ?? DateTime.now();
    final DateTime todayDate = DateTime(today.year, today.month, today.day);

    DateTime firstDate = todayDate;
    if (active.isNotEmpty) {
      final DateTime earliest = active
          .map((MemoryEntry e) => e.parsedDate)
          .reduce((DateTime a, DateTime b) => a.isBefore(b) ? a : b);
      firstDate = DateTime(earliest.year, earliest.month, earliest.day);
      if (firstDate.isAfter(todayDate)) firstDate = todayDate;
    }

    // 用日历字段加减，而不是 Duration(days:)，跨夏令时也不会少/多一天。
    final DateTime start = DateTime(firstDate.year, firstDate.month,
        firstDate.day - (firstDate.weekday - 1));
    final DateTime end = DateTime(todayDate.year, todayDate.month,
        todayDate.day + (7 - todayDate.weekday));

    // 真正限制最大列数：只保留最近 trailingWeeks 周。原实现用
    // max(trailingWeeks, 距今天数) 再取 min，结果永远等于总周数，
    // 既没有上限，也无法防御异常日期。
    final int totalWeeks = (_calendarDays(start, end) / 7).ceil();
    final int usedWeeks = math.min(totalWeeks, math.max(1, trailingWeeks));
    final DateTime gridStart =
        DateTime(end.year, end.month, end.day - (usedWeeks * 7 - 1));

    final List<List<HeatCell?>> weeks = <List<HeatCell?>>[];
    for (int w = 0; w < usedWeeks; w++) {
      final List<HeatCell?> column = <HeatCell?>[];
      for (int d = 0; d < 7; d++) {
        final DateTime day = DateTime(
            gridStart.year, gridStart.month, gridStart.day + w * 7 + d);
        if (day.isAfter(end) || day.isAfter(todayDate)) {
          column.add(null);
          continue;
        }
        final int key = day.year * 10000 + day.month * 100 + day.day;
        column.add(byDay[key] ?? HeatCell(day: day, times: 0, visits: 0));
      }
      weeks.add(column);
    }

    // 只统计当前网格窗口内的日期，避免上限裁掉旧数据后图例数字对不上。
    final int gridStartKey =
        gridStart.year * 10000 + gridStart.month * 100 + gridStart.day;
    final int todayKey =
        todayDate.year * 10000 + todayDate.month * 100 + todayDate.day;
    int maxTimes = 0;
    int activeDays = 0;
    int totalTimes = 0;
    for (final MapEntry<int, HeatCell> entry in byDay.entries) {
      if (entry.key < gridStartKey || entry.key > todayKey) continue;
      final HeatCell cell = entry.value;
      if (!cell.isEmpty) activeDays += 1;
      totalTimes += cell.times;
      if (cell.times > maxTimes) maxTimes = cell.times;
    }

    return HeatmapData(
      weeks: weeks,
      start: gridStart,
      end: end,
      maxTimes: maxTimes,
      activeDays: activeDays,
      totalTimes: totalTimes,
    );
  }
}
