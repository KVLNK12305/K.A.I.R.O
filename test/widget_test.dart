import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kairo/Nav/floating_command_dock.dart';
import 'package:kairo/Nav/main_scaffold.dart';

void main() {
  testWidgets('FloatingCommandDock shows four labelled tabs and responds to taps', (WidgetTester tester) async {
    int selectedIndex = 0;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: StatefulBuilder(
              builder: (context, setState) {
                return FloatingCommandDock(
                  currentIndex: selectedIndex,
                  onItemSelected: (index) {
                    setState(() {
                      selectedIndex = index;
                    });
                  },
                );
              },
            ),
          ),
        ),
      ),
    );

    for (final (index, label) in ['Today', 'Time', 'Money', 'More'].indexed) {
      await tester.tap(find.text(label));
      await tester.pumpAndSettle();
      expect(selectedIndex, index);
    }
  });

  Widget dock(int index, {bool still = false}) => MaterialApp(
        home: MediaQuery(
          data: MediaQueryData(size: const Size(412, 800), disableAnimations: still),
          child: Center(child: FloatingCommandDock(currentIndex: index, onItemSelected: (_) {})),
        ),
      );
  double highlight(WidgetTester t) => t.getTopLeft(find.byKey(const ValueKey('dock highlight'))).dx;

  testWidgets('the highlight travels to the new tab', (t) async {
    await t.pumpWidget(dock(0));
    final start = highlight(t);
    await t.pumpWidget(dock(2));
    await t.pump(const Duration(milliseconds: 60));
    expect(highlight(t), inExclusiveRange(start, start + 152));
    await t.pumpAndSettle();
    expect(highlight(t), start + 152);
    await t.pumpWidget(dock(1, still: true));
    await t.pump();
    await t.pump();
    expect(highlight(t), start + 76, reason: 'no travel when animations are off');
  });

  testWidgets('a new tab slides in from its side, or appears at once', (t) async {
    Widget tab({required bool still}) => MaterialApp(
          home: MediaQuery(
            data: MediaQueryData(disableAnimations: still),
            child: TabEntrance(key: ValueKey(still), fromRight: true, child: const Text('Page')),
          ),
        );
    await t.pumpWidget(tab(still: false));
    final from = t.getTopLeft(find.text('Page')).dx;
    await t.pumpAndSettle();
    final rest = t.getTopLeft(find.text('Page')).dx;
    expect(from, greaterThan(rest));
    await t.pumpWidget(tab(still: true));
    expect(t.getTopLeft(find.text('Page')).dx, rest);
  });
}
