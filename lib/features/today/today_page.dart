import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../core/providers/current_day_provider.dart';
import '../../core/services/daily_plan_service.dart';
import '../../core/services/sleep_intelligence_service.dart';
import '../../core/services/streak_service.dart';
import '../../core/theme/kairo_design_system.dart';
import '../assistant/assistant_page.dart';
import 'widgets/evening_review.dart';
import 'widgets/focus_card.dart';
import 'widgets/priority_card.dart';
import 'widgets/sleep_row.dart';
import 'widgets/task_list.dart';

class TodayPage extends ConsumerStatefulWidget {
  final DateTime Function() clock;
  const TodayPage({super.key, this.clock = DateTime.now});

  static const int eveningHour = 18;

  @override
  ConsumerState<TodayPage> createState() => _TodayPageState();
}

class _TodayPageState extends ConsumerState<TodayPage> {
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    // Coming back in the evening should show the review without a manual refresh.
    _lifecycle = AppLifecycleListener(onResume: () => setState(() {}));
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final day = ref.watch(currentDayProvider);
    final planAsync = ref.watch(todayPlanProvider);
    final streak = ref.watch(currentStreakProvider).value ?? 0;
    final isEvening = widget.clock().hour >= TodayPage.eveningHour;

    return Scaffold(
      backgroundColor: KairoTheme.background,
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: () async {
            ref.invalidate(todayPlanProvider);
            ref.invalidate(openTasksProvider);
            ref.invalidate(todaySleepLogProvider);
          },
          child: ListView(
            padding: const EdgeInsets.fromLTRB(KairoTheme.xl, KairoTheme.xl, KairoTheme.xl, 110),
            children: [
              Row(
                children: [
                  Expanded(child: Text(DateFormat('EEEE, d MMMM').format(day), style: KairoTheme.title)),
                  IconButton(
                    onPressed: () => AssistantPage.open(context),
                    tooltip: 'Ask',
                    icon: const Icon(Icons.auto_awesome_outlined, color: KairoTheme.textPrimary),
                  ),
                ],
              ),
              if (streak > 0)
                Text(
                  streak == 1 ? '1 day in a row' : '$streak days in a row',
                  style: const TextStyle(color: KairoTheme.textSecondary, fontSize: 14),
                ),
              const SizedBox(height: KairoTheme.xl),
              const FocusCard(),
              if (isEvening && planAsync.hasValue) EveningReviewCard(plan: planAsync.value),
              planAsync.when(
                skipLoadingOnRefresh: true,
                skipLoadingOnReload: true,
                loading: () => const SizedBox(height: 200),
                error: (e, _) => Text('Could not load today: $e', style: const TextStyle(color: KairoTheme.warning)),
                data: (plan) => PriorityCard(plan: plan),
              ),
              const SizedBox(height: KairoTheme.xxl),
              const TaskList(),
              const SizedBox(height: KairoTheme.lg),
              const SleepRow(),
            ],
          ),
        ),
      ),
    );
  }
}
