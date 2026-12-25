import 'package:isar_community/isar.dart';

part 'workout_routine.g.dart';

/// A workout the user repeats. It says what to do; the weights come from last time.
@collection
class WorkoutRoutine {
  Id id = Isar.autoIncrement;

  late String name;
  String splitType = 'Full Body';

  /// One JSON object per exercise: {"name", "sets", "reps"}.
  List<String> exercisesJson = [];

  DateTime createdAt = DateTime.now();

  WorkoutRoutine();
}
