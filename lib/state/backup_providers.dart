import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../services/backup_service.dart';
import '../services/telegram_service.dart';
import 'memory_providers.dart';

final Provider<TelegramService> telegramServiceProvider =
    Provider<TelegramService>((Ref ref) {
  final TelegramService service = TelegramService();
  ref.onDispose(service.dispose);
  return service;
});

final Provider<BackupService> backupServiceProvider =
    Provider<BackupService>((Ref ref) {
  return BackupService(
    ref.watch(memoryRepositoryProvider),
    ref.watch(telegramServiceProvider),
  );
});

/// Token / Chat ID / 自动备份开关 / 最近一次备份结果。
class TelegramConfigNotifier extends AsyncNotifier<TelegramConfig> {
  @override
  Future<TelegramConfig> build() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    return TelegramConfig.fromPrefs(prefs);
  }

  Future<void> saveConfig({
    String? token,
    String? chatId,
    String? proxy,
    bool? autoBackup,
  }) async {
    final TelegramConfig current = state.value ?? const TelegramConfig();
    final TelegramConfig next = current.copyWith(
      token: token,
      chatId: chatId,
      proxy: proxy,
      autoBackup: autoBackup,
    );
    state = AsyncValue<TelegramConfig>.data(next);
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    await next.saveToPrefs(prefs);
  }

  Future<void> record({required bool ok, required String status}) async {
    final TelegramConfig current = state.value ?? const TelegramConfig();
    final TelegramConfig next = current.copyWith(
      lastBackupAt:
          ok ? DateTime.now().millisecondsSinceEpoch : current.lastBackupAt,
      lastStatus: status,
      lastOk: ok,
    );
    state = AsyncValue<TelegramConfig>.data(next);
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    await next.saveToPrefs(prefs);
  }
}

final AsyncNotifierProvider<TelegramConfigNotifier, TelegramConfig>
    telegramConfigProvider =
    AsyncNotifierProvider<TelegramConfigNotifier, TelegramConfig>(
        TelegramConfigNotifier.new);

/// 一次备份 / 连接测试的执行态，供 UI 显示进度。
class BackupRun {
  const BackupRun({this.running = false, this.message, this.ok = false});

  final bool running;
  final String? message;
  final bool ok;
}

class BackupController extends Notifier<BackupRun> {
  Future<TelegramResult>? _inflight;
  bool _inflightSilent = false;
  int? _lastSuccessRevision;

  /// 是否已有手动或静默备份在上传。
  bool get isRunning => _inflight != null;

  /// 最近一次成功上传所覆盖的 `memoryRevisionProvider` 版本。
  int? get lastSuccessRevision => _lastSuccessRevision;

  @override
  BackupRun build() => const BackupRun();

  Future<TelegramResult> testConnection() async {
    final TelegramConfig config = await ref.read(telegramConfigProvider.future);
    if (config.token.trim().isEmpty) {
      return const TelegramResult.failure('先填 Bot Token');
    }
    state = const BackupRun(running: true, message: '正在验证 Token…');
    final TelegramResult result = await ref
        .read(telegramServiceProvider)
        .getMe(config.token, proxy: config.proxy);
    if (!result.ok) {
      state = BackupRun(message: result.message);
      return result;
    }

    // Token 有效，若已填 Chat ID 顺手发一条测试消息。
    if (config.chatId.trim().isNotEmpty) {
      state = const BackupRun(running: true, message: '正在发送测试消息…');
      final TelegramResult sent =
          await ref.read(telegramServiceProvider).sendMessage(
                token: config.token,
                chatId: config.chatId,
                proxy: config.proxy,
                text: '💜 Our Violet Memories 连接测试成功\n'
                    '备份会以 JSON 文件形式推送到这里。',
              );
      state = BackupRun(
        message: sent.ok ? '${result.message}，测试消息已发送' : sent.message,
        ok: sent.ok,
      );
      return sent;
    }

    state = BackupRun(message: result.message, ok: true);
    return result;
  }

  Future<TelegramResult> backupNow({bool silent = false}) async {
    // 同一时刻只允许一个上传。静默调用复用当前任务；手动调用如果撞上
    // 静默任务，会等它结束后用最新配置重新上传（用户可能刚改了 Token）。
    while (true) {
      final Future<TelegramResult>? pending = _inflight;
      if (pending == null) break;
      if (silent) return pending;

      state = const BackupRun(running: true, message: '正在等待上一次备份完成…');
      final bool pendingWasSilent = _inflightSilent;
      try {
        final TelegramResult result = await pending;
        if (!pendingWasSilent) {
          state = BackupRun(message: result.message, ok: result.ok);
          return result;
        }
      } catch (error) {
        if (!pendingWasSilent) {
          state = BackupRun(message: '备份失败：$error');
          rethrow;
        }
        // 静默任务失败：继续往下，用最新配置重新上传。
      }
      // 静默任务结束后重新检查：可能已有别的调用启动了新任务。
    }

    final Future<TelegramResult> future = _runBackup(silent: silent);
    _inflight = future;
    _inflightSilent = silent;
    try {
      return await future;
    } finally {
      if (identical(_inflight, future)) {
        _inflight = null;
        _inflightSilent = false;
      }
    }
  }

