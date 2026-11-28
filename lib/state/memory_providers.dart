import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/json_backup.dart';
import '../data/memory_database.dart';
import '../data/memory_repository.dart';
import '../core/location_detector.dart';
import '../models/heatmap_data.dart';
import '../models/memory_entry.dart';
import '../models/memory_stats.dart';

/// 启动时由 `main()` 创建数据库并覆盖本 Provider。
final Provider<MemoryDatabase> memoryDatabaseProvider =
    Provider<MemoryDatabase>((ref) {
  throw StateError('memoryDatabaseProvider 需要在 ProviderScope 中覆盖');
});

final Provider<MemoryRepository> memoryRepositoryProvider =
    Provider<MemoryRepository>((ref) {
  return MemoryRepository(ref.watch(memoryDatabaseProvider));
});

/// 每次真正写库（保存 / 删除 / 恢复 / 导入）后递增。
///
/// UI 与自动备份只监听它，避免搜索词、筛选条件变化被误当成数据变更。
class MemoryRevisionNotifier extends Notifier<int> {
  @override
  int build() => 0;

  void bump() => state += 1;
}

final NotifierProvider<MemoryRevisionNotifier, int> memoryRevisionProvider =
    NotifierProvider<MemoryRevisionNotifier, int>(MemoryRevisionNotifier.new);

/// 时光轴的筛选条件：关键字 + 里程碑 + 地点胶囊。
class MemoryFilter {
  const MemoryFilter(
      {this.search = '', this.milestoneOnly = false, this.location});

  final String search;
  final bool milestoneOnly;
  final String? location;

  bool get isActive => search.isNotEmpty || milestoneOnly || location != null;

  MemoryFilter copyWith({
    String? search,
    bool? milestoneOnly,
    Object? location = _unset,
  }) {
    return MemoryFilter(
      search: search ?? this.search,
      milestoneOnly: milestoneOnly ?? this.milestoneOnly,
      location:
          identical(location, _unset) ? this.location : location as String?,
    );
  }

  static const Object _unset = Object();

  @override
  bool operator ==(Object other) =>
      other is MemoryFilter &&
      other.search == search &&
      other.milestoneOnly == milestoneOnly &&
      other.location == location;

  @override
  int get hashCode => Object.hash(search, milestoneOnly, location);
}

class MemoryFilterNotifier extends Notifier<MemoryFilter> {
  Timer? _searchTimer;

  @override
  MemoryFilter build() {
    ref.onDispose(() => _searchTimer?.cancel());
    return const MemoryFilter();
  }

  void setSearch(String value) {
    _searchTimer?.cancel();
    final String trimmed = value.trim();
    if (trimmed == state.search) return;
    // 输入期间不立刻重建整棵列表，等用户停顿后再查询。
    _searchTimer = Timer(const Duration(milliseconds: 220), () {
      state = state.copyWith(search: trimmed);
    });
  }

  void clearSearch() {
    _searchTimer?.cancel();
    state = state.copyWith(search: '');
  }

  void toggleMilestone() {
    state = state.copyWith(milestoneOnly: !state.milestoneOnly);
  }

  void selectLocation(String? location) {
    state = state.copyWith(location: location);
  }

  /// 点击地点胶囊：再次点击同一地点则取消筛选项。
  void toggleLocation(String location) {
    state =
        state.copyWith(location: state.location == location ? null : location);
  }

  void reset() {
    state = const MemoryFilter();
  }
}

final NotifierProvider<MemoryFilterNotifier, MemoryFilter>
    memoryFilterProvider = NotifierProvider<MemoryFilterNotifier, MemoryFilter>(
        MemoryFilterNotifier.new);

/// 时光轴数据。
class MemoriesNotifier extends AsyncNotifier<List<MemoryEntry>> {
  @override
  Future<List<MemoryEntry>> build() async {
    final filter = ref.watch(memoryFilterProvider);
    final repo = ref.watch(memoryRepositoryProvider);
    final entries = await repo.timeline(
      search: filter.search.isEmpty ? null : filter.search,
      special: filter.milestoneOnly ? true : null,
    );
    final String? city = filter.location;
    if (city == null) return entries;
    // 地点筛选走「显式 location ?? 正文自动识别」，兼容没有 location 字段的历史备份。
    return entries
        .where((MemoryEntry e) =>
            (e.location ?? LocationDetector.detect(e)) == city)
        .toList(growable: false);
  }

  Future<void> _reload() async {
    // 不切到 loading：保留当前列表，查询完成后再原地替换，避免刷新闪空。
    try {
      state = AsyncValue<List<MemoryEntry>>.data(await build());
    } catch (error, stackTrace) {
      state = AsyncValue<List<MemoryEntry>>.error(error, stackTrace);
    }
  }

  Future<void> refresh() => _reload();

