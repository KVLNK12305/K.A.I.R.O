import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:googleapis/calendar/v3.dart' as calendar;
import 'package:isar_community/isar.dart';
import 'package:kairo/core/models/daily_plan.dart';
import 'package:kairo/core/models/financial_event.dart';
import 'package:kairo/core/models/focus_session.dart';
import 'package:kairo/core/models/sleep_log.dart';
import 'package:kairo/core/services/ai_service.dart';
import 'package:kairo/core/services/google_api_service.dart';
import 'package:kairo/core/services/home_widget_sync_service.dart';
import 'package:kairo/core/services/kairo_isar.dart';
import 'package:kairo/core/services/ledger_service.dart';
import 'package:kairo/core/services/time_audit_service.dart';
import 'package:kairo/core/services/week_record_service.dart';
import 'package:kairo/core/services/weekly_autopsy_service.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:kairo/main.dart' as app;
import 'support/test_isar.dart';

class _Listening extends AiService {
  final sent = <String>[];
  @override
  Future<String> chat(List<Map<String, dynamic>> messages) async {
    sent.addAll(messages.map((m) => m['content'] as String));
    return '{"verdict":"Good week","rootCause":"Steady mornings","requiredPivot":"Keep going"}';
  }
}

LedgerBreakdown week({
  double recurring = 0,
  double calendar = 0,
  bool sleptToday = true,
  bool calendarFailed = false,
  List<BusyTime> events = const [],
  List<UrgentOverride> oneOff = const [],
}) =>
    LedgerBreakdown(
      sleepHours: 49,
      maintenanceHours: 14,
      calendarHours: calendar,
      recurringHours: recurring,
      observedFocusHours: 0,
      screenTimeHours: 0,
      unobservedHours: 0,
      sleptToday: sleptToday,
      calendarFailed: calendarFailed,
      events: events,
      oneOff: oneOff,
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('hours left', () {
    final friday = DateTime(2026, 12, 25, 12); // 60 hours before the week ends

    test('count from now, not from Monday', () {
      final left = week().leftFrom(friday);
      expect(left.hours, 60);
      expect(left.taken, 7 * 2 + 2 * 60 / 24, reason: 'two nights and meals');
      expect(left.free, 60 - 19);
    });

    test('drop only the calendar time still ahead', () {
      final left = week(events: [
        BusyTime('Over', DateTime(2026, 12, 22, 9), DateTime(2026, 12, 22, 17)),
        BusyTime('Halfway', DateTime(2026, 12, 25, 11), DateTime(2026, 12, 25, 13)),
        BusyTime('Tomorrow', DateTime(2026, 12, 26, 9), DateTime(2026, 12, 26, 12)),
      ]).leftFrom(friday);
      expect(left.free, 41 - 1 - 3);
    });

    test('drop one-off time from today on, and forget days that have passed', () {
      final left = week(oneOff: [
        UrgentOverride(title: 'Yesterday', hours: 5, date: '2026-12-24'),
        UrgentOverride(title: 'Today', hours: 2, date: '2026-12-25'),
        UrgentOverride(title: 'Tomorrow', hours: 3, date: '2026-12-26'),
      ]).leftFrom(friday);
      expect(left.free, 41 - 5);
    });

    test('include the rest of tonight when it is after midnight', () {
      final oneAm = DateTime(2026, 12, 25, 1);
      expect(week(sleptToday: false).leftFrom(oneAm).taken - week().leftFrom(oneAm).taken, 6);
      expect(week(sleptToday: false).leftFrom(friday).free, 41, reason: 'by noon the night is over');
    });

    test('never go below zero, and say how much is too much', () {
      final left = week(oneOff: [UrgentOverride(title: 'Move house', hours: 50, date: '2026-12-26')]).leftFrom(friday);
      expect((left.free, left.tooMuch), (0, 9));
      expect(week(recurring: 60, calendar: 50).overbookedHours, 49 + 14 + 60 + 50 - 168);
    });
  });

  group('cooked meter', () {
    final friday = DateTime(2026, 12, 25, 12); // 41 waking hours before the week ends
    TimeLeft booked(double hours) =>
        week(oneOff: [UrgentOverride(title: 'Work', hours: hours, date: '2026-12-26')]).leftFrom(friday);

    test('is the booked share of waking hours', () {
      expect(booked(0).level, CookedLevel.raw);
      expect(booked(41 / 2).share, closeTo(0.5, 1e-9));
      expect([for (final h in [5.0, 15.0, 25.0, 41.0, 42.0]) booked(h).level], CookedLevel.values);
    });

    test('copes with the last minutes of the week', () {
      final late = DateTime(2026, 12, 27, 23, 59);
      expect(week().leftFrom(late).level, CookedLevel.raw);
      expect(week(oneOff: [UrgentOverride(title: 'Essay', hours: 2, date: '2026-12-27')]).leftFrom(late).level, CookedLevel.burnt);
    });
  });

  test('the widget is told when the calendar could not be read', () async {
    const channel = MethodChannel('home_widget');
    final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    final saved = <String, Object?>{};
    messenger.setMockMethodCallHandler(channel, (call) async {
      if (call.method == 'saveWidgetData') saved[call.arguments['id'] as String] = call.arguments['data'];
      return true;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    final friday = DateTime(2026, 12, 25, 12);

    await HomeWidgetSyncService.syncWeekData(week(calendarFailed: true), at: friday);
    expect(saved['cooked_calendar'], 'failed');
    await HomeWidgetSyncService.syncWeekData(week(), at: friday);
    expect(saved['cooked_calendar'], '', reason: 'the warning goes once it can be read again');
  });

  test('only calendar time that is really taken is counted', () {
    final monday = DateTime(2026, 12, 21), end = DateTime(2026, 12, 28);
    calendar.Event event(String title, int day, {String? id, String? status, String? show, String? reply}) => calendar.Event(
          summary: title,
          iCalUID: id ?? title,
          status: status,
          transparency: show,
          start: calendar.EventDateTime(dateTime: DateTime(2026, 12, day, 10).toUtc()),
          end: calendar.EventDateTime(dateTime: DateTime(2026, 12, day, 11).toUtc()),
          attendees: reply == null ? null : [calendar.EventAttendee(self: true, responseStatus: reply)],
        );
    final busy = LedgerService.busyFrom([
      event('Dentist', 24),
      event('Class', 22, id: 'weekly', reply: 'accepted'),
      event('Class', 23, id: 'weekly'),
      event('Class on a second calendar', 23, id: 'weekly'),
      event('Declined', 23, reply: 'declined'),
      event('Marked free', 23, show: 'transparent'),
      event('Cancelled', 23, status: 'cancelled'),
      event('⚡ PEAK 1: Report', 23),
      event('Last week', 20),
      calendar.Event(summary: 'All day', start: calendar.EventDateTime(date: DateTime(2026, 12, 23))),
    ], monday, end);
    expect([for (final e in busy) e.title], ['Class', 'Class', 'Dentist']);
  });

  test('a failed Google connection says why', () {
    String why(GoogleSignInExceptionCode code, String text) =>
        GoogleApiService.problemFor(GoogleSignInException(code: code, description: text));
    expect(why(GoogleSignInExceptionCode.unknownError, 'UNREGISTERED_ON_API_CONSOLE'), contains('Google Cloud'));
    expect(why(GoogleSignInExceptionCode.unknownError, '7: NETWORK_ERROR'), contains('internet'));
    expect(why(GoogleSignInExceptionCode.canceled, ''), contains('closed'));
  });

  test('one-off time can be added for a day and removed again', () async {
    SharedPreferences.setMockInitialValues({});
    final service = TimeAuditService();
    await service.addUrgentOverride('Dentist', 1.5, day: DateTime(2026, 12, 26));
    await service.addUrgentOverride('Dentist', 2);
    final first = (await service.getUrgentOverrides()).first;
    expect((first.title, first.hours, first.date), ('Dentist', 1.5, '2026-12-26'));
    await service.removeUrgentOverride(first);
    expect((await service.getUrgentOverrides()).single.hours, 2);
  });

  group('with a database', () {
    late Isar db;
    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      app.isar = db = await openTestIsar(kairoIsarSchemas);
    });
    tearDown(() => db.close(deleteFromDisk: true));

    test('a week holds its own days only', () async {
      final monday = DateTime(2026, 12, 14);
      FocusSession focus(DateTime at, int minutes) => FocusSession(startTime: at, title: 'Write', actualDurationMinutes: minutes);
      final plan = DailyPlan()
        ..date = DateTime(2026, 12, 15)
        ..peak1Title = 'Ship it'
        ..peak1Completed = true
        ..peak2Title = 'Read';
      await db.writeTxn(() async {
        await db.focusSessions.putAll([
          focus(DateTime(2026, 12, 13, 23, 59), 60),
          focus(monday, 30),
          focus(DateTime(2026, 12, 20, 23), 90),
          focus(DateTime(2026, 12, 21), 60),
        ]);
        await db.sleepLogs.put(SleepLog(date: DateTime(2026, 12, 16), hoursSlept: 6.5));
        await db.dailyPlans.put(plan);
      });
      final service = WeekRecordService(db);
      final record = await service.load(monday);
      expect(record.focus, [0.5, 0, 0, 0, 0, 0, 1.5]);
      expect(record.sleep, [null, null, 6.5, null, null, null, null]);
      expect((record.goalsDone, record.goalsSet), (1, 2));
      expect(record.sessions, [('Write', 2.0)]);
      expect(await service.firstWeek(), DateTime(2026, 12, 7));
    });

    test('the weekly review never sends money, and is kept', () async {
      await db.writeTxn(() => db.financialEvents.put(FinancialEvent()
        ..timestamp = DateTime.now()
        ..amount = 4321.5));
      final ai = _Listening();
      final service = WeeklyAutopsyService(db, ai);
      final (report, error) = await service.review();
      expect(error, isNull);
      final sent = ai.sent.join('\n');
      expect(sent, contains('Deep Work'));
      for (final word in ['4321', '₹', 'Spend', 'spend']) {
        expect(sent, isNot(contains(word)));
      }
      expect((await service.pastReviews()).single.mirrorSummary, report.mirrorSummary);
    });
  });
}
