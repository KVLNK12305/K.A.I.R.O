import 'dart:async';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import '../../core/models/workout_session.dart';
import '../../core/services/workout_service.dart';
import '../finance/widgets/money_motion.dart';
import '../finance/widgets/money_style.dart';
import 'widgets/exercise_picker.dart';
import 'widgets/stepper_field.dart';

/// Doing a workout set by set, or changing one from before.
class WorkoutLogPage extends ConsumerStatefulWidget {
  final WorkoutDraft? draft;
  final WorkoutSession? session;
  const WorkoutLogPage.doing(WorkoutDraft this.draft, {super.key}) : session = null;
  const WorkoutLogPage.edit(WorkoutSession this.session, {super.key}) : draft = null;

  @override
  ConsumerState<WorkoutLogPage> createState() => _WorkoutLogPageState();
}

class _WorkoutLogPageState extends ConsumerState<WorkoutLogPage> {
  late WorkoutDraft? _draft = widget.draft;
  late List<LoggedExercise> _exercises = widget.draft?.exercises ?? widget.session!.exercises;
  Map<String, List<LoggedSet>> _last = const {};
  int _rest = 90;
  (int, int)? _picked;

  WorkoutService get _service => ref.read(workoutServiceProvider);
  bool get _doing => _draft != null;

