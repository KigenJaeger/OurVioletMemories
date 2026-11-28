import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/location_detector.dart';
import '../../models/memory_entry.dart';
import '../../state/memory_providers.dart';
import '../../theme/monet_theme.dart';
import '../../theme/motion.dart';
import '../../widgets/monet_background.dart';
import '../../widgets/monet_card.dart';
import '../../widgets/pressable.dart';
import '../../widgets/safety_badge.dart';
import '../../widgets/spring_in.dart';
import '../../widgets/tab_deck.dart';
import '../editor/memory_editor_sheet.dart';
import '../timeline/widgets/memory_card.dart';

/// 详情页：Hero 展开后的完整内容，支持编辑与软删除。
class MemoryDetailScreen extends ConsumerStatefulWidget {
  const MemoryDetailScreen({super.key, required this.entry});

  final MemoryEntry entry;

  @override
  ConsumerState<MemoryDetailScreen> createState() => _MemoryDetailScreenState();
}

class _MemoryDetailScreenState extends ConsumerState<MemoryDetailScreen> {
  late MemoryEntry _entry = widget.entry;

  static const List<String> _quotes = <String>[
    '所有的相遇，都是久别重逢。',
    '你是我藏在心里的那句晚安。',
    '把日子过成我们喜欢的样子。',
    '山河远阔，人间烟火，无一是你，无一不是你。',
    '愿此后年年，都有你在身边。',
  ];

  String get _quote => _quotes[_entry.parsedDate.day % _quotes.length];

  Future<void> _edit() async {
    final MemoryEntry? updated = await showMemoryEditor(context, entry: _entry);
    if (updated == null) return;
    setState(() => _entry = updated);
  }

