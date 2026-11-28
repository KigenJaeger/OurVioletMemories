import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/json_backup.dart';
import '../../services/backup_service.dart';
import '../../services/telegram_service.dart';
import '../../state/backup_providers.dart';
import '../../state/memory_providers.dart';
import '../../state/theme_providers.dart';
import '../../theme/monet_theme.dart';
import '../../theme/motion.dart';
import '../../theme/spring.dart';
import '../../widgets/monet_card.dart';
import '../../widgets/pressable.dart';
import '../../widgets/spring_in.dart';
import 'recycle_bin_screen.dart';

/// 备份：Telegram 云同步 / 本地 JSON / 回收站。
class BackupScreen extends ConsumerStatefulWidget {
  const BackupScreen({super.key});

  @override
  ConsumerState<BackupScreen> createState() => _BackupScreenState();
}

class _BackupScreenState extends ConsumerState<BackupScreen> {
  final TextEditingController _token = TextEditingController();
  final TextEditingController _chatId = TextEditingController();
  final TextEditingController _proxy = TextEditingController();
  bool _obscure = true;
  bool _expanded = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final TelegramConfig config =
          await ref.read(telegramConfigProvider.future);
      if (!mounted) return;
      setState(() {
        _token.text = config.token;
        _chatId.text = config.chatId;
        _proxy.text = config.proxy;
        _expanded = !config.isComplete;
      });
    });
  }

  @override
  void dispose() {
    _token.dispose();
    _chatId.dispose();
    _proxy.dispose();
    super.dispose();
  }

  Future<void> _saveConfig() async {
    await ref.read(telegramConfigProvider.notifier).saveConfig(
          token: _token.text.trim(),
          chatId: _chatId.text.trim(),
          proxy: _proxy.text.trim(),
        );
    if (!mounted) return;
    HapticFeedback.lightImpact();
    _toast('配置已保存');
    setState(() => _expanded = false);
  }

  Future<void> _testConnection() async {
    await ref.read(telegramConfigProvider.notifier).saveConfig(
        token: _token.text.trim(),
        chatId: _chatId.text.trim(),
        proxy: _proxy.text.trim());
    if (!mounted) return;
    await ref.read(backupControllerProvider.notifier).testConnection();
  }

  Future<void> _backupNow() async {
    await ref.read(telegramConfigProvider.notifier).saveConfig(
        token: _token.text.trim(),
        chatId: _chatId.text.trim(),
        proxy: _proxy.text.trim());
    if (!mounted) return;
    final bool ok =
        (await ref.read(backupControllerProvider.notifier).backupNow()).ok;
    if (!mounted) return;
    if (ok) HapticFeedback.mediumImpact();
  }

  /// 逐项自检：DNS / TCP / HTTPS / 对照站点 / 代理链路。
  Future<void> _diagnose() async {
    await ref.read(telegramConfigProvider.notifier).saveConfig(
          token: _token.text.trim(),
          chatId: _chatId.text.trim(),
          proxy: _proxy.text.trim(),
        );
    if (!mounted) return;
    final String proxy = _proxy.text.trim();
    await showDialog<void>(
      context: context,
      builder: (BuildContext context) => _DiagDialog(proxy: proxy),
    );
  }

  Future<void> _importJson() async {
    final FilePickerResult? result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: <String>['json'],
      withData: true,
      dialogTitle: '选择 OurVioletMemories 备份文件',
    );
    final List<PlatformFile> picked = result?.files ?? const <PlatformFile>[];
    if (picked.isEmpty) return;
    final PlatformFile file = picked.first;

    final Uint8List? bytes = file.bytes;
    if (bytes == null) {
      _toast('无法读取文件内容');
      return;
    }
    final String raw = utf8.decode(bytes, allowMalformed: true);

    final MergeOutcome preview;
    try {
      preview = await ref.read(memoriesProvider.notifier).previewImport(raw);
    } catch (error) {
      _toast('文件格式不正确：$error');
      return;
    }
    if (!mounted) return;

    final bool? ok = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) => AlertDialog(
        backgroundColor: context.monet.card,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(
          '合并这份备份？',
          style: TextStyle(
              fontSize: 15, fontWeight: FontWeight.w700, color: context.monet.ink),
        ),
        content: Text(
          '新增 ${preview.inserted} 条\n'
          '更新 ${preview.updated} 条\n'
          '跳过 ${preview.skipped} 条（本地版本更新或重复）',
          style: TextStyle(fontSize: 13, height: 1.8, color: context.monet.muted),
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text('取消', style: TextStyle(color: context.monet.muted)),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text('合并', style: TextStyle(color: context.monet.primary)),
          ),
        ],
      ),
    );
    if (ok != true) return;

    final MergeOutcome outcome =
        await ref.read(memoriesProvider.notifier).importJson(raw);
    if (!mounted) return;
    HapticFeedback.lightImpact();
    _toast('已合并：新增 ${outcome.inserted} · 更新 ${outcome.updated}');
  }

  Future<void> _exportJson() async {
    final String json = await ref.read(memoriesProvider.notifier).exportJson();
    final String name = BackupService.fileName();
    try {
      final String? path = await FilePicker.platform.saveFile(
        dialogTitle: '保存备份文件',
        fileName: name,
        type: FileType.custom,
        allowedExtensions: <String>['json'],
        bytes: Uint8List.fromList(utf8.encode(json)),
      );
      if (!mounted) return;
      _toast(path == null ? '已取消' : '已导出到 $path');
    } catch (error) {
      if (!mounted) return;
      _toast('导出失败：$error');
    }
  }

  void _toast(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message, style: const TextStyle(fontSize: 12.5)),
          backgroundColor: context.monet.cardHigh,
          behavior: SnackBarBehavior.floating,
          margin: EdgeInsets.fromLTRB(
            16,
            0,
            16,
            MediaQuery.paddingOf(context).bottom + 88,
          ),
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final AsyncValue<TelegramConfig> configAsync =
        ref.watch(telegramConfigProvider);
    final TelegramConfig config = configAsync.value ?? const TelegramConfig();
    final BackupRun run = ref.watch(backupControllerProvider);
    final int trashCount = ref.watch(trashProvider).value?.length ?? 0;
    final double topInset = MediaQuery.paddingOf(context).top;

    return CustomScrollView(
      physics:
          const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
      slivers: <Widget>[
        SliverPadding(
          padding: EdgeInsets.fromLTRB(20, topInset + 18, 20, 0),
          sliver: SliverToBoxAdapter(
            child: Row(
              children: <Widget>[
                Text(
                  '备份',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: context.monet.ink,
                    letterSpacing: 0.2,
                  ),
                ),
                Expanded(
                  child: Text(
                    config.lastBackupAt == null
                        ? '还没有备份过'
                        : '上次 ${_formatTime(DateTime.fromMillisecondsSinceEpoch(config.lastBackupAt!))}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.right,
                    style: TextStyle(fontSize: 11, color: context.monet.faint),
                  ),
                ),
                const SizedBox(width: 8),
                const _ThemeToggle(),
              ],
            ),
          ),
        ),
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
          sliver: SliverToBoxAdapter(
            child: SpringIn(
              index: 0,
              child: MonetCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        _StatusDot(ok: config.isComplete, busy: run.running),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            config.isComplete
                                ? 'Telegram 云端同步'
                                : '连接你的 Telegram 机器人',
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                              color: context.monet.ink,
                            ),
                          ),
                        ),
                        if (config.isComplete)
                          MonetPill(
                            label: _expanded ? '收起' : '配置',
                            icon: _expanded
                                ? Icons.expand_less_rounded
                                : Icons.expand_more_rounded,
                            onTap: () => setState(() => _expanded = !_expanded),
                          ),
                      ],
                    ),
                    AnimatedCrossFade(
                      duration: MonetMotion.base,
                      sizeCurve: MonetMotion.standard,
                      crossFadeState: _expanded
                          ? CrossFadeState.showSecond
                          : CrossFadeState.showFirst,
                      firstChild: const SizedBox(width: double.infinity),
                      secondChild: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          const SizedBox(height: 16),
                          _Field(
                            controller: _token,
                            hint: 'Bot Token，如 8123456:AAH...',
                            obscure: _obscure,
                            suffix: IconButton(
                              iconSize: 17,
                              color: context.monet.faint,
                              onPressed: () =>
                                  setState(() => _obscure = !_obscure),
                              icon: Icon(
                                _obscure
                                    ? Icons.visibility_off_outlined
                                    : Icons.visibility_outlined,
                              ),
                            ),
                          ),
                          const SizedBox(height: 10),
                          _Field(
                            controller: _chatId,
                            hint: 'Chat ID，如 5123456789',
                            keyboardType: TextInputType.number,
                          ),
                          const SizedBox(height: 10),
                          _Field(
                            controller: _proxy,
                            hint: '代理地址（可选），如 127.0.0.1:7890',
                          ),
                          const SizedBox(height: 12),
                          Wrap(
                            spacing: 10,
                            runSpacing: 10,
                            children: <Widget>[
                              MonetCapsuleButton(
                                label: '保存配置',
                                icon: Icons.save_outlined,
                                expand: false,
                                onPressed: _saveConfig,
                              ),
                              MonetCapsuleButton(
                                label: '测试连接',
                                icon: Icons.wifi_tethering_rounded,
                                expand: false,
                                onPressed: run.running ? null : _testConnection,
                              ),
                              MonetCapsuleButton(
                                label: '网络诊断',
                                icon: Icons.troubleshoot_rounded,
                                expand: false,
                                onPressed: _diagnose,
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                    MonetPrimaryButton(
                      label: run.running ? '正在处理…' : '立即备份至 Telegram',
                      icon: Icons.cloud_upload_rounded,
                      busy: run.running,
                      onPressed:
                          config.isComplete && !run.running ? _backupNow : null,
                    ),
                    const SizedBox(height: 6),
                    SwitchListTile.adaptive(
                      contentPadding: EdgeInsets.zero,
                      dense: true,
                      value: config.autoBackup,
                      activeThumbColor: context.monet.primary,
                      activeTrackColor: context.monet.primary.withValues(alpha: 0.4),
                      title: Text(
                        '每次保存后自动静默备份',
                        style: TextStyle(fontSize: 12.5, color: context.monet.ink),
                      ),
                      subtitle: Text(
                        '保存后 8 秒自动推送，失败不影响使用',
                        style: TextStyle(fontSize: 10.5, color: context.monet.faint),
                      ),
                      onChanged: config.isComplete
                          ? (bool value) => ref
                              .read(telegramConfigProvider.notifier)
                              .saveConfig(autoBackup: value)
                          : null,
                    ),
                    if (run.message != null) ...<Widget>[
                      const SizedBox(height: 6),
                      Text(
                        run.message!,
                        style: TextStyle(
                          fontSize: 11,
                          height: 1.6,
                          color: run.ok == false ? context.monet.danger : context.monet.muted,
                        ),
                      ),
                    ],
                    if (config.lastStatus != null) ...<Widget>[
                      const SizedBox(height: 4),
                      Text(
                        config.lastStatus!,
                        style: TextStyle(
                          fontSize: 10.5,
                          color: config.lastOk == false
                              ? context.monet.danger
                              : context.monet.faint,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
          sliver: SliverToBoxAdapter(
            child: SpringIn(
                index: 1,
                child: MonetCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        '本地 JSON',
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                          color: context.monet.ink,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '兼容 OurVioletMemories_*.json 的 count / times / special / deleted 字段',
                        style: TextStyle(
                            fontSize: 10.5, height: 1.6, color: context.monet.faint),
                      ),
                      const SizedBox(height: 14),
                      Row(
                        children: <Widget>[
                          MonetCapsuleButton(
                            label: '导入 JSON 合并',
                            icon: Icons.file_download_outlined,
                            onPressed: _importJson,
                          ),
                          const SizedBox(width: 10),
                          MonetCapsuleButton(
                            label: '导出本地文件',
                            icon: Icons.file_upload_outlined,
                            onPressed: _exportJson,
                          ),
                        ],
                      ),
                    ],
                  ),
                )),
          ),
        ),
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
          sliver: SliverToBoxAdapter(
            child: SpringIn(
                index: 2,
                child: MonetCard(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
                  onTap: () => Navigator.of(context).push(
                    springRoute<void>(const RecycleBinScreen()),
                  ),
                  child: Row(
                    children: <Widget>[
                      Icon(Icons.delete_outline_rounded,
                          size: 17, color: context.monet.muted),
                      const SizedBox(width: 10),
                      Text(
                        '回收站',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: context.monet.ink,
                        ),
                      ),
                      const Spacer(),
                      if (trashCount > 0)
                        MonetPill(
                          label: '$trashCount',
                          selected: true,
                          fontSize: 10.5,
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 3),
                        )
                      else
                        Text(
                          '空',
                          style: TextStyle(fontSize: 11, color: context.monet.faint),
                        ),
                      const SizedBox(width: 6),
                      Icon(
                        Icons.chevron_right_rounded,
                        size: 18,
                        color: context.monet.faint,
                      ),
                    ],
                  ),
                )),
          ),
        ),
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 0),
          sliver: SliverToBoxAdapter(
            child: Text(
              '提示：在 @BotFather 创建机器人拿 Token；在 @userinfobot 查自己的 Chat ID。'
              '备份文件会以文档形式发到与机器人的私聊里，可随时导出到本地。'
              '若提示网络不可达，检查代理是否接管了本应用：VPN/TUN 模式需勾选本应用，'
              'HTTP/SOCKS 端口则直接填上面的「代理地址」（如 127.0.0.1:7890）。',
              style: TextStyle(fontSize: 10.5, height: 1.8, color: context.monet.faint),
            ),
          ),
        ),
        const SliverToBoxAdapter(child: SizedBox(height: 160)),
      ],
    );
  }

  String _formatTime(DateTime time) {
    final DateTime local = time.toLocal();
    String two(int v) => v.toString().padLeft(2, '0');
    return '${local.month}/${local.day} ${two(local.hour)}:${two(local.minute)}';
  }
}