  /// The set being worked on: the one tapped, else the first not done.
  (int, int)? get _active {
    if (_picked case (final e, final s)? when e < _exercises.length && s < _exercises[e].sets.length) return _picked;
    if (!_doing) return null;
    for (final (e, exercise) in _exercises.indexed) {
      final s = exercise.sets.indexWhere((s) => !s.done);
      if (s >= 0) return (e, s);
    }
    return null;
  }

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final last = await _service.lastSets(except: widget.session?.id);
    final rest = await _service.restSeconds();
    if (mounted) {
      setState(() {
        _last = last;
        _rest = rest;
      });
    }
  }

  void _change(List<LoggedExercise> exercises, {DateTime? Function()? restUntil}) {
    setState(() {
      _exercises = exercises;
      _draft = _draft?.copyWith(exercises: exercises, restUntil: restUntil);
    });
    if (_draft case final d?) _service.saveDraft(d);
  }

  List<LoggedExercise> _withSets(int e, List<LoggedSet> sets) => [
        for (final (i, x) in _exercises.indexed) i == e ? LoggedExercise(x.name, sets) : x,
      ];

  /// A new weight also goes to the sets after it that had the same one.
  void _setWeight(int e, int s, double weight) {
    final old = _exercises[e].sets[s].weight;
    _change(_withSets(e, [
      for (final (i, x) in _exercises[e].sets.indexed)
        i == s || (_doing && i > s && !x.done && x.weight == old) ? x.copyWith(weight: weight) : x,
    ]));
  }

  void _setReps(int e, int s, int reps) =>
      _change(_withSets(e, [for (final (i, x) in _exercises[e].sets.indexed) i == s ? x.copyWith(reps: reps) : x]));

  void _setDone(int e, int s, bool done) {
    HapticFeedback.lightImpact();
    _picked = null;
    _change(
      _withSets(e, [for (final (i, x) in _exercises[e].sets.indexed) i == s ? x.copyWith(done: done) : x]),
      restUntil: () => done && _rest > 0 ? DateTime.now().add(Duration(seconds: _rest)) : null,
    );
  }

  void _addSet(int e) {
    final sets = _exercises[e].sets;
    final next = (sets.lastOrNull ?? _last[_exercises[e].key]?.firstOrNull ?? const LoggedSet(0, 10)).copyWith(done: !_doing);
    _change(_withSets(e, [...sets, next]));
  }

  void _removeSet(int e, int s) {
    _picked = null;
    final sets = [..._exercises[e].sets]..removeAt(s);
    _change(sets.isEmpty ? ([..._exercises]..removeAt(e)) : _withSets(e, sets));
  }

  Future<void> _addExercise() async {
    final name = await pickExercise(context);
    if (name == null || !mounted) return;
    final [started] = WorkoutService.startingSets([PlannedExercise(name, 3, _last[LoggedExercise.keyOf(name)]?.first.reps ?? 10)], _last);
    _change([
      ..._exercises,
      _doing ? started : LoggedExercise(name, [for (final s in started.sets) s.copyWith(done: true)]),
    ]);
  }

  Future<void> _chooseRest() async {
    final picked = await showMoneySheet<int>(
      context,
      title: 'Rest between sets',
      child: Builder(
        builder: (ctx) => MoneyChoices<int>(
          options: const [(0, 'No timer'), (60, '1 min'), (90, '1½ min'), (120, '2 min'), (180, '3 min'), (300, '5 min')],
          selected: _rest,
          onSelected: (s) => Navigator.pop(ctx, s),
        ),
      ),
    );
    if (picked == null || !mounted) return;
    setState(() => _rest = picked);
    await _service.setRestSeconds(picked);
  }

  Future<void> _finish() async {
    final result = await showMoneySheet<_Finish>(
      context,
      title: _doing ? 'Finish workout' : 'Save changes',
      child: _FinishSheet(draft: _draft, session: widget.session, exercises: _exercises),
    );
    if (result == null || !mounted) return;
    if (result.delete) {
      if (_doing) {
        await _service.clearDraft();
      } else {
        await _service.deleteSession(widget.session!.id);
      }
      if (!mounted) return;
      refreshWorkouts(ref);
      Navigator.pop(context);
      return;
    }
    final draft = _draft;
    final started = draft?.startedAt ?? widget.session!.startTime;
    final session = widget.session ?? (WorkoutSession()..splitType = draft!.split);
    session
      ..title = result.title
      ..startTime = started
      ..endTime = started.add(Duration(minutes: result.minutes))
      ..durationMinutes = result.minutes
      ..perceivedExertion = result.effort
      ..notes = result.notes;
    final bests = _doing ? await _service.newBests(_exercises) : const <String>[];
    WorkoutService.setExercises(session, _exercises);
    await _service.saveSession(session);
    if (_doing) await _service.clearDraft();
    if (!mounted) return;
    refreshWorkouts(ref);
    showMoneyMessage(context, bests.isEmpty ? 'Workout saved' : 'Workout saved. New best: ${bests.join(', ')}');
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final active = _active;
    return Scaffold(
      backgroundColor: Money.page,
      appBar: moneyAppBar(_draft?.title ?? widget.session!.title, actions: [
        if (_doing) IconButton(onPressed: _chooseRest, tooltip: 'Rest between sets', icon: const Icon(Icons.timer_outlined)),
      ]),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
        children: [
          Text(
            _doing ? 'Started at ${DateFormat('h:mm a').format(_draft!.startedAt)}' : DateFormat('EEEE, d MMM yyyy').format(widget.session!.startTime),
            style: Money.caption,
          ),
          if (_exercises.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 24),
              child: Text('Add an exercise to log sets. For a run or a class, finish with just the time.', style: Money.caption),
            ),
          for (final (e, exercise) in _exercises.indexed) ...[
            const SizedBox(height: 16),
            _card(e, exercise, active),
          ],
          const SizedBox(height: 16),
          MoneyButton('Add exercise', icon: Icons.add_rounded, primary: false, onPressed: _addExercise),
        ],
      ),
      bottomNavigationBar: SafeArea(
        minimum: const EdgeInsets.fromLTRB(16, 8, 16, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (_draft?.restUntil case final until?)
              RestBar(
                until,
                key: ValueKey(until),
                onMore: () => _change(_exercises, restUntil: () => until.add(const Duration(seconds: 30))),
                onOver: () => _change(_exercises, restUntil: () => null),
              ),
            MoneyButton(_doing ? 'Finish workout' : 'Save changes', primary: !_doing || active == null, onPressed: _finish),
          ],
        ),
      ),
    );
  }

  Widget _card(int e, LoggedExercise exercise, (int, int)? active) {
    final last = _last[exercise.key];
    return MoneyCard(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Semantics(header: true, child: Text(exercise.name, style: Money.heading)),
          ),
          for (final (s, set) in exercise.sets.indexed)
            _set(e, s, set, before: last != null && s < last.length ? last[s] : null, active: active == (e, s)),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton(
              onPressed: () => _addSet(e),
              style: TextButton.styleFrom(foregroundColor: Money.received, textStyle: Money.button, minimumSize: const Size(48, 48), padding: const EdgeInsets.symmetric(horizontal: 16)),
              child: const Text('Add set'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _set(int e, int s, LoggedSet set, {LoggedSet? before, required bool active}) => ColoredBox(
        color: active ? Money.raised.withValues(alpha: 0.5) : Colors.transparent,
        child: AnimatedSize(
          duration: motion(context, 200),
          curve: Curves.easeOutCubic,
          alignment: Alignment.topCenter,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: InkWell(
                      onTap: () => setState(() => _picked = active && _picked != null ? null : (e, s)),
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(16, 14, 8, 14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Set ${s + 1}   ${set.label}', style: Money.button),
                            if (before != null) Text('Last time ${before.label}', style: Money.meta),
                          ],
                        ),
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: () => _setDone(e, s, !set.done),
                    tooltip: set.done ? 'Set ${s + 1} done. Undo' : 'Mark set ${s + 1} done',
                    constraints: const BoxConstraints(minWidth: 56, minHeight: 48),
                    icon: Icon(set.done ? Icons.check_circle_rounded : Icons.circle_outlined,
                        size: 28, color: set.done ? Money.received : Money.muted),
                  ),
                ],
              ),
              if (active)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      StepperField(
                          label: 'Weight', unit: 'kg', value: set.weight, step: 2.5, max: 600, whole: false, onChanged: (v) => _setWeight(e, s, v)),
                      const SizedBox(height: 8),
                      StepperField(label: 'Reps', unit: 'reps', value: set.reps.toDouble(), max: 200, onChanged: (v) => _setReps(e, s, v.round())),
                      const SizedBox(height: 12),
                      if (!set.done)
                        MoneyButton('Set done', icon: Icons.check_rounded, onPressed: () => _setDone(e, s, true)),
                      TextButton(
                        onPressed: () => _removeSet(e, s),
                        style: TextButton.styleFrom(foregroundColor: Money.problem, textStyle: Money.button, minimumSize: const Size(48, 48)),
                        child: const Text('Remove set'),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      );
}

/// Counts down to the next set. It goes by the clock, so locking the phone doesn't stop it.
class RestBar extends StatefulWidget {
  final DateTime until;
  final VoidCallback onMore;
  final VoidCallback onOver;
  const RestBar(this.until, {super.key, required this.onMore, required this.onOver});

  @override
  State<RestBar> createState() => _RestBarState();
}

class _RestBarState extends State<RestBar> {
  late final Timer _tick;

  int get _left => (widget.until.difference(DateTime.now()).inMilliseconds / 1000).ceil();

  @override
  void initState() {
    super.initState();
    _tick = Timer.periodic(const Duration(seconds: 1), (_) {
      if (_left > 0) return setState(() {});
      _tick.cancel();
      HapticFeedback.heavyImpact();
      widget.onOver();
    });
  }

  @override
  void dispose() {
    _tick.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final left = _left < 0 ? 0 : _left;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Text('Rest ${left ~/ 60}:${(left % 60).toString().padLeft(2, '0')}', style: Money.number(28, weight: 800, color: Money.accent)),
          Row(mainAxisSize: MainAxisSize.min, children: [
            TextButton(
              onPressed: widget.onMore,
              style: TextButton.styleFrom(foregroundColor: Money.text, textStyle: Money.button, minimumSize: const Size(48, 48)),
              child: const Text('+30 sec'),
            ),
            TextButton(
              onPressed: widget.onOver,
              style: TextButton.styleFrom(foregroundColor: Money.text, textStyle: Money.button, minimumSize: const Size(48, 48)),
              child: const Text('Skip'),
            ),
          ]),
        ],
      ),
    );
  }
}

