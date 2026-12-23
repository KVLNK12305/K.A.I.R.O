import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:isar_community/isar.dart';
import 'package:kairo/core/models/daily_plan.dart';
import 'package:kairo/core/models/decision_log.dart';
import 'package:kairo/core/models/focus_session.dart';
import 'package:kairo/core/models/sleep_log.dart';
import 'package:kairo/core/models/task.dart';
import 'package:kairo/core/theme/app_theme.dart';
import 'package:kairo/features/today/today_page.dart';
import 'package:kairo/main.dart' as app;
import 'package:shared_preferences/shared_preferences.dart';
import 'support/test_isar.dart';

void main() {
  WidgetController.hitTestWarningShouldBeFatal = true;
  late Isar db;

  /// Isar works on real time, widgets on fake time: alternate until both are idle.
  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 12; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 10)));
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  /// Waits for database work while still advancing the widgets' fake clock. Plain runAsync
  /// would deadlock if a widget is midway through a write.
  Future<T> onDb<T>(WidgetTester tester, Future<T> Function() work) async {
    T? result;
    var done = false;
    Object? error;
    work().then((v) => result = v, onError: (Object e) {
      error = e;
    }).whenComplete(() => done = true);
    for (var i = 0; i < 200 && !done; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 5)));
      await tester.pump();
    }
    if (!done) fail('Database work did not finish');
    if (error != null) fail('Database work failed: $error');
    return result as T;
  }

  Future<void> open(WidgetTester tester, {int hour = 9, Size size = const Size(390, 844), double textScale = 1}) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = textScale;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    SharedPreferences.setMockInitialValues({});
    await tester.runAsync(() async {
      db = await openTestIsar([DailyPlanSchema, TaskSchema, FocusSessionSchema, SleepLogSchema, DecisionLogSchema]);
      app.isar = db;
    });
    await tester.pumpWidget(ProviderScope(
      child: MaterialApp(theme: AppTheme.brutalist, home: TodayPage(clock: () => DateTime(2026, 12, 23, hour))),
    ));
    await settle(tester);
  }

  Future<void> close(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await settle(tester);
    await onDb(tester, () => db.close(deleteFromDisk: true));
  }

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await settle(tester); // a focused field may still be scrolling itself into view
    await tester.tap(finder);
    await settle(tester);
  }

  Future<void> waitFor(WidgetTester tester, Finder finder) async {
    for (var i = 0; i < 10 && finder.evaluate().isEmpty; i++) {
      await settle(tester);
    }
    expect(finder, findsOneWidget);
  }

  Future<List<DailyPlan>> plans(WidgetTester tester) =>
      onDb(tester, () => db.dailyPlans.where().sortByDate().findAll());

  testWidgets('set one priority, start focusing, end, mark done', (tester) async {
    await open(tester);
    await tap(tester, find.text('Set priority'));
    expect(find.text('Type one thing first.'), findsOneWidget);

    await tester.enterText(find.byType(TextField).first, 'Ship the app');
    await tap(tester, find.text('Set priority'));
    expect(find.text('Ship the app'), findsOneWidget);

    await tap(tester, find.text('25 min'));
    await tap(tester, find.text('Start 25 min'));
    expect(find.text('Focusing on Ship the app'), findsOneWidget);
    await tap(tester, find.text('End session'));
    expect(find.text('Focusing on Ship the app'), findsNothing);
    final sessions = await onDb(tester, () => db.focusSessions.where().findAll());
    expect((sessions.single.peakTaskId, sessions.single.plannedDurationMinutes), ('peak1', 25));

    await tap(tester, find.text('Mark as done'));
    expect(find.text('Done for today'), findsOneWidget);
    expect(find.text('1 day in a row'), findsOneWidget);
    expect((await plans(tester)).single.peak1Completed, isTrue);
    await close(tester);
  });

  testWidgets('quick add a task, complete it, undo', (tester) async {
    await open(tester);
    await tester.enterText(find.widgetWithText(TextField, 'Add a task'), 'Buy milk');
    await tap(tester, find.byTooltip('Add task'));
    expect(find.text('Buy milk'), findsOneWidget);
    await tap(tester, find.byType(Checkbox));
    expect(find.text('Buy milk'), findsNothing);
    await settle(tester);
    await tap(tester, find.text('Undo'));
    expect(find.text('Buy milk'), findsOneWidget);
    await close(tester);
  });

  testWidgets('evening review closes the day and sets tomorrow', (tester) async {
    await open(tester, hour: 20);
    await tester.enterText(find.byType(TextField).first, 'Ship the app');
    await tap(tester, find.text('Set priority'));
    await tap(tester, find.text('Close the day'));
    await tap(tester, find.text('Carry today\'s over'));
    await tap(tester, find.text('Close the day').last);
    await waitFor(tester, find.text('Day closed'));
    await waitFor(tester, find.text('Tomorrow: Ship the app'));
    final saved = await plans(tester);
    expect(saved, hasLength(2));
    expect((saved[0].peak1Completed, saved[0].reviewedAt != null), (false, true));
    expect((saved[1].peak1Title, saved[1].reviewedAt), ('Ship the app', null));
    await close(tester);
  });

  testWidgets('no review in the morning', (tester) async {
    await open(tester);
    expect(find.text('Close the day'), findsNothing);
    await close(tester);
  });

  testWidgets('fits a small phone with large text', (tester) async {
    await open(tester, hour: 20, size: const Size(320, 640), textScale: 1.6);
    await tester.enterText(find.byType(TextField).first, 'A fairly long priority that wraps over lines');
    await tap(tester, find.text('Set priority'));
    await tap(tester, find.textContaining('Start '));
    expect(tester.takeException(), isNull);
    await close(tester);
  });
}
