import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import '../../Nav/smooth_page_route.dart';
import '../../core/models/workout_routine.dart';
import '../../core/models/workout_session.dart';
import '../../core/services/workout_service.dart';
import '../assistant/assistant_page.dart';
import '../finance/widgets/category_style.dart';
import '../finance/widgets/money_motion.dart';
import '../finance/widgets/money_state.dart';
import '../finance/widgets/money_style.dart';
import 'routine_page.dart';
import 'widgets/exercise_progress.dart';
import 'workout_log_page.dart';

/// What to train next, how the week is going, and how each exercise is getting on.
class WorkoutPage extends ConsumerStatefulWidget {
  const WorkoutPage({super.key});

  @override
  ConsumerState<WorkoutPage> createState() => _WorkoutPageState();
}

class _WorkoutPageState extends ConsumerState<WorkoutPage> {
  bool _allProgress = false, _allHistory = false, _starting = false;

  Future<void> _open(Widget page) async {
    await Navigator.push(context, SmoothPageRoute<void>(page: page));
    if (mounted) ref.invalidate(workoutDraftProvider); // It changed while its page was open
  }

  Future<void> _start([WorkoutRoutine? routine]) async {
    if (_starting) return;
    _starting = true;
    try {
      final draft = await ref.read(workoutServiceProvider).start(routine: routine);
      if (!mounted) return;
      ref.invalidate(workoutDraftProvider);
      _open(WorkoutLogPage.doing(draft));
    } finally {
      _starting = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(moneySettingsProvider); // Colours are read while building
    final sessions = ref.watch(recentWorkoutsProvider);
    final routines = ref.watch(routinesProvider);
    final draft = ref.watch(workoutDraftProvider);
    final next = ref.watch(nextRoutineProvider);
    final progress = ref.watch(exerciseProgressProvider);
    final week = ref.watch(weeklyWorkoutStatsProvider);
    final all = <AsyncValue<Object?>>[sessions, routines, draft, next, progress, week];
    final failed = all.any((a) => a.hasError && !a.hasValue);
    return Scaffold(
      backgroundColor: Money.page,
      appBar: moneyAppBar('Gym'),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
        children: [
          if (failed) ...[
            Text('Couldn’t load your workouts', style: Money.caption.copyWith(color: Money.problem)),
            const SizedBox(height: 8),
            MoneyButton('Try again', primary: false, onPressed: () => refreshWorkouts(ref)),
          ] else
            SkeletonHandoff(
              loading: all.any((a) => !a.hasValue),
              skeleton: const Column(children: [SkeletonBlock(height: 220), SizedBox(height: 32), SkeletonRows(4)]),
              child: all.any((a) => !a.hasValue)
                  ? const SizedBox.shrink()
                  : MoneyColumns(
                      first: [
                        _hero(draft.requireValue, next.requireValue),
                        const AskRow('What should I train next?'),
                        const _Week(),
                        ..._progress(progress.requireValue),
                      ],
                      second: [
                        ..._routines(routines.requireValue, draft.requireValue != null),
                        ..._history(sessions.requireValue),
                      ],
                    ),
            ),
        ],
      ),
    );
  }

