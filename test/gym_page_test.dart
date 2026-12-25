import 'package:flutter_test/flutter_test.dart';
import 'package:isar_community/isar.dart';
import 'package:kairo/core/models/workout_routine.dart';
import 'package:kairo/core/models/workout_session.dart';
import 'package:kairo/core/services/workout_service.dart';
import 'package:kairo/features/finance/widgets/money_style.dart';
import 'package:kairo/features/workout/workout_log_page.dart';
import 'package:kairo/features/workout/workout_page.dart';
import 'package:kairo/main.dart' as app;
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'support/pages.dart';

Future<void> _data() async {
  final service = WorkoutService(app.isar);
  final now = DateTime.now();
  for (final (i, (name, split, plan)) in starterRoutines.take(3).indexed) {
    await service.saveRoutine(WorkoutRoutine()
      ..name = name
      ..splitType = split
      ..exercises = plan
      ..createdAt = DateTime(2026, 1, 1 + i));
  }
  for (var i = 0; i < 6; i++) {
    final (name, split, plan) = starterRoutines[i % 3];
    final s = WorkoutSession()
      ..title = name
      ..splitType = split
      ..startTime = DateTime(now.year, now.month, now.day - 12 + i * 2, 0, 5)
      ..durationMinutes = 50 + i;
    WorkoutService.setExercises(s, [
      for (final (j, e) in plan.indexed) LoggedExercise(e.name, List.filled(e.sets, LoggedSet(20.0 + 10 * j + i ~/ 3 * 2.5, e.reps, done: true))),
    ]);
    await service.saveSession(s);
  }
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    fakeSecrets();
  });

  testWidgets('shows the next workout, the week, progress and history', (t) async {
    await openPage(t, const WorkoutPage(), data: _data, size: const Size(412, 1900));
    for (final text in ['Next workout', 'Start Push', 'This week', 'Progress', 'Routines', 'History']) {
      expect(find.text(text), findsOneWidget, reason: text);
    }
    await shoot('gym');
    await tapOn(t, find.widgetWithText(MoneyRow, 'Squat').first);
    expect(find.textContaining('Your best is'), findsOneWidget);
    await shoot('gym_progress');
    await closePage(t);
  });

  testWidgets('a workout is logged with the numbers entered, and nothing made up', (t) async {
    await openPage(t, const WorkoutPage());
    await shoot('gym_empty');
    await tapOn(t, find.text('Start an empty workout'));
    await tapOn(t, find.text('Add exercise'));
    await tapOn(t, find.text('Bench press'));
    expect(find.textContaining('80 kg'), findsNothing);
    for (var i = 0; i < 2; i++) {
      await tapOn(t, find.byTooltip('More weight'));
    }
    await tapOn(t, find.byTooltip('Less reps'));
    expect(find.text('Set 1   5 kg × 9'), findsOneWidget);
    expect(find.text('Set 2   5 kg × 10'), findsOneWidget, reason: 'the weight carries on to the next sets');
    await shoot('gym_log');
    await tapOn(t, find.text('Set done'));
    expect(find.textContaining('Rest 1:'), findsOneWidget);
    await shoot('gym_rest');
    await tapOn(t, find.text('Finish workout'));
    expect(find.textContaining('2 not done won’t be saved'), findsOneWidget);
    await shoot('gym_finish');
    await tapOn(t, find.text('Save workout'));
    final saved = await t.runAsync(() => app.isar.workoutSessions.where().findAll());
    expect(saved!.single.exercises.single.sets.single.label, '5 kg × 9');
    expect(saved.single.totalVolumeKg, 45);
    expect(find.text('Bench press'), findsOneWidget, reason: 'it is in progress now');
    await closePage(t);
  });

  testWidgets('leaving halfway keeps the workout', (t) async {
    await openPage(t, const WorkoutPage(), data: _data);
    await tapOn(t, find.text('Start Push'));
    await tapOn(t, find.text('Set done'));
    await tapOn(t, find.byType(BackButton));
    expect(find.text('In progress'), findsOneWidget);
    expect(find.text('1 of 15 sets done'), findsOneWidget);
    await tapOn(t, find.text('Continue workout'));
    expect(find.byTooltip('Set 1 done. Undo'), findsOneWidget);
    await closePage(t);
  });

  testWidgets('an old workout can be corrected', (t) async {
    await openPage(t, const WorkoutPage(), data: _data, size: const Size(412, 1900));
    await tapOn(t, find.widgetWithText(MoneyRow, 'Legs').last);
    expect(find.byType(WorkoutLogPage), findsOneWidget);
    await tapOn(t, find.textContaining('Set 1   ').first);
    await tapOn(t, find.byTooltip('More reps'));
    await tapOn(t, find.text('Save changes'));
    await tapOn(t, find.text('Save workout'));
    final all = await t.runAsync(() => app.isar.workoutSessions.where().findAll());
    expect(all, hasLength(6));
    expect(all!.where((s) => s.exercises.first.sets.first.reps == 9), hasLength(1));
    await closePage(t);
  });

  testWidgets('a starter routine can be changed and saved', (t) async {
    await openPage(t, const WorkoutPage());
    await tapOn(t, find.text('Full body'));
    await shoot('gym_routine');
    await tapOn(t, find.text('Squat'));
    await tapOn(t, find.byTooltip('More sets'));
    await tapOn(t, find.text('Done'));
    await tapOn(t, find.text('Save routine'));
    expect(find.text('Start Full body'), findsOneWidget);
    final saved = await t.runAsync(() => WorkoutService(app.isar).routines());
    expect(saved!.single.exercises.first.label, '4 × 8');
    await closePage(t);
  });

  testWidgets('fits a small phone with large text', (t) async {
    await openPage(t, const WorkoutPage(), data: _data, size: smallPhone, textScale: 2);
    await shoot('gym_small');
    await scrollThrough(t);
    await t.drag(find.byType(Scrollable).first, const Offset(0, 9000));
    await settlePage(t);
    await tapOn(t, find.text('Start Push'));
    await shoot('gym_log_small');
    await tapOn(t, find.text('Set done'));
    await scrollThrough(t);
    expect(t.takeException(), isNull);
    await closePage(t);
  });
}
