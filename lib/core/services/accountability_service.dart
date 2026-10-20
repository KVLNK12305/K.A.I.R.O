import 'package:flutter/foundation.dart';
import 'package:isar/isar.dart';
import 'daily_plan_service.dart';
import 'notification_service.dart';

class AccountabilityService {
  final Isar isar;
  AccountabilityService(this.isar);

  /// Runs all accountability checks and fires real notifications for detected breaches.
  /// Returns the list of observations for callers that want to display them in-app.
  Future<List<String>> runAccountabilityChecks() async {
    final observations = <String>[];
    final notifier = NotificationService();

    // 1. Check weekly execution rate across committed DailyPlan Peaks
    try {
      final now = DateTime.now();
      final sevenDaysAgo = DateTime(now.year, now.month, now.day).subtract(const Duration(days: 7));
      final stats = await DailyPlanService(isar).getPeakExecutionSince(sevenDaysAgo);

      final executionRate = stats.rate;
      if (stats.committed >= 5 && executionRate != null && executionRate < 0.30) {
        final msg = 'Weekly Peak completion rate is ${(executionRate * 100).toStringAsFixed(0)}% '
            '(${stats.completed} of ${stats.committed} committed Peaks).';
        observations.add(msg);
        await notifier.showInstantNotification(
          '📉 Execution Deficit',
          msg,
        );
      }
    } catch (e) {
      debugPrint('Notice: Accountability peak check failed: $e');
    }

    return observations;
  }
}
