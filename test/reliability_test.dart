// ignore_for_file: deprecated_member_use
import 'dart:convert';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:isar_community/isar.dart';
import 'package:kairo/core/models/daily_plan.dart';
import 'package:kairo/core/models/financial_event.dart';
import 'package:kairo/core/models/focus_session.dart';
import 'package:kairo/core/models/sleep_log.dart';
import 'package:kairo/core/models/weekly_autopsy.dart';
import 'package:kairo/core/providers/current_day_provider.dart';
import 'package:kairo/core/services/ai_service.dart';
import 'package:kairo/core/services/focus_timer_service.dart';
import 'package:kairo/core/services/google_api_service.dart';
import 'package:kairo/core/services/notification_service.dart';
import 'package:kairo/core/services/time_audit_service.dart';
import 'package:kairo/core/services/weekly_autopsy_service.dart';
import 'package:kairo/main.dart' as app;
import 'package:shared_preferences/shared_preferences.dart';
import 'support/test_isar.dart';

class _FakeAi extends AiService {
  final String? reply;
  _FakeAi(this.reply);

  @override
  Future<String> chat(List<Map<String, dynamic>> messages) async =>
      reply ?? (throw AiServiceException('model retired'));
}

void main() {
  final binding = TestWidgetsFlutterBinding.ensureInitialized();
  const storageKey = 'kairo_active_focus_session';

  test('the day rolls over when the app resumes after midnight', () {
    var now = DateTime(2026, 12, 23, 23, 50);
    final notifier = CurrentDayNotifier(clock: () => now);
    addTearDown(notifier.dispose);
    expect(notifier.debugState, DateTime(2026, 12, 23));
    now = DateTime(2026, 12, 24, 0, 5);
    notifier.didChangeAppLifecycleState(AppLifecycleState.resumed);
    expect(notifier.debugState, DateTime(2026, 12, 24));
  });

  testWidgets('the day rolls over at midnight while the app stays open', (tester) async {
    var now = DateTime(2026, 12, 23, 23, 59);
    final notifier = CurrentDayNotifier(clock: () => now);
    now = DateTime(2026, 12, 24, 0, 0, 1);
    await tester.pump(const Duration(seconds: 62));
    expect(notifier.debugState, DateTime(2026, 12, 24));
    notifier.dispose();
  });

  test('Google sign-in state is shared by every caller', () {
    expect(identical(GoogleApiService(), GoogleApiService()), isTrue);
  });

  test('Peak 1 reminder only when unfinished and still ahead', () {
    final plan = DailyPlan()..peak1Title = 'Ship';
    final morning = DateTime(2026, 12, 23, 9);
    expect(NotificationService.shouldRemindPeak1(plan, morning), isTrue);
    expect(NotificationService.shouldRemindPeak1(plan, DateTime(2026, 12, 23, 15)), isFalse);
    expect(NotificationService.shouldRemindPeak1(plan..peak1Completed = true, morning), isFalse);
    expect(NotificationService.shouldRemindPeak1(null, morning), isFalse);
  });

  test('commitments start empty and old pre-filled ones are dropped', () async {
    SharedPreferences.setMockInitialValues({});
    expect(await TimeAuditService().getCustomRecurringBlocks(), isEmpty);
    SharedPreferences.setMockInitialValues({
      'kairo_custom_recurring_blocks': [
        jsonEncode({'id': 'gym_default', 'title': 'Gym', 'hoursPerWeek': 6}),
        jsonEncode({'id': '1', 'title': 'Work', 'hoursPerWeek': 40}),
      ],
    });
    expect((await TimeAuditService().getCustomRecurringBlocks()).single.title, 'Work');
  });

  group('with a database', () {
    late Isar db;
    var deviceInUse = true;

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      db = await openTestIsar([
        FocusSessionSchema, DailyPlanSchema, SleepLogSchema, WeeklyAutopsySchema, FinancialEventSchema,
      ]);
      app.isar = db;
      binding.defaultBinaryMessenger.setMockMethodCallHandler(
        const MethodChannel('com.kairo.app/wellbeing'),
        (call) async => call.method == 'isDeviceInUse' ? deviceInUse : null,
      );
    });
    tearDown(() async {
      // Let fire-and-forget widget syncs finish before the database goes away.
      await Future<void>.delayed(const Duration(milliseconds: 100));
      await db.close(deleteFromDisk: true);
    });

    Map<String, Object?> saved({DateTime? endsAt, int secondsRemaining = 0}) => {
          'title': 'Write',
          'peakTaskId': 'peak1',
          'startTime': DateTime.now().subtract(const Duration(hours: 2)).toIso8601String(),
          'plannedMinutes': 90,
          'endsAt': endsAt?.toIso8601String(),
          'secondsRemaining': secondsRemaining,
          'distractions': 1,
        };

    test('a session that ended while the app was killed is logged once, in full', () async {
      final endsAt = DateTime.now().subtract(const Duration(minutes: 30));
      SharedPreferences.setMockInitialValues({storageKey: jsonEncode(saved(endsAt: endsAt))});
      final timer = FocusTimerController(db);
      await timer.restored;
      final logged = (await db.focusSessions.where().findAll()).single;
      expect((logged.actualDurationMinutes, logged.completed, logged.distractionCount), (90, true, 1));
      expect(logged.endTime, endsAt);
      expect((await SharedPreferences.getInstance()).getString(storageKey), isNull);
      expect(timer.debugState.isRunning, isFalse);
      timer.dispose();
    });

    test('running and paused sessions resume after a restart', () async {
      SharedPreferences.setMockInitialValues(
          {storageKey: jsonEncode(saved(endsAt: DateTime.now().add(const Duration(minutes: 10))))});
      final running = FocusTimerController(db);
      await running.restored;
      expect(running.debugState.isRunning, isTrue);
      expect(running.debugState.secondsRemaining, inInclusiveRange(590, 600));
      running.dispose();

      SharedPreferences.setMockInitialValues({storageKey: jsonEncode(saved(secondsRemaining: 300))});
      final paused = FocusTimerController(db);
      await paused.restored;
      expect((paused.debugState.isPaused, paused.debugState.secondsRemaining), (true, 300));
      paused.dispose();
    });

    test('leaving the app counts as one distraction, locking the phone does not', () async {
      final timer = FocusTimerController(db);
      await timer.restored;
      timer.startSession('Write');
      Future<void> background() async {
        for (final s in [AppLifecycleState.inactive, AppLifecycleState.hidden, AppLifecycleState.paused]) {
          timer.didChangeAppLifecycleState(s);
        }
        await Future<void>.delayed(const Duration(milliseconds: 20));
      }

      deviceInUse = false;
      await background();
      expect(timer.debugState.distractionCount, 0);
      deviceInUse = true;
      await background();
      expect(timer.debugState.distractionCount, 1);
      timer.cancelSession();
      timer.dispose();
    });

    test('the autopsy uses real figures and says when AI was unavailable', () async {
      final now = DateTime.now();
      await db.writeTxn(() async {
        await db.focusSessions.put(FocusSession(startTime: now, title: 'x', actualDurationMinutes: 90));
        await db.financialEvents.put(FinancialEvent()
          ..amount = 500
          ..type = FinancialEventType.outflow
          ..timestamp = now);
        await db.financialEvents.put(FinancialEvent()
          ..amount = 9000
          ..type = FinancialEventType.outflow
          ..timestamp = now.subtract(const Duration(days: 20)));
      });

      final offline = await WeeklyAutopsyService(db, _FakeAi(null)).generateOrUpdateWeeklyAutopsy();
      expect((offline.aiError, offline.focusHours, offline.autopsy.financeBurnRate), ('model retired', 1.5, 500));

      final online = await WeeklyAutopsyService(
              db, _FakeAi('{"verdict":"Good","rootCause":"a","requiredPivot":"b"}'))
          .generateOrUpdateWeeklyAutopsy();
      expect((online.aiError, online.autopsy.aiVerdict), (null, 'Good'));
    });
  });
}
