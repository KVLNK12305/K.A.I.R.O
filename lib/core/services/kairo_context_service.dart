import 'package:isar_community/isar.dart';
import '../models/daily_plan.dart';
import '../models/decision_log.dart';
import 'streak_service.dart';
import 'time_audit_service.dart';
import 'sleep_intelligence_service.dart';
import 'focus_timer_service.dart';

class SystemicDossier {
  final int streakDays;
  final double freeHours168;
  final String timeAuditAssessment;
  final String recurringCommitmentsSummary;
  final List<String> todayPeaksSummary;
  final int completedPeaksCount;
  final int totalPeaksCount;
  final List<String> pendingDecisionsSummary;
  final String wakatimeStats;
  final String financeBurnToday;
  final String sleepAndRecoverySummary;
  final String focusEngineSummary;

  SystemicDossier({
    required this.streakDays,
    required this.freeHours168,
    required this.timeAuditAssessment,
    required this.recurringCommitmentsSummary,
    required this.todayPeaksSummary,
    required this.completedPeaksCount,
    required this.totalPeaksCount,
    required this.pendingDecisionsSummary,
    required this.wakatimeStats,
    required this.financeBurnToday,
    required this.sleepAndRecoverySummary,
    required this.focusEngineSummary,
  });

  String toFormattedPromptContext() {
    final streakStr = streakDays == 0
        ? 'No current run'
        : '$streakDays consecutive day${streakDays == 1 ? '' : 's'} with every planned Peak completed';

    final peaksListStr = todayPeaksSummary.isEmpty
        ? '  - No Peaks set yet today.'
        : todayPeaksSummary.map((t) => '  - $t').join('\n');

    final decisionsStr = pendingDecisionsSummary.isEmpty
        ? '  - No decisions currently pending review.'
        : pendingDecisionsSummary.map((d) => '  - $d').join('\n');

    return '''
==================================================
        K.A.I.R.O. SYSTEMIC USER DOSSIER
==================================================

1. MOMENTUM:
- Peak Streak: $streakStr

2. BANDWIDTH:
- 168-Hour Time Audit: ${freeHours168.toStringAsFixed(1)} free hours/week remaining ($timeAuditAssessment)
- Fixed Recurring Commitments: $recurringCommitmentsSummary

3. PEAKS TODAY ($completedPeaksCount/$totalPeaksCount completed):
$peaksListStr

4. DECISION PIPELINE (Predictions Pending Review):
$decisionsStr

5. OUTPUT & SPEND TODAY:
- Deep Work (WakaTime Today): $wakatimeStats
- Focus Engine Sessions: $focusEngineSummary
- Spend Today: $financeBurnToday

6. SLEEP & RECOVERY:
- $sleepAndRecoverySummary
==================================================
''';
  }
}

class KairoContextService {
  final Isar isar;

  KairoContextService(this.isar);

  Future<SystemicDossier> buildSystemicDossier({
    TimeAuditResult? timeAudit,
    double? todayExpense,
    String wakatimeStats = 'N/A',
  }) async {
    // 1. Streak
    final streakDays = await StreakService().getCurrentStreak();

    // 2. Time Audit
    final audit = timeAudit ?? await TimeAuditService().calculateWeeklyAudit();

    // 3. Today's Peaks
    final now = DateTime.now();
    final todayStart = DateTime(now.year, now.month, now.day);
    final plan = await isar.dailyPlans.filter().dateEqualTo(todayStart).findFirst();
    final peaksSummary = <String>[];
    int totalPeaks = 0;
    int completedPeaks = 0;
    if (plan != null) {
      for (final (label, title, done) in [
        ('PEAK 1', plan.peak1Title, plan.peak1Completed),
        ('PEAK 2', plan.peak2Title, plan.peak2Completed),
      ]) {
        if (title.trim().isEmpty) continue;
        totalPeaks++;
        if (done) completedPeaks++;
        peaksSummary.add('[$label] "${title.trim()}" -> ${done ? "COMPLETED" : "PENDING"}');
      }
    }

    // 4. Pending Decisions
    final pendingDecisions = await isar.decisionLogs
        .filter()
        .verdictEqualTo('Pending')
        .findAll();
    final decisionsSummary = pendingDecisions.map((d) {
      final daysRemaining = d.reviewDate.difference(now).inDays;
      return '"${d.title}" (Confidence: ${d.confidenceScore}/10) -> Due for review in $daysRemaining days. Prediction: "${d.expectedOutcome}"';
    }).toList();

    final burnTodayStr = todayExpense != null ? '₹${todayExpense.toStringAsFixed(2)}' : 'N/A';

    final recurringStr = audit.customRecurringBlocks.isNotEmpty
        ? audit.customRecurringBlocks.map((b) => '${b.title} (${b.hoursPerWeek}h/wk - ${b.category})').join(' | ')
        : 'None logged';

    // 5. Sleep & Focus
    final sleepReport = await SleepIntelligenceService(isar).calculateCorrelation();
    final todayLog = await SleepIntelligenceService(isar).getTodayLog();
    final sleepStr = todayLog != null
        ? 'Today logged: ${todayLog.hoursSlept}h (Quality ${todayLog.qualityRating}/5). Insight: ${sleepReport.correlationInsight}'
        : 'Today unlogged. Insight: ${sleepReport.correlationInsight}';

    final focusHours = await FocusService(isar).getTodayTotalFocusHours();
    final focusStr = '${focusHours.toStringAsFixed(1)} hours logged today.';

    return SystemicDossier(
      streakDays: streakDays,
      freeHours168: audit.freeHours,
      timeAuditAssessment: audit.brutalAssessment,
      recurringCommitmentsSummary: recurringStr,
      todayPeaksSummary: peaksSummary,
      completedPeaksCount: completedPeaks,
      totalPeaksCount: totalPeaks,
      pendingDecisionsSummary: decisionsSummary,
      wakatimeStats: wakatimeStats,
      financeBurnToday: burnTodayStr,
      sleepAndRecoverySummary: sleepStr,
      focusEngineSummary: focusStr,
    );
  }
}
