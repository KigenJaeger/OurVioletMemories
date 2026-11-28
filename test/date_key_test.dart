import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:our_violet_memories/core/location_detector.dart';
import 'package:our_violet_memories/data/memory_database.dart';
import 'package:our_violet_memories/models/heatmap_data.dart';
import 'package:our_violet_memories/models/memory_entry.dart';

void main() {
  group('MemoryEntry 日期解析', () {
    test('兼容点、横线、斜杠与单位数月日', () {
      expect(MemoryEntry.parseDate('2023.03.27'), DateTime(2023, 3, 27));
      expect(MemoryEntry.parseDate('2023-3-27'), DateTime(2023, 3, 27));
      expect(MemoryEntry.parseDate('2023/03/27'), DateTime(2023, 3, 27));
      expect(MemoryEntry.parseDate('  2023.03.27  '), DateTime(2023, 3, 27));
    });

    test('非法日期返回 null', () {
      expect(MemoryEntry.parseDate(null), isNull);
      expect(MemoryEntry.parseDate(''), isNull);
      expect(MemoryEntry.parseDate('2023.13.01'), isNull);
      expect(MemoryEntry.parseDate('2023.00.01'), isNull);
      expect(MemoryEntry.parseDate('not-a-date'), isNull);
      // 与旧实现保持一致：带符号年份、ISO 的 T 后缀、紧贴日的额外数字都不算合法。
      expect(MemoryEntry.parseDate('-999.12.31'), isNull);
      expect(MemoryEntry.parseDate('-231.05.31'), isNull);
      expect(MemoryEntry.parseDate('2023.03.27T12:00:00'), isNull);
      expect(MemoryEntry.parseDate('2023.03.271'), isNull);
    });

    test('fromJson 预计算 dateKey，导出仍保留原始日期文本', () {
      final entry = MemoryEntry.fromJson(<String, dynamic>{
        'uuid': 'u1',
        'date': '2023-3-27',
        'title': 't',
        'details': '',
      });
      expect(entry.date, '2023-3-27');
      expect(entry.parsedDate, DateTime(2023, 3, 27));
      expect(entry.dateKey, 20230327);
      expect(entry.toJson()['date'], '2023-3-27');
    });

    test('copyWith 修改日期后不沿用旧的解析结果', () {
      final entry = MemoryEntry.fromJson(<String, dynamic>{
        'uuid': 'u1',
        'date': '2023.03.27',
        'title': 't',
        'details': '',
      });
      final changed = entry.copyWith(date: '2024.04.05');
      expect(changed.dateKey, 20240405);
      expect(changed.parsedDate, DateTime(2024, 4, 5));
    });
  });

  group('Footprint 聚合', () {
    test('首末日期与代表标题在 add 时维护', () {
      final Footprint footprint = Footprint(city: '荆州');
      footprint.add(const MemoryEntry(
          uuid: 'a', date: '2023.01.01', title: '最早', details: ''));
      footprint.add(const MemoryEntry(
          uuid: 'b',
          date: '2024.05.06',
          title: '最晚',
          details: '',
          updatedAt: 10));
      footprint.add(const MemoryEntry(
          uuid: 'c', date: '2022.12.31', title: '更早', details: ''));
      // 同一天多条时，代表标题取 updatedAt 最新的那条。
      footprint.add(const MemoryEntry(
          uuid: 'd',
          date: '2024.05.06',
          title: '同日晚更新',
          details: '',
          updatedAt: 20));

      expect(footprint.visits, 4);
      expect(footprint.firstDate, DateTime(2022, 12, 31));
      expect(footprint.lastDate, DateTime(2024, 5, 6));
      expect(footprint.highlight, '同日晚更新');
    });
  });

  group('HeatmapData 列数上限', () {
    test('超过上限时只保留最近 trailingWeeks 周', () {
      final HeatmapData data = HeatmapData.fromEntries(
        const <MemoryEntry>[
          MemoryEntry(
              uuid: 'old',
              date: '0000.01.01',
              title: '',
              details: '',
              times: 5),
          MemoryEntry(
              uuid: 'new',
              date: '2026.01.01',
              title: '',
              details: '',
              times: 3),
        ],
        now: DateTime(2026, 11, 23),
        trailingWeeks: 78,
      );
      expect(data.weeks.length, 78);
      // 0000 年的记录已被窗口裁掉，图例数字也只统计窗口内。
      expect(data.activeDays, 1);
      expect(data.totalTimes, 3);
      expect(data.maxTimes, 3);
    });

    test('窗口内没有记录时 activeDays 为 0，供 UI 显示空状态', () {
      final HeatmapData data = HeatmapData.fromEntries(
        const <MemoryEntry>[],
        now: DateTime(2026, 11, 23),
      );
      expect(data.activeDays, 0);
      expect(data.totalTimes, 0);
      expect(data.weeks, isNotEmpty);
    });

    test('默认窗口能覆盖当前日记，异常年份也不会生成巨大网格', () {
      final HeatmapData data = HeatmapData.fromEntries(
        const <MemoryEntry>[
          MemoryEntry(
              uuid: 'ancient',
              date: '0000.12.31',
              title: '',
              details: '',
              times: 5),
          MemoryEntry(
              uuid: 'now',
              date: '2026.01.01',
              title: '',
              details: '',
              times: 3),
        ],
        now: DateTime(2026, 11, 23),
      );
      expect(data.weeks.length, 520);
      expect(data.activeDays, 1);
      expect(data.totalTimes, 3);
      expect(data.maxTimes, 3);
    });
  });

  group('数据库回填 date_key', () {
    setUpAll(() {
      sqfliteFfiInit();
      databaseFactory = databaseFactoryFfi;
    });

    test('读回后 dateKey 与 parsedDate 和写入一致', () async {
      final MemoryDatabase database =
          await MemoryDatabase.open(path: inMemoryDatabasePath);
      addTearDown(database.close);

      const MemoryEntry entry = MemoryEntry(
        uuid: 'db-date-1',
        date: '2023.03.27',
        title: '相恋之始',
        details: '',
        updatedAt: 1,
      );
      await database.upsert(entry);

      final MemoryEntry? loaded = await database.findById(entry.uuid);
      expect(loaded, isNotNull);
      expect(loaded!.date, '2023.03.27');
      expect(loaded.dateKey, 20230327);
      expect(loaded.parsedDate, DateTime(2023, 3, 27));

      final MemoryEntry changed = loaded.copyWith(date: '2024.04.05');
      expect(changed.dateKey, 20240405);
      expect(changed.parsedDate, DateTime(2024, 4, 5));
    });

    test('损坏或越界的 date_key 会回退到 date 文本', () async {
      final Directory dir =
          await Directory.systemTemp.createTemp('ovm_date_key_');
      final String dbPath = p.join(dir.path, 'corrupt.db');
      final MemoryDatabase database = await MemoryDatabase.open(path: dbPath);
      final Database raw = await databaseFactoryFfi.openDatabase(
        dbPath,
        options: OpenDatabaseOptions(singleInstance: false),
      );
      addTearDown(() async {
        await raw.close();
        await database.close();
        await dir.delete(recursive: true);
      });

      const MemoryEntry entry = MemoryEntry(
        uuid: 'corrupt-1',
        date: '2023.02.28',
        title: 't',
        details: '',
        updatedAt: 1,
      );
      await database.upsert(entry);

      // 2 月 31 日：DateTime 会自动进位，不能让 dateKey 与 parsedDate 不一致。
      await raw.update(
        MemoryDatabase.table,
        <String, Object?>{'date_key': 20230231},
        where: 'uuid = ?',
        whereArgs: <Object?>['corrupt-1'],
      );
      final MemoryEntry? impossible = await database.findById('corrupt-1');
      expect(impossible, isNotNull);
      expect(impossible!.dateKey, 20230228);
      expect(impossible.parsedDate, DateTime(2023, 2, 28));

      // 超出 DateTime 年份范围：应回退而不是让查询抛异常。
      await raw.update(
        MemoryDatabase.table,
        <String, Object?>{'date_key': 2757610113},
        where: 'uuid = ?',
        whereArgs: <Object?>['corrupt-1'],
      );
      final MemoryEntry? outOfRange = await database.findById('corrupt-1');
      expect(outOfRange, isNotNull);
      expect(outOfRange!.dateKey, 20230228);
      expect(outOfRange.parsedDate, DateTime(2023, 2, 28));

      // 合法但与 date 文本不一致的 key：以文本为准，避免界面显示与排序错位。
      await raw.update(
        MemoryDatabase.table,
        <String, Object?>{'date_key': 20240101},
        where: 'uuid = ?',
        whereArgs: <Object?>['corrupt-1'],
      );
      final MemoryEntry? mismatched = await database.findById('corrupt-1');
      expect(mismatched, isNotNull);
      expect(mismatched!.dateKey, 20230228);
      expect(mismatched.parsedDate, DateTime(2023, 2, 28));

      // 非整数类型（TEXT / REAL）：不抛异常，继续以 date 文本为准。
      for (final Object badKey in <Object>['abc', 1e300]) {
        await raw.update(
          MemoryDatabase.table,
          <String, Object?>{'date_key': badKey},
          where: 'uuid = ?',
          whereArgs: <Object?>['corrupt-1'],
        );
        final MemoryEntry? fallback = await database.findById('corrupt-1');
        expect(fallback, isNotNull);
        expect(fallback!.dateKey, 20230228);
        expect(fallback.parsedDate, DateTime(2023, 2, 28));
      }
    });
  });
}
