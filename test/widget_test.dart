import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kairo/Nav/floating_command_dock.dart';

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
}
