import 'dart:convert';
import 'dart:math' as math;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:isar_community/isar.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/workout_routine.dart';
import '../models/workout_session.dart';
import '../providers/current_day_provider.dart';
import '../../main.dart';

/// "80" or "82.5".
String plainNumber(double v) => v == v.roundToDouble() ? v.toStringAsFixed(0) : '${(v * 100).round() / 100}';

class LoggedSet {
  final double weight;
  final int reps;
  final bool done;
  const LoggedSet(this.weight, this.reps, {this.done = false});

  LoggedSet copyWith({double? weight, int? reps, bool? done}) =>
      LoggedSet(weight ?? this.weight, reps ?? this.reps, done: done ?? this.done);

  double get volume => weight * reps;

  /// What one rep might be, by Epley's formula. Only used to compare sets with each other.
  double get strength => reps <= 1 ? weight : weight * (1 + reps / 30);

  String get label => weight == 0 ? '$reps reps' : '${plainNumber(weight)} kg × $reps';

  Map<String, dynamic> toJson() => {'weight': weight, 'reps': reps, 'done': done};

  static LoggedSet? tryParse(Object? json) {
    if (json is! Map) return null;
    final weight = json['weight'], reps = json['reps'];
    if (weight != null && weight is! num || reps is! num) return null;
    final w = ((weight as num?) ?? 0).toDouble();
    if (!w.isFinite || w < 0 || !reps.isFinite || reps < 0) return null;
    return LoggedSet(w, reps.toInt(), done: json['done'] != false);
  }
}

class LoggedExercise {
  final String name;
  final List<LoggedSet> sets;
  const LoggedExercise(this.name, this.sets);

  static String keyOf(String name) => name.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');
  String get key => keyOf(name);

  List<LoggedSet> get done => [for (final s in sets) if (s.done) s];

  Map<String, dynamic> toJson() => {'name': name, 'sets': [for (final s in sets) s.toJson()]};

  static LoggedExercise? tryParse(Object? json) {
    if (json is! Map || json['name'] is! String || json['sets'] is! List) return null;
    final name = (json['name'] as String).trim();
    if (name.isEmpty) return null;
    return LoggedExercise(name, [for (final s in json['sets'] as List) ?LoggedSet.tryParse(s)]);
  }

  static LoggedExercise? tryDecode(String source) {
    try {
      return tryParse(jsonDecode(source));
    } on FormatException {
      return null;
    }
  }
}

/// An exercise in a routine: how many sets of how many reps.
class PlannedExercise {
  final String name;
  final int sets;
  final int reps;
  const PlannedExercise(this.name, this.sets, this.reps);

  String get label => '$sets × $reps';

  Map<String, dynamic> toJson() => {'name': name, 'sets': sets, 'reps': reps};

  static PlannedExercise? tryParse(Object? json) {
    if (json is! Map || json['name'] is! String) return null;
    final name = (json['name'] as String).trim();
    final sets = json['sets'], reps = json['reps'];
    if (name.isEmpty || name.length > 80 || sets is! num || reps is! num || !sets.isFinite || !reps.isFinite) return null;
    if (sets < 1 || sets > 12 || reps < 1 || reps > 200) return null;
    return PlannedExercise(name, sets.toInt(), reps.toInt());
  }
}

extension WorkoutSessionSets on WorkoutSession {
  /// Entries that can't be read are left out here, but stay in the database.
  List<LoggedExercise> get exercises => [for (final e in exercisesJson) ?LoggedExercise.tryDecode(e)];
}

extension WorkoutRoutineExercises on WorkoutRoutine {
  List<PlannedExercise> get exercises {
    final list = <PlannedExercise>[];
    for (final e in exercisesJson) {
      try {
        final parsed = PlannedExercise.tryParse(jsonDecode(e));
        if (parsed != null) list.add(parsed);
      } on FormatException {
        continue;
      }
    }
    return list;
  }

  set exercises(List<PlannedExercise> list) => exercisesJson = [for (final e in list) jsonEncode(e.toJson())];
}

/// A workout being done now. Kept on disk after every change, so closing the app loses nothing.
class WorkoutDraft {
  final String title;
  final String split;
  final DateTime startedAt;
  final List<LoggedExercise> exercises;
  final DateTime? restUntil;
  const WorkoutDraft({required this.title, required this.split, required this.startedAt, required this.exercises, this.restUntil});

  WorkoutDraft copyWith({List<LoggedExercise>? exercises, DateTime? Function()? restUntil}) => WorkoutDraft(
        title: title,
        split: split,
        startedAt: startedAt,
        exercises: exercises ?? this.exercises,
        restUntil: restUntil == null ? this.restUntil : restUntil(),
      );