class _StatusDot extends StatelessWidget {
  const _StatusDot({required this.ok, required this.busy});

  final bool ok;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final Color color = busy ? context.monet.tertiary : (ok ? context.monet.safe : context.monet.faint);
    return Container(
      width: 8,
      height: 8,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: color,
        boxShadow: <BoxShadow>[
          BoxShadow(
              color: color.withValues(alpha: 0.5),
              blurRadius: 8,
              spreadRadius: 1),
        ],
      ),
    );
  }
}

class _Field extends StatelessWidget {
  const _Field({
    required this.controller,
    required this.hint,
    this.obscure = false,
    this.suffix,
    this.keyboardType,
  });

  final TextEditingController controller;
  final String hint;
  final bool obscure;
  final Widget? suffix;
  final TextInputType? keyboardType;

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      obscureText: obscure,
      keyboardType: keyboardType,
      style: TextStyle(fontSize: 13, color: context.monet.ink),
      cursorColor: context.monet.primary,
      decoration: InputDecoration(
        hintText: hint,
        hintStyle: TextStyle(fontSize: 12.5, color: context.monet.faint),
        filled: true,
        fillColor: context.monet.capsule,
        isDense: true,
        suffixIcon: suffix,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide.none,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: context.monet.primary.withValues(alpha: 0.5)),
        ),
      ),
    );
  }
}

