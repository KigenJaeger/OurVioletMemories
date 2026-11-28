import '../models/memory_entry.dart';
import 'json_backup.dart';
import 'memory_database.dart';

/// 业务层：所有对回忆条目的读写都走这里，UI 不直接接触 sqflite。
class MemoryRepository {
  MemoryRepository(this._db);

  final MemoryDatabase _db;

  // -------------------------------------------------------------- 读取

  Future<List<MemoryEntry>> timeline({
    String? search,
    bool? special,
    String? location,
  }) {
    return _db.query(search: search, special: special, location: location);
  }

  Future<List<MemoryEntry>> riskEntries() => _db.query(onlyRisk: true);

  Future<List<MemoryEntry>> recycleBin() => _db.query(onlyDeleted: true);

  Future<MemoryEntry?> findById(String uuid) => _db.findById(uuid);

  Future<List<String>> locations() => _db.distinctLocations();

  Future<int> count() => _db.countAll();

  // -------------------------------------------------------------- 写入

  /// 新增或更新。写入前统一刷新 `updated_at`，作为合并冲突的判据。
  Future<MemoryEntry> save(MemoryEntry entry, {DateTime? now}) async {
    final stamp = (now ?? DateTime.now()).millisecondsSinceEpoch;
    final normalized = entry.copyWith(
      updatedAt: stamp,
      deleted: false,
      deletedAt: null,
      times: entry.times < 0 ? 0 : entry.times,
    );
    await _db.upsert(normalized);
    return normalized;
  }

  Future<void> softDelete(String uuid, {DateTime? now}) =>
      _db.softDelete(uuid, now: now);

  Future<void> restore(String uuid, {DateTime? now}) =>
      _db.restore(uuid, now: now);

  /// 彻底物理删除。
  Future<void> purge(String uuid) => _db.purge(uuid);

  Future<int> purgeExpiredTrash({int retentionDays = 30}) =>
      _db.purgeExpiredTrash(retentionDays: retentionDays);

  // -------------------------------------------------------------- 导入导出

  /// 导出为与旧版完全兼容的 JSON 数组字符串。
  Future<String> exportJsonString(
      {bool includeDeleted = true, bool pretty = true}) async {
    final entries = await _db.query(includeDeleted: includeDeleted);
    return MemoryEntry.listToJson(entries, pretty: pretty);
  }

  Future<List<MemoryEntry>> exportEntries({bool includeDeleted = true}) =>
      _db.query(includeDeleted: includeDeleted);

  /// 预览导入结果：只计算新增 / 更新 / 跳过，不写库。
  Future<MergeOutcome> previewImportJson(String raw) async {
    final incoming = parseBackup(raw);
    final existing = await _db.query(includeDeleted: true);
    return mergeEntries(existing: existing, incoming: incoming);
  }

  /// 导入 JSON：按 `uuid` 去重合并，本地更新时不会被旧备份覆盖。
  Future<MergeOutcome> importJsonString(String raw) async {
    final incoming = parseBackup(raw);
    if (incoming.isEmpty) {
      return const MergeOutcome(
        inserted: 0,
        updated: 0,
        skipped: 0,
        toWrite: <MemoryEntry>[],
        merged: <MemoryEntry>[],
      );
    }
    final existing = await _db.query(includeDeleted: true);
    final outcome = mergeEntries(existing: existing, incoming: incoming);
    if (outcome.toWrite.isNotEmpty) {
      await _db.upsertAll(outcome.toWrite);
    }
    return outcome;
  }
}
