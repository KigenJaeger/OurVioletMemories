import 'package:material_ui/material_ui.dart';

import '../../../core/location_detector.dart';
import '../../../models/memory_entry.dart';
import '../../../theme/monet_theme.dart';
import '../../../theme/motion.dart';
import '../../../widgets/monet_card.dart';
import '../../../widgets/pressable.dart';

/// Hero 共享元素标签：卡片 ↔ 详情页。
String memoryHeroTag(MemoryEntry entry) => 'memory-${entry.uuid}';

/// 无边框轻卡片：日期 + 标题 + 两行摘要。
///
/// 靠留白与字号拉开呼吸感，绝不放一堆角标。
class MemoryCard extends StatelessWidget {
  const MemoryCard({
    super.key,
    required this.entry,
    this.onTap,
    this.onLongPress,
    this.onTimesTap,
    this.highlight = '',
    this.hero = true,
  });

  final MemoryEntry entry;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;

  /// 点击右上角次数徽章（+1 一次），为空时徽章只做展示。
  final VoidCallback? onTimesTap;

  /// 搜索命中词，非空时在标题与摘要里做淡紫底色高亮。
  final String highlight;

  /// 详情页里作为 Hero 接收端时传 false，避免嵌套重复 Hero。
  final bool hero;

  @override
  Widget build(BuildContext context) {
    final String? city = entry.location ?? LocationDetector.detect(entry);
    final String title = entry.title.isEmpty ? '无题' : entry.title;

    final Widget card = MonetCard(
      milestone: entry.isMilestone,
      onTap: onTap,
      onLongPress: onLongPress,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Text(
                entry.date,
                style: TextStyle(
                  fontSize: 11.5,
                  color: context.monet.muted,
                  letterSpacing: 0.8,
                  fontWeight: FontWeight.w600,
                ),
              ),
              if (entry.isMilestone) ...<Widget>[
                const SizedBox(width: 6),
                _MilestoneMark(),
              ],
              const Spacer(),
              _TimesBadge(times: entry.times, onTap: onTimesTap),
            ],
          ),
          const SizedBox(height: 9),
          _HighlightedText(
            text: title,
            query: highlight,
            style: TextStyle(
              fontSize: 17,
              height: 1.25,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.2,
              color: context.monet.ink,
            ),
            maxLines: 2,
          ),
          if (entry.details.isNotEmpty) ...<Widget>[
            const SizedBox(height: 7),
            _HighlightedText(
              text: entry.details.replaceAll('\n', ' '),
              query: highlight,
              style: TextStyle(
                fontSize: 13.5,
                height: 1.5,
                color: context.monet.muted,
              ),
              maxLines: 2,
            ),
          ],
          if (city != null ||
              entry.hasMedia ||
              entry.safetyTag != SafetyTag.none) ...<Widget>[
            const SizedBox(height: 10),
            Row(
              children: <Widget>[
                if (city != null) ...<Widget>[
                  Icon(Icons.place_rounded, size: 11, color: context.monet.faint),
                  const SizedBox(width: 3),
                  Text(
                    city,
                    style: TextStyle(fontSize: 10.5, color: context.monet.faint),
                  ),
                ],
                const Spacer(),
                if (entry.hasMedia)
                  Row(
                    children: <Widget>[
                      Icon(Icons.movie_outlined, size: 11, color: context.monet.faint),
                      const SizedBox(width: 3),
                      Text(
                        '${entry.mediaIds.length}',
                        style: TextStyle(fontSize: 10.5, color: context.monet.faint),
                      ),
                    ],
                  ),
                if (entry.safetyTag == SafetyTag.riskAlert)
                  Padding(
                    padding: const EdgeInsets.only(left: 8),
                    child: Icon(Icons.error_outline_rounded,
                        size: 12, color: context.monet.danger),
                  ),
              ],
            ),
          ],
        ],
      ),
    );

    if (!hero) return card;
    return Hero(
      tag: memoryHeroTag(entry),
      child: Material(color: Colors.transparent, child: card),
    );
  }
}