/// 「备份」页右上角的日 / 夜主题开关：太阳 ↔ 月亮，旋转 + 淡入切换。
class _ThemeToggle extends ConsumerWidget {
  const _ThemeToggle();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bool dark = ref.watch(themeModeProvider) == ThemeMode.dark;
    return PressableScale(
      scale: 0.88,
      haptic: true,
      onTap: () => ref.read(themeModeProvider.notifier).toggle(),
      child: AnimatedContainer(
        duration: MonetMotion.base,
        curve: MonetMotion.standard,
        width: 44,
        height: 44,
        decoration: BoxDecoration(
          color: context.monet.capsule,
          shape: BoxShape.circle,
          border: Border.all(color: context.monet.glassBorder),
        ),
        child: AnimatedSwitcher(
          duration: MonetMotion.base,
          switchInCurve: MonetMotion.standard,
          switchOutCurve: Curves.easeInCubic,
          transitionBuilder: (Widget child, Animation<double> animation) {
            return FadeTransition(
              opacity: animation,
              child: RotationTransition(
                turns: Tween<double>(begin: 0.72, end: 1).animate(animation),
                child: child,
              ),
            );
          },
          child: Icon(
            dark ? Icons.light_mode_rounded : Icons.dark_mode_rounded,
            key: ValueKey<bool>(dark),
            size: 17,
            color: context.monet.primary,
          ),
        ),
      ),
    );
  }
}