  String encode() => jsonEncode({
        'title': title,
        'split': split,
        'startedAt': startedAt.toIso8601String(),
        'restUntil': restUntil?.toIso8601String(),
        'exercises': [for (final e in exercises) e.toJson()],
      });

  static WorkoutDraft? tryDecode(String source) {
    try {
      final json = jsonDecode(source) as Map<String, dynamic>;
      return WorkoutDraft(
        title: json['title'] as String,
        split: json['split'] as String,
        startedAt: DateTime.parse(json['startedAt'] as String),
        restUntil: DateTime.tryParse(json['restUntil'] as String? ?? ''),
        exercises: [for (final e in json['exercises'] as List) ?LoggedExercise.tryParse(e)],
      );
    } catch (_) {
      return null;
    }
  }
}

/// One exercise over time, oldest first.
class ExerciseProgress {
  final String name;
  final List<(DateTime day, LoggedSet best)> days;
  const ExerciseProgress(this.name, this.days);

  bool get bodyweight => days.every((d) => d.$2.weight == 0);
  double valueOf(LoggedSet s) => bodyweight ? s.reps.toDouble() : s.weight;
  LoggedSet get latest => days.last.$2;

  /// The heaviest set, or the most reps when no weight was used.
  LoggedSet get best => days.map((d) => d.$2).reduce((a, b) => _better(b, a) ? b : a);
  double get change => valueOf(latest) - valueOf(days.first.$2);

  static bool _better(LoggedSet a, LoggedSet b) => a.weight != b.weight ? a.weight > b.weight : a.reps > b.reps;
}

class WorkoutStats {
  final int sessionsCount;
  final double totalVolumeKg;
  final int totalMinutes;
  final Set<int> weekdays;

  const WorkoutStats({
    required this.sessionsCount,
    required this.totalVolumeKg,
    required this.totalMinutes,
    this.weekdays = const {},
  });
}

class WorkoutService {
  final Isar isar;

  WorkoutService(this.isar);

  static const splits = ['Push', 'Pull', 'Legs', 'Upper', 'Lower', 'Full Body', 'Conditioning'];
  static const goalKey = 'kairo_workouts_per_week';
  static const restKey = 'kairo_rest_seconds';
  static const _draftKey = 'kairo_workout_draft';

  Future<List<WorkoutSession>> getRecentSessions({int limit = 20}) async {
    return await isar.workoutSessions.where().sortByStartTimeDesc().limit(limit).findAll();
  }

  Future<WorkoutSession> saveSession(WorkoutSession session) async {
    await isar.writeTxn(() => isar.workoutSessions.put(session));
    return session;
  }

  Future<void> deleteSession(Id id) async {
    await isar.writeTxn(() => isar.workoutSessions.delete(id));
  }

  static double volumeOf(List<LoggedExercise> exercises) =>
      exercises.fold(0, (sum, e) => sum + e.done.fold<double>(0, (s, set) => s + set.volume));

  /// Puts [exercises] on [session], leaving out sets that weren't done. Older entries that
  /// can't be read are kept as they are.
  static void setExercises(WorkoutSession session, List<LoggedExercise> exercises) {
    final unreadable = [for (final e in session.exercisesJson) if (LoggedExercise.tryDecode(e) == null) e];
    final hadSets = session.exercises.isNotEmpty;
    final kept = [for (final e in exercises) if (e.done.isNotEmpty) LoggedExercise(e.name, e.done)];
    session.exercisesJson = [for (final e in kept) jsonEncode(e.toJson()), ...unreadable];
    if (kept.isNotEmpty || hadSets) session.totalVolumeKg = volumeOf(kept);
  }

  Future<WorkoutStats> getWeeklyStats([DateTime? at]) async {
    final now = at ?? DateTime.now();
    final start = DateTime(now.year, now.month, now.day + 1 - now.weekday);
    final end = DateTime(start.year, start.month, start.day + 7);
    final sessions = await isar.workoutSessions.filter().startTimeBetween(start, end, includeUpper: false).findAll();
    return WorkoutStats(
      sessionsCount: sessions.length,
      totalVolumeKg: sessions.fold(0, (sum, s) => sum + s.totalVolumeKg),
      totalMinutes: sessions.fold(0, (sum, s) => sum + s.durationMinutes),
      weekdays: {for (final s in sessions) s.startTime.weekday},
    );
  }

  // Routines

