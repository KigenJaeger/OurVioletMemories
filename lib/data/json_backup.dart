import '../models/memory_entry.dart';

/// 一次导入的合并结果。
class MergeOutcome {
  const MergeOutcome({
    required this.inserted,
    required this.updated,
    required this.skipped,
    required this.toWrite,
    required this.merged,
  });

  /// 新增的条目数。
  final int inserted;

  /// 覆盖更新的条目数。
  final int updated;

  /// 本地更新、被跳过的条目数。
  final int skipped;

  /// 需要写回数据库的条目（新增 + 更新）。
  final List<MemoryEntry> toWrite;

  /// 合并后的完整集合。顺序不保证，生产代码只用它统计总数。
  final List<MemoryEntry> merged;

  int get total => merged.length;

  @override
  String toString() =>
      'MergeOutcome(inserted=$inserted, updated=$updated, skipped=$skipped, total=$total)';
}

/// 以 `uuid` 为键合并条目：
/// - 本地不存在 → 新增
/// - 本地存在且导入数据更新（`updated_at` 更大）→ 覆盖
/// - 本地存在且导入数据更旧或相同 → 跳过，避免旧备份回滚新记录
MergeOutcome mergeEntries({
  required List<MemoryEntry> existing,
  required List<MemoryEntry> incoming,
}) {
  final index = <String, MemoryEntry>{};
  for (final entry in existing) {
    index[entry.uuid] = entry;
  }

  var inserted = 0;
  var updated = 0;
  var skipped = 0;
  final toWrite = <MemoryEntry>[];

  for (final entry in incoming) {
    final current = index[entry.uuid];
    if (current == null) {
      index[entry.uuid] = entry;
      toWrite.add(entry);
      inserted += 1;
      continue;
    }
    if (entry.updatedAt > current.updatedAt) {
      index[entry.uuid] = entry;
      toWrite.add(entry);
      updated += 1;
    } else {
      skipped += 1;
    }
  }

  // 生产代码只读 inserted / updated / skipped / toWrite；merged 仅用于
  // 统计总数和测试断言长度，因此不再排序。这里的排序曾让每次导入都按
  // dateKey 重新解析日期，1k 条就要几百毫秒。
  final merged = index.values.toList(growable: false);

  return MergeOutcome(
    inserted: inserted,
    updated: updated,
    skipped: skipped,
    toWrite: toWrite,
    merged: merged,
  );
}

/// 解析备份文件，容忍三种常见外壳格式。
List<MemoryEntry> parseBackup(String raw) => MemoryEntry.listFromJson(raw);
