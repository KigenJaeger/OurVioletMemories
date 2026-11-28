import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:our_violet_memories/widgets/tab_deck.dart';

void main() {
  testWidgets('CountUp 滚动过程中不会超过目标值', (WidgetTester tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: CountUp(value: 1330, style: TextStyle(fontSize: 20)),
        ),
      ),
    );

    final List<int> seen = <int>[];
    for (int i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 50));
      for (final Text text in tester.widgetList<Text>(find.byType(Text))) {
        final int? value = int.tryParse(
          (text.data ?? '').replaceAll(',', ''),
        );
        if (value != null) seen.add(value);
      }
    }

    expect(seen, isNotEmpty);
    expect(seen.every((int value) => value <= 1330), isTrue);

    await tester.pumpAndSettle();
    expect(find.text('1,330'), findsOneWidget);
  });

  testWidgets('减少动态效果时 CountUp 直接显示最终值', (WidgetTester tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: MediaQuery(
          data: MediaQueryData(disableAnimations: true),
          child: Directionality(
            textDirection: TextDirection.ltr,
            child: CountUp(value: 42, style: TextStyle(fontSize: 20)),
          ),
        ),
      ),
    );

    await tester.pump();
    expect(find.text('42'), findsOneWidget);
  });
}
