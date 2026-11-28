import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import '../models/memory_entry.dart';

/// SQLite 持久层。
///
/// 一条记录一行，软删除通过 `deleted` / `deleted_at` 标记，
/// 支持按关键字、里程碑、地点、防护状态多条件筛选。
class MemoryDatabase {
  MemoryDatabase._(this._db);

  final Database _db;

  static const String table = 'memories';
  static const String databaseFileName = 'our_violet_memories.db';

  /// 打开数据库。
  ///
  /// 测试用 `:memory:` 默认每次创建独立实例，避免多个用例共享同一份数据；
  /// 需要共享内存库时显式传 `singleInstance: true`。
  static Future<MemoryDatabase> open({
    String? path,
    bool? singleInstance,
  }) async {
    final dbPath = path ?? p.join(await getDatabasesPath(), databaseFileName);
    final db = await openDatabase(
      dbPath,
      version: 1,
      singleInstance: singleInstance ?? dbPath != inMemoryDatabasePath,
      onCreate: _onCreate,
      onUpgrade: _onUpgrade,
    );
    return MemoryDatabase._(db);
  }

  static Future<void> _onCreate(Database db, int version) async {
    await db.execute('''
      CREATE TABLE $table (
        uuid TEXT PRIMARY KEY NOT NULL,
        date TEXT NOT NULL,
        date_key INTEGER NOT NULL,
        title TEXT NOT NULL DEFAULT '',
        details TEXT NOT NULL DEFAULT '',
        times INTEGER NOT NULL DEFAULT 0,
        special INTEGER NOT NULL DEFAULT 0,
        deleted INTEGER NOT NULL DEFAULT 0,
        deleted_at INTEGER,
        updated_at INTEGER NOT NULL,
        location TEXT,
        safety_tag TEXT NOT NULL DEFAULT 'none',
        media_ids TEXT NOT NULL DEFAULT ''
      )
    ''');
    await db
        .execute('CREATE INDEX idx_memories_date ON $table (date_key DESC)');
    await db.execute(
        'CREATE INDEX idx_memories_deleted ON $table (deleted, deleted_at)');
    await db.execute('CREATE INDEX idx_memories_location ON $table (location)');
  }

  static Future<void> _onUpgrade(
      Database db, int oldVersion, int newVersion) async {
    // v1 为首个版本；后续版本在此追加 ALTER TABLE / 数据迁移。
  }

  // -------------------------------------------------------------- 查询

  Future<List<MemoryEntry>> query({
    bool includeDeleted = false,
    bool onlyDeleted = false,
    String? search,
    bool? special,
    String? location,
    SafetyTag? safetyTag,
    bool onlyRisk = false,
    int? limit,
  }) async {
    final where = <String>[];
    final args = <Object?>[];

    if (onlyDeleted) {
      where.add('deleted = 1');
    } else if (!includeDeleted) {
      where.add('deleted = 0');
    }

    if (special != null) {
      where.add('special = ?');
      args.add(special ? 1 : 0);
    }

    if (onlyRisk) {
      where.add('safety_tag = ?');
      args.add(SafetyTag.riskAlert.wire);
    } else if (safetyTag != null) {
      where.add('safety_tag = ?');
      args.add(safetyTag.wire);
    }

    if (location != null && location.isNotEmpty) {
      where.add('location = ?');
      args.add(location);
    }

    if (search != null && search.trim().isNotEmpty) {
      final like = '%${search.trim()}%';
      where.add(
          '(title LIKE ? OR details LIKE ? OR IFNULL(location, \'\') LIKE ?)');
      args.addAll(<Object?>[like, like, like]);
    }

    final rows = await _db.query(
      table,
      where: where.isEmpty ? null : where.join(' AND '),
      whereArgs: where.isEmpty ? null : args,
      orderBy: 'date_key DESC, updated_at DESC',
      limit: limit,
    );
    return rows.map(_fromRow).toList(growable: false);
  }

  Future<MemoryEntry?> findById(String uuid) async {
    final rows = await _db.query(table,
        where: 'uuid = ?', whereArgs: <Object?>[uuid], limit: 1);
    if (rows.isEmpty) return null;
    return _fromRow(rows.first);
  }

  Future<List<String>> distinctLocations() async {
    final rows = await _db.rawQuery(
      "SELECT DISTINCT location FROM $table WHERE deleted = 0 AND location IS NOT NULL AND TRIM(location) != '' ORDER BY location ASC",
    );
    return rows
        .map((row) => (row['location'] as String?)?.trim())
        .whereType<String>()
        .where((value) => value.isNotEmpty)
        .toList(growable: false);
  }

  Future<int> countAll() async {
    final rows = await _db
        .rawQuery('SELECT COUNT(*) AS c FROM $table WHERE deleted = 0');
    return Sqflite.firstIntValue(rows) ?? 0;
  }

  // -------------------------------------------------------------- 写入

