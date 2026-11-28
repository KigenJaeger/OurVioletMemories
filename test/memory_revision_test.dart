import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:our_violet_memories/data/memory_database.dart';
import 'package:our_violet_memories/models/memory_entry.dart';
import 'package:our_violet_memories/state/memory_providers.dart';

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  test('搜索与筛选不递增写入版本，保存 / 次数 / 删除才递增', () async {
    final MemoryDatabase database =
        await MemoryDatabase.open(path: inMemoryDatabasePath);
    addTearDown(database.close);

    final ProviderContainer container = ProviderContainer.test(
      overrides: [memoryDatabaseProvider.overrideWithValue(database)],
    );

    await container.read(memoriesProvider.future);
    expect(container.read(memoryRevisionProvider), 0);

    // 搜索词与筛选条件变化只影响查询，不得触发自动备份。
    container.read(memoryFilterProvider.notifier).setSearch('烟火');
    await Future<void>.delayed(const Duration(milliseconds: 260));
    container.read(memoryFilterProvider.notifier).toggleMilestone();
    expect(container.read(memoryRevisionProvider), 0);

    final MemoriesNotifier notifier = container.read(memoriesProvider.notifier);
    final MemoryEntry saved = await notifier.save(
      const MemoryEntry(
        uuid: 'revision-1',
        date: '2026.01.01',
        title: '烟火',
        details: '在江边',
        times: 1,
      ),
    );
    expect(container.read(memoryRevisionProvider), 1);

    await notifier.setTimes(saved, 2);
    expect(container.read(memoryRevisionProvider), 2);

    await notifier.softDelete(saved.uuid);
    expect(container.read(memoryRevisionProvider), 3);

    // 查询条件继续变化，写入版本保持不变。
    container.read(memoryFilterProvider.notifier).clearSearch();
    await Future<void>.delayed(const Duration(milliseconds: 30));
    expect(container.read(memoryRevisionProvider), 3);
  });
}
