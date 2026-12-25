import 'dart:io';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kairo/core/models/daily_plan.dart';
import 'package:kairo/core/models/focus_session.dart';
import 'package:kairo/core/models/report.dart';
import 'package:kairo/core/models/sleep_log.dart';
import 'package:kairo/core/services/finance/money_settings.dart';
import 'package:kairo/core/services/kairo_isar.dart';
import 'package:kairo/core/services/ledger_service.dart';
import 'package:kairo/core/services/streak_service.dart';
import 'package:kairo/core/services/time_audit_service.dart';
import 'package:kairo/core/theme/app_theme.dart';
import 'package:kairo/features/finance/widgets/money_motion.dart';
import 'package:kairo/features/finance/widgets/money_style.dart';
import 'package:kairo/features/time/time_page.dart';
import 'package:kairo/features/time/widgets/commitments.dart';
import 'package:kairo/main.dart' as app;
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'support/test_isar.dart';

// Set KAIRO_SHOTS to a folder to also save pictures of each screen.
final _shots = Platform.environment['KAIRO_SHOTS'];

Future<void> _loadFonts() async {
  Future<void> load(String family, String path) =>
      (FontLoader(family)..addFont(Future.value(ByteData.sublistView(File(path).readAsBytesSync())))).load();
  await load('Anek Latin', 'assets/fonts/AnekLatin.ttf');
  final icons = '${Platform.environment['FLUTTER_ROOT']}/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf';
  if (File(icons).existsSync()) await load('MaterialIcons', icons);
}