/// 里程碑小徽标：一枚香槟金 ✦，带极短弹入与柔光。
class _MilestoneMark extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0, end: 1),
      duration: const Duration(milliseconds: 460),
      curve: springEnter,
      builder: (BuildContext context, double t, Widget? child) {
        return Opacity(
          opacity: t.clamp(0.0, 1.0),
          child: Transform.scale(scale: 0.6 + 0.4 * t, child: child),
        );
      },
      child: Text(
        '✦',
        style: TextStyle(
          fontSize: 11,
          height: 1,
          color: context.monet.tertiary,
          shadows: <Shadow>[
            const Shadow(color: Color(0x8CF5C77E), blurRadius: 7),
          ],
        ),
      ),
    );
  }
}

/// 次数徽章：点击 +1，数字用滚动动画切换。
class _TimesBadge extends StatelessWidget {
  const _TimesBadge({required this.times, this.onTap});

  final int times;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final Widget badge = AnimatedContainer(
      duration: MonetMotion.base,
      curve: MonetMotion.standard,
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
      decoration: BoxDecoration(
        color: context.monet.isDark
            ? context.monet.primary.withValues(alpha: 0.16)
            : context.monet.capsule,
        borderRadius: BorderRadius.circular(999),
      ),
      child: AnimatedSwitcher(
        duration: MonetMotion.micro,
        switchInCurve: MonetMotion.standard,
        transitionBuilder: (Widget child, Animation<double> animation) {
          return FadeTransition(
            opacity: animation,
            child: SlideTransition(
              position: Tween<Offset>(
                begin: const Offset(0, -0.45),
                end: Offset.zero,
              ).animate(animation),
              child: child,
            ),
          );
        },
        child: Text(
          '×$times',
          key: ValueKey<int>(times),
          style: TextStyle(
            fontSize: 10.5,
            color: context.monet.isDark ? context.monet.primary : context.monet.onCapsule,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.2,
          ),
        ),
      ),
    );
    if (onTap == null) return badge;
    return Semantics(
      button: true,
      label: '亲密次数 $times，点击加一',
      child: PressableScale(
        scale: 0.9,
        haptic: false,
        onTap: onTap,
        child: SizedBox(
          width: 44,
          height: 24,
          child: Center(child: badge),
        ),
      ),
    );
  }
}

/// 标题 / 摘要：命中搜索词时铺 `context.monet.highlight` 底色。
class _HighlightedText extends StatelessWidget {
  const _HighlightedText({
    required this.text,
    required this.query,
    required this.style,
    this.maxLines,
  });

  final String text;
  final String query;
  final TextStyle style;
  final int? maxLines;

  @override
  Widget build(BuildContext context) {
    final String needle = query.trim();
    if (needle.isEmpty) {
      return Text(
        text,
        style: style,
        maxLines: maxLines,
        overflow: maxLines == null ? null : TextOverflow.ellipsis,
      );
    }

    final String haystack = text.toLowerCase();
    final String lower = needle.toLowerCase();
    final List<TextSpan> spans = <TextSpan>[];
    int cursor = 0;
    while (true) {
      final int hit = haystack.indexOf(lower, cursor);
      if (hit < 0) break;
      if (hit > cursor) {
        spans.add(TextSpan(text: text.substring(cursor, hit)));
      }
      spans.add(
        TextSpan(
          text: text.substring(hit, hit + needle.length),
          style: TextStyle(
            backgroundColor: context.monet.highlight,
            color: context.monet.ink,
            fontWeight: FontWeight.w700,
          ),
        ),
      );
      cursor = hit + needle.length;
    }
    if (cursor < text.length) {
      spans.add(TextSpan(text: text.substring(cursor)));
    }

    return Text.rich(
      TextSpan(children: spans),
      style: style,
      maxLines: maxLines,
      overflow: maxLines == null ? TextOverflow.clip : TextOverflow.ellipsis,
    );
  }
}

