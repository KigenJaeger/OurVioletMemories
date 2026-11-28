import 'dart:ui' show ImageFilter;

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../models/memory_entry.dart';
import '../../models/memory_stats.dart';
import '../../state/memory_providers.dart';
import '../../theme/monet_theme.dart';
import '../../theme/motion.dart';
import '../../theme/spring.dart';
import '../../widgets/banner_watermark.dart';
import '../../widgets/monet_card.dart';
import '../../widgets/pressable.dart';
import '../../widgets/spring_in.dart';
import '../../widgets/tab_deck.dart';
import '../detail/memory_detail_screen.dart';
import '../editor/memory_editor_sheet.dart';
import 'widgets/memory_card.dart';

/// 主界面：极简看板 + 两个筛选胶囊 + 无边框轻卡片列表。
class TimelineScreen extends ConsumerStatefulWidget {
  const TimelineScreen({super.key});

  /// 右下角 + 按钮 / 空状态按钮共用入口。
  static Future<void> openCreate(BuildContext context) async {
    await showMemoryEditor(context);
  }

  @override
  ConsumerState<TimelineScreen> createState() => _TimelineScreenState();
}

class _TimelineScreenState extends ConsumerState<TimelineScreen> {
  final TextEditingController _search = TextEditingController();
  bool _searching = false;

  /// 行模型只在 entries 列表本身变化时重建；主题动画、搜索框展开等
  /// 普通 setState 不再重新展平并解析全部日期。
  List<Object>? _cachedRows;
  List<MemoryEntry>? _cachedRowsSource;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _toggleSearch() {
    setState(() => _searching = !_searching);
    if (!_searching) {
      _search.clear();
      ref.read(memoryFilterProvider.notifier).clearSearch();
    }
  }

  Future<void> _openDetail(MemoryEntry entry) async {
    await Navigator.of(context)
        .push(springRoute<void>(MemoryDetailScreen(entry: entry)));
  }

