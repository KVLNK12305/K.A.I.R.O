import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:isar_community/isar.dart';
import '../models/daily_plan.dart';
import '../models/task.dart';
import 'home_widget_sync_service.dart';
import 'notification_service.dart';
import '../providers/current_day_provider.dart';
import '../../main.dart';

class DailyPlanService {
  final Isar isar;
  DailyPlanService(this.isar);

  DateTime _todayStart() {
    final now = DateTime.now();
    return DateTime(now.year, now.month, now.day);
  }

  Future<DailyPlan?> getTodayPlan() async {
    final dateKey = _todayStart();
    return await isar.dailyPlans.filter().dateEqualTo(dateKey).findFirst();
  }

  Future<DailyPlan?> getPlanFor(DateTime day) {
    return isar.dailyPlans.filter().dateEqualTo(DateTime(day.year, day.month, day.day)).findFirst();
  }

  /// Saves the day's one required priority and an optional second one.
  /// Renaming a priority clears its tick, since it is now a different thing.
  Future<DailyPlan> savePlan({required String priority, String second = '', DateTime? day}) async {
    final title1 = priority.trim();
    final title2 = second.trim();
    if (title1.isEmpty) throw ArgumentError('A priority is required');

    final target = day ?? DateTime.now();
    final dateKey = DateTime(target.year, target.month, target.day);
    final plan = await getPlanFor(dateKey) ?? (DailyPlan()..date = dateKey);

    if (plan.peak1Title != title1) plan.peak1Completed = false;
    if (plan.peak2Title != title2) plan.peak2Completed = false;
    plan.peak1Title = title1;
    plan.peak2Title = title2;
    plan.plannedAt = DateTime.now();
    await isar.writeTxn(() => isar.dailyPlans.put(plan));

    _afterPlanChange(plan);
    return plan;
  }

  /// Evening review: records whether today's priority got done and, optionally,
  /// a note and tomorrow's priority.
  Future<void> closeDay({required DateTime day, required bool priorityDone, String note = '', String tomorrow = ''}) async {
    final dateKey = DateTime(day.year, day.month, day.day);
    final plan = await getPlanFor(dateKey) ?? (DailyPlan()..date = dateKey);
    if (plan.peak1Title.trim().isNotEmpty) plan.peak1Completed = priorityDone;
    plan.nonNegotiableNote = note.trim().isEmpty ? null : note.trim();
    plan.reviewedAt = DateTime.now();
    await isar.writeTxn(() => isar.dailyPlans.put(plan));

    if (tomorrow.trim().isNotEmpty) {
      final next = DateTime(day.year, day.month, day.day + 1);
      final existing = await getPlanFor(next);
      await savePlan(priority: tomorrow, second: existing?.peak2Title ?? '', day: next);
    }
    _afterPlanChange(plan);
  }

  void _afterPlanChange(DailyPlan plan) {
    HomeWidgetSyncService.syncDailyPeaks(
      peak1: plan.peak1Title,
      peak1Done: plan.peak1Completed,
      peak2: plan.peak2Title,
      peak2Done: plan.peak2Completed,
    );
    _refreshReminders();
  }

  Future<DailyPlan?> togglePeak({required int peakNumber}) async {
    final dateKey = _todayStart();
    final plan = await isar.dailyPlans.filter().dateEqualTo(dateKey).findFirst();
    if (plan == null) return null;

    if (peakNumber == 1) {
      plan.peak1Completed = !plan.peak1Completed;
    } else if (peakNumber == 2) {
      plan.peak2Completed = !plan.peak2Completed;
    }

    await isar.writeTxn(() => isar.dailyPlans.put(plan));
    _afterPlanChange(plan);
    return plan;
  }

  /// Keeps pending reminders in step with the Peaks that were just changed.
  void _refreshReminders() {
    NotificationService().scheduleContextualNotifications(isar).catchError((e) {
      debugPrint('Notice: Reminder refresh failed: $e');
    });
  }

  /// Committed vs completed peaks across all DailyPlans dated on/after [start].
  Future<PeakExecutionStats> getPeakExecutionSince(DateTime start) async {
    final plans = await isar.dailyPlans.filter().dateGreaterThan(start, include: true).findAll();
    int committed = 0;
    int completed = 0;
    for (final p in plans) {
      if (p.peak1Title.trim().isNotEmpty) {
        committed++;
        if (p.peak1Completed) completed++;
      }
      if (p.peak2Title.trim().isNotEmpty) {
        committed++;
        if (p.peak2Completed) completed++;
      }
    }
    return PeakExecutionStats(committed: committed, completed: completed);
  }

  /// Number of days on/after [start] with at least one Peak set.
  Future<int> countPlannedDaysSince(DateTime start) async {
    final plans = await isar.dailyPlans.filter().dateGreaterThan(start, include: true).findAll();
    return plans.where((p) => p.peak1Title.trim().isNotEmpty || p.peak2Title.trim().isNotEmpty).length;
  }

  Future<Task> addTask(String title) async {
    final task = Task(title.trim(), '');
    await isar.writeTxn(() => isar.tasks.put(task));
    return task;
  }

  /// Tasks committed from Needs / Project DNA that are not yet done.
  Future<List<Task>> getOpenTasks() async {
    return await isar.tasks
        .filter()
        .isCompletedEqualTo(false)
        .and()
        .isFailedEqualTo(false)
        .sortByCreatedAtDesc()
        .findAll();
  }

  Future<void> setTaskCompleted(int taskId, bool completed) async {
    final task = await isar.tasks.get(taskId);
    if (task == null) return;
    task.isCompleted = completed;
    task.progressPercent = completed ? 100 : task.progressPercent;
    await isar.writeTxn(() async {
      await isar.tasks.put(task);
    });
  }
}

class PeakExecutionStats {
  final int committed;
  final int completed;
  const PeakExecutionStats({required this.committed, required this.completed});

  /// Null when nothing was committed, so callers can pick their own neutral baseline.
  double? get rate => committed == 0 ? null : completed / committed;
}

final dailyPlanServiceProvider = Provider<DailyPlanService>((ref) {
  return DailyPlanService(isar);
});

final todayPlanProvider = FutureProvider<DailyPlan?>((ref) async {
  ref.watch(currentDayProvider);
  final service = ref.watch(dailyPlanServiceProvider);
  return await service.getTodayPlan();
});

final tomorrowPlanProvider = FutureProvider<DailyPlan?>((ref) async {
  final today = ref.watch(currentDayProvider);
  return await ref.watch(dailyPlanServiceProvider).getPlanFor(DateTime(today.year, today.month, today.day + 1));
});

final openTasksProvider = FutureProvider.autoDispose<List<Task>>((ref) async {
  final service = ref.watch(dailyPlanServiceProvider);
  return await service.getOpenTasks();
});
