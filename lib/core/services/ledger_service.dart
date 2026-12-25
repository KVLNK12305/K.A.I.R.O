import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:googleapis/calendar/v3.dart' as calendar;
import 'package:isar_community/isar.dart';
import 'google_api_service.dart';
import 'home_widget_sync_service.dart';
import 'wellbeing_service.dart';
import '../models/focus_session.dart';
import '../models/sleep_log.dart';
import 'time_audit_service.dart';
import 'focus_timer_service.dart';
import '../providers/current_day_provider.dart';
import '../../main.dart';

/// A calendar event's share of this week.
class BusyTime {
  final String title;
  final DateTime start;
  final DateTime end;
  const BusyTime(this.title, this.start, this.end);

  double hoursAfter(DateTime from) {
    final begin = start.isAfter(from) ? start : from;
    return end.isAfter(begin) ? end.difference(begin).inMinutes / 60 : 0;
  }
}

/// How full the rest of the week is, by the share of waking hours already booked.
enum CookedLevel {
  raw('Raw', 'Plenty of room left'),
  simmering('Simmering', 'A comfortable week'),
  wellDone('Well done', 'Filling up, so think before adding more'),
  cooked('Cooked', 'Nearly every waking hour is booked'),
  burnt('Burnt', 'More is booked than you have, so drop or move something');

  final String label;
  final String meaning;
  const CookedLevel(this.label, this.meaning);

  static CookedLevel of(double share) => switch (share) {
        < 0.25 => raw,
        < 0.5 => simmering,
        < 0.75 => wellDone,
        <= 1 => cooked,
        _ => burnt,
      };
}

/// What is left of the week from a moment on.
class TimeLeft {
  /// Until the week ends on Sunday at midnight.
  final double hours;

  /// Already spoken for: sleep, meals, calendar and commitments still to come.
  final double taken;

  /// The part of [taken] that is calendar and commitments, not sleep and meals.
  final double booked;
  const TimeLeft(this.hours, this.taken, {this.booked = 0});

  /// Left after sleep and meals.
  double get waking => (hours - (taken - booked)).clamp(0, hours).toDouble();

  /// 1 is every waking hour. Goes over 1 when there is more than fits.
  double get share => booked <= 0 ? 0 : (waking <= 0 ? 2 : booked / waking);
  CookedLevel get level => CookedLevel.of(share);

  double get free => (hours - taken).clamp(0, hours).toDouble();
  double get tooMuch => taken > hours ? taken - hours : 0;
}

class LedgerBreakdown {
  final double totalHours = 168.0;
  final double sleepHours;          // Logged nights averaged, else the user's baseline, × 7
  final bool sleepIsObserved;       // True when at least one SleepLog exists this week
  final double maintenanceHours;    // Biological buffer (food, hygiene)
  final double calendarHours;       // Google Calendar, excluding K.A.I.R.O. ritual/peak blocks
  final double recurringHours;      // User-defined recurring blocks (classes, gym, commute…)
  final double urgentHours;         // This week's urgent overrides
  final double observedFocusHours;  // Observed from Focus Engine sessions
  final double screenTimeHours;     // Android UsageStats since Monday (overlaps other buckets)
  final double unobservedHours;     // The true remaining bandwidth

  const LedgerBreakdown({
    required this.sleepHours,
    this.sleepIsObserved = false,
    required this.maintenanceHours,
    required this.calendarHours,
    this.recurringHours = 0.0,
    this.urgentHours = 0.0,
    required this.observedFocusHours,
    required this.screenTimeHours,
    required this.unobservedHours,
    this.sleepPerNight = 7,
    this.nightsLogged = 0,
    this.sleptToday = false,
    this.calendarConnected = false,
    this.calendarFailed = false,
    this.events = const [],
    this.recurring = const [],
    this.oneOff = const [],
  });

