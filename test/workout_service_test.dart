import 'package:flutter_test/flutter_test.dart';
import 'package:isar_community/isar.dart';
import 'package:kairo/core/models/knowledge_note.dart';
import 'package:kairo/core/models/workout_routine.dart';
import 'package:kairo/core/models/workout_session.dart';
import 'package:kairo/core/services/assistant/knowledge_service.dart';
import 'package:kairo/core/services/backup_export_service.dart';
import 'package:kairo/core/services/kairo_isar.dart';
import 'package:kairo/core/services/workout_service.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'support/test_isar.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Isar db;
  late WorkoutService service;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    db = await openTestIsar(kairoIsarSchemas);
    service = WorkoutService(db);
  });
  tearDown(() => db.close(deleteFromDisk: true));

  Future<WorkoutSession> done(String title, DateTime at, Map<String, List<LoggedSet>> sets) {
    final s = WorkoutSession()
      ..title = title
      ..startTime = at
      ..durationMinutes = 50;
    WorkoutService.setExercises(s, [for (final e in sets.entries) LoggedExercise(e.key, e.value)]);
    return service.saveSession(s);
  }

  Future<WorkoutRoutine> routine(String name, List<PlannedExercise> exercises, DateTime made) async {
    final r = WorkoutRoutine()
      ..name = name
      ..exercises = exercises
      ..createdAt = made;
    await service.saveRoutine(r);
    return r;
  }

  test('workouts saved by the old screen still read the same', () {
    final old = WorkoutSession()
      ..exercisesJson = ['{"name":"Row","sets":[{"weight":40.0,"reps":8,"done":true},{"weight":40,"reps":7}]}']
      ..totalVolumeKg = 600;
    expect(old.exercises.single.done.map((s) => s.label), ['40 kg × 8', '40 kg × 7']);
  });

  test('saving keeps done sets, and never drops an entry it cannot read', () {
    final s = WorkoutSession()
      ..exercisesJson = ['something else']
      ..totalVolumeKg = 900;
    WorkoutService.setExercises(s, []);
    expect(s.exercisesJson, ['something else']);
    expect(s.totalVolumeKg, 900);
    WorkoutService.setExercises(s, const [
      LoggedExercise('Squat', [LoggedSet(60, 5, done: true), LoggedSet(60, 5)]),
      LoggedExercise('Not done', [LoggedSet(10, 5)]),
    ]);
    expect(s.exercisesJson, hasLength(2));
    expect(s.exercisesJson, contains('something else'));
    expect(s.exercises.single.sets, hasLength(1));
    expect(s.totalVolumeKg, 300);
  });

  test('bad numbers are ignored instead of crashing', () {
    expect(LoggedSet.tryParse({'weight': 'heavy', 'reps': 5}), isNull);
    expect(LoggedSet.tryParse({'weight': -5, 'reps': 5}), isNull);
    expect(LoggedExercise.tryDecode('{'), isNull);
    expect(PlannedExercise.tryParse({'name': 'Squat', 'sets': 90, 'reps': 5}), isNull);
    expect(WorkoutDraft.tryDecode('{"title":1}'), isNull);
  });

  test('routines take turns, whatever case they were saved in', () async {
    const plan = [PlannedExercise('Squat', 3, 5)];
    await routine('Push', plan, DateTime(2026, 1, 1));
    await routine('Pull', plan, DateTime(2026, 1, 2));
    expect((await service.nextRoutine())!.name, 'Push');
    await done('push', DateTime(2026, 2, 1), const {});
    expect((await service.nextRoutine())!.name, 'Pull');
    await done('A run', DateTime(2026, 2, 2), const {});
    expect((await service.nextRoutine())!.name, 'Pull', reason: 'a run is not a turn');
    await done('Pull', DateTime(2026, 2, 3), const {});
    expect((await service.nextRoutine())!.name, 'Push');
  });

  test('a workout starts from last time, with no made-up weights', () async {
    await done('Legs', DateTime(2026, 2, 1), {'Squat': const [LoggedSet(60, 5, done: true), LoggedSet(65, 5, done: true)]});
    final r = await routine('Legs', const [PlannedExercise('squat', 3, 6), PlannedExercise('Lunge', 2, 10)], DateTime(2026));
    final draft = await service.start(routine: r);
    expect(draft.exercises.first.sets.map((s) => s.weight), [60, 65, 65]);
    expect(draft.exercises.last.sets.map((s) => (s.weight, s.done)), [(0, false), (0, false)]);
  });

  test('an unfinished workout comes back, but not once it is saved', () async {
    final draft = await service.start(at: DateTime(2026, 2, 1, 18));
    await service.saveDraft(draft.copyWith(exercises: const [LoggedExercise('Squat', [LoggedSet(60, 5, done: true)])]));
    expect((await service.loadDraft())!.exercises.single.done.single.label, '60 kg × 5');
    // Saved, then the app was killed before the draft was cleared
    await done('Workout', DateTime(2026, 2, 1, 18), const {});
    expect(await service.loadDraft(), isNull);
  });

  test('bests compare with earlier workouts only', () async {
    const heavier = [LoggedExercise('Squat', [LoggedSet(65, 3, done: true)])];
    expect(await service.newBests(heavier), isEmpty, reason: 'nothing to beat yet');
    await done('Legs', DateTime(2026, 2, 1), {'Squat': const [LoggedSet(60, 5, done: true)]});
    expect(await service.newBests(heavier), ['Squat']);
    expect(await service.newBests(const [LoggedExercise('Squat', [LoggedSet(60, 5, done: true)])]), isEmpty);
    expect(await service.newBests(const [LoggedExercise('Squat', [LoggedSet(70, 5)])]), isEmpty, reason: 'it was not done');
  });

  test('progress follows weight, or reps for body weight', () async {
    await done('A', DateTime(2026, 2, 1), {'Squat': const [LoggedSet(60, 5, done: true)], 'Pull-up': const [LoggedSet(0, 5, done: true)]});
    await done('B', DateTime(2026, 2, 8), {'Squat': const [LoggedSet(50, 9, done: true), LoggedSet(62.5, 5, done: true)], 'Pull-up': const [LoggedSet(0, 8, done: true)]});
    final [a, b] = await service.progress();
    final squat = a.name == 'Squat' ? a : b, pull = a.name == 'Squat' ? b : a;
    expect((squat.latest.weight, squat.change), (62.5, 2.5));
    expect((pull.bodyweight, pull.change), (true, 3));
  });

  test('the week runs Monday to Sunday', () async {
    for (final day in [DateTime(2026, 12, 20, 23), DateTime(2026, 12, 21), DateTime(2026, 12, 27, 23), DateTime(2026, 12, 28)]) {
      await done('X', day, const {});
    }
    expect((await service.getWeeklyStats(DateTime(2026, 12, 25))).weekdays, {1, 7});
  });

  test('routines, notes and gym settings are in the backup', () async {
    await routine('Push', const [PlannedExercise('Bench press', 3, 8)], DateTime(2026));
    await KnowledgeService(db).save('Sore left knee', NoteKind.health);
    await service.setWeeklyGoal(4);
    await service.setRestSeconds(120);
    final backups = BackupExportService(db);
    final file = await backups.buildBackupJson();
    await db.writeTxn(() => db.clear());
    SharedPreferences.setMockInitialValues({});
    await backups.restore(backups.parse(file));
    expect((await service.routines()).single.exercises.single.label, '3 × 8');
    final note = (await KnowledgeService(db).all()).single;
    expect((note.text, note.kind), ('Sore left knee', NoteKind.health));
    expect((await service.weeklyGoal(), await service.restSeconds()), (4, 120));
  });
}
