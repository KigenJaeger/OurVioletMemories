import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/location_detector.dart';
import '../../models/memory_entry.dart';
import '../../state/memory_providers.dart';
import '../../theme/monet_theme.dart';
import '../../theme/motion.dart';
import '../../widgets/monet_card.dart';
import '../../widgets/pressable.dart';
import '../../widgets/safety_badge.dart';

/// 打开新建 / 编辑底部弹窗；保存成功返回保存后的条目。
Future<MemoryEntry?> showMemoryEditor(
  BuildContext context, {
  MemoryEntry? entry,
}) {
  return showModalBottomSheet<MemoryEntry>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    barrierColor: context.monet.isDark
        ? const Color(0xCC05030B)
        : const Color(0x337C4DFF),
    useSafeArea: true,
    enableDrag: false,
    sheetAnimationStyle: const AnimationStyle(
      duration: MonetMotion.sheetIn,
      reverseDuration: MonetMotion.sheetOut,
      curve: Curves.easeOutCubic,
      reverseCurve: Curves.easeInCubic,
    ),
    builder: (BuildContext context) => MemoryEditorSheet(entry: entry),
  );
}

class MemoryEditorSheet extends ConsumerStatefulWidget {
  const MemoryEditorSheet({super.key, this.entry});

  final MemoryEntry? entry;

  @override
  ConsumerState<MemoryEditorSheet> createState() => _MemoryEditorSheetState();
}

class _MemoryEditorSheetState extends ConsumerState<MemoryEditorSheet> {
  late final MemoryEntry _base = widget.entry ?? MemoryEntry.draft();
  final TextEditingController _title = TextEditingController();
  final TextEditingController _details = TextEditingController();
  final TextEditingController _location = TextEditingController();
  final TextEditingController _times = TextEditingController();