class _Finish {
  final String title, notes;
  final int minutes, effort;
  final bool delete;
  const _Finish(this.title, this.minutes, this.effort, this.notes) : delete = false;
  const _Finish.delete()
      : title = '',
        notes = '',
        minutes = 0,
        effort = 0,
        delete = true;
}

class _FinishSheet extends StatefulWidget {
  final WorkoutDraft? draft;
  final WorkoutSession? session;
  final List<LoggedExercise> exercises;
  const _FinishSheet({this.draft, this.session, required this.exercises});

  @override
  State<_FinishSheet> createState() => _FinishSheetState();
}

class _FinishSheetState extends State<_FinishSheet> {
  late final _title = TextEditingController(text: widget.draft?.title ?? widget.session!.title);
  late final _minutes = TextEditingController(text: _startingMinutes);
  late final _notes = TextEditingController(text: widget.session?.notes ?? '');
  late int _effort = (widget.session?.perceivedExertion ?? 7).clamp(1, 10);
  String? _error;

  String get _startingMinutes {
    if (widget.session case final s?) return '${s.durationMinutes}';
    final minutes = DateTime.now().difference(widget.draft!.startedAt).inMinutes;
    return minutes > 240 ? '' : '${minutes < 1 ? 1 : minutes}'; // Left open overnight: ask instead of guessing
  }