  /// 卡片右上角次数徽章：+1 一次，给一次可撤销的轻提示。
  Future<void> _bumpTimes(MemoryEntry entry) async {
    HapticFeedback.lightImpact();
    final MemoriesNotifier notifier = ref.read(memoriesProvider.notifier);
    final MemoryEntry updated = await notifier.setTimes(entry, entry.times + 1);
    if (!mounted) return;
    final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        backgroundColor: context.monet.cardHigh,
        elevation: 0,
        margin: EdgeInsets.fromLTRB(
          16,
          0,
          16,
          MediaQuery.paddingOf(context).bottom + 148,
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        duration: const Duration(seconds: 3),
        content: Text(
          '已记一次 · 共 ${updated.times} 次',
          style: TextStyle(fontSize: 12.5, color: context.monet.ink),
        ),
        action: SnackBarAction(
          label: '撤销',
          textColor: context.monet.primary,
          onPressed: () => notifier.setTimes(updated, entry.times),
        ),
      ),
    );
  }

  List<Object> _rowsFor(List<MemoryEntry> entries) {
    if (identical(entries, _cachedRowsSource)) return _cachedRows!;
    final List<Object> rows = _buildRows(entries);
    _cachedRows = rows;
    _cachedRowsSource = entries;
    return rows;
  }

  /// 展平成「年份分隔 + 卡片」的行模型，交给 SliverList 按需构建。
  List<Object> _buildRows(List<MemoryEntry> entries) {
    final List<Object> rows = <Object>[];
    String? lastYear;
    for (int i = 0; i < entries.length; i++) {
      final MemoryEntry entry = entries[i];
      final String year = _yearOf(entry.date);
      if (year.isNotEmpty && year != lastYear) {
        lastYear = year;
        rows.add(_YearMarker(year: year, first: i == 0));
      }
      rows.add(entry);
    }
    return rows;
  }

  static String _yearOf(String date) {
    // parseDate 现在带缓存，逐条调用只剩一次 Map 查找；保留原实现可以
    // 正确处理 2023.3.7、5 位年份等边界格式。
    final DateTime? parsed = MemoryEntry.parseDate(date);
    return parsed?.year.toString() ?? '';
  }

  @override
  Widget build(BuildContext context) {
    final AsyncValue<List<MemoryEntry>> async = ref.watch(memoriesProvider);
    final MemoryFilter filter = ref.watch(memoryFilterProvider);
    final MemoryStats stats = ref.watch(memoryStatsProvider);
    final double topInset = MediaQuery.paddingOf(context).top;
    final List<MemoryEntry> entries = async.value ?? const <MemoryEntry>[];
    final List<Object> rows = _rowsFor(entries);

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: RefreshIndicator(
        color: context.monet.primary,
        backgroundColor: context.monet.card,
        onRefresh: () => ref.read(memoriesProvider.notifier).refresh(),
        child: CustomScrollView(
          physics: const BouncingScrollPhysics(
            parent: AlwaysScrollableScrollPhysics(),
          ),
          slivers: <Widget>[
            SliverPersistentHeader(
              pinned: true,
              delegate: _GlassHeaderDelegate(
                topInset: topInset,
                child: AnimatedSwitcher(
                  duration: MonetMotion.base,
                  switchInCurve: MonetMotion.standard,
                  switchOutCurve: Curves.easeInCubic,
                  transitionBuilder:
                      (Widget child, Animation<double> animation) {
                    return FadeTransition(
                      opacity: animation,
                      child: SlideTransition(
                        position: Tween<Offset>(
                          begin: const Offset(0, -0.18),
                          end: Offset.zero,
                        ).animate(animation),
                        child: child,
                      ),
                    );
                  },
                  child: _searching
                      ? _SearchField(
                          key: const ValueKey<String>('search'),
                          controller: _search,
                          onChanged: (String value) => ref
                              .read(memoryFilterProvider.notifier)
                              .setSearch(value),
                          onClose: _toggleSearch,
                        )
                      : _TitleBar(
                          key: const ValueKey<String>('title'),
                          onSearch: _toggleSearch,
                          trailing: const <Widget>[],
                        ),
                ),
              ),
            ),
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 6, 16, 0),
              sliver: SliverToBoxAdapter(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    SpringIn(index: 0, child: _DayBanner(stats: stats)),
                    const SizedBox(height: 16),
                    _FilterRow(filter: filter),
                    const SizedBox(height: 14),
                  ],
                ),
              ),
            ),
            if (async.hasError && !async.hasValue)
              SliverPadding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                sliver: SliverToBoxAdapter(
                  child: _ErrorBlock(
                    message: '${async.error}',
                    onRetry: () => ref.invalidate(memoriesProvider),
                  ),
                ),
              )
            else if (async.isLoading && !async.hasValue)
              const SliverPadding(
                padding: EdgeInsets.symmetric(horizontal: 16),
                sliver: SliverToBoxAdapter(child: _SkeletonList()),
              )
            else if (entries.isEmpty)
              SliverPadding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                sliver: SliverToBoxAdapter(
                  child: _EmptyState(
                    key: ValueKey<String>('empty-${filter.hashCode}'),
                    filtered: filter.isActive,
                    onAction: filter.isActive
                        ? () => ref.read(memoryFilterProvider.notifier).reset()
                        : () => TimelineScreen.openCreate(context),
                  ),
                ),
              )
            else
              SliverPadding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                sliver: SliverList.builder(
                  itemCount: rows.length,
                  itemBuilder: (BuildContext context, int index) {
                    final Object row = rows[index];
                    if (row is _YearMarker) {
                      return _YearDivider(year: row.year, first: row.first);
                    }
                    final MemoryEntry entry = row as MemoryEntry;
                    return SpringIn(
                      index: index + 1,
                      child: Padding(
                        padding: const EdgeInsets.only(bottom: Monet.gap),
                        child: MemoryCard(
                          entry: entry,
                          highlight: filter.search,
                          onTap: () => _openDetail(entry),
                          onLongPress: () =>
                              showMemoryEditor(context, entry: entry),
                          onTimesTap: () => _bumpTimes(entry),
                        ),
                      ),
                    );
                  },
                ),
              ),
            const SliverToBoxAdapter(child: SizedBox(height: 160)),
          ],
        ),
      ),
    );
  }
}