/// This week and last, up to today.
Future<void> _addSampleData() async {
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  await app.isar.writeTxn(() async {
    for (var back = 0; back < 14; back++) {
      final day = DateTime(today.year, today.month, today.day - back);
      await app.isar.focusSessions.put(FocusSession(
          startTime: day, title: back.isEven ? 'Write the report' : 'Study', actualDurationMinutes: 45 + back * 25 % 120));
      if (back % 3 != 1) await app.isar.sleepLogs.put(SleepLog(date: day, hoursSlept: 6 + back % 4 * 0.75));
      await app.isar.dailyPlans.put(DailyPlan()
        ..date = day
        ..peak1Title = 'Report'
        ..peak1Completed = back.isEven);
    }
    await app.isar.reports.put(Report()
      ..periodStart = DateTime(today.year, today.month, today.day - 13)
      ..periodEnd = DateTime(today.year, today.month, today.day - 7)
      ..plannedPeaks = 8
      ..completedPeaks = 5
      ..observedFocusHours = 9.5
      ..mirrorSummary = 'A steady week');
  });
  await TimeAuditService().addCustomRecurringBlock('Classes', 18, 'Other', 0xFF8E24AA);
  await TimeAuditService().addUrgentOverride('Dentist', 1.5);
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    MoneySettings.current = const MoneySettings();
  });

  Future<void> settle(WidgetTester t) async {
    for (var i = 0; i < 20; i++) {
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
      await t.pump(const Duration(milliseconds: 200));
    }
  }

  Future<void> shoot(String name) async {
    if (_shots != null) await expectLater(find.byType(MaterialApp), matchesGoldenFile('$_shots/time_$name.png'));
  }

  Future<void> open(WidgetTester t, {bool sample = true, double textScale = 1, Size size = const Size(412, 2100)}) async {
    await t.runAsync(() async {
      await _loadFonts();
      app.isar = await openTestIsar(kairoIsarSchemas);
      if (sample) await _addSampleData();
    });
    t.view.devicePixelRatio = 2;
    t.view.physicalSize = size * 2;
    t.platformDispatcher.textScaleFactorTestValue = textScale;
    addTearDown(t.view.reset);
    addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
    await t.pumpWidget(ProviderScope(
      retry: (_, _) => null,
      child: MaterialApp(debugShowCheckedModeBanner: false, theme: AppTheme.brutalist, home: const TimePage()),
    ));
    expect(find.byType(SkeletonBlock), findsWidgets, reason: 'nothing wrong is shown while loading');
    await settle(t);
  }

  Future<void> tapOn(WidgetTester t, Finder f) async {
    await t.ensureVisible(f);
    await t.pump();
    await t.tap(f);
    await settle(t);
  }

  Future<void> close(WidgetTester t) async {
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 1));
  }

  testWidgets('shows hours left, the week, commitments, days and reviews', (t) async {
    await open(t);
    for (final text in ['This week', 'Free until Sunday night', 'Sleep', 'Classes', 'Dentist', 'Day by day', 'Priorities', 'Weekly review']) {
      expect(find.text(text), findsWidgets, reason: text);
    }
    expect(find.textContaining('5 of 8 priorities'), findsOneWidget);
    expect(t.widget<Scaffold>(find.byType(Scaffold)).backgroundColor, const Color(0xFF000000));
    expect(find.text('Not connected'), findsOneWidget, reason: 'not the same as an empty calendar');
    await shoot('week');
    expect(find.text('How cooked are you?'), findsOneWidget);
    expect(find.textContaining('more to reach'), findsOneWidget);
    await tapOn(t, find.widgetWithText(MoneyRow, 'Calendar'));
    expect(find.textContaining('events are counted here'), findsOneWidget);
    await close(t);
  });

  testWidgets('goes back to earlier weeks and stops at the first one', (t) async {
    await open(t);
    await tapOn(t, find.byTooltip('Week before'));
    expect(find.text('Last week'), findsOneWidget);
    expect(find.text('Commitments'), findsNothing, reason: 'they were not recorded for past weeks');
    await shoot('past');
    for (var i = 0; i < 3; i++) {
      await tapOn(t, find.byTooltip('Week before'));
    }
    expect(find.text('Nothing was recorded this week'), findsNothing);
    await tapOn(t, find.byTooltip('Week after'));
    await close(t);
  });

  testWidgets('a commitment can be added, moved to one day, and deleted by holding', (t) async {
    await open(t, sample: false);
    await shoot('empty');
    await tapOn(t, find.text('Add'));
    await tapOn(t, find.text('Save'));
    expect(find.text('Give it a name'), findsOneWidget);
    await t.enterText(find.byType(TextField).first, 'Gym');
    await t.enterText(find.byType(TextField).last, '4.5');
    await tapOn(t, find.text('Save'));
    expect(find.text('Gym'), findsOneWidget);
    expect((await t.runAsync(TimeAuditService().getCustomRecurringBlocks))!.single.hoursPerWeek, 4.5);

    await tapOn(t, find.text('Gym'));
    await tapOn(t, find.text('This week only'));
    await shoot('edit');
    await tapOn(t, find.text('Save'));
    expect(await t.runAsync(TimeAuditService().getCustomRecurringBlocks), isEmpty);
    expect((await t.runAsync(TimeAuditService().getUrgentOverrides))!.single.title, 'Gym');

    await tapOn(t, find.text('Gym'));
    await t.ensureVisible(find.byType(HoldToDelete));
    final finger = await t.startGesture(t.getCenter(find.byType(HoldToDelete)));
    await t.pump(const Duration(milliseconds: 150));
    await t.pump(const Duration(milliseconds: 900));
    await finger.up();
    await settle(t);
    expect(find.byType(CommitmentSheet), findsNothing);
    expect(await t.runAsync(TimeAuditService().getUrgentOverrides), isEmpty);
    await close(t);
  });

  testWidgets('a week with too much in it says so', (t) async {
    await t.runAsync(() => TimeAuditService().addCustomRecurringBlock('Everything', 160, 'Other', 0));
    await open(t, sample: false);
    expect(find.textContaining('more than'), findsOneWidget);
    await shoot('too_much');
    await close(t);
  });

  testWidgets('shows what is next on the calendar, and explains the cooked meter', (t) async {
    final now = DateTime(2026, 12, 23, 12);
    await t.runAsync(() async {
      await _loadFonts();
      app.isar = await openTestIsar(kairoIsarSchemas);
    });
    t.view.devicePixelRatio = 2;
    t.view.physicalSize = const Size(412, 1500) * 2;
    addTearDown(t.view.reset);
    await t.pumpWidget(ProviderScope(
      retry: (_, _) => null,
      overrides: [
        weeklyLedgerProvider.overrideWith((_) async => LedgerBreakdown(
              sleepHours: 49,
              maintenanceHours: 14,
              calendarHours: 44,
              observedFocusHours: 6,
              screenTimeHours: 0,
              unobservedHours: 55,
              sleptToday: true,
              calendarConnected: true,
              events: [
                BusyTime('Over already', DateTime(2026, 12, 22, 9), DateTime(2026, 12, 22, 11)),
                BusyTime('Team call', DateTime(2026, 12, 23, 11), DateTime(2026, 12, 23, 13)),
                BusyTime('Dentist', DateTime(2026, 12, 24, 16, 30), DateTime(2026, 12, 24, 17, 30)),
                BusyTime('Workshop', DateTime(2026, 12, 25, 8), DateTime(2026, 12, 26, 20)),
              ],
            )),
        streakRecordProvider.overrideWith((_) async => StreakRecord(5, 12, {for (var d = 18; d < 23; d++) DateTime(2026, 12, d)})),
      ],
      child: MaterialApp(debugShowCheckedModeBanner: false, theme: AppTheme.brutalist, home: TimePage(clock: () => now)),
    ));
    await settle(t);
    expect(find.text('Over already'), findsNothing);
    expect(find.text('Now, until 1:00 PM'), findsOneWidget);
    expect(find.text('Dentist'), findsOneWidget);
    expect(find.text('Sync'), findsOneWidget);
    expect(find.text('5 days'), findsOneWidget);
    expect(find.text('2 more to reach 7 days'), findsOneWidget);
    await shoot('busy');
    await tapOn(t, find.text('How cooked are you?'));
    expect(find.text('Waking hours left'), findsOneWidget);
    await close(t);
  });

  testWidgets('connecting Google Calendar says why when it fails', (t) async {
    await open(t, sample: false);
    await tapOn(t, find.text('Connect Google Calendar'));
    expect(find.textContaining('Google didn’t give access'), findsOneWidget);
    await close(t);
  });

  testWidgets('an error offers another try', (t) async {
    await t.pumpWidget(ProviderScope(
      retry: (_, _) => null,
      overrides: [weeklyLedgerProvider.overrideWith((_) async => throw StateError('no'))],
      child: MaterialApp(home: const TimePage()),
    ));
    await settle(t);
    expect(find.text('Couldn’t work out your week'), findsOneWidget);
    expect(find.text('Try again'), findsWidgets);
    await close(t);
  });

  for (final (name, size, scale) in [
    ('small_large_text', const Size(320, 3200), 2.0),
    ('tablet', const Size(1000, 1200), 1.0),
  ]) {
    testWidgets('fits: $name', (t) async {
      await open(t, size: size, textScale: scale);
      expect(t.takeException(), isNull);
      await shoot(name);
      await tapOn(t, find.text('Add'));
      await tapOn(t, find.text('This week only'));
      expect(t.takeException(), isNull);
      await close(t);
    });
  }

  testWidgets('works in the light theme', (t) async {
    MoneySettings.current = const MoneySettings(light: true);
    await open(t);
    await shoot('light');
    await close(t);
  });
}
