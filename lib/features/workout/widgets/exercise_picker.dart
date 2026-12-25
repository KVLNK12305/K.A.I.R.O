import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import '../../../core/services/workout_service.dart';
import '../../finance/widgets/money_style.dart';

/// Pick an exercise done before, a common one, or type a new name.
Future<String?> pickExercise(BuildContext context) =>
    showMoneySheet<String>(context, title: 'Add exercise', child: const _ExercisePicker());

class _ExercisePicker extends ConsumerStatefulWidget {
  const _ExercisePicker();

  @override
  ConsumerState<_ExercisePicker> createState() => _ExercisePickerState();
}

class _ExercisePickerState extends ConsumerState<_ExercisePicker> {
  final _search = TextEditingController();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final typed = _search.text.trim();
    final query = LoggedExercise.keyOf(typed);
    final yours = [for (final p in ref.watch(exerciseProgressProvider).value ?? const <ExerciseProgress>[]) p.name];
    final yourKeys = {for (final n in yours) LoggedExercise.keyOf(n)};
    final groups = {
      'Done before': yours,
      for (final MapEntry(:key, :value) in commonExercises.entries)
        key: [for (final n in value) if (!yourKeys.contains(LoggedExercise.keyOf(n))) n],
    };
    final known = groups.values.expand((g) => g).any((n) => LoggedExercise.keyOf(n) == query);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        MoneyField(controller: _search, label: 'Search or type a name', onChanged: (_) => setState(() {})),
        if (typed.isNotEmpty && !known) ...[
          const SizedBox(height: 12),
          MoneyButton('Add “$typed”', icon: Icons.add_rounded, onPressed: () => Navigator.pop(context, typed)),
        ],
        for (final MapEntry(key: group, value: names) in groups.entries)
          if ([for (final n in names) if (LoggedExercise.keyOf(n).contains(query)) n] case final shown when shown.isNotEmpty) ...[
            const SizedBox(height: 16),
            Text(group, style: Money.caption),
            for (final n in shown)
              InkWell(
                onTap: () => Navigator.pop(context, n),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 48),
                  child: Align(alignment: Alignment.centerLeft, child: Text(n, style: Money.body)),
                ),
              ),
          ],
      ],
    );
  }
}