  Future<MemoryEntry> save(MemoryEntry entry) async {
    final saved = await ref.read(memoryRepositoryProvider).save(entry);
    ref.read(memoryRevisionProvider.notifier).bump();
    await _reload();
    return saved;
  }

  /// 直接改写「次数」，供卡片徽章 +1 / 撤销使用。
  ///
  /// 这里做乐观更新而不是整页 `_reload()`，否则每点一次 +1，
  /// 列表都会闪一帧骨架屏。
  Future<MemoryEntry> setTimes(MemoryEntry entry, int times) async {
    final int next = times < 0 ? 0 : times;
    if (next == entry.times) return entry;
    final MemoryEntry saved = await ref
        .read(memoryRepositoryProvider)
        .save(entry.copyWith(times: next));
    ref.read(memoryRevisionProvider.notifier).bump();
    final List<MemoryEntry>? current = state.value;
    if (current != null) {
      state = AsyncValue<List<MemoryEntry>>.data(<MemoryEntry>[
        for (final MemoryEntry e in current)
          if (e.uuid == saved.uuid) saved else e,
      ]);
    }
    return saved;
  }

  Future<void> softDelete(String uuid) async {
    await ref.read(memoryRepositoryProvider).softDelete(uuid);
    ref.read(memoryRevisionProvider.notifier).bump();
    await _reload();
  }

  Future<void> restore(String uuid) async {
    await ref.read(memoryRepositoryProvider).restore(uuid);
    ref.read(memoryRevisionProvider.notifier).bump();
    await _reload();
  }

  Future<void> purge(String uuid) async {
    await ref.read(memoryRepositoryProvider).purge(uuid);
    ref.read(memoryRevisionProvider.notifier).bump();
    await _reload();
  }

  Future<MergeOutcome> importJson(String raw) async {
    final outcome =
        await ref.read(memoryRepositoryProvider).importJsonString(raw);
    if (outcome.toWrite.isNotEmpty) {
      ref.read(memoryRevisionProvider.notifier).bump();
    }
    await _reload();
    return outcome;
  }

  /// 只预览合并结果，不写库。
  Future<MergeOutcome> previewImport(String raw) {
    return ref.read(memoryRepositoryProvider).previewImportJson(raw);
  }

  Future<String> exportJson() {
    return ref.read(memoryRepositoryProvider).exportJsonString();
  }
}

final AsyncNotifierProvider<MemoriesNotifier, List<MemoryEntry>>
    memoriesProvider =
    AsyncNotifierProvider<MemoriesNotifier, List<MemoryEntry>>(
        MemoriesNotifier.new);

/// 不筛选的全部有效记录：给看板、城市足迹与热力矩阵用。
final FutureProvider<List<MemoryEntry>> allEntriesProvider =
    FutureProvider<List<MemoryEntry>>((ref) {
  // 只依赖真实写入版本，搜索/筛选不会触发看板重查。
  ref.watch(memoryRevisionProvider);
  return ref.watch(memoryRepositoryProvider).timeline();
});

/// 数据看板聚合（基于全部有效记录，不受筛选影响）。
final Provider<MemoryStats> memoryStatsProvider = Provider<MemoryStats>((ref) {
  final entries = ref.watch(allEntriesProvider).value ?? const <MemoryEntry>[];
  return MemoryStats.fromEntries(entries);
});

/// 城市足迹（主动识别 + 汇总）。
///
/// 直接复用 [MemoryStats.fromEntries] 已经算好的 footprints，避免同一份
/// 列表在每次写入后被 `LocationDetector.aggregate` 聚合两遍。
final Provider<List<Footprint>> footprintsProvider =
    Provider<List<Footprint>>((ref) {
  return ref.watch(memoryStatsProvider).footprints;
});

/// 圆点热力矩阵。
final Provider<HeatmapData> heatmapProvider = Provider<HeatmapData>((ref) {
  final entries = ref.watch(allEntriesProvider).value ?? const <MemoryEntry>[];
  return HeatmapData.fromEntries(entries);
});

/// 地点胶囊来源（独立查询，不受当前筛选影响）。
final FutureProvider<List<String>> memoryLocationsProvider =
    FutureProvider<List<String>>((ref) {
  ref.watch(memoryRevisionProvider);
  return ref.watch(memoryRepositoryProvider).locations();
});

/// 回收站。
final FutureProvider<List<MemoryEntry>> trashProvider =
    FutureProvider<List<MemoryEntry>>((ref) {
  ref.watch(memoryRevisionProvider);
  return ref.watch(memoryRepositoryProvider).recycleBin();
});

/// 需关注复盘的记录。
final FutureProvider<List<MemoryEntry>> riskEntriesProvider =
    FutureProvider<List<MemoryEntry>>((ref) {
  ref.watch(memoryRevisionProvider);
  return ref.watch(memoryRepositoryProvider).riskEntries();
});
