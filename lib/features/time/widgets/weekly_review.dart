import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import '../../../core/models/report.dart';
import '../../../core/services/ledger_service.dart';
import '../../../core/services/weekly_autopsy_service.dart';
import '../../../main.dart';
import '../../finance/widgets/money_motion.dart';
import '../../finance/widgets/money_style.dart';
import 'time_style.dart';

final weeklyReviewServiceProvider = Provider((_) => WeeklyAutopsyService(isar));

final pastReviewsProvider = FutureProvider<List<Report>>((ref) => ref.watch(weeklyReviewServiceProvider).pastReviews());

/// Asks for a review of the last seven days, and keeps the earlier ones.
class WeeklyReview extends ConsumerStatefulWidget {
  const WeeklyReview({super.key});

  @override
  ConsumerState<WeeklyReview> createState() => _WeeklyReviewState();
}

class _WeeklyReviewState extends ConsumerState<WeeklyReview> {
  bool _busy = false;
  bool _all = false;

  Future<void> _run() async {
    setState(() => _busy = true);
    try {
      final week = ref.read(weeklyLedgerProvider).value;
      final (report, problem) = await ref
          .read(weeklyReviewServiceProvider)
          .review(calendarHours: week?.calendarHours ?? 0, screenTimeHours: week?.screenTimeHours ?? 0);
      if (!mounted) return;
      ref.invalidate(pastReviewsProvider);
      _show(report, problem: problem);
    } catch (_) {
      if (mounted) showMoneyMessage(context, 'Couldn’t write the review. Try again.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  static String _dates(Report r) => '${DateFormat('d MMM').format(r.periodStart)} – ${DateFormat('d MMM').format(r.periodEnd)}';
  static String _facts(Report r) => '${r.completedPeaks} of ${r.plannedPeaks} priorities, ${hoursText(r.observedFocusHours)} focus';

  void _show(Report r, {String? problem}) {
    Widget part(String title, String text) => Padding(
          padding: const EdgeInsets.only(bottom: 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [Text(title, style: Money.button), const SizedBox(height: 4), Text(text, style: Money.caption)],
          ),
        );
    showMoneySheet<void>(
      context,
      title: _dates(r),
      note: _facts(r),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (problem != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 20),
              child: Text('Written without AI. $problem', style: Money.caption.copyWith(color: Money.spent)),
            ),
          if (r.mirrorSummary.isNotEmpty) part('How it went', r.mirrorSummary),
          if (r.rootCauseDiagnosis.isNotEmpty) part('Why', r.rootCauseDiagnosis),
          if (r.recommendedAction.isNotEmpty) part('Try next', r.recommendedAction),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final past = ref.watch(pastReviewsProvider).value ?? const <Report>[];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        MoneyHeading(
          'Weekly review',
          action: past.length > 3 ? (_all ? 'Show less' : 'See all') : null,
          onAction: () => setState(() => _all = !_all),
        ),
        Text('Looks at your priorities and focus over the last 7 days. With a Groq key saved, those figures go to Groq. Your money and sleep don’t.',
            style: Money.caption),
        const SizedBox(height: 12),
        ProgressButton('Review my last 7 days', busyLabel: 'Writing your review', busy: _busy, onPressed: _run),
        if (past.isNotEmpty) ...[
          const SizedBox(height: 16),
          MoneyGroup([
            for (final r in _all ? past : past.take(3))
              MoneyRow(
                leading: RoundIcon(Icons.notes_rounded, Money.raised),
                title: _dates(r),
                subtitle: _facts(r),
                trailing: Icon(Icons.chevron_right_rounded, color: Money.muted),
                onTap: () => _show(r),
              ),
          ]),
        ],
      ],
    );
  }
}