  Future<void> upsert(MemoryEntry entry) async {
    await _db.insert(table, _toRow(entry),
        conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<void> upsertAll(Iterable<MemoryEntry> entries) async {
    final batch = _db.batch();
    for (final entry in entries) {
      batch.insert(table, _toRow(entry),
          conflictAlgorithm: ConflictAlgorithm.replace);
    }
    await batch.commit(noResult: true);
  }

  Future<int> softDelete(String uuid, {DateTime? now}) async {
    final stamp = (now ?? DateTime.now()).millisecondsSinceEpoch;
    return _db.update(
      table,
      <String, Object?>{'deleted': 1, 'deleted_at': stamp, 'updated_at': stamp},
      where: 'uuid = ?',
      whereArgs: <Object?>[uuid],
    );
  }

  Future<int> restore(String uuid, {DateTime? now}) async {
    final stamp = (now ?? DateTime.now()).millisecondsSinceEpoch;
    return _db.update(
      table,
      <String, Object?>{'deleted': 0, 'deleted_at': null, 'updated_at': stamp},
      where: 'uuid = ?',
      whereArgs: <Object?>[uuid],
    );
  }

  /// 物理删除，不可恢复（彻底清除 / 清空回收站）。
  Future<int> purge(String uuid) async {
    return _db.delete(table, where: 'uuid = ?', whereArgs: <Object?>[uuid]);
  }

  /// 清理超过保留期的回收站条目。
  Future<int> purgeExpiredTrash({int retentionDays = 30, DateTime? now}) async {
    final deadline = (now ?? DateTime.now()).millisecondsSinceEpoch -
        Duration(days: retentionDays).inMilliseconds;
    return _db.delete(
      table,
      where: 'deleted = 1 AND IFNULL(deleted_at, updated_at) <= ?',
      whereArgs: <Object?>[deadline],
    );
  }

  Future<void> clear() async {
    await _db.delete(table);
  }

  Future<void> close() => _db.close();

  // -------------------------------------------------------------- 映射

  static Map<String, Object?> _toRow(MemoryEntry entry) {
    return <String, Object?>{
      'uuid': entry.uuid,
      'date': entry.date,
      'date_key': entry.dateKey,
      'title': entry.title,
      'details': entry.details,
      'times': entry.times,
      'special': entry.special ? 1 : 0,
      'deleted': entry.deleted ? 1 : 0,
      'deleted_at': entry.deletedAt,
      'updated_at': entry.updatedAt,
      'location': entry.location,
      'safety_tag': entry.safetyTag.wire,
      'media_ids': entry.mediaIds.join(','),
    };
  }

  static MemoryEntry _fromRow(Map<String, Object?> row) {
    final mediaRaw = (row['media_ids'] as String?) ?? '';
    final String dateText = (row['date'] as String?) ?? '';
    // 查询已经带回了 date_key，回填给模型可以省掉大部分日期解析。
    // 只接受“能无损还原且与 date 文本一致”的 key：外部改库造成的
    // 2 月 31 日、超范围年份、key 与文本不一致，一律回退到文本解析，
    // 保证 date、dateKey、parsedDate 三者永远说同一天。
    final Object? rawKey = row['date_key'];
    // 列声明是 INTEGER，正常写入一定是 int；外部改库塞进 TEXT/REAL 时
    // 不做强制转换，直接回退到 date 文本，避免查询抛异常。
    final int? storedKey = rawKey is int ? rawKey : null;
    int? dateKeyOverride;
    DateTime? parsedDateOverride;
    if (storedKey != null && storedKey > 0) {
      final int year = storedKey ~/ 10000;
      final int month = (storedKey ~/ 100) % 100;
      final int day = storedKey % 100;
      if (month >= 1 && month <= 12 && day >= 1 && day <= 31) {
        try {
          final DateTime candidate = DateTime(year, month, day);
          final DateTime? fromText =
              dateText.isEmpty ? null : MemoryEntry.parseDate(dateText);
          if (candidate.year == year &&
              candidate.month == month &&
              candidate.day == day &&
              fromText != null &&
              fromText.year == candidate.year &&
              fromText.month == candidate.month &&
              fromText.day == candidate.day) {
            dateKeyOverride = storedKey;
            parsedDateOverride = candidate;
          }
        } on ArgumentError {
          // DateTime 年份越界：忽略损坏的 date_key。
        }
      }
    }

    return MemoryEntry(
      uuid: (row['uuid'] as String?) ?? '',
      date: dateText,
      title: (row['title'] as String?) ?? '',
      details: (row['details'] as String?) ?? '',
      times: (row['times'] as num?)?.toInt() ?? 0,
      special: ((row['special'] as num?)?.toInt() ?? 0) != 0,
      deleted: ((row['deleted'] as num?)?.toInt() ?? 0) != 0,
      deletedAt: (row['deleted_at'] as num?)?.toInt(),
      updatedAt: (row['updated_at'] as num?)?.toInt() ?? 0,
      location: row['location'] as String?,
      safetyTag: SafetyTag.fromWire(row['safety_tag']),
      mediaIds: mediaRaw.isEmpty
          ? const <String>[]
          : mediaRaw
              .split(',')
              .where((e) => e.isNotEmpty)
              .toList(growable: false),
      dateKeyOverride: dateKeyOverride,
      parsedDateOverride: parsedDateOverride,
    );
  }
}
