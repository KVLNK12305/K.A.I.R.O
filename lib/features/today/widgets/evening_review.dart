import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/models/daily_plan.dart';
import '../../../core/providers/current_day_provider.dart';
import '../../../core/services/daily_plan_service.dart';
import '../../../core/theme/kairo_design_system.dart';
import 'today_controls.dart';

/// Shown from 6 pm. One short sheet, then it gets out of the way.
class EveningReviewCard extends ConsumerWidget {
  final DailyPlan? plan;
  const EveningReviewCard({super.key, required this.plan});

  Future<void> _open(BuildContext context, WidgetRef ref) async {
    final day = ref.read(currentDayProvider);
    final tomorrow = await ref.read(tomorrowPlanProvider.future);
    if (!context.mounted) return;
    await showTodaySheet<void>(context, _ReviewSheet(plan: plan, day: day, tomorrow: tomorrow));
    if (!context.mounted) return;
    ref.invalidate(todayPlanProvider);
    ref.invalidate(tomorrowPlanProvider);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final closed = plan?.reviewedAt != null;
    final tomorrow = ref.watch(tomorrowPlanProvider).value?.peak1Title ?? '';

    return Padding(
      padding: const EdgeInsets.only(bottom: KairoTheme.lg),
      child: KairoCard(
        onTap: () => _open(context, ref),
        child: Row(
          children: [
            Icon(closed ? Icons.check_rounded : Icons.nightlight_outlined,
                color: closed ? KairoTheme.success : KairoTheme.recommended),
            const SizedBox(width: KairoTheme.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(closed ? 'Day closed' : 'Close the day', style: KairoTheme.title),
                  Text(
                    !closed
                        ? 'Look back, then pick tomorrow\'s priority.'
                        : tomorrow.isEmpty
                            ? 'Nothing set for tomorrow yet.'
                            : 'Tomorrow: $tomorrow',
                    style: const TextStyle(color: KairoTheme.textSecondary, fontSize: 14),
                  ),
                ],
              ),
            ),
            const Icon(Icons.chevron_right_rounded, color: KairoTheme.textSecondary),
          ],
        ),
      ),
    );
  }
}

class _ReviewSheet extends ConsumerStatefulWidget {
  final DailyPlan? plan;
  final DateTime day;
  final DailyPlan? tomorrow;
  const _ReviewSheet({required this.plan, required this.day, required this.tomorrow});

  @override
  ConsumerState<_ReviewSheet> createState() => _ReviewSheetState();
}

class _ReviewSheetState extends ConsumerState<_ReviewSheet> {
  late bool _done = widget.plan?.peak1Completed ?? false;
  late final _note = TextEditingController(text: widget.plan?.nonNegotiableNote ?? '');
  late final _tomorrow = TextEditingController(text: widget.tomorrow?.peak1Title ?? '');

  @override
  void dispose() {
    _note.dispose();
    _tomorrow.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    await ref.read(dailyPlanServiceProvider).closeDay(
          day: widget.day,
          priorityDone: _done,
          note: _note.text,
          tomorrow: _tomorrow.text,
        );
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final priority = widget.plan?.peak1Title.trim() ?? '';
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (priority.isNotEmpty) ...[
          Text('Did you finish "$priority"?', style: KairoTheme.title),
          const SizedBox(height: KairoTheme.sm),
          Wrap(
            spacing: KairoTheme.sm,
            children: [
              PickChip(label: 'Yes', selected: _done, onTap: () => setState(() => _done = true)),
              PickChip(label: 'Not today', selected: !_done, onTap: () => setState(() => _done = false)),
            ],
          ),
          const SizedBox(height: KairoTheme.lg),
        ],
        const Text('Tomorrow\'s priority', style: KairoTheme.title),
        const SizedBox(height: KairoTheme.sm),
        PlainField(controller: _tomorrow, hint: 'One thing', action: TextInputAction.next),
        if (priority.isNotEmpty && !_done)
          TextButton(
            onPressed: () => _tomorrow.text = priority,
            child: const Text('Carry today\'s over'),
          ),
        const SizedBox(height: KairoTheme.lg),
        const Text('Anything to remember? (optional)', style: TextStyle(color: KairoTheme.textSecondary, fontSize: 14)),
        const SizedBox(height: KairoTheme.sm),
        PlainField(controller: _note, hint: 'A short note'),
        const SizedBox(height: KairoTheme.xl),
        BigButton(label: 'Close the day', onPressed: _save),
      ],
    );
  }
}