/// 「网络诊断」结果弹窗：逐项列出 DNS / TCP / HTTPS / 对照站点 / 代理链路。
class _DiagDialog extends ConsumerStatefulWidget {
  const _DiagDialog({required this.proxy});

  final String proxy;

  @override
  ConsumerState<_DiagDialog> createState() => _DiagDialogState();
}

class _DiagDialogState extends ConsumerState<_DiagDialog> {
  List<NetDiagStep>? _steps;

  @override
  void initState() {
    super.initState();
    _run();
  }

  Future<void> _run() async {
    setState(() => _steps = null);
    final List<NetDiagStep> steps =
        await ref.read(telegramServiceProvider).diagnose(proxy: widget.proxy);
    if (!mounted) return;
    setState(() => _steps = steps);
  }

  String _hint(List<NetDiagStep> steps) {
    bool okOf(int index) => index < steps.length && steps[index].ok;
    if (steps.isEmpty) return '';
    if (!okOf(3)) {
      return '对照站点也打不开 → 手机本身没联网，或系统把本应用的网络权限关了。';
    }
    if (!okOf(0)) {
      return 'DNS 解析失败 → 代理没有接管本应用：'
          'VPN/TUN 模式请在代理 App 里把「Our Violet Memories」加入受管应用；'
          'HTTP/SOCKS 端口模式请在上方填写「代理地址」。';
    }
    if (!okOf(1) || !okOf(2)) {
      return 'DNS 正常但连不上 api.telegram.org → 出站被拦截。'
          '请让代理走全局（TUN），或在「代理地址」里填本机端口（如 127.0.0.1:7890）。';
    }
    for (int i = 4; i < steps.length; i++) {
      if (!steps[i].ok) {
        return '直连是通的，但「${steps[i].label}」失败 → 代理地址/端口填写有误，或代理未允许 HTTPS CONNECT。';
      }
    }
    return '本机到 Telegram 的链路全部正常，可以直接点「测试连接」。';
  }

