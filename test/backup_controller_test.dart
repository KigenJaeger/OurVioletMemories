import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:our_violet_memories/data/memory_database.dart';
import 'package:our_violet_memories/data/memory_repository.dart';
import 'package:our_violet_memories/services/backup_service.dart';
import 'package:our_violet_memories/services/telegram_service.dart';
import 'package:our_violet_memories/state/backup_providers.dart';
import 'package:our_violet_memories/state/memory_providers.dart';

class _FakeConfigNotifier extends TelegramConfigNotifier {
  _FakeConfigNotifier(this.config);

  final TelegramConfig config;

  @override
  Future<TelegramConfig> build() async => config;

  @override
  Future<void> record({required bool ok, required String status}) async {}
}

class _FakeBackupService extends BackupService {
  _FakeBackupService(MemoryRepository repo) : super(repo, TelegramService());

  int pushCalls = 0;
  final Completer<void> gate = Completer<void>();

  @override
  Future<TelegramResult> push(TelegramConfig config) async {
    pushCalls += 1;
    await gate.future;
    return const TelegramResult.success('ok');
  }
}

class _AutoBackupService extends BackupService {
  _AutoBackupService(MemoryRepository repo) : super(repo, TelegramService());

  int pushCalls = 0;
  int failuresRemaining = 0;
  Completer<void>? gate;

  @override
  Future<TelegramResult> push(TelegramConfig config) async {
    pushCalls += 1;
    final Completer<void>? currentGate = gate;
    if (currentGate != null) await currentGate.future;
    if (failuresRemaining > 0) {
      failuresRemaining -= 1;
      return const TelegramResult.failure('offline');
    }
    return const TelegramResult.success('ok');
  }
}

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  test('静默上传中请求手动备份：结束后用最新配置重跑', () async {
    final MemoryDatabase database =
        await MemoryDatabase.open(path: inMemoryDatabasePath);
    addTearDown(database.close);
    final MemoryRepository repository = MemoryRepository(database);
    final _FakeBackupService fake = _FakeBackupService(repository);

    final ProviderContainer container = ProviderContainer.test(
      overrides: [
        backupServiceProvider.overrideWithValue(fake),
        telegramConfigProvider.overrideWith(
          () => _FakeConfigNotifier(
            const TelegramConfig(token: 'token', chatId: 'chat'),
          ),
        ),
      ],
    );
    addTearDown(container.dispose);

    final BackupController controller =
        container.read(backupControllerProvider.notifier);

    final Future<TelegramResult> silent = controller.backupNow(silent: true);
    final Future<TelegramResult> manual = controller.backupNow();
    await Future<void>.delayed(Duration.zero);

    expect(fake.pushCalls, 1, reason: '不应并发上传');
    expect(container.read(backupControllerProvider).running, isTrue);

    fake.gate.complete();
    final List<TelegramResult> results =
        await Future.wait(<Future<TelegramResult>>[silent, manual]);

    expect(fake.pushCalls, 2, reason: '手动备份应在静默任务结束后重新上传');
    expect(results.every((TelegramResult r) => r.ok), isTrue);
    expect(container.read(backupControllerProvider).ok, isTrue);
  });

  group('AutoBackup', () {
    Future<(ProviderContainer, _AutoBackupService)> setUpContainer() async {
      final MemoryDatabase database =
          await MemoryDatabase.open(path: inMemoryDatabasePath);
      final MemoryRepository repository = MemoryRepository(database);
      final _AutoBackupService fake = _AutoBackupService(repository);
      final ProviderContainer container = ProviderContainer.test(
        overrides: [
          backupServiceProvider.overrideWithValue(fake),
          telegramConfigProvider.overrideWith(
            () => _FakeConfigNotifier(
              const TelegramConfig(
                token: 'token',
                chatId: 'chat',
                autoBackup: true,
              ),
            ),
          ),
          autoBackupProvider.overrideWith((Ref ref) {
            final AutoBackup auto =
                AutoBackup(ref, delay: const Duration(milliseconds: 10));
            ref.onDispose(auto.dispose);
            return auto;
          }),
        ],
      );
      addTearDown(() async {
        container.dispose();
        await database.close();
      });
      return (container, fake);
    }

    test('冷启动配置未加载时，第一次写入仍会备份', () async {
      final (ProviderContainer container, _AutoBackupService fake) =
          await setUpContainer();

      // 不预先读取 telegramConfigProvider，模拟冷启动时备份页尚未构建。
      container.read(autoBackupProvider).schedule();
      await Future<void>.delayed(const Duration(milliseconds: 80));

      expect(fake.pushCalls, 1);
    });

    test('上传期间的新写入会在本次结束后补一次备份', () async {
      final (ProviderContainer container, _AutoBackupService fake) =
          await setUpContainer();
      final Completer<void> gate = Completer<void>();
      fake.gate = gate;

      final AutoBackup auto = container.read(autoBackupProvider);
      auto.schedule();
      await Future<void>.delayed(const Duration(milliseconds: 40));
      expect(fake.pushCalls, 1);

      container.read(memoryRevisionProvider.notifier).bump();
      auto.schedule(); // 上传尚未结束时又写入了新数据
      gate.complete();
      await Future<void>.delayed(const Duration(milliseconds: 100));

      expect(fake.pushCalls, 2);
    });

    test('手动备份进行中时，自动备份等它结束后再补一次', () async {
      final (ProviderContainer container, _AutoBackupService fake) =
          await setUpContainer();
      final Completer<void> gate = Completer<void>();
      fake.gate = gate;

      final BackupController controller =
          container.read(backupControllerProvider.notifier);
      final Future<TelegramResult> manual = controller.backupNow();
      await Future<void>.delayed(const Duration(milliseconds: 30));
      expect(fake.pushCalls, 1);

      container.read(memoryRevisionProvider.notifier).bump();
      container.read(autoBackupProvider).schedule();
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(fake.pushCalls, 1, reason: '不应与手动备份并发上传');

      gate.complete();
      await manual;
      await Future<void>.delayed(const Duration(milliseconds: 100));
      expect(fake.pushCalls, 2);
    });

    test('手动备份已覆盖本次写入时，自动备份不再重复上传', () async {
      final (ProviderContainer container, _AutoBackupService fake) =
          await setUpContainer();

      container.read(autoBackupProvider).schedule();
      await container.read(backupControllerProvider.notifier).backupNow();
      await Future<void>.delayed(const Duration(milliseconds: 80));

      expect(fake.pushCalls, 1);
    });

    test('静默备份失败后会有限次重试', () async {
      final (ProviderContainer container, _AutoBackupService fake) =
          await setUpContainer();
      fake.failuresRemaining = 1;

      container.read(autoBackupProvider).schedule();
      await Future<void>.delayed(const Duration(milliseconds: 160));

      expect(fake.pushCalls, 2);
      expect(
        container.read(backupControllerProvider.notifier).lastSuccessRevision,
        isNotNull,
      );
    });

    test('dispose 后不再触发备份', () async {
      final (ProviderContainer container, _AutoBackupService fake) =
          await setUpContainer();
      final AutoBackup auto = container.read(autoBackupProvider);

      auto.schedule();
      auto.dispose();
      await Future<void>.delayed(const Duration(milliseconds: 60));

      expect(fake.pushCalls, 0);
    });
  });
}
