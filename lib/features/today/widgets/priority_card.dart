import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../core/models/daily_plan.dart';
import '../../../core/services/daily_plan_service.dart';
import '../../../core/services/focus_timer_service.dart';
import '../../../core/theme/kairo_design_system.dart';
import 'today_controls.dart';

/// The one thing that matters today: name it, start it, finish it.
class PriorityCard extends ConsumerStatefulWidget {
  final DailyPlan? plan;
  const PriorityCard({super.key, required this.plan});

  @override
  ConsumerState<PriorityCard> createState() => _PriorityCardState();
}

class _PriorityCardState extends ConsumerState<PriorityCard> {
  static const _minutesKey = 'kairo_focus_minutes';
  static const _choices = [25, 50, 90];

  final _newPriority = TextEditingController();
  String? _error;
  int _minutes = 50;

  @override
  void initState() {
    super.initState();
    SharedPreferences.getInstance().then((prefs) {
      final saved = prefs.getInt(_minutesKey);
      if (mounted && _choices.contains(saved)) setState(() => _minutes = saved!);
    });
  }

  @override
  void dispose() {
    _newPriority.dispose();
    super.dispose();
  }

  Future<void> _setPriority() async {
    if (_newPriority.text.trim().isEmpty) {
      setState(() => _error = 'Type one thing first.');
      return;
    }
    await ref.read(dailyPlanServiceProvider).savePlan(priority: _newPriority.text);
    if (!mounted) return;
    FocusScope.of(context).unfocus();
    _newPriority.clear();
    setState(() => _error = null);
    ref.invalidate(todayPlanProvider);
  }

  Future<void> _toggle(int number) async {
    await ref.read(dailyPlanServiceProvider).togglePeak(peakNumber: number);
    if (mounted) ref.invalidate(todayPlanProvider);
  }

  void _start(String title, int number) {
    ref.read(focusTimerProvider.notifier).startSession(title, peakTaskId: 'peak$number', durationMinutes: _minutes);
  }

  Future<void> _chooseMinutes(int minutes) async {
    setState(() => _minutes = minutes);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_minutesKey, minutes);
  }

  Future<void> _edit(DailyPlan plan) async {
    await showTodaySheet<void>(context, _EditPlanSheet(plan: plan));
    if (mounted) ref.invalidate(todayPlanProvider);
  }

  @override
  Widget build(BuildContext context) {
    final plan = widget.plan;
    if (plan == null || plan.peak1Title.trim().isEmpty) return _buildEmpty();

    final focusing = ref.watch(focusTimerProvider.select((s) => s.isRunning));
    return KairoCard(
      padding: const EdgeInsets.all(KairoTheme.xl),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  plan.peak1Completed ? 'Done for today' : 'Today\'s priority',
                  style: TextStyle(
                    color: plan.peak1Completed ? KairoTheme.success : KairoTheme.textSecondary,
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              TextButton(onPressed: () => _edit(plan), child: const Text('Edit')),
            ],
          ),
          Text(
            plan.peak1Title,
            style: TextStyle(
              color: plan.peak1Completed ? KairoTheme.textSecondary : KairoTheme.textPrimary,
              fontSize: 26,
              height: 1.2,
              fontWeight: FontWeight.w700,
              decoration: plan.peak1Completed ? TextDecoration.lineThrough : null,
            ),
          ),
          const SizedBox(height: KairoTheme.xl),
          if (!plan.peak1Completed && !focusing) ...[
            BigButton(
              label: 'Start $_minutes min',
              icon: Icons.play_arrow_rounded,
              onPressed: () => _start(plan.peak1Title, 1),
            ),
            const SizedBox(height: KairoTheme.md),
            Wrap(
              spacing: KairoTheme.sm,
              children: [
                for (final m in _choices)
                  PickChip(label: '$m min', selected: m == _minutes, onTap: () => _chooseMinutes(m),
                  ),
              ],
            ),
            const SizedBox(height: KairoTheme.sm),
          ],
          SizedBox(
            width: double.infinity,
            child: TextButton(
              onPressed: () => _toggle(1),
              child: Text(plan.peak1Completed ? 'Not done yet' : 'Mark as done'),
            ),
          ),
          if (plan.peak2Title.trim().isNotEmpty) ...[
            const KairoDivider(verticalMargin: KairoTheme.sm),
            Row(
              children: [
                Checkbox(value: plan.peak2Completed, onChanged: (_) => _toggle(2)),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('If there\'s time', style: TextStyle(color: KairoTheme.textSecondary, fontSize: 13)),
                      Text(plan.peak2Title, style: const TextStyle(color: KairoTheme.textPrimary, fontSize: 16)),
                    ],
                  ),
                ),
                if (!plan.peak2Completed && !focusing)
                  IconButton(
                    tooltip: 'Start ${plan.peak2Title}',
                    icon: const Icon(Icons.play_arrow_rounded, color: KairoTheme.textPrimary),
                    onPressed: () => _start(plan.peak2Title, 2),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildEmpty() {
    return KairoCard(
      padding: const EdgeInsets.all(KairoTheme.xl),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'What matters most today?',
            style: TextStyle(color: KairoTheme.textPrimary, fontSize: 24, height: 1.2, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: KairoTheme.lg),
          PlainField(
            controller: _newPriority,
            hint: 'One thing',
            error: _error,
            onSubmitted: (_) => _setPriority(),
          ),
          const SizedBox(height: KairoTheme.md),
          BigButton(label: 'Set priority', onPressed: _setPriority),
        ],
      ),
    );
  }
}

class _EditPlanSheet extends ConsumerStatefulWidget {
  final DailyPlan plan;
  const _EditPlanSheet({required this.plan});

  @override
  ConsumerState<_EditPlanSheet> createState() => _EditPlanSheetState();
}

class _EditPlanSheetState extends ConsumerState<_EditPlanSheet> {
  late final _first = TextEditingController(text: widget.plan.peak1Title);
  late final _second = TextEditingController(text: widget.plan.peak2Title);
  String? _error;

  @override
  void dispose() {
    _first.dispose();
    _second.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_first.text.trim().isEmpty) {
      setState(() => _error = 'Keep at least one priority.');
      return;
    }
    await ref.read(dailyPlanServiceProvider).savePlan(
          priority: _first.text,
          second: _second.text,
          day: widget.plan.date,
        );
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('Today\'s priority', style: KairoTheme.title),
        const SizedBox(height: KairoTheme.sm),
        PlainField(controller: _first, hint: 'One thing', error: _error, action: TextInputAction.next),
        const SizedBox(height: KairoTheme.lg),
        const Text(
          'If there\'s time (optional)',
          style: TextStyle(color: KairoTheme.textSecondary, fontSize: 14),
        ),
        const SizedBox(height: KairoTheme.sm),
        PlainField(controller: _second, hint: 'A second thing', onSubmitted: (_) => _save()),
        const SizedBox(height: KairoTheme.xl),
        BigButton(label: 'Save', onPressed: _save),
      ],
    );
  }
}