  @override
  Widget build(BuildContext context) {
    final List<NetDiagStep>? steps = _steps;
    return AlertDialog(
      backgroundColor: context.monet.card,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      title: Text(
        '网络诊断',
        style: TextStyle(
          fontSize: 15,
          fontWeight: FontWeight.w700,
          color: context.monet.ink,
        ),
      ),
      content: SizedBox(
        width: 320,
        child: steps == null
            ? Row(
                children: <Widget>[
                  SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: context.monet.primary,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Text(
                    '正在逐项检测…',
                    style: TextStyle(fontSize: 12.5, color: context.monet.muted),
                  ),
                ],
              )
            : SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    for (final NetDiagStep step in steps)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 9),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Icon(
                              step.ok
                                  ? Icons.check_circle_rounded
                                  : Icons.error_rounded,
                              size: 15,
                              color: step.ok ? context.monet.safe : context.monet.danger,
                            ),
                            const SizedBox(width: 7),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: <Widget>[
                                  Text(
                                    '${step.label} · ${step.elapsedMs}ms',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                      color: context.monet.ink,
                                    ),
                                  ),
                                  Text(
                                    step.detail,
                                    style: TextStyle(
                                      fontSize: 11,
                                      height: 1.5,
                                      color: context.monet.muted,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    const SizedBox(height: 4),
                    Text(
                      _hint(steps),
                      style: TextStyle(
                        fontSize: 11.5,
                        height: 1.7,
                        color: context.monet.faint,
                      ),
                    ),
                  ],
                ),
              ),
      ),
      actions: <Widget>[
        MonetCapsuleButton(label: '重新检测', expand: false, onPressed: _run),
        MonetCapsuleButton(
          label: '关闭',
          expand: false,
          onPressed: () => Navigator.of(context).pop(),
        ),
      ],
    );
  }
}