  final double sleepPerNight;
  final int nightsLogged;
  final bool sleptToday; // Last night is logged, so it can't still be ahead
  final bool calendarConnected;
  final bool calendarFailed; // Connected before, but it couldn't be read this time
  final List<BusyTime> events;
  final List<CustomRecurringBlock> recurring;
  final List<UrgentOverride> oneOff;

  /// Hours planned beyond what a week has.
  double get overbookedHours => allocatedHours > totalHours ? allocatedHours - totalHours : 0;

  /// Weekly commitments have no set day, so they are spread evenly over the week.
  TimeLeft leftFrom(DateTime now) {
    final today = DateTime(now.year, now.month, now.day);
    final end = DateTime(now.year, now.month, now.day + 8 - now.weekday);
    final hours = end.difference(now).inMinutes / 60;
    final tonight = sleptToday ? 0.0 : (sleepPerNight - now.difference(today).inMinutes / 60).clamp(0.0, 24.0);
    final needed = tonight +
        sleepPerNight * (7 - now.weekday) +
        LedgerService.maintenanceHoursPerDay * 7 * hours / totalHours;
    final booked = recurringHours * hours / totalHours +
        events.fold<double>(0, (sum, e) => sum + e.hoursAfter(now)) +
        oneOff.where((o) => !o.isBefore(today)).fold<double>(0, (sum, o) => sum + o.hours);
    return TimeLeft(hours, needed + booked, booked: booked);
  }

  /// Recurring blocks + urgent overrides: committed time that isn't on the calendar.
  double get commitmentHours => recurringHours + urgentHours;

  double get allocatedHours =>
      sleepHours + maintenanceHours + calendarHours + commitmentHours + observedFocusHours;

  double get capacityPercent =>
      ((allocatedHours / totalHours) * 100).clamp(0, 100);
}

/// Single source of truth for the weekly 168-hour budget. The TIME tab, the AI
/// context (via [TimeAuditService.calculateWeeklyAudit]) and exports all read from here.
class LedgerService {
  final Isar isar;
  LedgerService(this.isar);

  static const double maintenanceHoursPerDay = 2.0; // meals, hygiene

  /// Calendar blocks K.A.I.R.O. itself schedules for peaks/rituals. They are excluded
  /// from calendar hours because the actual work is counted via focus sessions.
  static bool isKairoEvent(String title) {
    return title.startsWith('🔥') ||
        title.startsWith('⚡') ||
        title.startsWith('🧘') ||
        title.startsWith('🔪') ||
        title.startsWith('K.A.I.R.O') ||
        title.contains('PEAK 1:') ||
        title.contains('PEAK 2:');
  }

  /// The events that really take up time this week: not all-day, declined, marked free or
  /// cancelled ones, nor the blocks K.A.I.R.O. makes. An event on two calendars counts once.
  static List<BusyTime> busyFrom(List<calendar.Event> events, DateTime weekStart, DateTime weekEnd) {
    final busy = <BusyTime>[];
    final seen = <String>{};
    for (final event in events) {
      final start = event.start?.dateTime?.toLocal(), end = event.end?.dateTime?.toLocal();
      if (start == null || end == null || isKairoEvent(event.summary ?? '')) continue;
      if (event.status == 'cancelled' || event.transparency == 'transparent') continue;
      if (event.attendees?.any((a) => a.self == true && a.responseStatus == 'declined') ?? false) continue;
      final id = event.iCalUID ?? event.id;
      if (id != null && !seen.add('$id $start')) continue;
      // An event can start before Monday or run past Sunday; only this week's part counts.
      final from = start.isBefore(weekStart) ? weekStart : start;
      final to = end.isAfter(weekEnd) ? weekEnd : end;
      if (to.isAfter(from)) busy.add(BusyTime(event.summary ?? 'Busy', from, to));
    }
    return busy..sort((a, b) => a.start.compareTo(b.start));
  }

