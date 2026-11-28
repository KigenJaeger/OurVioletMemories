import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/location_detector.dart';
import '../../models/heatmap_data.dart';
import '../../models/memory_entry.dart';
import '../../state/memory_providers.dart';
import '../../theme/monet_theme.dart';
import '../../theme/motion.dart';
import '../../theme/spring.dart';
import '../../widgets/dot_heatmap.dart';
import '../../widgets/monet_card.dart';
import '../../widgets/pressable.dart';
import '../../widgets/spring_in.dart';
import '../detail/memory_detail_screen.dart';
import '../timeline/widgets/memory_card.dart';

/// 走过的轨迹：上半横滑城市卡片，下半莫奈紫圆点热力矩阵。
class InsightsScreen extends ConsumerStatefulWidget {
  const InsightsScreen({super.key});

  @override
  ConsumerState<InsightsScreen> createState() => _InsightsScreenState();
}

class _InsightsScreenState extends ConsumerState<InsightsScreen> {
  String? _city;

  @override
  Widget build(BuildContext context) {
    final List<Footprint> footprints = ref.watch(footprintsProvider);
    final HeatmapData heatmap = ref.watch(heatmapProvider);
    final List<MemoryEntry> all =
        ref.watch(allEntriesProvider).value ?? const <MemoryEntry>[];
    final List<MemoryEntry> risk =
        ref.watch(riskEntriesProvider).value ?? const <MemoryEntry>[];
    final double topInset = MediaQuery.paddingOf(context).top;

    Footprint? selected;
    for (final Footprint footprint in footprints) {
      if (footprint.city == _city) {
        selected = footprint;
        break;
      }
    }
    final List<MemoryEntry> cityEntries =
        selected?.entries.toList() ?? const <MemoryEntry>[];

    return CustomScrollView(
      physics:
          const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
      slivers: <Widget>[
        SliverPadding(
          padding: EdgeInsets.fromLTRB(20, topInset + 18, 20, 0),
          sliver: SliverToBoxAdapter(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: <Widget>[
                Text(
                  '走过的轨迹',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: context.monet.ink,
                    letterSpacing: 0.2,
                  ),
                ),
                const Spacer(),
                Text(
                  '${footprints.where((Footprint f) => f.city != '未标注').length} 座城市'
                  ' · ${all.length} 段记忆',
                  style: TextStyle(fontSize: 11, color: context.monet.faint),
                ),
              ],
            ),
          ),
        ),
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(0, 16, 0, 0),
          sliver: SliverToBoxAdapter(
            child: SizedBox(
              height: 132,
              child: footprints.isEmpty
                  ? const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 20),
                      child: _Hint('写下第一篇回忆后，这里会自动识别你们去过的城市'),
                    )
                  : ListView.separated(
                      scrollDirection: Axis.horizontal,
                      physics: const BouncingScrollPhysics(),
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      itemCount: footprints.length,
                      separatorBuilder: (_, __) => const SizedBox(width: 12),
                      itemBuilder: (BuildContext context, int index) {
                        final Footprint footprint = footprints[index];
                        return SpringIn(
                          index: index,
                          staggerMs: 45,
                          child: _CityCard(
                            footprint: footprint,
                            gradient: context.monet.cityGradients[
                                index % context.monet.cityGradients.length],
                            selected: _city == footprint.city,
                            onTap: () {
                              setState(() {
                                _city = _city == footprint.city
                                    ? null
                                    : footprint.city;
                              });
                            },
                          ),
                        );
                      },
                    ),
            ),
          ),
        ),
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(20, 22, 20, 0),
          sliver: SliverToBoxAdapter(
            child: Row(
              children: <Widget>[
                Text(
                  '相聚节律',
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: context.monet.ink,
                  ),
                ),
                const Spacer(),
                Text(
                  '${heatmap.activeDays} 天有记录 · 累计 ${heatmap.totalTimes} 次',
                  style: TextStyle(fontSize: 10.5, color: context.monet.faint),
                ),
              ],
            ),
          ),
        ),
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
          sliver: SliverToBoxAdapter(
            child: MonetCard(
              padding: const EdgeInsets.fromLTRB(14, 16, 8, 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  if (heatmap.activeDays == 0)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 12),
                      child: _Hint('还没有可以用来绘制的数据'),
                    )
                  else
                    DotHeatmap(data: heatmap),
                  const SizedBox(height: 10),
                  Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: Row(
                      children: <Widget>[
                        Text(
                          '颜色越亮，那天越亲密',
                          style: TextStyle(
                              fontSize: 10, color: context.monet.faint),
                        ),
                        const Spacer(),
                        const HeatmapLegend(),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(20, 22, 20, 10),
          sliver: SliverToBoxAdapter(
            child: AnimatedSwitcher(
              duration: MonetMotion.base,
              switchInCurve: MonetMotion.standard,
              switchOutCurve: Curves.easeInCubic,
              transitionBuilder: (Widget child, Animation<double> animation) {
                return FadeTransition(
                  opacity: animation,
                  child: SizeTransition(
                    sizeFactor: animation,
                    alignment: Alignment.topCenter,
                    child: child,
                  ),
                );
              },
              child: selected == null
                  ? Text(
                      '点上面任意一座城市，展开那里的全部时光',
                      key: const ValueKey<String>('city-hint'),
                      style:
                          TextStyle(fontSize: 11.5, color: context.monet.faint),
                    )
                  : Row(
                      key: ValueKey<String>('city-${selected.city}'),
                      children: <Widget>[
                        Text(
                          selected.city,
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                            color: context.monet.ink,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          '${selected.visits} 次相聚 · ${selected.days} 天 · ${selected.times} 次',
                          style: TextStyle(
                              fontSize: 10.5, color: context.monet.faint),
                        ),
                        const Spacer(),
                        MonetPill(
                          label: '收起',
                          icon: Icons.expand_less_rounded,
                          onTap: () => setState(() => _city = null),
                        ),
                      ],
                    ),
            ),
          ),
        ),
        if (selected != null)
          SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            sliver: SliverList.builder(
              itemCount: cityEntries.length,
              itemBuilder: (BuildContext context, int i) {
                final MemoryEntry entry = cityEntries[i];
                return SpringIn(
                  index: i,
                  staggerMs: 40,
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: Monet.gap),
                    child: MemoryCard(
                      entry: entry,
                      hero: false,
                      onTap: () => Navigator.of(context).push(
                        springRoute<void>(MemoryDetailScreen(entry: entry)),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        if (risk.isNotEmpty)
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            sliver: SliverToBoxAdapter(child: _RiskSection(entries: risk)),
          ),
        const SliverToBoxAdapter(child: SizedBox(height: 160)),
      ],
    );
  }
}

class _CityCard extends StatelessWidget {
  const _CityCard({
    required this.footprint,
    required this.gradient,
    required this.selected,
    required this.onTap,
  });

  final Footprint footprint;
  final LinearGradient gradient;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    // 只取一次：原代码在条件里和分支里各调用一次，每次都会重排整组记录。
    final String highlight = footprint.highlight;
    return PressableScale(
      onTap: onTap,
      scale: 0.96,
      child: AnimatedContainer(
        duration: MonetMotion.base,
        curve: MonetMotion.standard,
        width: 196,
        padding: const EdgeInsets.fromLTRB(16, 15, 16, 14),
        decoration: BoxDecoration(
          gradient: gradient,
          borderRadius: BorderRadius.circular(20),
          boxShadow: selected ? context.monet.primaryGlow : null,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                Text(
                  footprint.city,
                  style: TextStyle(
                    fontSize: 16.5,
                    fontWeight: FontWeight.w700,
                    color: context.monet.ink,
                    letterSpacing: 0.3,
                  ),
                ),
                const Spacer(),
                // 选中打勾带一次弹性缩放，而不是硬切。
                AnimatedScale(
                  scale: selected ? 1 : 0.6,
                  duration: MonetMotion.base,
                  curve: springPop,
                  child: AnimatedOpacity(
                    duration: MonetMotion.micro,
                    opacity: selected ? 1 : 0,
                    child: Icon(
                      Icons.check_circle_rounded,
                      size: 14,
                      color: context.monet.primary,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              '${footprint.visits} 次相聚 · ${footprint.days} 天',
              style: TextStyle(fontSize: 11, color: context.monet.muted),
            ),
            const SizedBox(height: 2),
            Text(
              '亲密 ${footprint.times} 次',
              style: TextStyle(fontSize: 11, color: context.monet.muted),
            ),
            const Spacer(),
            Text(
              highlight.isNotEmpty
                  ? highlight
                  : MemoryEntry.formatDate(footprint.firstDate),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 10.5, color: context.monet.faint),
            ),
          ],
        ),
      ),
    );
  }
}