  @override
  void dispose() {
    _title.dispose();
    _minutes.dispose();
    _notes.dispose();
    super.dispose();
  }

  static String _effortText(int e) => switch (e) {
        <= 3 => 'Very easy',
        <= 5 => 'Easy',
        6 || 7 => 'Steady',
        8 => 'Hard',
        9 => 'Very hard',
        _ => 'Everything I had',
      };

  void _save() {
    final minutes = int.tryParse(_minutes.text.trim());
    if (minutes == null || minutes < 0 || minutes > 1440) return setState(() => _error = 'Enter how many minutes it took');
    final title = _title.text.trim();
    Navigator.pop(context, _Finish(title.isEmpty ? 'Workout' : title, minutes, _effort, _notes.text.trim()));
  }

  @override
  Widget build(BuildContext context) {
    final all = widget.exercises.expand((e) => e.sets).toList();
    final done = all.where((s) => s.done).length;
    final nothing = all.isNotEmpty && done == 0;
    final volume = NumberFormat.decimalPattern('en_IN').format(WorkoutService.volumeOf(widget.exercises).round());
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (all.isNotEmpty) ...[
          Text(
            nothing
                ? 'No sets are marked done yet. Mark the ones you did first.'
                : '$done ${done == 1 ? 'set' : 'sets'}, $volume kg lifted in total.'
                    '${done < all.length ? ' ${all.length - done} not done won’t be saved.' : ''}',
            style: Money.caption.copyWith(color: nothing ? Money.problem : null),
          ),
          const SizedBox(height: 16),
        ],
        MoneyField(controller: _title, label: 'Name'),
        const SizedBox(height: 12),
        MoneyField(controller: _minutes, label: 'Minutes', error: _error, keyboard: TextInputType.number),
        const SizedBox(height: 16),
        Text('How hard was it? ${_effortText(_effort)}, $_effort of 10', style: Money.caption),
        Slider(
          value: _effort.toDouble(),
          min: 1,
          max: 10,
          divisions: 9,
          activeColor: Money.accent,
          inactiveColor: Money.hairline,
          semanticFormatterCallback: (v) => '${v.round()} of 10, ${_effortText(v.round())}',
          onChanged: (v) => setState(() => _effort = v.round()),
        ),
        MoneyField(controller: _notes, label: 'Notes', maxLines: 4),
        const SizedBox(height: 20),
        MoneyButton('Save workout', icon: Icons.check_rounded, onPressed: nothing ? null : _save),
        const SizedBox(height: 8),
        HoldToDelete(
          onDelete: () async => Navigator.pop(context, const _Finish.delete()),
          question: 'Delete this workout?',
          note: 'Its sets will be gone for good.',
        ),
      ],
    );
  }
}
