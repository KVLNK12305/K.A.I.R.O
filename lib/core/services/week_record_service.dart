import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:isar_community/isar.dart';
import '../../main.dart';
import '../models/daily_plan.dart';
import '../models/focus_session.dart';
import '../models/sleep_log.dart';
import '../providers/current_day_provider.dart';
import 'daily_plan_service.dart';
import 'focus_timer_service.dart';
import 'sleep_intelligence_service.dart';

/// What was recorded in one week, Monday first. Nothing here is estimated.
class WeekRecord {
  final DateTime start;
  final List<double> focus;

  /// Null for a night that wasn't logged.
  final List<double?> sleep;
  final List<(String title, double hours)> sessions;
  final int goalsSet;
  final int goalsDone;
  const WeekRecord(this.start, this.focus, this.sleep, this.sessions, this.goalsSet, this.goalsDone);

  double get focusTotal => focus.fold(0, (sum, h) => sum + h);
  bool get isEmpty => focusTotal == 0 && sleep.every((h) => h == null) && goalsSet == 0;
}

class WeekRecordService {
  final Isar isar;
  WeekRecordService(this.isar);

  static DateTime weekOf(DateTime day) => DateTime(day.year, day.month, day.day + 1 - day.weekday);

  Future<WeekRecord> load(DateTime start) async {
    final end = DateTime(start.year, start.month, start.day + 7);
    final focus = List.filled(7, 0.0);
    final sleep = List<double?>.filled(7, null);
    final titles = <String, double>{};

    final sessions = await isar.focusSessions.filter().startTimeBetween(start, end, includeUpper: false).findAll();
    for (final s in sessions.where((s) => s.actualDurationMinutes > 0)) {
      final hours = s.actualDurationMinutes / 60;
      focus[s.startTime.weekday - 1] += hours;
      titles.update(s.title, (h) => h + hours, ifAbsent: () => hours);
    }
    for (final l in await isar.sleepLogs.filter().dateBetween(start, end, includeUpper: false).findAll()) {
      if (l.hoursSlept > 0) sleep[l.date.weekday - 1] = l.hoursSlept;
    }
    var goals = 0, done = 0;
    for (final p in await isar.dailyPlans.filter().dateBetween(start, end, includeUpper: false).findAll()) {
      for (final (title, completed) in [(p.peak1Title, p.peak1Completed), (p.peak2Title, p.peak2Completed)]) {
        if (title.trim().isEmpty) continue;
        goals++;
        if (completed) done++;
      }
    }
    final byTime = [for (final e in titles.entries) (e.key, e.value)]..sort((a, b) => b.$2.compareTo(a.$2));
    return WeekRecord(start, focus, sleep, byTime, goals, done);
  }

  /// The first week with anything in it, or null.
  Future<DateTime?> firstWeek() async {
    final days = [
      (await isar.focusSessions.where().sortByStartTime().findFirst())?.startTime,
      (await isar.sleepLogs.where().sortByDate().findFirst())?.date,
      (await isar.dailyPlans.where().sortByDate().findFirst())?.date,
    ].nonNulls.toList()
      ..sort();
    return days.isEmpty ? null : weekOf(days.first);
  }
}

final weekRecordProvider = FutureProvider.family<WeekRecord, DateTime>((ref, start) {
  ref.watch(currentDayProvider);
  ref.watch(todayPlanProvider);
  ref.watch(todaySleepLogProvider);
  ref.watch(focusTimerProvider.select((s) => s.isRunning));
  return WeekRecordService(isar).load(start);
});

final firstWeekProvider = FutureProvider<DateTime?>((ref) {
  ref.watch(currentDayProvider);
  return WeekRecordService(isar).firstWeek();
});