  late DateTime _date = _base.parsedDate;
  late bool _special = _base.special;
  late SafetyTag _safetyTag = _base.safetyTag;
  bool _saving = false;
  bool _dirty = false;
  bool _discardDialogOpen = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _title.text = _base.title;
    _details.text = _base.details;
    _location.text = _base.location ?? '';
    _times.text = _base.times > 0 ? '${_base.times}' : '';
    _title.addListener(_syncDirty);
    _details.addListener(_syncDirty);
    _location.addListener(_syncDirty);
    _times.addListener(_syncDirty);
  }

  @override
  void dispose() {
    _title.dispose();
    _details.dispose();
    _location.dispose();
    _times.dispose();
    super.dispose();
  }

  int? get _timesValue => int.tryParse(_times.text.trim());

  bool get _timesInvalid {
    final String text = _times.text.trim();
    if (text.isEmpty) return false;
    final int? value = _timesValue;
    return value == null || value < 0;
  }

  int get _parsedTimes {
    final int? value = _timesValue;
    return value == null || value < 0 ? 0 : value;
  }

  bool get _isDirty {
    final String baseLocation = (_base.location ?? '').trim();
    return _title.text.trim() != _base.title.trim() ||
        _details.text.trim() != _base.details.trim() ||
        _location.text.trim() != baseLocation ||
        _timesInvalid ||
        _parsedTimes != _base.times ||
        MemoryEntry.formatDate(_date) !=
            MemoryEntry.formatDate(_base.parsedDate) ||
        _special != _base.special ||
        _safetyTag != _base.safetyTag;
  }

  void _syncDirty() {
    final bool dirty = _isDirty;
    if (!mounted || (dirty == _dirty && _error == null)) return;
    setState(() {
      _dirty = dirty;
      _error = null;
    });
  }

  Future<void> _requestClose() async {
    if (_saving || _discardDialogOpen) return;
    if (!_isDirty) {
      Navigator.of(context).pop();
      return;
    }

    _discardDialogOpen = true;
    final bool? discard = await showDialog<bool>(
      context: context,
      builder: (BuildContext dialogContext) {
        return AlertDialog(
          title: const Text('放弃未保存的内容？'),
          content: Text(
            widget.entry == null ? '这段回忆还没有保存，关闭后草稿会丢失。' : '这次修改还没有保存，关闭后会丢失。',
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('继续编辑'),
            ),
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              style: TextButton.styleFrom(
                foregroundColor: dialogContext.monet.danger,
              ),
              child: const Text('丢弃'),
            ),
          ],
        );
      },
    );
    _discardDialogOpen = false;
    if (discard == true && mounted) {
      Navigator.of(context).pop();
    }
  }

  Future<void> _pickDate() async {
    // 导入的备份可能带 1999 年或更早的日期；showDatePicker 要求
    // initialDate 落在 [firstDate, lastDate] 内，这里先夹紧，避免断言。
    final DateTime firstDate = DateTime(1900);
    final DateTime lastDate = DateTime.now().add(const Duration(days: 365));
    DateTime initialDate = _date;
    if (initialDate.isBefore(firstDate)) initialDate = firstDate;
    if (initialDate.isAfter(lastDate)) initialDate = lastDate;

    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: initialDate,
      firstDate: firstDate,
      lastDate: lastDate,
      helpText: '选择日期',
      builder: (BuildContext context, Widget? child) {
        final ThemeData base = Theme.of(context);
        return Theme(
          data: base.copyWith(
            colorScheme: base.colorScheme.copyWith(
              primary: context.monet.primary,
              onPrimary: context.monet.onPrimary,
              surface: context.monet.cardHigh,
              onSurface: context.monet.ink,
            ),
          ),
          child: child ?? const SizedBox.shrink(),
        );
      },
    );
    if (picked != null) {
      setState(() => _date = picked);
      _syncDirty();
    }
  }

  Future<void> _save() async {
    final String title = _title.text.trim();
    final String details = _details.text.trim();
    if (title.isEmpty && details.isEmpty) {
      setState(() => _error = '标题和内容至少写一样');
      return;
    }
    if (_timesInvalid) {
      setState(() => _error = '次数需要填写非负整数');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });

    final String typedLocation = _location.text.trim();
    final MemoryEntry prepared = _base.copyWith(
      date: MemoryEntry.formatDate(_date),
      title: title,
      details: details,
      times: _parsedTimes,
      special: _special,
      safetyTag: _safetyTag,
      location: typedLocation.isNotEmpty
          ? typedLocation
          : LocationDetector.detect(
              _base.copyWith(title: title, details: details),
            ),
      updatedAt: DateTime.now().millisecondsSinceEpoch,
    );

    try {
      final MemoryEntry saved =
          await ref.read(memoriesProvider.notifier).save(prepared);
      if (!mounted) return;
      HapticFeedback.lightImpact();
      Navigator.of(context).pop(saved);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = '保存失败：$error';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final double bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    final double maxHeight = MediaQuery.sizeOf(context).height * 0.92;

    return PopScope<MemoryEntry>(
      canPop: !_dirty && !_saving,
      onPopInvokedWithResult: (bool didPop, MemoryEntry? result) {
        if (didPop) return;
        _requestClose();
      },
      child: Padding(
        padding: EdgeInsets.only(bottom: bottomInset),
        child: Container(
          constraints: BoxConstraints(maxHeight: maxHeight),
          decoration: BoxDecoration(
            color: context.monet.canvas,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              const SizedBox(height: 10),
              Container(
                width: 38,
                height: 4,
                decoration: BoxDecoration(
                  color: context.monet.capsule,
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 14, 12, 6),
                child: Row(
                  children: <Widget>[
                    Text(
                      widget.entry == null ? '新的回忆' : '编辑回忆',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: context.monet.ink,
                      ),
                    ),
                    const Spacer(),
                    MonetIconButton(
                      icon: Icons.close_rounded,
                      tooltip: '关闭',
                      onPressed: _requestClose,
                    ),
                  ],
                ),
              ),
              Flexible(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(16, 6, 16, 18),
                  physics: const BouncingScrollPhysics(),
                  children: <Widget>[
                    MonetCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          _Label(text: '日期', trailing: _dateLabel),
                          const SizedBox(height: 8),
                          GestureDetector(
                            onTap: _pickDate,
                            behavior: HitTestBehavior.opaque,
                            child: Container(
                              height: 44,
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 14),
                              decoration: BoxDecoration(
                                color: context.monet.capsule,
                                borderRadius: BorderRadius.circular(14),
                              ),
                              child: Row(
                                children: <Widget>[
                                  Icon(
                                    Icons.calendar_today_rounded,
                                    size: 15,
                                    color: context.monet.primary,
                                  ),
                                  const SizedBox(width: 10),
                                  Text(
                                    MemoryEntry.formatDate(_date),
                                    style: TextStyle(
                                      fontSize: 13.5,
                                      color: context.monet.ink,
                                      letterSpacing: 0.6,
                                    ),
                                  ),
                                  const Spacer(),
                                  Icon(
                                    Icons.keyboard_arrow_down_rounded,
                                    size: 18,
                                    color: context.monet.faint,
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(height: 18),
                          const _Label(text: '标题'),
                          const SizedBox(height: 8),
                          _Input(
                            controller: _title,
                            hint: '比如：晨光缱绻',
                            maxLength: 40,
                          ),
                          const SizedBox(height: 18),
                          const _Label(text: '内容'),
                          const SizedBox(height: 8),
                          _Input(
                            controller: _details,
                            hint: '写下这段时光……',
                            maxLines: 6,
                            minLines: 4,
                          ),
                          const SizedBox(height: 18),
                          Row(
                            children: <Widget>[
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: <Widget>[
                                    const _Label(text: '地点'),
                                    const SizedBox(height: 8),
                                    _Input(
                                      controller: _location,
                                      hint: '内乡 / 武汉 / 荆州',
                                      maxLength: 20,
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 12),
                              SizedBox(
                                width: 96,
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: <Widget>[
                                    const _Label(text: '次数'),
                                    const SizedBox(height: 8),
                                    _Input(
                                      controller: _times,
                                      hint: '0',
                                      keyboardType: TextInputType.number,
                                      textAlign: TextAlign.center,
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                    MonetCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Row(
                            children: <Widget>[
                              Icon(
                                Icons.star_rounded,
                                size: 17,
                                color: context.monet.tertiary,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  '标为里程碑',
                                  style: TextStyle(
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w600,
                                    color: context.monet.ink,
                                  ),
                                ),
                              ),
                              Switch.adaptive(
                                value: _special,
                                activeThumbColor: context.monet.tertiary,
                                activeTrackColor: context.monet.tertiary
                                    .withValues(alpha: 0.4),
                                onChanged: (bool value) {
                                  setState(() => _special = value);
                                  _syncDirty();
                                },
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          const _Label(text: '防护状态'),
                          const SizedBox(height: 10),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: <Widget>[
                              for (final SafetyTag tag in SafetyTag.values)
                                MonetPill(
                                  label: tag.label,
                                  icon:
                                      SafetyVisuals.of(context.monet, tag).icon,
                                  selected: _safetyTag == tag,
                                  color: _safetyTag == tag
                                      ? SafetyVisuals.of(context.monet, tag)
                                          .color
                                      : context.monet.muted,
                                  background: _safetyTag == tag
                                      ? SafetyVisuals.of(context.monet, tag)
                                          .color
                                          .withValues(alpha: 0.14)
                                      : context.monet.capsule,
                                  onTap: () {
                                    setState(() => _safetyTag = tag);
                                    _syncDirty();
                                  },
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 18),
                    if (_error != null) ...<Widget>[
                      Text(
                        _error!,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 12,
                          height: 1.5,
                          color: context.monet.danger,
                        ),
                      ),
                      const SizedBox(height: 10),
                    ],
                    MonetPrimaryButton(
                      label: widget.entry == null ? '保存这段回忆' : '保存修改',
                      icon: Icons.check_rounded,
                      busy: _saving,
                      onPressed: _saving ? null : _save,
                    ),
                    const SizedBox(height: 8),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  String get _dateLabel {
    final int diff = _daysFromToday;
    if (diff == 0) return '今天';
    if (diff == 1) return '昨天';
    if (diff > 1 && diff < 7) return '$diff 天前';
    return '';
  }

  int get _daysFromToday {
    final DateTime now = DateTime.now();
    final DateTime today = DateTime(now.year, now.month, now.day);
    final DateTime day = DateTime(_date.year, _date.month, _date.day);
    return today.difference(day).inDays;
  }
}

class _Label extends StatelessWidget {
  const _Label({required this.text, this.trailing});

  final String text;
  final String? trailing;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: <Widget>[
        Text(
          text,
          style: TextStyle(
            fontSize: 11,
            color: context.monet.faint,
            letterSpacing: 1.0,
            fontWeight: FontWeight.w600,
          ),
        ),
        if (trailing != null && trailing!.isNotEmpty) ...<Widget>[
          const SizedBox(width: 8),
          Text(
            trailing!,
            style: TextStyle(
                fontSize: 10.5,
                color: context.monet.primary.withValues(alpha: 0.8)),
          ),
        ],
      ],
    );
  }
}

class _Input extends StatelessWidget {
  const _Input({
    required this.controller,
    required this.hint,
    this.maxLines = 1,
    this.minLines,
    this.maxLength,
    this.keyboardType,
    this.textAlign = TextAlign.start,
  });

  final TextEditingController controller;
  final String hint;
  final int maxLines;
  final int? minLines;
  final int? maxLength;
  final TextInputType? keyboardType;
  final TextAlign textAlign;

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      maxLines: maxLines,
      minLines: minLines,
      maxLength: maxLength,
      keyboardType: keyboardType,
      textAlign: textAlign,
      style: TextStyle(fontSize: 13.5, height: 1.5, color: context.monet.ink),
      cursorColor: context.monet.primary,
      decoration: InputDecoration(
        hintText: hint,
        counterText: '',
        filled: true,
        fillColor: context.monet.capsule,
        isDense: true,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
        hintStyle: TextStyle(fontSize: 13, color: context.monet.faint),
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
          borderSide:
              BorderSide(color: context.monet.primary.withValues(alpha: 0.5)),
        ),
      ),
    );
  }
}
