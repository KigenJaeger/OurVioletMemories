import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/app_constants.dart';
import '../../models/memory_entry.dart';
import '../../state/memory_providers.dart';
import '../../theme/monet_theme.dart';
import '../../widgets/monet_background.dart';
import '../../widgets/monet_card.dart';
import '../../widgets/pressable.dart';
import '../../widgets/spring_in.dart';

/// 回收站：软删除的记录在这里保留 30 天，可恢复或彻底删除。
class RecycleBinScreen extends ConsumerWidget {
  const RecycleBinScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AsyncValue<List<MemoryEntry>> async = ref.watch(trashProvider);

    return Scaffold(
      backgroundColor: context.monet.canvas,
      body: MonetBackground(
        child: SafeArea(
          bottom: false,
          child: Column(
            children: <Widget>[
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
                child: Row(
                  children: <Widget>[
                    MonetIconButton(
                      icon: Icons.arrow_back_ios_new_rounded,
                      iconSize: 15,
                      tooltip: '返回',
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                    const SizedBox(width: 10),
                    Text(
                      '回收站',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: context.monet.ink,
                      ),
                    ),
                    const Spacer(),
                    MonetPill(
                      label: '清理过期',
                      icon: Icons.auto_delete_outlined,
                      onTap: () async {
                        final int removed = await ref
                            .read(memoryRepositoryProvider)
                            .purgeExpiredTrash(
                              retentionDays: AppConstants.trashRetentionDays,
                            );
                        ref.invalidate(trashProvider);
                        if (!context.mounted) return;
                        ScaffoldMessenger.of(context)
                          ..hideCurrentSnackBar()
                          ..showSnackBar(
                            SnackBar(
                              content: Text(
                                removed > 0 ? '已清理 $removed 条过期记录' : '没有过期记录',
                                style: const TextStyle(fontSize: 12.5),
                              ),
                              backgroundColor: context.monet.cardHigh,
                              behavior: SnackBarBehavior.floating,
                              margin: const EdgeInsets.all(16),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                          );
                      },
                    ),
                  ],
                ),
              ),
              Expanded(
                child: async.when(
                  loading: () => Center(
                    child: SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 1.8,
                        valueColor:
                            AlwaysStoppedAnimation<Color>(context.monet.primary),
                      ),
                    ),
                  ),
                  error: (Object error, _) => Center(
                    child: Text(
                      '$error',
                      style: TextStyle(fontSize: 12, color: context.monet.muted),
                    ),
                  ),
                  data: (List<MemoryEntry> entries) {
                    if (entries.isEmpty) {
                      return Center(
                        child: Text(
                          '回收站是空的',
                          style: TextStyle(fontSize: 12.5, color: context.monet.faint),
                        ),
                      );
                    }
                    return ListView.separated(
                      physics: const BouncingScrollPhysics(),
                      padding: const EdgeInsets.fromLTRB(16, 6, 16, 120),
                      itemCount: entries.length,
                      separatorBuilder: (_, __) =>
                          const SizedBox(height: Monet.gap),
                      itemBuilder: (BuildContext context, int index) =>
                          SpringIn(
                        index: index,
                        staggerMs: 45,
                        child: _TrashTile(
                          entry: entries[index],
                          onChanged: () => ref.invalidate(trashProvider),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TrashTile extends ConsumerWidget {
  const _TrashTile({required this.entry, required this.onChanged});

  final MemoryEntry entry;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final int sinceMs = entry.deletedAt ?? entry.updatedAt;
    final DateTime deletedAt = DateTime.fromMillisecondsSinceEpoch(sinceMs);
    final int daysLeft = AppConstants.trashRetentionDays -
        DateTime.now().difference(deletedAt).inDays;

    return MonetCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Text(
                entry.date,
                style: TextStyle(
                  fontSize: 11,
                  color: context.monet.faint,
                  letterSpacing: 0.8,
                ),
              ),
              const Spacer(),
              Text(
                daysLeft > 0 ? '$daysLeft 天后自动清理' : '即将清理',
                style: TextStyle(
                  fontSize: 10,
                  color: daysLeft > 3 ? context.monet.faint : context.monet.danger,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            entry.title.isEmpty ? '无题' : entry.title,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 14.5,
              fontWeight: FontWeight.w600,
              color: context.monet.ink,
            ),
          ),
          if (entry.details.isNotEmpty) ...<Widget>[
            const SizedBox(height: 4),
            Text(
              entry.details.replaceAll('\n', ' '),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 11.5, height: 1.6, color: context.monet.muted),
            ),
          ],
          const SizedBox(height: 12),
          Row(
            children: <Widget>[
              MonetPill(
                label: '恢复',
                icon: Icons.restore_rounded,
                color: context.monet.safe,
                background: context.monet.safe.withValues(alpha: 0.12),
                onTap: () async {
                  await ref.read(memoriesProvider.notifier).restore(entry.uuid);
                  ref.invalidate(trashProvider);
                  onChanged();
                },
              ),
              const SizedBox(width: 8),
              MonetPill(
                label: '彻底删除',
                icon: Icons.delete_forever_outlined,
                color: context.monet.danger,
                background: context.monet.danger.withValues(alpha: 0.12),
                onTap: () async {
                  final bool? ok = await showDialog<bool>(
                    context: context,
                    builder: (BuildContext context) => AlertDialog(
                      backgroundColor: context.monet.card,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(20),
                      ),
                      title: Text(
                        '彻底删除？',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: context.monet.ink,
                        ),
                      ),
                      content: Text(
                        '此操作不可恢复。',
                        style: TextStyle(fontSize: 13, color: context.monet.muted),
                      ),
                      actions: <Widget>[
                        TextButton(
                          onPressed: () => Navigator.of(context).pop(false),
                          child:
                              Text('取消', style: TextStyle(color: context.monet.muted)),
                        ),
                        TextButton(
                          onPressed: () => Navigator.of(context).pop(true),
                          child:
                              Text('删除', style: TextStyle(color: context.monet.danger)),
                        ),
                      ],
                    ),
                  );
                  if (ok != true) return;
                  await ref.read(memoriesProvider.notifier).purge(entry.uuid);
                  ref.invalidate(trashProvider);
                  onChanged();
                },
              ),
            ],
          ),
        ],
      ),
    );
  }
}