  Future<TelegramResult> _runBackup({required bool silent}) async {
    final TelegramConfig config = await ref.read(telegramConfigProvider.future);
    if (!config.isComplete) {
      return const TelegramResult.failure('先填好 Bot Token 与 Chat ID');
    }
    if (!silent) {
      state = const BackupRun(running: true, message: '正在生成并上传备份…');
    }

    // 记录本次快照对应的数据版本，供自动备份判断“这次写入是否已被覆盖”。
    final int revision = ref.read(memoryRevisionProvider);
    try {
      final TelegramResult result =
          await ref.read(backupServiceProvider).push(config);
      if (!silent) {
        state = BackupRun(message: result.message, ok: result.ok);
      }
      try {
        await ref.read(telegramConfigProvider.notifier).record(
              ok: result.ok,
              status: result.message,
            );
      } catch (_) {
        // 记录备份状态失败不影响上传结果。
      }
      if (result.ok) {
        final int? current = _lastSuccessRevision;
        if (current == null || revision > current) {
          _lastSuccessRevision = revision;
        }
      }
      return result;
    } catch (error) {
      if (!silent) {
        state = BackupRun(message: '备份失败：$error');
      }
      rethrow;
    }
  }
}

final NotifierProvider<BackupController, BackupRun> backupControllerProvider =
    NotifierProvider<BackupController, BackupRun>(BackupController.new);

/// 防抖自动备份：连续编辑时只在最后一次变更后 8 秒推送一次。
///
/// 配置可能还没加载（冷启动时备份页尚未构建），因此真正的开关检查放在
/// 防抖回调里 await `telegramConfigProvider.future`，而不是在这里读
/// `.value ?? 默认配置`（那会让冷启动后的第一次写入被静默跳过）。
class AutoBackup {
  AutoBackup(this._ref, {this.delay = const Duration(seconds: 8)});

  final Ref _ref;

  /// 防抖窗口。测试可以注入更短的值。
  final Duration delay;
  Timer? _timer;
  bool _running = false;
  bool _dirty = false;
  int? _dirtyRevision;
  int _retries = 0;
  int _generation = 0;

  void schedule() {
    final TelegramConfig? cached = _ref.read(telegramConfigProvider).value;
    // 配置已知且关闭时不必起定时器；配置未知（冷启动）则等回调里再判断。
    if (cached != null && (!cached.autoBackup || !cached.isComplete)) {
      return;
    }
    _dirty = true;
    _dirtyRevision = _ref.read(memoryRevisionProvider);
    _retries = 0;
    _generation += 1;
    _timer?.cancel();
    final int generation = _generation;
    _timer = Timer(delay, () => _flush(generation));
  }

  Future<void> _flush(int generation) async {
    if (generation != _generation || !_dirty) return;
    // 上一轮还在上传：保留 dirty，结束后会重新排一次。
    if (_running) return;

    TelegramConfig config;
    try {
      config = await _ref.read(telegramConfigProvider.future);
    } catch (_) {
      _dirty = false;
      return;
    }
    if (generation != _generation) return; // 等待期间又有新写入，交给新定时器
    if (!config.autoBackup || !config.isComplete) {
      _dirty = false;
      return;
    }
    final BackupController controller =
        _ref.read(backupControllerProvider.notifier);
    // 手动备份正在上传：不要直接复用它的结果，否则这次写入可能没进
    // 那份快照。保持 dirty，等它结束后再单独备份一次。
    if (controller.isRunning) {
      _rearm();
      return;
    }
    // 已经有一次成功的备份覆盖了本次写入（例如用户刚点了“立即备份”），
    // 不再重复上传同样的快照。
    final int? covered = controller.lastSuccessRevision;
    final int? dirtyRevision = _dirtyRevision;
    if (covered != null && dirtyRevision != null && covered >= dirtyRevision) {
      _dirty = false;
      return;
    }

    _dirty = false;
    _running = true;
    TelegramResult? result;
    try {
      result = await controller.backupNow(silent: true);
    } catch (_) {
      // 静默失败不打扰用户，下面按失败重试。
      result = null;
    } finally {
      _running = false;
      final bool failed = result == null || !result.ok;
      if (!failed) {
        _retries = 0;
      } else if (_retries < 3) {
        _retries += 1;
        _dirty = true;
      }
      if (_dirty) {
        if (failed && _retries > 0) {
          _rearm(
              Duration(milliseconds: delay.inMilliseconds * (1 << _retries)));
        } else {
          _rearm();
        }
      }
    }
  }

  void _rearm([Duration? after]) {
    _generation += 1;
    final int next = _generation;
    _timer?.cancel();
    _timer = Timer(after ?? delay, () => _flush(next));
  }

  void dispose() {
    _generation += 1;
    _timer?.cancel();
    _timer = null;
    _dirty = false;
  }
}

final Provider<AutoBackup> autoBackupProvider = Provider<AutoBackup>((Ref ref) {
  final AutoBackup auto = AutoBackup(ref);
  ref.onDispose(auto.dispose);
  return auto;
});
