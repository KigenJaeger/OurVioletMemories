import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../screens/backup/backup_screen.dart';
import '../screens/insights/insights_screen.dart';
import '../screens/timeline/timeline_screen.dart';
import '../state/backup_providers.dart';
import '../state/memory_providers.dart';
import '../theme/monet_theme.dart';
import '../theme/motion.dart';
import '../widgets/glass_layer.dart';
import '../widgets/monet_background.dart';
import '../widgets/pressable.dart';
import '../widgets/tab_deck.dart';

/// 三个核心界面：主界面 / 走过的轨迹 / 备份。
class AppShell extends ConsumerStatefulWidget {
  const AppShell({super.key});

  @override
  ConsumerState<AppShell> createState() => _AppShellState();
}

class _AppShellState extends ConsumerState<AppShell> {
  int _index = 0;
  final PageController _deck = PageController();

  static const List<Widget> _pages = <Widget>[
    TimelineScreen(),
    InsightsScreen(),
    BackupScreen(),
  ];

  static const List<DockItem> _items = <DockItem>[
    DockItem(
      icon: Icons.auto_awesome_motion_outlined,
      activeIcon: Icons.auto_awesome_motion_rounded,
      label: '主界面',
    ),
    DockItem(
      icon: Icons.timeline_rounded,
      activeIcon: Icons.route_rounded,
      label: '走过的轨迹',
    ),
    DockItem(
      icon: Icons.cloud_outlined,
      activeIcon: Icons.cloud_done_rounded,
      label: '备份',
    ),
  ];

  void _onSelect(int index) {
    if (index == _index) return;
    HapticFeedback.lightImpact();
    setState(() => _index = index);
    _deck.animateToPage(
      index,
      duration: MonetMotion.tab,
      curve: MonetMotion.standard,
    );
  }

  @override
  void dispose() {
    _deck.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // 只有真正写库（保存 / 删除 / 恢复 / 导入）才触发静默自动备份。
    ref.listen<int>(memoryRevisionProvider, (int? previous, int next) {
      if (previous != null && next != previous) {
        ref.read(autoBackupProvider).schedule();
      }
    });

    final double bottomInset = MediaQuery.paddingOf(context).bottom;

    return Scaffold(
      backgroundColor: context.monet.canvas,
      extendBody: true,
      resizeToAvoidBottomInset: false,
      body: Stack(
        children: <Widget>[
          MonetBackground(
            child: TabDeck(controller: _deck, index: _index, children: _pages),
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child:
                FloatingDock(index: _index, onSelect: _onSelect, items: _items),
          ),
          Positioned(
            right: 18,
            bottom: (bottomInset > 0 ? bottomInset : 16) + 84,
            child: AnimatedSlide(
              duration: MonetMotion.base,
              curve: springSwitch,
              offset: _index == 0 ? Offset.zero : const Offset(0.35, 0.35),
              child: AnimatedScale(
                duration: MonetMotion.base,
                curve: springPop,
                scale: _index == 0 ? 1 : 0.55,
                child: AnimatedOpacity(
                  duration: MonetMotion.micro,
                  opacity: _index == 0 ? 1 : 0,
                  child: IgnorePointer(
                    ignoring: _index != 0,
                    child: const ExcludeSemantics(child: _CreateButton()),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CreateButton extends StatelessWidget {
  const _CreateButton();

  @override
  Widget build(BuildContext context) {
    return PressableScale(
      onTap: () => TimelineScreen.openCreate(context),
      child: Container(
        width: 56,
        height: 56,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: context.monet.primaryGradient,
          boxShadow: context.monet.primaryGlow,
        ),
        child: Icon(Icons.add_rounded, size: 26, color: context.monet.onPrimary),
      ),
    );
  }
}

