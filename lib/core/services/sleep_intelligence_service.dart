import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:isar_community/isar.dart';
import '../models/sleep_log.dart';
import '../models/daily_plan.dart';
import '../../main.dart';
import 'home_widget_sync_service.dart';
import '../providers/current_day_provider.dart';

class SleepCorrelationReport {
  final double averageHoursSlept;
  final double averageQuality;
  final String correlationInsight;
  final String recommendedBedTime;

  const SleepCorrelationReport({
    required this.averageHoursSlept,
    required this.averageQuality,
    required this.correlationInsight,
    required this.recommendedBedTime,
  });
}

class SleepIntelligenceService {
  final Isar isar;
  SleepIntelligenceService(this.isar);

  Future<SleepLog?> getTodayLog() async {
    final now = DateTime.now();
    final startOfDay = DateTime(now.year, now.month, now.day);
    return await isar.sleepLogs.filter().dateEqualTo(startOfDay).findFirst();
  }

  Future<List<SleepLog>> getRecentLogs({int days = 14}) async {
    final cutoff = DateTime.now().subtract(Duration(days: days));
    return await isar.sleepLogs.filter().dateGreaterThan(cutoff).sortByDateDesc().findAll();
  }

  Future<void> logSleep({
    required DateTime date,
    required double hours,
    required int quality,
    String? bedTime,
    String? wakeTime,
    String? notes,
  }) async {
    final startOfDay = DateTime(date.year, date.month, date.day);
    var existing = await isar.sleepLogs.filter().dateEqualTo(startOfDay).findFirst();
    existing ??= SleepLog(date: startOfDay);

    existing.hoursSlept = hours;
    existing.qualityRating = quality;
    existing.bedTime = bedTime;
    existing.wakeTime = wakeTime;
    existing.notes = notes;

    await isar.writeTxn(() async {
      await isar.sleepLogs.put(existing!);
    });

    HomeWidgetSyncService.syncDailyAuditData();
    HomeWidgetSyncService.syncEnergyArcData();
  }

  Future<SleepCorrelationReport> calculateCorrelation() async {
    final logs = await getRecentLogs(days: 30);
    if (logs.isEmpty) {
      return const SleepCorrelationReport(
        averageHoursSlept: 7.0,
        averageQuality: 3.0,
        correlationInsight: "No sleep logs recorded yet. Log your sleep on the Today page to see how it relates to Peak completion.",
        recommendedBedTime: "23:00",
      );
    }

    final avgHours = logs.fold<double>(0.0, (sum, l) => sum + l.hoursSlept) / logs.length;
    final avgQuality = logs.fold<int>(0, (sum, l) => sum + l.qualityRating) / logs.length;

    // Cross-reference with Peak completion on the same days
    final plans = await isar.dailyPlans.where().findAll();
    final planMap = {for (final p in plans) DateTime(p.date.year, p.date.month, p.date.day): p};

    int peaksSetLow = 0, peaksDoneLow = 0;
    int peaksSetRested = 0, peaksDoneRested = 0;

    for (final l in logs) {
      final plan = planMap[DateTime(l.date.year, l.date.month, l.date.day)];
      if (plan == null) continue;
      int set = 0, done = 0;
      if (plan.peak1Title.trim().isNotEmpty) {
        set++;
        if (plan.peak1Completed) done++;
      }
      if (plan.peak2Title.trim().isNotEmpty) {
        set++;
        if (plan.peak2Completed) done++;
      }
      if (l.hoursSlept < 6.5) {
        peaksSetLow += set;
        peaksDoneLow += done;
      } else {
        peaksSetRested += set;
        peaksDoneRested += done;
      }
    }

    String insight = "Sleep duration has averaged ${avgHours.toStringAsFixed(1)}h over the last ${logs.length} logged nights.";
    if (peaksSetLow > 0 && peaksSetRested > 0) {
      final lowRate = (peaksDoneLow / peaksSetLow * 100).round();
      final restedRate = (peaksDoneRested / peaksSetRested * 100).round();
      insight = "After nights under 6.5h you completed $lowRate% of Peaks, vs $restedRate% when rested.";
    } else if (avgHours < 6.5) {
      insight = "Sleep has averaged ${avgHours.toStringAsFixed(1)}h — below 6.5h, which tends to cut into focus capacity.";
    }

    return SleepCorrelationReport(
      averageHoursSlept: avgHours,
      averageQuality: avgQuality,
      correlationInsight: insight,
      recommendedBedTime: "22:45",
    );
  }
}

final sleepIntelligenceProvider = FutureProvider<SleepCorrelationReport>((ref) async {
  final service = SleepIntelligenceService(isar);
  return await service.calculateCorrelation();
});

final todaySleepLogProvider = FutureProvider<SleepLog?>((ref) async {
  ref.watch(currentDayProvider);
  final service = SleepIntelligenceService(isar);
  return await service.getTodayLog();
});