class _YearMarker {
  const _YearMarker({required this.year, required this.first});

  final String year;
  final bool first;
}

/// 顶部毛玻璃栏：滚动时内容从下方滑过并触发 sigma 18 模糊。
class _GlassHeaderDelegate extends SliverPersistentHeaderDelegate {
  _GlassHeaderDelegate({required this.topInset, required this.child});

  final double topInset;
  final Widget child;

  @override
  double get minExtent => topInset + 58;

  @override
  double get maxExtent => topInset + 58;

  @override
  Widget build(
      BuildContext context, double shrinkOffset, bool overlapsContent) {
    final bool blurred = overlapsContent || shrinkOffset > 0;
    return Stack(
      children: <Widget>[
        Positioned.fill(
          child: ClipRect(
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
              child: AnimatedOpacity(
                duration: MonetMotion.micro,
                opacity: blurred ? 1 : 0,
                child: ColoredBox(color: context.monet.glassTint),
              ),
            ),
          ),
        ),
        Padding(
          padding: EdgeInsets.only(top: topInset),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: child,
          ),
        ),
      ],
    );
  }

  @override
  bool shouldRebuild(covariant _GlassHeaderDelegate oldDelegate) =>
      oldDelegate.child != child || oldDelegate.topInset != topInset;
}

class _TitleBar extends StatelessWidget {
  const _TitleBar({super.key, required this.onSearch, required this.trailing});

  final VoidCallback onSearch;
  final List<Widget> trailing;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 58,
      child: Row(
        children: <Widget>[
          Expanded(
            child: Text(
              'Our Violet Memories',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: context.monet.ink,
                letterSpacing: 0.2,
              ),
            ),
          ),
          ...trailing,
          MonetIconButton(
            icon: Icons.search_rounded,
            tooltip: '搜索',
            onPressed: onSearch,
          ),
        ],
      ),
    );
  }
}

class _SearchField extends StatelessWidget {
  const _SearchField({
    super.key,
    required this.controller,
    required this.onChanged,
    required this.onClose,
  });