  Future<List<WorkoutRoutine>> routines() => isar.workoutRoutines.where().sortByCreatedAt().findAll();

  Future<void> saveRoutine(WorkoutRoutine routine) => isar.writeTxn(() => isar.workoutRoutines.put(routine));

  Future<void> deleteRoutine(Id id) => isar.writeTxn(() => isar.workoutRoutines.delete(id));

  /// The routine after the one done last, so they take turns.
  Future<WorkoutRoutine?> nextRoutine() async {
    final all = await routines();
    if (all.isEmpty) return null;
    final names = [for (final r in all) LoggedExercise.keyOf(r.name)];
    for (final s in await getRecentSessions(limit: 30)) {
      final i = names.indexOf(LoggedExercise.keyOf(s.title));
      if (i >= 0) return all[(i + 1) % all.length];
    }
    return all.first;
  }

  // Past sets

  /// The sets done last time for each exercise, by [LoggedExercise.keyOf].
  Future<Map<String, List<LoggedSet>>> lastSets({Id? except}) async {
    final last = <String, List<LoggedSet>>{};
    for (final s in await isar.workoutSessions.where().sortByStartTimeDesc().findAll()) {
      if (s.id == except) continue;
      for (final e in s.exercises) {
        if (e.done.isNotEmpty) last.putIfAbsent(e.key, () => e.done);
      }
    }
    return last;
  }

  /// Every exercise done, most recently done first.
  Future<List<ExerciseProgress>> progress() async {
    final names = <String, String>{};
    final days = <String, List<(DateTime, LoggedSet)>>{};
    for (final s in await isar.workoutSessions.where().sortByStartTime().findAll()) {
      for (final e in s.exercises) {
        if (e.done.isEmpty) continue;
        final best = e.done.reduce((a, b) => ExerciseProgress._better(b, a) ? b : a);
        names[e.key] = e.name;
        (days[e.key] ??= []).add((s.startTime, best));
      }
    }
    return [for (final e in days.entries) ExerciseProgress(names[e.key]!, e.value)]
      ..sort((a, b) => b.days.last.$1.compareTo(a.days.last.$1));
  }

  /// Exercises in [done] that beat everything before them. A first time isn't a record.
  Future<List<String>> newBests(List<LoggedExercise> done, {Id? except}) async {
    final before = <String, LoggedSet>{};
    for (final s in await isar.workoutSessions.where().findAll()) {
      if (s.id == except) continue;
      for (final e in s.exercises) {
        for (final set in e.done) {
          final best = before[e.key];
          if (best == null || ExerciseProgress._better(set, best)) before[e.key] = set;
        }
      }
    }
    return [
      for (final e in done)
        if (before[e.key] case final best? when e.done.any((s) => ExerciseProgress._better(s, best))) e.name,
    ];
  }

  // The workout in progress

  /// Sets to start with: the routine's, with last time's weight and reps where there are any.
  static List<LoggedExercise> startingSets(List<PlannedExercise> plan, Map<String, List<LoggedSet>> last) => [
        for (final p in plan)
          LoggedExercise(p.name, [
            for (var i = 0; i < p.sets; i++)
              switch (last[LoggedExercise.keyOf(p.name)]) {
                final before? when before.isNotEmpty => LoggedSet(before[math.min(i, before.length - 1)].weight, p.reps),
                _ => LoggedSet(0, p.reps),
              },
          ]),
      ];

  Future<WorkoutDraft> start({WorkoutRoutine? routine, DateTime? at}) async {
    final draft = WorkoutDraft(
      title: routine?.name ?? 'Workout',
      split: routine?.splitType ?? 'Full Body',
      startedAt: at ?? DateTime.now(),
      exercises: routine == null ? const [] : startingSets(routine.exercises, await lastSets()),
    );
    await saveDraft(draft);
    return draft;
  }

  Future<void> saveDraft(WorkoutDraft draft) async =>
      (await SharedPreferences.getInstance()).setString(_draftKey, draft.encode());

  Future<void> clearDraft() async => (await SharedPreferences.getInstance()).remove(_draftKey);

  Future<WorkoutDraft?> loadDraft() async {
    final source = (await SharedPreferences.getInstance()).getString(_draftKey);
    final draft = source == null ? null : WorkoutDraft.tryDecode(source);
    if (draft == null) return null;
    // Saved, but the app closed before the draft was cleared
    if (await isar.workoutSessions.filter().startTimeEqualTo(draft.startedAt).findFirst() != null) {
      await clearDraft();
      return null;
    }
    return draft;
  }

  // Preferences. Read as num: a restored backup holds every number as a double.