  Widget _hero(WorkoutDraft? draft, WorkoutRoutine? next) {
    final (label, title, note, button) = switch ((draft, next)) {
      (final d?, _) => (
          'In progress',
          d.title,
          '${d.exercises.expand((e) => e.done).length} of ${d.exercises.expand((e) => e.sets).length} sets done',
          MoneyButton('Continue workout', icon: Icons.play_arrow_rounded, onPressed: () => _open(WorkoutLogPage.doing(d))),
        ),
      (_, final r?) => (
          'Next workout',
          r.name,
          r.exercises.map((e) => e.name).join(', '),
          MoneyButton('Start ${r.name}', icon: Icons.play_arrow_rounded, onPressed: () => _start(r)),
        ),
      _ => (
          'Start here',
          'Pick a routine',
          'Begin from one of these and change anything you like.',
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final s in starterRoutines)
              MoneyPill(s.$1, Icons.add_rounded, onTap: () => _open(RoutinePage(starter: s))),
          ]),
        ),
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        MoneyCard(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(label, style: Money.caption),
              Text(title, style: Money.number(36, weight: 800), maxLines: 2, overflow: TextOverflow.ellipsis),
              Text(note, style: Money.caption),
              const SizedBox(height: 20),
              button,
            ],
          ),
        ),
        if (draft == null) ...[
          const SizedBox(height: 8),
          MoneyButton('Start an empty workout', primary: false, onPressed: _start),
        ],
      ],
    );
  }

  List<Widget> _progress(List<ExerciseProgress> all) => [
        MoneyHeading('Progress',
            action: all.length > 4 ? (_allProgress ? 'Show less' : 'See all') : null,
            onAction: () => setState(() => _allProgress = !_allProgress)),
        if (all.isEmpty)
          Text('Each exercise shows up here after you log it', style: Money.caption)
        else
          MoneyGroup([for (final p in _allProgress ? all : all.take(4)) ProgressRow(p)]),
      ];

  List<Widget> _routines(List<WorkoutRoutine> all, bool busy) => [
        MoneyHeading('Routines', action: 'Add', onAction: () => _open(const RoutinePage())),
        if (all.isEmpty)
          Text('None yet', style: Money.caption)
        else
          MoneyGroup([
            for (final r in all)
              MoneyRow(
                leading: RoundIcon(Icons.repeat_rounded, Money.accent),
                title: r.name,
                subtitle: '${r.exercises.length} ${r.exercises.length == 1 ? 'exercise' : 'exercises'}',
                trailing: busy
                    ? Icon(Icons.chevron_right_rounded, color: Money.muted)
                    : RoundButton(Icons.play_arrow_rounded, 'Start ${r.name}', onPressed: () => _start(r)),
                onTap: () => _open(RoutinePage(routine: r)),
              ),
          ]),
      ];

  List<Widget> _history(List<WorkoutSession> all) => [
        MoneyHeading('History',
            action: all.length > 5 ? (_allHistory ? 'Show less' : 'See all') : null,
            onAction: () => setState(() => _allHistory = !_allHistory)),
        if (all.isEmpty)
          Text('Finished workouts are kept here', style: Money.caption)
        else
          MoneyGroup([
            for (final s in _allHistory ? all : all.take(5))
              MoneyRow(
                leading: RoundIcon(Icons.fitness_center_rounded, Money.raised),
                title: s.title,
                subtitle: '${DateFormat('EEE, d MMM').format(s.startTime)} · ${s.durationMinutes} min'
                    '${s.totalVolumeKg > 0 ? ' · ${NumberFormat.decimalPattern('en_IN').format(s.totalVolumeKg.round())} kg' : ''}',
                trailing: Icon(Icons.chevron_right_rounded, color: Money.muted),
                onTap: () => _open(WorkoutLogPage.edit(s)),
              ),
          ]),
      ];
}

/// The days trained this week, against the user's own goal.
class _Week extends ConsumerWidget {
  const _Week();

  Future<void> _changeGoal(BuildContext context, WidgetRef ref, int goal) async {
    final picked = await showMoneySheet<int>(
      context,
      title: 'Workouts a week',
      child: Builder(
        builder: (ctx) => MoneyChoices<int>(
          options: [for (var i = 1; i <= 7; i++) (i, '$i')],
          selected: goal,
          onSelected: (v) => Navigator.pop(ctx, v),
        ),
      ),
    );
    if (picked == null) return;
    await ref.read(workoutServiceProvider).setWeeklyGoal(picked);
    if (context.mounted) ref.invalidate(weeklyWorkoutStatsProvider);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final (stats, goal) = ref.watch(weeklyWorkoutStatsProvider).value ??
        (const WorkoutStats(sessionsCount: 0, totalVolumeKg: 0, totalMinutes: 0), 3);
    final today = DateTime.now().weekday;
    final lifted = NumberFormat.decimalPattern('en_IN').format(stats.totalVolumeKg.round());
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        MoneyHeading('This week', action: 'Change goal', onAction: () => _changeGoal(context, ref, goal)),
        MoneyCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('${stats.sessionsCount} of $goal workouts', style: Money.body),
              Text('${stats.totalMinutes} min, $lifted kg lifted', style: Money.caption),
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  for (final (i, name) in const ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'].indexed)
                    Semantics(
                      label: '$name, ${stats.weekdays.contains(i + 1) ? 'trained' : 'no workout'}',
                      excludeSemantics: true,
                      child: Column(
                        children: [
                          Container(
                            width: 28,
                            height: 28,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: stats.weekdays.contains(i + 1) ? Money.accent : null,
                              border: stats.weekdays.contains(i + 1)
                                  ? null
                                  : Border.all(color: i + 1 == today ? Money.accent : Money.hairline, width: 2),
                            ),
                            child: stats.weekdays.contains(i + 1) ? Icon(Icons.check_rounded, size: 18, color: inkOn(Money.accent)) : null,
                          ),
                          const SizedBox(height: 4),
                          Text(name[0], textScaler: TextScaler.noScaling, style: Money.meta),
                        ],
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}
