import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kairo/Nav/floating_command_dock.dart';
import 'package:kairo/core/theme/kairo_design_system.dart';

void main() {
  testWidgets('FloatingCommandDock renders 5 core V2 tabs and responds to taps', (WidgetTester tester) async {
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

    // Initial state: tab 0 ('TODAY') selected
    expect(find.text('TODAY'), findsOneWidget);

    // Tap tab 1 (Time icon)
    final timeIconFinder = find.byIcon(Icons.hourglass_bottom_rounded);
    expect(timeIconFinder, findsOneWidget);
    await tester.tap(timeIconFinder);
    await tester.pumpAndSettle();

    expect(selectedIndex, 1);
    expect(find.text('TIME'), findsOneWidget);

    // Tap tab 2 (Money icon)
    final moneyIconFinder = find.byIcon(Icons.account_balance_wallet_outlined);
    expect(moneyIconFinder, findsOneWidget);
    await tester.tap(moneyIconFinder);
    await tester.pumpAndSettle();

    expect(selectedIndex, 2);
    expect(find.text('MONEY'), findsOneWidget);

    // Tap tab 3 (Work icon)
    final workIconFinder = find.byIcon(Icons.shield_outlined);
    expect(workIconFinder, findsOneWidget);
    await tester.tap(workIconFinder);
    await tester.pumpAndSettle();

    expect(selectedIndex, 3);
    expect(find.text('WORK'), findsOneWidget);

    // Tap tab 4 (Review icon)
    final reviewIconFinder = find.byIcon(Icons.explore_outlined);
    expect(reviewIconFinder, findsOneWidget);
    await tester.tap(reviewIconFinder);
    await tester.pumpAndSettle();

    expect(selectedIndex, 4);
    expect(find.text('REVIEW'), findsOneWidget);
  });

  testWidgets('FloatingCommandDock triggers onQuickCommand when provided', (WidgetTester tester) async {
    bool opened = false;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: FloatingCommandDock(
              currentIndex: 0,
              onItemSelected: (_) {},
              onQuickCommand: () => opened = true,
            ),
          ),
        ),
      ),
    );

    final addFinder = find.byIcon(Icons.add_rounded);
    expect(addFinder, findsOneWidget);
    await tester.tap(addFinder);
    expect(opened, isTrue);
  });

  testWidgets('Dock + KairoSheet + KairoToast survive keyboard viewInsets transitions cleanly',
      (WidgetTester tester) async {
    tester.view.viewInsets = FakeViewPadding.zero;
    addTearDown(tester.view.resetViewInsets);

    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData.dark(),
        home: Builder(
          builder: (context) {
            final viewInsetsBottom = MediaQuery.viewInsetsOf(context).bottom;
            final keyboardOpen = viewInsetsBottom > 0;
            return Scaffold(
              body: Stack(
                children: [
                  Center(
                    child: ElevatedButton(
                      onPressed: () async {
                        final ctrl = TextEditingController();
                        await KairoSheet.show<void>(
                          context: context,
                          title: 'Test Sheet',
                          disposeOnClose: [ctrl],
                          builder: (sheetCtx) {
                            return Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                KairoTextField(
                                  controller: ctrl,
                                  autofocus: true,
                                  label: 'AMOUNT',
                                ),
                                KairoButton(
                                  text: 'DONE',
                                  isPrimary: true,
                                  onPressed: () {
                                    Navigator.pop(sheetCtx);
                                    KairoToast.show(context, 'Saved');
                                  },
                                ),
                              ],
                            );
                          },
                        );
                      },
                      child: const Text('OPEN SHEET'),
                    ),
                  ),
                  AnimatedPositioned(
                    duration: const Duration(milliseconds: 220),
                    left: 0,
                    right: 0,
                    bottom: keyboardOpen ? -100 : 16,
                    child: IgnorePointer(
                      ignoring: keyboardOpen,
                      child: AnimatedOpacity(
                        duration: const Duration(milliseconds: 180),
                        opacity: keyboardOpen ? 0.0 : 1.0,
                        child: Center(
                          child: FloatingCommandDock(
                            currentIndex: 0,
                            onItemSelected: (_) {},
                            onQuickCommand: () {},
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );

    await tester.tap(find.text('OPEN SHEET'));
    await tester.pump();
    tester.view.viewInsets = const FakeViewPadding(bottom: 320);
    await tester.pumpAndSettle();

    await tester.tap(find.text('DONE'));
    await tester.pump();
    tester.view.viewInsets = FakeViewPadding.zero;
    await tester.pumpAndSettle();

    KairoToast.dismiss();
    await tester.pumpAndSettle();
  });
}