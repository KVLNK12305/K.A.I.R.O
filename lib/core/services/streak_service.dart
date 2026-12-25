import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:isar_community/isar.dart';
import '../../main.dart';
import '../models/daily_plan.dart';
import '../providers/current_day_provider.dart';
import 'daily_plan_service.dart';

/// The run so far, with every finished day.
class StreakRecord {
  final int current;
  final int best;
  final Set<DateTime> days;
  const StreakRecord(this.current, this.best, this.days);

  bool isDone(DateTime day) => days.contains(DateTime(day.year, day.month, day.day));

  /// The next length worth reaching.
  int get next => const [3, 7, 14, 21, 30, 50, 75].where((n) => n > current).firstOrNull ?? (current ~/ 100 + 1) * 100;
}

/// Streak: consecutive days on which everything planned got done. One priority is enough;
/// a second one counts only if it was set.
///
/// Derived directly from [DailyPlan] records, so ticking (or un-ticking) a Peak
/// is reflected immediately with no separate bookkeeping.
class StreakService {
  static final StreakService _instance = StreakService._internal();
  factory StreakService() => _instance;
  StreakService._internal();

  static bool isDayComplete(DailyPlan plan) {
    return plan.peak1Title.trim().isNotEmpty &&
        plan.peak1Completed &&
        (plan.peak2Title.trim().isEmpty || plan.peak2Completed);
  }

  Future<Set<DateTime>> _completedDays() async {
    final plans = await isar.dailyPlans.where().findAll();
    return {
      for (final p in plans)
        if (isDayComplete(p)) DateTime(p.date.year, p.date.month, p.date.day),
    };
  }

  Future<StreakRecord> load(DateTime now) async {
    final days = await _completedDays();
    return StreakRecord(currentStreakFrom(days, now), bestStreakFrom(days), days);
  }

  /// Current run length. An unfinished today doesn't break a run that reached yesterday.
  Future<int> getCurrentStreak() async {
    return currentStreakFrom(await _completedDays(), DateTime.now());
  }

  Future<int> getBestStreak() async {
    return bestStreakFrom(await _completedDays());
  }

  static int currentStreakFrom(Set<DateTime> completedDays, DateTime now) {
    var day = DateTime(now.year, now.month, now.day);
    if (!completedDays.contains(day)) {
      day = DateTime(day.year, day.month, day.day - 1);
    }
    int streak = 0;
    while (completedDays.contains(day)) {
      streak++;
      day = DateTime(day.year, day.month, day.day - 1);
    }
    return streak;
  }

  static int bestStreakFrom(Set<DateTime> completedDays) {
    final sorted = completedDays.toList()..sort();
    int best = 0;
    int run = 0;
    DateTime? prev;
    for (final d in sorted) {
      final isNext = prev != null && DateTime(prev.year, prev.month, prev.day + 1) == d;
      run = isNext ? run + 1 : 1;
      if (run > best) best = run;
      prev = d;
    }
    return best;
  }
}

final streakRecordProvider = FutureProvider<StreakRecord>((ref) {
  ref.watch(currentDayProvider);
  ref.watch(todayPlanProvider);
  return StreakService().load(DateTime.now());
});

final currentStreakProvider = FutureProvider<int>((ref) async {
  ref.watch(todayPlanProvider);
  return await StreakService().getCurrentStreak();
});
