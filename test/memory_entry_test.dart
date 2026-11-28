import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:our_violet_memories/data/json_backup.dart';
import 'package:our_violet_memories/models/memory_entry.dart';
import 'package:our_violet_memories/models/memory_stats.dart';

void main() {
  group('MemoryEntry 旧版 JSON 兼容', () {
    test('完整字段往返，count 与 times 同时保留', () {
      const raw = '''
      {
        "uuid": "legacy-105",
        "id": "legacy-105",
        "date": "2025.05.04",
        "title": "结合日·初试云雨",
        "details": "依然在武汉的城市便捷酒店。",
        "count": 2,
        "times": 2,
        "special": true,
        "deleted": false,
        "updated_at": 1790569662000
      }
      ''';

      final entry =
          MemoryEntry.fromJson(jsonDecode(raw) as Map<String, dynamic>);
      expect(entry.uuid, 'legacy-105');
      expect(entry.id, 'legacy-105');
      expect(entry.times, 2);
      expect(entry.special, isTrue);
      expect(entry.deleted, isFalse);
      expect(entry.updatedAt, 1790569662000);
      expect(entry.parsedDate, DateTime(2025, 5, 4));
      expect(entry.location, isNull);
      expect(entry.safetyTag, SafetyTag.none);
      expect(entry.mediaIds, isEmpty);

      final json = entry.toJson();
      expect(json['count'], 2);
      expect(json['times'], 2);
      expect(json['uuid'], 'legacy-105');
      expect(json['id'], 'legacy-105');
      expect(json['safety_tag'], 'none');
    });

    test('缺少 times 时回落到 count，缺省字段使用安全默认值', () {
      final entry = MemoryEntry.fromJson(<String, dynamic>{
        'id': 'legacy-999',
        'date': '2026-01-27',
        'title': '新年伊始 · 小插曲',
        'details': '险些怀孕，后怕。',
        'count': 1,
      });
      expect(entry.uuid, 'legacy-999');
      expect(entry.times, 1);
      expect(entry.special, isFalse);
      expect(entry.deleted, isFalse);
      expect(entry.safetyTag, SafetyTag.none);
      expect(entry.parsedDate, DateTime(2026, 1, 27));
      // 没有 updated_at 的旧格式按最旧处理，不能在合并时覆盖新记录。
      expect(entry.updatedAt, 0);
    });

    test('新增扩展字段可解析与导出', () {
      final entry = MemoryEntry.fromJson(<String, dynamic>{
        'uuid': 'm_1',
        'date': '2026.09.25',
        'title': '金秋赴约',
        'details': '荆州相聚。',
        'times': 2,
        'location': '荆州·秋果酒店',
        'safety_tag': 'risk_alert',
        'media_ids': <String>['a1', 'b2'],
      });
      expect(entry.location, '荆州·秋果酒店');
      expect(entry.safetyTag, SafetyTag.riskAlert);
      expect(entry.mediaIds, <String>['a1', 'b2']);
      expect(entry.hasMedia, isTrue);

      final restored = MemoryEntry.fromJson(
          jsonDecode(jsonEncode(entry.toJson())) as Map<String, dynamic>);
      expect(restored.location, entry.location);
      expect(restored.safetyTag, entry.safetyTag);
      expect(restored.mediaIds, entry.mediaIds);
    });

    test('裸数组与 memories 外壳都能解析，软删除记录不丢失', () {
      const raw = '''
      {
        "memories": [
          {"uuid": "a", "date": "2023.03.27", "title": "相恋之始", "details": "", "times": 0, "deleted": false, "updated_at": 1},
          {"uuid": "b", "date": "2025.05.04", "title": "结合日", "details": "", "count": 2, "deleted": true, "updated_at": 2}
        ]
      }
      ''';
      final entries = MemoryEntry.listFromJson(raw);
      expect(entries, hasLength(2));
      expect(entries.last.deleted, isTrue);
      expect(entries.last.times, 2);

      final reExported = MemoryEntry.listToJson(entries);
      expect(MemoryEntry.listFromJson(reExported), hasLength(2));
    });

    test('损坏的 JSON 返回空列表而不是抛异常', () {
      expect(MemoryEntry.listFromJson('{not json'), isEmpty);
      expect(MemoryEntry.listFromJson(''), isEmpty);
    });
  });

  group('导入合并', () {
    MemoryEntry entry(String uuid, int updatedAt,
        {int times = 0, bool deleted = false}) {
      return MemoryEntry(
        uuid: uuid,
        date: '2026.09.25',
        title: uuid,
        details: '',
        times: times,
        deleted: deleted,
        updatedAt: updatedAt,
      );
    }

    test('新 uuid 新增，旧数据不覆盖新数据', () {
      final outcome = mergeEntries(
        existing: <MemoryEntry>[entry('a', 100), entry('b', 200)],
        incoming: <MemoryEntry>[
          entry('a', 50),
          entry('b', 300),
          entry('c', 10)
        ],
      );
      expect(outcome.inserted, 1);
      expect(outcome.updated, 1);
      expect(outcome.skipped, 1);
      expect(outcome.toWrite.map((e) => e.uuid).toSet(), <String>{'b', 'c'});
      expect(outcome.merged, hasLength(3));
    });

    test('相同 uuid 且时间相同时跳过', () {
      final outcome = mergeEntries(
        existing: <MemoryEntry>[entry('a', 100)],
        incoming: <MemoryEntry>[entry('a', 100)],
      );
      expect(outcome.skipped, 1);
      expect(outcome.toWrite, isEmpty);
    });

    test('parseBackup 兼容旧备份数组', () {
      const raw =
          '[{"uuid":"legacy-101","date":"2023.03.27","title":"相恋之始","details":"起点","count":0,"times":0,"special":true,"deleted":false,"updated_at":1790569662000}]';
      final entries = parseBackup(raw);
      expect(entries.single.special, isTrue);
      expect(entries.single.times, 0);
    });
  });

  group('数据看板聚合', () {
    test('汇总篇数、次数、地点与月度', () {
      final entries = <MemoryEntry>[
        const MemoryEntry(
          uuid: '1',
          date: '2026.09.25',
          title: '金秋赴约',
          details: '',
          times: 2,
          special: true,
          location: '荆州·秋果酒店',
          updatedAt: 1,
        ),
        const MemoryEntry(
          uuid: '2',
          date: '2026.09.27',
          title: '晨光缱绻',
          details: '',
          times: 1,
          location: '荆州·秋果酒店',
          updatedAt: 2,
        ),
        const MemoryEntry(
          uuid: '3',
          date: '2026.04.03',
          title: '春日赴约',
          details: '',
          times: 1,
          location: '荆州',
          updatedAt: 3,
        ),
        const MemoryEntry(
          uuid: '4',
          date: '2026.04.06',
          title: '已删除',
          details: '',
          times: 5,
          deleted: true,
          updatedAt: 4,
        ),
      ];

      final stats =
          MemoryStats.fromEntries(entries, now: DateTime(2026, 10, 1));
      expect(stats.totalEntries, 3);
      expect(stats.totalTimes, 4);
      expect(stats.milestoneCount, 1);
      expect(stats.cityCount, 1);
      expect(stats.monthly, hasLength(2));
      expect(stats.monthly.first.month, '2026.04');
      expect(stats.monthly.last.times, 3);
      expect(stats.footprints.first.city, '荆州');
      expect(stats.footprints.first.visits, 3);
      expect(stats.daysTogether, greaterThan(1000));
    });

    test('相恋跨度按真实年月计算，而不是有记录的月份数', () {
      final stats = MemoryStats.fromEntries(
        const <MemoryEntry>[
          MemoryEntry(
              uuid: '1', date: '2023.03.27', title: '相恋之始', details: ''),
          MemoryEntry(
              uuid: '2', date: '2026.09.27', title: '晨光缱绻', details: ''),
        ],
        now: DateTime(2026, 11, 16),
      );
      expect(stats.monthsTogether, 43);
      expect(stats.spanLabel, '3 年 7 个月');
    });

    test('地点从正文自动识别并汇总', () {
      final stats = MemoryStats.fromEntries(
        const <MemoryEntry>[
          MemoryEntry(
            uuid: '1',
            date: '2025.05.04',
            title: '结合日',
            details: '依然在武汉的城市便捷酒店。',
          ),
          MemoryEntry(
            uuid: '2',
            date: '2026.04.03',
            title: '春日赴约',
            details: '清明假期再次从郑州奔赴荆州相聚。',
          ),
        ],
        now: DateTime(2026, 11, 16),
      );
      expect(stats.cityCount, greaterThanOrEqualTo(2));
    });
  });
}