  static Future<int> _number(String key, int fallback) async {
    final value = (await SharedPreferences.getInstance()).get(key);
    return value is num ? value.toInt() : fallback;
  }

  static Future<void> _setNumber(String key, int value) async =>
      (await SharedPreferences.getInstance()).setDouble(key, value.toDouble());

  Future<int> weeklyGoal() => _number(goalKey, 3);
  Future<void> setWeeklyGoal(int days) => _setNumber(goalKey, days);
  Future<int> restSeconds() => _number(restKey, 90);
  Future<void> setRestSeconds(int seconds) => _setNumber(restKey, seconds);
}

/// Common exercises to pick from. Anything else can be typed in.
const commonExercises = <String, List<String>>{
  'Chest': ['Bench press', 'Incline dumbbell press', 'Dumbbell press', 'Push-up', 'Dip', 'Cable fly'],
  'Back': ['Deadlift', 'Pull-up', 'Lat pulldown', 'Barbell row', 'Dumbbell row', 'Seated cable row', 'Face pull'],
  'Shoulders': ['Overhead press', 'Dumbbell shoulder press', 'Lateral raise', 'Rear delt fly'],
  'Arms': ['Barbell curl', 'Dumbbell curl', 'Hammer curl', 'Triceps pushdown', 'Overhead triceps extension'],
  'Legs': ['Squat', 'Leg press', 'Romanian deadlift', 'Lunge', 'Leg curl', 'Leg extension', 'Hip thrust', 'Calf raise'],
  'Core': ['Hanging leg raise', 'Cable crunch', 'Crunch', 'Ab wheel'],
};

/// Routines to begin from. They hold no weights, because only the user knows those.
const starterRoutines = <(String, String, List<PlannedExercise>)>[
  ('Push', 'Push', [
    PlannedExercise('Bench press', 3, 8),
    PlannedExercise('Overhead press', 3, 8),
    PlannedExercise('Incline dumbbell press', 3, 10),
    PlannedExercise('Lateral raise', 3, 12),
    PlannedExercise('Triceps pushdown', 3, 12),
  ]),
  ('Pull', 'Pull', [
    PlannedExercise('Pull-up', 3, 8),
    PlannedExercise('Barbell row', 3, 8),
    PlannedExercise('Lat pulldown', 3, 10),
    PlannedExercise('Face pull', 3, 12),
    PlannedExercise('Dumbbell curl', 3, 12),
  ]),
  ('Legs', 'Legs', [
    PlannedExercise('Squat', 3, 8),
    PlannedExercise('Romanian deadlift', 3, 8),
    PlannedExercise('Leg press', 3, 10),
    PlannedExercise('Leg curl', 3, 12),
    PlannedExercise('Calf raise', 3, 12),
  ]),
  ('Full body', 'Full Body', [
    PlannedExercise('Squat', 3, 8),
    PlannedExercise('Bench press', 3, 8),
    PlannedExercise('Barbell row', 3, 8),
    PlannedExercise('Romanian deadlift', 2, 10),
    PlannedExercise('Overhead press', 2, 10),
  ]),
];

final workoutServiceProvider = Provider<WorkoutService>((ref) => WorkoutService(isar));

final recentWorkoutsProvider =
    FutureProvider<List<WorkoutSession>>((ref) => ref.watch(workoutServiceProvider).getRecentSessions(limit: 200));

final weeklyWorkoutStatsProvider = FutureProvider<(WorkoutStats, int goal)>((ref) async {
  ref.watch(currentDayProvider);
  final service = ref.watch(workoutServiceProvider);
  return (await service.getWeeklyStats(), await service.weeklyGoal());
});

final routinesProvider = FutureProvider<List<WorkoutRoutine>>((ref) => ref.watch(workoutServiceProvider).routines());
final nextRoutineProvider = FutureProvider<WorkoutRoutine?>((ref) => ref.watch(workoutServiceProvider).nextRoutine());
final workoutDraftProvider = FutureProvider<WorkoutDraft?>((ref) => ref.watch(workoutServiceProvider).loadDraft());
final exerciseProgressProvider =
    FutureProvider<List<ExerciseProgress>>((ref) => ref.watch(workoutServiceProvider).progress());

void refreshWorkouts(WidgetRef ref) {
  ref.invalidate(recentWorkoutsProvider);
  ref.invalidate(weeklyWorkoutStatsProvider);
  ref.invalidate(routinesProvider);
  ref.invalidate(nextRoutineProvider);
  ref.invalidate(workoutDraftProvider);
  ref.invalidate(exerciseProgressProvider);
}