  Future<LedgerBreakdown> calculateWeeklyBreakdown() async {
    final weekStart = GoogleApiService.getStartOfCurrentWeek();
    final timeAudit = TimeAuditService();

    // 1. Sleep: average of this week's logged nights, falling back to the baseline
    final baseline = await timeAudit.getSleepBaseline();
    final logs = await isar.sleepLogs.filter().dateGreaterThan(weekStart, include: true).findAll();
    final loggedNights = logs.where((l) => l.hoursSlept > 0).toList();
    final sleepPerNight = loggedNights.isEmpty
        ? baseline
        : loggedNights.fold<double>(0, (sum, l) => sum + l.hoursSlept) / loggedNights.length;
    final sleepHours = sleepPerNight * 7;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    const maintenanceHours = maintenanceHoursPerDay * 7;

    // 2. Calendar commitments (excluding K.A.I.R.O.-generated blocks)
    final weekEnd = DateTime(weekStart.year, weekStart.month, weekStart.day + 7);
    var busy = <BusyTime>[];
    var calendarConnected = false;
    var calendarFailed = false;
    try {
      final googleApi = GoogleApiService();
      if (googleApi.isConnected || await googleApi.reconnectSilently().timeout(const Duration(seconds: 6))) {
        busy = busyFrom(await googleApi.fetchWeeklyEvents().timeout(const Duration(seconds: 10)), weekStart, weekEnd);
        calendarConnected = true;
      } else {
        calendarFailed = await googleApi.wasConnected();
      }
    } catch (_) {
      calendarFailed = true; // The page says the calendar isn't counted
    }
    final calendarHours = busy.fold<double>(0, (sum, e) => sum + e.hoursAfter(weekStart));

    // 3. Recurring blocks and urgent overrides
    final recurring = await timeAudit.getCustomRecurringBlocks();
    final recurringHours = recurring.fold<double>(0, (sum, b) => sum + b.hoursPerWeek);
    final urgent = await timeAudit.getUrgentOverrides();
    final urgentHours = urgent.fold<double>(0, (sum, u) => sum + u.hours);

    // 4. Observed Focus sessions for the current week
    double focusHours = 0.0;
    try {
      final sessions = await isar.focusSessions
          .filter()
          .startTimeGreaterThan(weekStart, include: true)
          .findAll();
      for (final s in sessions) {
        focusHours += s.actualDurationMinutes / 60.0;
      }
    } catch (_) {}

    // 5. Screen time since Monday (informational — overlaps the buckets above)
    double screenHours = 0.0;
    try {
      final hasPerm = await WellbeingService.checkUsagePermission();
      if (hasPerm) {
        screenHours = await WellbeingService.getScreenTimeSince(weekStart);
      }
    } catch (_) {}

    final allocated = sleepHours + maintenanceHours + calendarHours + recurringHours + urgentHours + focusHours;
    final unobserved = (168.0 - allocated).clamp(0.0, 168.0);

    return LedgerBreakdown(
      sleepHours: sleepHours,
      sleepIsObserved: loggedNights.isNotEmpty,
      maintenanceHours: maintenanceHours,
      calendarHours: calendarHours,
      recurringHours: recurringHours,
      urgentHours: urgentHours,
      observedFocusHours: focusHours,
      screenTimeHours: screenHours,
      unobservedHours: unobserved,
      sleepPerNight: sleepPerNight,
      nightsLogged: loggedNights.length,
      sleptToday: loggedNights.any((l) => !l.date.isBefore(today)),
      calendarConnected: calendarConnected,
      calendarFailed: calendarFailed,
      events: busy,
      recurring: recurring,
      oneOff: urgent,
    );
  }
}

final ledgerServiceProvider = Provider<LedgerService>((ref) {
  return LedgerService(isar);
});

final weeklyLedgerProvider = FutureProvider<LedgerBreakdown>((ref) async {
  ref.watch(currentDayProvider);
  ref.watch(focusTimerProvider.select((s) => s.isRunning));
  final service = ref.watch(ledgerServiceProvider);
  final week = await service.calculateWeeklyBreakdown();
  HomeWidgetSyncService.syncWeekData(week).catchError((e) => debugPrint('Error syncing week widget: $e'));
  return week;
});