  Future<void> _confirmDelete() async {
    final bool? ok = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) => AlertDialog(
        backgroundColor: context.monet.card,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(
          '移入回收站？',
          style: TextStyle(
              fontSize: 16, fontWeight: FontWeight.w700, color: context.monet.ink),
        ),
        content: Text(
          '记录会进入回收站，30 天内可以随时恢复。',
          style: TextStyle(fontSize: 13, height: 1.6, color: context.monet.muted),
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text('取消', style: TextStyle(color: context.monet.muted)),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text('删除', style: TextStyle(color: context.monet.danger)),
          ),
        ],
      ),
    );
    if (ok != true) return;
    HapticFeedback.mediumImpact();
    await ref.read(memoriesProvider.notifier).softDelete(_entry.uuid);
    if (!mounted) return;
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final String? city = _entry.location ?? LocationDetector.detect(_entry);

    return Scaffold(
      backgroundColor: context.monet.canvas,
      body: MonetBackground(
        child: SafeArea(
          bottom: false,
          child: CustomScrollView(
            physics: const BouncingScrollPhysics(
              parent: AlwaysScrollableScrollPhysics(),
            ),
            slivers: <Widget>[
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(12, 8, 12, 6),
                  child: Row(
                    children: <Widget>[
                      MonetIconButton(
                        icon: Icons.arrow_back_ios_new_rounded,
                        iconSize: 15,
                        tooltip: '返回',
                        onPressed: () => Navigator.of(context).pop(),
                      ),
                      const Spacer(),
                      MonetIconButton(
                        icon: Icons.edit_outlined,
                        tooltip: '编辑',
                        onPressed: _edit,
                      ),
                      const SizedBox(width: 8),
                      MonetIconButton(
                        icon: Icons.delete_outline_rounded,
                        tooltip: '删除',
                        onPressed: _confirmDelete,
                      ),
                    ],
                  ),
                ),
              ),
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 6, 16, 0),
                sliver: SliverToBoxAdapter(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      Hero(
                        tag: memoryHeroTag(widget.entry),
                        child: Material(
                          color: Colors.transparent,
                          child: MonetCard(
                            milestone: _entry.isMilestone,
                            padding: const EdgeInsets.fromLTRB(20, 20, 20, 20),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Row(
                                  children: <Widget>[
                                    Text(
                                      _entry.date,
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: context.monet.muted,
                                        letterSpacing: 1.0,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    const Spacer(),
                                    if (_entry.times > 0)
                                      MonetPill(
                                        label: '×${_entry.times}',
                                        selected: true,
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 10,
                                          vertical: 3,
                                        ),
                                        fontSize: 11,
                                      ),
                                  ],
                                ),
                                const SizedBox(height: 12),
                                Text(
                                  _entry.title.isEmpty ? '无题' : _entry.title,
                                  style: TextStyle(
                                    fontSize: 22,
                                    height: 1.3,
                                    fontWeight: FontWeight.w700,
                                    color: context.monet.ink,
                                    letterSpacing: 0.2,
                                  ),
                                ),
                                if (city != null) ...<Widget>[
                                  const SizedBox(height: 10),
                                  Row(
                                    children: <Widget>[
                                      Icon(
                                        Icons.place_rounded,
                                        size: 12,
                                        color: context.monet.faint,
                                      ),
                                      const SizedBox(width: 4),
                                      Text(
                                        city,
                                        style: TextStyle(
                                          fontSize: 11.5,
                                          color: context.monet.faint,
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                      SpringIn(index: 1, child: _StatRow(entry: _entry)),
                      const SizedBox(height: 16),
                      SpringIn(
                        index: 2,
                        child: MonetCard(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              _entry.details.isEmpty
                                  ? Text(
                                      '这段回忆还没有写下来。',
                                      style: TextStyle(
                                          fontSize: 13, color: context.monet.faint),
                                    )
                                  : Text(
                                      _entry.details,
                                      style: TextStyle(
                                        fontSize: 14,
                                        height: 1.85,
                                        color: context.monet.ink,
                                        letterSpacing: 0.2,
                                      ),
                                    ),
                              const SizedBox(height: 18),
                              Row(
                                children: <Widget>[
                                  SafetyBadge(
                                      tag: _entry.safetyTag, showNone: true),
                                  const Spacer(),
                                  if (_entry.hasMedia)
                                    Row(
                                      children: <Widget>[
                                        Icon(
                                          Icons.movie_outlined,
                                          size: 13,
                                          color: context.monet.faint,
                                        ),
                                        const SizedBox(width: 4),
                                        Text(
                                          '${_entry.mediaIds.length} 个影像',
                                          style: TextStyle(
                                            fontSize: 11,
                                            color: context.monet.faint,
                                          ),
                                        ),
                                      ],
                                    ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 18),
                      SpringIn(
                        index: 3,
                        child: Center(
                          child: Text(
                            _quote,
                            style: TextStyle(
                              fontSize: 12,
                              color: context.monet.faint,
                              letterSpacing: 0.6,
                              fontStyle: FontStyle.italic,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 120),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StatRow extends StatelessWidget {
  const _StatRow({required this.entry});

  final MemoryEntry entry;

  @override
  Widget build(BuildContext context) {
    final int days = entry.daysSince;
    return Row(
      children: <Widget>[
        Expanded(
          child: _StatTile(
            label: '距今',
            value: days < 0 ? 0 : days,
            unit: '天',
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _StatTile(label: '亲密', value: entry.times, unit: '次'),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _StatTile(label: '周年', value: entry.anniversary, unit: '年'),
        ),
      ],
    );
  }
}

class _StatTile extends StatelessWidget {
  const _StatTile(
      {required this.label, required this.value, required this.unit});

  final String label;
  final int value;
  final String unit;

  @override
  Widget build(BuildContext context) {
    return MonetCard(
      padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            label,
            style: TextStyle(
                fontSize: 10.5, color: context.monet.faint, letterSpacing: 0.8),
          ),
          const SizedBox(height: 6),
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: <Widget>[
              CountUp(
                value: value,
                style: MonetTheme.numeric(context, size: 20),
                duration: MonetMotion.page,
              ),
              const SizedBox(width: 2),
              Text(unit, style: TextStyle(fontSize: 10.5, color: context.monet.muted)),
            ],
          ),
        ],
      ),
    );
  }
}