  final TextEditingController controller;
  final ValueChanged<String> onChanged;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 58,
      child: Row(
        children: <Widget>[
          Expanded(
            child: Container(
              height: 40,
              padding: const EdgeInsets.symmetric(horizontal: 14),
              decoration: BoxDecoration(
                color: context.monet.capsule,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Row(
                children: <Widget>[
                  Icon(Icons.search_rounded,
                      size: 17, color: context.monet.muted),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: controller,
                      autofocus: true,
                      onChanged: onChanged,
                      style:
                          TextStyle(fontSize: 13.5, color: context.monet.ink),
                      cursorColor: context.monet.primary,
                      decoration: InputDecoration(
                        isDense: true,
                        border: InputBorder.none,
                        hintText: '搜索标题、正文或地点',
                        hintStyle: TextStyle(
                            fontSize: 13.5, color: context.monet.faint),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 8),
          MonetIconButton(
            icon: Icons.close_rounded,
            tooltip: '取消搜索',
            onPressed: onClose,
          ),
        ],
      ),
    );
  }
}

/// 极简莫奈渐变横幅：相识天数 + 记忆/相拥/城市。
class _DayBanner extends ConsumerWidget {
  const _DayBanner({required this.stats});

  final MemoryStats stats;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final List<MemoryEntry> entries =
        ref.watch(allEntriesProvider).value ?? const <MemoryEntry>[];
    final DateTime? last = _lastDate(entries);
    final int? sinceDays = last == null
        ? null
        : DateTime.now()
            .difference(DateTime(last.year, last.month, last.day))
            .inDays;
    final int away = sinceDays == null || sinceDays < 0 ? 0 : sinceDays;

    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        gradient: context.monet.banner,
        borderRadius: BorderRadius.circular(22),
        boxShadow: context.monet.cardShadow,
      ),
      child: Stack(
        children: <Widget>[
          // 右上角极淡双心 + 星芒，把看板从普通卡片里拎出来。
          Positioned.fill(
            child: BannerWatermark(
              color: context.monet.primary,
              opacity: context.monet.watermarkOpacity,
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: <Widget>[
                    Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: Text(
                        '相识',
                        style: TextStyle(
                          fontSize: 12,
                          color: context.monet.muted,
                          letterSpacing: 0.6,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    CountUp(
                      value: stats.daysTogether,
                      style: MonetTheme.numeric(context, size: 40),
                    ),
                    Padding(
                      padding: const EdgeInsets.only(bottom: 7, left: 4),
                      child: Text(
                        '天',
                        style: TextStyle(
                          fontSize: 13,
                          color: context.monet.muted,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Text(
                          stats.spanLabel,
                          maxLines: 1,
                          textAlign: TextAlign.right,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 11,
                            color: context.monet.faint,
                            letterSpacing: 0.4,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  '${stats.totalEntries} 段记忆 · ${stats.totalTimes} 次相拥 · ${stats.cityCount} 城',
                  style: TextStyle(
                    fontSize: 12.5,
                    color: context.monet.muted,
                    letterSpacing: 0.3,
                  ),
                ),
                const SizedBox(height: 12),
                // 右下角动态状态：距离最新一条日记多少天，给数字一点温度。
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: <Widget>[
                    Container(
                      width: 4,
                      height: 4,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: context.monet.primary
                            .withValues(alpha: sinceDays == null ? 0.3 : 0.7),
                      ),
                    ),
                    const SizedBox(width: 7),
                    if (sinceDays == null)
                      Text(
                        '还没有相聚记录，写下第一段吧',
                        style: TextStyle(
                          fontSize: 11.5,
                          color: context.monet.faint,
                          letterSpacing: 0.3,
                        ),
                      )
                    else if (away == 0)
                      Text(
                        '今天也在一起',
                        style: TextStyle(
                          fontSize: 11.5,
                          color: context.monet.faint,
                          letterSpacing: 0.3,
                        ),
                      )
                    else ...<Widget>[
                      Text(
                        '距离上次相聚已 ',
                        style: TextStyle(
                          fontSize: 11.5,
                          color: context.monet.faint,
                          letterSpacing: 0.3,
                        ),
                      ),
                      CountUp(
                        value: away,
                        style: MonetTheme.numeric(
                          context,
                          size: 12.5,
                          color: context.monet.muted,
                          weight: FontWeight.w800,
                        ),
                      ),
                      Text(
                        ' 天',
                        style: TextStyle(
                          fontSize: 11.5,
                          color: context.monet.faint,
                          letterSpacing: 0.3,
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  static DateTime? _lastDate(List<MemoryEntry> entries) {
    DateTime? last;
    for (final MemoryEntry e in entries) {
      // 必须走 MemoryEntry.parseDate：导出的历史记录是 2023.03.27 这种点分隔格式，
      // parseDate 带缓存后这里只剩 Map 查找，不再重新编译 RegExp。
      final DateTime? date = MemoryEntry.parseDate(e.date);
      if (date == null) continue;
      if (last == null || date.isAfter(last)) last = date;
    }
    return last;
  }
}

/// 跨年分隔：一行极简的淡紫年份标，给编年史阅读节奏。
class _YearDivider extends StatelessWidget {
  const _YearDivider({required this.year, this.first = false});

  final String year;
  final bool first;

  @override
  Widget build(BuildContext context) {
    final Widget line = Expanded(
      child: Container(
        height: 1,
        color: context.monet.primary.withValues(alpha: 0.09),
      ),
    );
    return Padding(
      padding: EdgeInsets.only(top: first ? 0 : 6, bottom: 13),
      child: Row(
        children: <Widget>[
          line,
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Text(
              year,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                color: context.monet.faint,
                letterSpacing: 3.4,
              ),
            ),
          ),
          Expanded(
            child: Container(
              height: 1,
              color: context.monet.primary.withValues(alpha: 0.09),
            ),
          ),
        ],
      ),
    );
  }
}

class _FilterRow extends ConsumerWidget {
  const _FilterRow({required this.filter});

  final MemoryFilter filter;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final MemoryFilterNotifier notifier =
        ref.read(memoryFilterProvider.notifier);
    final bool all = !filter.milestoneOnly && filter.location == null;
    return SizedBox(
      height: 34,
      child: ListView(
        scrollDirection: Axis.horizontal,
        physics: const BouncingScrollPhysics(),
        children: <Widget>[
          MonetPill(
            label: '全部',
            selected: all,
            onTap: notifier.reset,
          ),
          const SizedBox(width: 8),
          MonetPill(
            label: '里程碑',
            icon: Icons.star_rounded,
            selected: filter.milestoneOnly,
            color: filter.milestoneOnly
                ? context.monet.tertiary
                : context.monet.muted,
            background: filter.milestoneOnly
                ? context.monet.tertiary.withValues(alpha: 0.14)
                : context.monet.capsule,
            onTap: notifier.toggleMilestone,
          ),
          // 地点胶囊滑入滑出，而不是突然出现。
          AnimatedSize(
            duration: MonetMotion.base,
            curve: MonetMotion.standard,
            alignment: Alignment.centerLeft,
            child: AnimatedSwitcher(
              duration: MonetMotion.base,
              switchInCurve: MonetMotion.standard,
              transitionBuilder: (Widget child, Animation<double> animation) =>
                  SizeTransition(
                sizeFactor: animation,
                axis: Axis.horizontal,
                alignment: Alignment.centerLeft,
                child: FadeTransition(opacity: animation, child: child),
              ),
              child: filter.location == null
                  ? const SizedBox.shrink(key: ValueKey<String>('no-city'))
                  : Padding(
                      key: ValueKey<String>('city-${filter.location}'),
                      padding: const EdgeInsets.only(left: 8),
                      child: MonetPill(
                        label: filter.location!,
                        icon: Icons.place_rounded,
                        selected: true,
                        onTap: () => notifier.selectLocation(null),
                      ),
                    ),
            ),
          ),
        ],
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState(
      {super.key, required this.filtered, required this.onAction});

  final bool filtered;
  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 60),
      child: Column(
        children: <Widget>[
          Icon(
            filtered ? Icons.search_off_rounded : Icons.auto_awesome_rounded,
            size: 34,
            color: context.monet.primary.withValues(alpha: 0.7),
          ),
          const SizedBox(height: 16),
          Text(
            filtered ? '没有找到匹配的回忆' : '这里还很安静',
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w600,
              color: context.monet.ink,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            filtered
                ? '换个关键词，或点「全部」看看所有时光'
                : '没有预置内容，也没有别人的故事。\n点右下角的 + ，写下第一段时光。',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 12.5,
              height: 1.7,
              color: context.monet.faint,
            ),
          ),
          const SizedBox(height: 22),
          PressableScale(
            onTap: onAction,
            child: MonetPill(
              label: filtered ? '回到全部' : '记录第一段回忆',
              icon: filtered ? Icons.refresh_rounded : Icons.add_rounded,
              selected: true,
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 11),
              fontSize: 12.5,
            ),
          ),
        ],
      ),
    );
  }
}

class _SkeletonList extends StatelessWidget {
  const _SkeletonList();

  @override
  Widget build(BuildContext context) {
    return Column(
      children: <Widget>[
        for (int i = 0; i < 4; i++)
          Container(
            height: 96,
            margin: const EdgeInsets.only(bottom: Monet.gap),
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
            decoration: BoxDecoration(
              color: context.monet.card.withValues(alpha: 0.6),
              borderRadius: BorderRadius.circular(Monet.radius),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: <Widget>[
                const SkeletonBar(width: 92, height: 10),
                const SizedBox(height: 12),
                SkeletonBar(width: 150 + i * 18, height: 14),
                const SizedBox(height: 12),
                const SkeletonBar(width: 210, height: 10),
              ],
            ),
          ),
      ],
    );
  }
}

class _ErrorBlock extends StatelessWidget {
  const _ErrorBlock({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 50),
      child: Column(
        children: <Widget>[
          Icon(Icons.error_outline_rounded,
              color: context.monet.danger, size: 28),
          const SizedBox(height: 12),
          Text(
            message,
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 12, color: context.monet.muted),
          ),
          const SizedBox(height: 14),
          PressableScale(
            onTap: onRetry,
            child: const MonetPill(label: '重试', selected: true),
          ),
        ],
      ),
    );
  }
}
