import 'dart:convert';
import 'package:isar/isar.dart';
import '../models/weekly_autopsy.dart';
import 'ai_service.dart';
import 'daily_plan_service.dart';
import 'streak_service.dart';

class WeeklyAutopsyService {
  final Isar isar;
  final AiService _aiService = AiService();

  WeeklyAutopsyService(this.isar);

  Future<WeeklyAutopsy?> getLatestAutopsy() async {
    return await isar.weeklyAutopsys.where().sortByWeekStartDateDesc().findFirst();
  }

  Future<List<WeeklyAutopsy>> getHistoricalAutopsies() async {
    return await isar.weeklyAutopsys.where().sortByWeekStartDateDesc().findAll();
  }

  Future<WeeklyAutopsy> generateOrUpdateWeeklyAutopsy({
    double focusHours = 0.0,
    int githubPrs = 0,
    double burnRate = 0.0,
  }) async {
    final now = DateTime.now();
    final weekEndDate = now;
    final weekStartDate = DateTime(now.year, now.month, now.day).subtract(const Duration(days: 7));

    // 1. Peak Execution Rate (committed DailyPlan Peaks)
    final dailyPlans = DailyPlanService(isar);
    final peakStats = await dailyPlans.getPeakExecutionSince(weekStartDate);
    final peakRate = peakStats.rate ?? 0.5; // Neutral baseline if no peaks committed

    // 2. Planning consistency: share of the last 7 days with at least one Peak set
    final plannedDays = await dailyPlans.countPlannedDaysSince(weekStartDate);
    final planningRate = (plannedDays / 7.0).clamp(0.0, 1.0);

    // 3. Power Score: 60% Peak completion, 40% planning consistency
    final powerScore = ((peakRate * 0.6) + (planningRate * 0.4)) * 100;
    final streakDays = await StreakService().getCurrentStreak();

    // 4. AI Synthesis Prompt
    final prompt = '''
You are the K.A.I.R.O. Weekly Review Engine. Review this user's quantitative performance over the past 7 days and give direct, honest, constructive feedback. Be specific and grounded in the numbers; do not shame or threaten.

=== 7-DAY METRICS ===
- Composite Power Score: ${powerScore.toStringAsFixed(1)} / 100 (60% Peak completion, 40% planning consistency)
- Peak Execution Rate: ${(peakRate * 100).toStringAsFixed(1)}% (${peakStats.completed} of ${peakStats.committed} committed Peaks completed)
- Days with Peaks planned: $plannedDays of 7
- Current Peak Streak: $streakDays days
- Deep Work (Focus Engine sessions): ${focusHours.toStringAsFixed(1)} hours
- GitHub PRs Logged: $githubPrs
- Spend This Week: ₹${burnRate.toStringAsFixed(2)}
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
      ..githubPrCount = githubPrs
      ..financeBurnRate = burnRate
      ..aiVerdict = verdict
      ..aiRootCause = rootCause
      ..aiRequiredPivot = requiredPivot
      ..createdAt = now;

    await isar.writeTxn(() async {
      await isar.weeklyAutopsys.put(autopsy);
    });

    return autopsy;
  }
}