class _Hint extends StatelessWidget {
  const _Hint(this.message);

  final String message;

  @override
  Widget build(BuildContext context) {
    return Text(
      message,
      style: TextStyle(fontSize: 11.5, height: 1.7, color: context.monet.faint),
    );
  }
}

/// 需关注复盘的记录：默认收起成一行，展开后可一键标记安全。
class _RiskSection extends ConsumerStatefulWidget {
  const _RiskSection({required this.entries});

  final List<MemoryEntry> entries;

  @override
  ConsumerState<_RiskSection> createState() => _RiskSectionState();
}

class _RiskSectionState extends ConsumerState<_RiskSection> {
  bool _open = false;

  Future<void> _markSafe(MemoryEntry entry) async {
    final TextEditingController controller = TextEditingController();
    final bool? ok = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) => AlertDialog(
        backgroundColor: context.monet.card,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(
          '标记为确认安全',
          style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: context.monet.ink),
        ),
        content: TextField(
          controller: controller,
          maxLines: 3,
          style: TextStyle(fontSize: 13, color: context.monet.ink),
          cursorColor: context.monet.primary,
          decoration: InputDecoration(
            hintText: '写下复盘备注（可选）',
            hintStyle: TextStyle(fontSize: 12.5, color: context.monet.faint),
            filled: true,
            fillColor: context.monet.capsule,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide.none,
            ),
          ),
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text('取消', style: TextStyle(color: context.monet.muted)),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text('确认', style: TextStyle(color: context.monet.safe)),
          ),
        ],
      ),
    );
    final String note = controller.text.trim();
    controller.dispose();
    if (ok != true) return;

    final String details =
        note.isEmpty ? entry.details : '${entry.details}\n\n复盘：$note'.trim();
    await ref.read(memoriesProvider.notifier).save(
          entry.copyWith(
            safetyTag: SafetyTag.verifiedSafe,
            details: details,
            updatedAt: DateTime.now().millisecondsSinceEpoch,
          ),
        );
  }

  @override
  Widget build(BuildContext context) {
    return MonetCard(
      onTap: () => setState(() => _open = !_open),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Icon(Icons.error_outline_rounded,
                  size: 15, color: context.monet.danger),
              const SizedBox(width: 8),
              Text(
                '${widget.entries.length} 条需要复盘',
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: context.monet.ink,
                ),
              ),
              const Spacer(),
              AnimatedRotation(
                turns: _open ? 0.5 : 0,
                duration: MonetMotion.base,
                curve: springSwitch,
                child: Icon(
                  Icons.keyboard_arrow_down_rounded,
                  size: 18,
                  color: context.monet.faint,
                ),
              ),
            ],
          ),
          AnimatedCrossFade(
            firstChild: const SizedBox(width: double.infinity),
            secondChild: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                const SizedBox(height: 12),
                for (final MemoryEntry entry in widget.entries)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Row(
                      children: <Widget>[
                        Expanded(
                          child: Text(
                            '${entry.date} · ${entry.title}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                                fontSize: 12, color: context.monet.muted),
                          ),
                        ),
                        const SizedBox(width: 8),
                        MonetPill(
                          label: '已安全',
                          icon: Icons.verified_rounded,
                          color: context.monet.safe,
                          background:
                              context.monet.safe.withValues(alpha: 0.12),
                          onTap: () => _markSafe(entry),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
            crossFadeState:
                _open ? CrossFadeState.showSecond : CrossFadeState.showFirst,
            duration: MonetMotion.base,
          ),
        ],
      ),
    );
  }
}
