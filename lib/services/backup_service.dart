import 'dart:convert';
import 'dart:io';

import 'package:shared_preferences/shared_preferences.dart';

import '../data/memory_repository.dart';
import '../models/memory_entry.dart';
import 'telegram_service.dart';

/// Telegram 备份配置（保存在 SharedPreferences，Token 只留本机）。
class TelegramConfig {
  const TelegramConfig({
    this.token = '',
    this.chatId = '',
    this.proxy = '',
    this.autoBackup = false,
    this.lastBackupAt,
    this.lastStatus,
    this.lastOk = false,
  });

  final String token;
  final String chatId;

  /// HTTP 代理地址，如 `127.0.0.1:7890`；空表示直连。
  final String proxy;
  final bool autoBackup;
  final int? lastBackupAt;
  final String? lastStatus;
  final bool lastOk;

  bool get isComplete => token.trim().isNotEmpty && chatId.trim().isNotEmpty;

  static const String keyToken = 'telegram_token';
  static const String keyChatId = 'telegram_chat_id';
  static const String keyProxy = 'telegram_proxy';
  static const String keyAuto = 'telegram_auto_backup';
  static const String keyLastAt = 'telegram_last_at';
  static const String keyLastStatus = 'telegram_last_status';
  static const String keyLastOk = 'telegram_last_ok';

  TelegramConfig copyWith({
    String? token,
    String? chatId,
    String? proxy,
    bool? autoBackup,
    Object? lastBackupAt = _unset,
    Object? lastStatus = _unset,
    bool? lastOk,
  }) {
    return TelegramConfig(
      token: token ?? this.token,
      chatId: chatId ?? this.chatId,
      proxy: proxy ?? this.proxy,
      autoBackup: autoBackup ?? this.autoBackup,
      lastBackupAt: identical(lastBackupAt, _unset)
          ? this.lastBackupAt
          : lastBackupAt as int?,
      lastStatus: identical(lastStatus, _unset)
          ? this.lastStatus
          : lastStatus as String?,
      lastOk: lastOk ?? this.lastOk,
    );
  }

  static const Object _unset = Object();

  factory TelegramConfig.fromPrefs(SharedPreferences prefs) {
    return TelegramConfig(
      token: prefs.getString(keyToken) ?? '',
      chatId: prefs.getString(keyChatId) ?? '',
      proxy: prefs.getString(keyProxy) ?? '',
      autoBackup: prefs.getBool(keyAuto) ?? false,
      lastBackupAt: prefs.getInt(keyLastAt),
      lastStatus: prefs.getString(keyLastStatus),
      lastOk: prefs.getBool(keyLastOk) ?? false,
    );
  }

  Future<void> saveToPrefs(SharedPreferences prefs) async {
    await prefs.setString(keyToken, token.trim());
    await prefs.setString(keyChatId, chatId.trim());
    await prefs.setString(keyProxy, TelegramService.normalizeProxy(proxy));
    await prefs.setBool(keyAuto, autoBackup);
    final int? at = lastBackupAt;
    if (at == null) {
      await prefs.remove(keyLastAt);
    } else {
      await prefs.setInt(keyLastAt, at);
    }
    final String? status = lastStatus;
    if (status == null) {
      await prefs.remove(keyLastStatus);
    } else {
      await prefs.setString(keyLastStatus, status);
    }
    await prefs.setBool(keyLastOk, lastOk);
  }
}

/// 备份文件生成 + 推送。
class BackupService {
  BackupService(this._repo, this._telegram);

  final MemoryRepository _repo;
  final TelegramService _telegram;

  /// `OurVioletMemories_20261116_151314.json`
  static String fileName([DateTime? at]) {
    final DateTime now = at ?? DateTime.now();
    String two(int value) => value.toString().padLeft(2, '0');
    return 'OurVioletMemories_${now.year}${two(now.month)}${two(now.day)}'
        '_${two(now.hour)}${two(now.minute)}${two(now.second)}.json';
  }

  /// 备份摘要：条数与累计亲密次数。
  static String caption(
      {required int entries, required int times, required String fileName}) {
    return '💜 OurVioletMemories 备份\n'
        '共 $entries 条记录 · 累计亲密 $times 次\n'
        '文件：$fileName';
  }

  Future<BackupSnapshot> snapshot() async {
    final List<MemoryEntry> all =
        await _repo.exportEntries(includeDeleted: true);
    final List<MemoryEntry> alive = all
        .where((MemoryEntry entry) => !entry.deleted)
        .toList(growable: false);
    final int times =
        alive.fold<int>(0, (int sum, MemoryEntry entry) => sum + entry.times);
    final String json = MemoryEntry.listToJson(all, pretty: true);
    return BackupSnapshot(
      json: json,
      entries: alive.length,
      trashed: all.length - alive.length,
      times: times,
      fileName: fileName(),
    );
  }

  /// 推送到 Telegram，返回结果；同时把结果写进配置。
  Future<TelegramResult> push(TelegramConfig config) async {
    if (!config.isComplete) {
      return const TelegramResult.failure('先填好 Bot Token 与 Chat ID');
    }
    final BackupSnapshot data = await snapshot();
    return _telegram.sendDocument(
      token: config.token,
      chatId: config.chatId,
      proxy: config.proxy,
      fileName: data.fileName,
      bytes: utf8.encode(data.json),
      caption: caption(
          entries: data.entries, times: data.times, fileName: data.fileName),
    );
  }

  /// 写到应用文档目录，供系统分享 / 手动保存。
  Future<File> writeTemporary(
      {required Directory directory, BackupSnapshot? data}) async {
    final BackupSnapshot snapshot = data ?? await this.snapshot();
    final File file = File('${directory.path}/${snapshot.fileName}');
    await file.writeAsString(snapshot.json, flush: true);
    return file;
  }
}

class BackupSnapshot {
  const BackupSnapshot({
    required this.json,
    required this.entries,
    required this.trashed,
    required this.times,
    required this.fileName,
  });

  final String json;
  final int entries;
  final int trashed;
  final int times;
  final String fileName;
}
