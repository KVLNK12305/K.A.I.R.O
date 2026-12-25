import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import '../../core/models/workout_routine.dart';
import '../../core/services/workout_service.dart';
import '../finance/widgets/money_motion.dart';
import '../finance/widgets/money_style.dart';
import 'widgets/exercise_picker.dart';
import 'widgets/stepper_field.dart';

/// Make or change a routine.
class RoutinePage extends ConsumerStatefulWidget {
  final WorkoutRoutine? routine;

  /// Something to begin from, for a new one.
  final (String, String, List<PlannedExercise>)? starter;
  const RoutinePage({super.key, this.routine, this.starter});

  @override
  ConsumerState<RoutinePage> createState() => _RoutinePageState();
}

class _RoutinePageState extends ConsumerState<RoutinePage> {
  late final _name = TextEditingController(text: widget.routine?.name ?? widget.starter?.$1 ?? '');
  late String _split = widget.routine?.splitType ?? widget.starter?.$2 ?? 'Full Body';
  late final List<PlannedExercise> _exercises = [...?(widget.routine?.exercises ?? widget.starter?.$3)];
  String? _error;
  String? _missing;
  bool _saving = false;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _add() async {
    final name = await pickExercise(context);
    if (name == null || !mounted) return;
    setState(() {
      _missing = null;
      _exercises.add(PlannedExercise(name, 3, 10));
    });
  }

  Future<void> _edit(int i) async {
    final next = await showMoneySheet<(PlannedExercise?, int)>(
      context,
      title: _exercises[i].name,
      child: _PlanSheet(_exercises[i], canMoveUp: i > 0, canMoveDown: i < _exercises.length - 1),
    );
    if (next == null || !mounted) return;
    setState(() {
      _exercises.removeAt(i);
      if (next.$1 case final e?) _exercises.insert(i + next.$2, e);
    });
  }

  Future<void> _save() async {
    final name = _name.text.trim();
    final service = ref.read(workoutServiceProvider);
    final taken = (await service.routines())
        .any((r) => r.id != widget.routine?.id && LoggedExercise.keyOf(r.name) == LoggedExercise.keyOf(name));
    if (!mounted) return;
    setState(() {
      _error = name.isEmpty ? 'Give it a name' : (taken ? 'You already have a routine with this name' : null);
      _missing = _exercises.isEmpty ? 'Add at least one exercise' : null;
    });
    if (_error != null || _missing != null) return;
    setState(() => _saving = true);
    await service.saveRoutine((widget.routine ?? WorkoutRoutine())
      ..name = name
      ..splitType = _split
      ..exercises = _exercises);
    if (!mounted) return;
    refreshWorkouts(ref);
    Navigator.pop(context);
  }

  Future<void> _delete() async {
    await ref.read(workoutServiceProvider).deleteRoutine(widget.routine!.id);
    if (!mounted) return;
    refreshWorkouts(ref);
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: Money.page,
        appBar: moneyAppBar(widget.routine == null ? 'New routine' : 'Edit routine'),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
          children: [
            MoneyField(controller: _name, label: 'Name', hint: 'Push', error: _error),
            const SizedBox(height: 16),
            MoneyChoices<String>(
              options: [for (final s in WorkoutService.splits) (s, s)],
              selected: _split,
              onSelected: (s) => setState(() => _split = s),
            ),
            MoneyHeading('Exercises', action: 'Add', onAction: _add),
            if (_exercises.isEmpty)
              Text(_missing ?? 'Add what you do in this workout, in order',
                  style: Money.caption.copyWith(color: _missing == null ? null : Money.problem))
            else
              MoneyGroup([
                for (final (i, e) in _exercises.indexed)
                  MoneyRow(
                    leading: RoundIcon(Icons.fitness_center_rounded, Money.raised),
                    title: e.name,
                    subtitle: '${e.sets} sets of ${e.reps}',
                    trailing: Icon(Icons.chevron_right_rounded, color: Money.muted),
                    onTap: () => _edit(i),
                  ),
              ]),
            const SizedBox(height: 24),
            MoneyButton('Save routine', icon: Icons.check_rounded, onPressed: _saving ? null : _save),
            if (widget.routine != null) ...[
              const SizedBox(height: 8),
              HoldToDelete(onDelete: _delete, question: 'Delete this routine?', note: 'Workouts you did with it stay in your history.'),
            ],
          ],
        ),
      );
}

/// Returns the changed exercise and how far to move it; no exercise means remove it.
class _PlanSheet extends StatefulWidget {
  final PlannedExercise exercise;
  final bool canMoveUp, canMoveDown;
  const _PlanSheet(this.exercise, {required this.canMoveUp, required this.canMoveDown});

  @override
  State<_PlanSheet> createState() => _PlanSheetState();
}

class _PlanSheetState extends State<_PlanSheet> {
  late int _sets = widget.exercise.sets, _reps = widget.exercise.reps;

  void _close([int move = 0]) => Navigator.pop(context, (PlannedExercise(widget.exercise.name, _sets, _reps), move));

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          StepperField(label: 'Sets', value: _sets.toDouble(), min: 1, max: 12, onChanged: (v) => setState(() => _sets = v.round())),
          const SizedBox(height: 12),
          StepperField(label: 'Reps', value: _reps.toDouble(), min: 1, max: 200, onChanged: (v) => setState(() => _reps = v.round())),
          const SizedBox(height: 20),
          MoneyButton('Done', onPressed: _close),
          const SizedBox(height: 8),
          if (widget.canMoveUp) ...[
            MoneyButton('Move up', icon: Icons.arrow_upward_rounded, primary: false, onPressed: () => _close(-1)),
            const SizedBox(height: 8),
          ],
          if (widget.canMoveDown) ...[
            MoneyButton('Move down', icon: Icons.arrow_downward_rounded, primary: false, onPressed: () => _close(1)),
            const SizedBox(height: 8),
          ],
          MoneyButton('Remove', primary: false, danger: true, onPressed: () => Navigator.pop(context, (null as PlannedExercise?, 0))),
        ],
      );
}
