import 'dart:convert';
import 'package:isar_community/isar.dart';
import 'finance/paise.dart';
import '../models/financial_event.dart';
import '../models/focus_session.dart';
import '../models/report.dart';
import '../models/weekly_autopsy.dart';
import 'ai_service.dart';
import 'daily_plan_service.dart';
import 'streak_service.dart';

class AutopsyResult {
  final WeeklyAutopsy autopsy;
  final PeakExecutionStats peaks;
  final double focusHours;

  /// Why the text is rule-based instead of AI-written; null when the AI wrote it.
  final String? aiError;

  const AutopsyResult({required this.autopsy, required this.peaks, required this.focusHours, this.aiError});
}

class WeeklyAutopsyService {
  final Isar isar;
  final AiService _aiService;

  WeeklyAutopsyService(this.isar, [AiService? aiService]) : _aiService = aiService ?? AiService();

  Future<WeeklyAutopsy?> getLatestAutopsy() async {
    return await isar.weeklyAutopsys.where().sortByWeekStartDateDesc().findFirst();
  }

  Future<List<WeeklyAutopsy>> getHistoricalAutopsies() async {
    return await isar.weeklyAutopsys.where().sortByWeekStartDateDesc().findAll();
  }

  /// Writes a review and keeps it with the past ones.
  Future<(Report, String? aiError)> review({double calendarHours = 0, double screenTimeHours = 0}) async {
    final result = await generateOrUpdateWeeklyAutopsy();
    final week = result.autopsy;
    final report = Report()
      ..type = ReportType.weekly
      ..periodStart = week.weekStartDate
      ..periodEnd = week.weekEndDate
      ..plannedPeaks = result.peaks.committed
      ..completedPeaks = result.peaks.completed
      ..observedFocusHours = result.focusHours
      ..observedCalendarHours = calendarHours
      ..observedScreenTimeHours = screenTimeHours
      ..mirrorSummary = week.aiVerdict
      ..rootCauseDiagnosis = week.aiRootCause
      ..recommendedAction = week.aiRequiredPivot
      ..generatedAt = DateTime.now();
    await isar.writeTxn(() => isar.reports.put(report));
    return (report, result.aiError);
  }

  Future<List<Report>> pastReviews() => isar.reports.filter().typeEqualTo(ReportType.weekly).sortByGeneratedAtDesc().findAll();

  /// Reviews the last 7 days, today included. Every figure is read from the database.
  Future<AutopsyResult> generateOrUpdateWeeklyAutopsy() async {
    final now = DateTime.now();
    final weekEndDate = now;
    final weekStartDate = DateTime(now.year, now.month, now.day - 6);

    final sessions = await isar.focusSessions.filter().startTimeGreaterThan(weekStartDate, include: true).findAll();
    final focusHours = sessions.fold<int>(0, (sum, s) => sum + s.actualDurationMinutes) / 60.0;
    final spending = await isar.financialEvents
        .filter()
        .typeEqualTo(FinancialEventType.outflow)
        .timestampGreaterThan(weekStartDate, include: true)
        .findAll();
    final burnRate = sumMoney(spending.map((e) => e.amount));

    // 1. Peak Execution Rate (committed DailyPlan Peaks)
    final dailyPlans = DailyPlanService(isar);
    final peakStats = await dailyPlans.getPeakExecutionSince(weekStartDate);
    final peakRate = peakStats.rate ?? 0.0;

    // 2. Planning consistency: share of the last 7 days with at least one Peak set
    final plannedDays = await dailyPlans.countPlannedDaysSince(weekStartDate);
    final planningRate = (plannedDays / 7.0).clamp(0.0, 1.0);

    // 3. Power Score: 60% Peak completion, 40% planning consistency
    final powerScore = ((peakRate * 0.6) + (planningRate * 0.4)) * 100;
    final streakDays = await StreakService().getCurrentStreak();

    // 4. AI Synthesis Prompt. Money never goes in it: that stays on the phone.
    final prompt = '''
You are the K.A.I.R.O. Weekly Review Engine. Review this user's quantitative performance over the past 7 days and give direct, honest, constructive feedback. Be specific and grounded in the numbers; do not shame or threaten.

=== 7-DAY METRICS ===
- Composite Power Score: ${powerScore.toStringAsFixed(1)} / 100 (60% Peak completion, 40% planning consistency)
- Peak Execution Rate: ${(peakRate * 100).toStringAsFixed(1)}% (${peakStats.completed} of ${peakStats.committed} committed Peaks completed)
- Days with Peaks planned: $plannedDays of 7
- Current Peak Streak: $streakDays days
- Deep Work (Focus Engine sessions): ${focusHours.toStringAsFixed(1)} hours
=====================

You MUST respond strictly in valid JSON format with exactly these three string keys:
{
  "verdict": "Direct 2-3 sentence assessment of the week's overall trajectory and output.",
  "rootCause": "The single most likely bottleneck behind the week's results, based on the data.",
  "requiredPivot": "One concrete, achievable change to try next week."
}
Do not include markdown code block formatting (like ```json), output raw JSON only.
''';

    String verdict = "A mixed week: some Peaks landed, others slipped.";
    String rootCause = "Peak completion was inconsistent across the week.";
    String requiredPivot = "Plan both Peaks each morning and protect the first focus block.";

    String? aiError;
    try {
      final response = await _aiService.chat([
        {'role': 'system', 'content': 'You are K.A.I.R.O. Respond only with valid JSON.'},
        {'role': 'user', 'content': prompt},
      ]);

      final cleaned = response.replaceAll('```json', '').replaceAll('```', '').trim();
      final decoded = jsonDecode(cleaned) as Map<String, dynamic>;
      if (decoded['verdict'] != null) verdict = decoded['verdict'].toString();
      if (decoded['rootCause'] != null) rootCause = decoded['rootCause'].toString();
      if (decoded['requiredPivot'] != null) requiredPivot = decoded['requiredPivot'].toString();
    } catch (e) {
      aiError = e is AiServiceException ? e.message : 'The AI reply could not be read.';
      // Fallback if AI synthesis errors or returns non-JSON — use structured fallbacks based on score
      if (powerScore < 40) {
        verdict = "A hard week: Power score ${powerScore.toStringAsFixed(1)}/100, with ${peakStats.completed} of ${peakStats.committed} Peaks completed.";
        rootCause = plannedDays < 4
            ? "Peaks were only planned on $plannedDays of 7 days, so there was little to execute against."
            : "Peaks were planned but mostly not completed — they may be scoped too large for one block.";
        requiredPivot = "Next week, aim to finish one Peak per day before adding a second.";
      } else if (powerScore > 75) {
        verdict = "Strong week: Power score ${powerScore.toStringAsFixed(1)}/100 with consistent Peak execution.";
        rootCause = "Daily planning and follow-through were consistent.";
        requiredPivot = "Keep the routine; consider raising the scope of one Peak while protecting sleep.";
      }
    }

    final autopsy = WeeklyAutopsy()
      ..weekStartDate = weekStartDate
      ..weekEndDate = weekEndDate
      ..powerScore = powerScore
      ..peakExecutionRate = peakRate
      ..financeBurnRate = burnRate
      ..aiVerdict = verdict
      ..aiRootCause = rootCause
      ..aiRequiredPivot = requiredPivot
      ..createdAt = now;

    await isar.writeTxn(() async {
      await isar.weeklyAutopsys.put(autopsy);
    });

    return AutopsyResult(autopsy: autopsy, peaks: peakStats, focusHours: focusHours, aiError: aiError);
  }
}
