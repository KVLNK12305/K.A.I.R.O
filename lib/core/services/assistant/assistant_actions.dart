import 'dart:convert';
import 'package:intl/intl.dart';
import 'package:isar_community/isar.dart';
import '../../models/daily_plan.dart';
import '../../models/knowledge_note.dart';
import '../../models/need.dart';
import '../../models/sleep_log.dart';
import '../../models/workout_routine.dart';
import '../../models/workout_session.dart';
import '../daily_plan_service.dart';
import '../need_service.dart';
import '../order_service.dart';
import '../sleep_intelligence_service.dart';
import '../time_audit_service.dart';
import '../workout_service.dart';
import 'knowledge_service.dart';

enum ActionKind { priority, task, need, idea, commitment, sleep, routine, workout, note }

/// A change the assistant suggests. Nothing is saved until the user approves it.
class ProposedAction {
  final ActionKind kind;
  final String title;

  /// Everything that will be saved, in words, so approving is an informed choice.
  final List<String> details;

  /// What it would replace, when it would.
  final String? replaces;
  final Future<void> Function() _save;
  const ProposedAction(this.kind, this.title, this._save, {this.details = const [], this.replaces});

  Future<void> save() => _save();
}

/// Said back to the model, so it can correct itself.
class BadAction implements Exception {
  final String message;
  const BadAction(this.message);
}

/// Turns the model's requests into checked proposals. Its input is untrusted: a calendar event
/// or the model itself could ask for anything.
class AssistantActions {
  final Isar isar;
  final DateTime Function() clock;
  AssistantActions(this.isar, {this.clock = DateTime.now});

  static Map<String, dynamic> _tool(String name, String description, Map<String, dynamic> fields, List<String> required) => {
        'type': 'function',
        'function': {
          'name': name,
          'description': description,
          'parameters': {'type': 'object', 'properties': fields, 'required': required},
        },
      };
  static const _text = {'type': 'string'};
  static const _number = {'type': 'number'};
  static const _whole = {'type': 'integer'};
  static Map<String, dynamic> _oneOf(List<String> values) => {'type': 'string', 'enum': values};
  static Map<String, dynamic> _list(Map<String, dynamic> fields) => {
        'type': 'array',
        'items': {'type': 'object', 'properties': fields, 'required': fields.keys.toList()},
      };
  static const _day = {'type': 'string', 'description': 'YYYY-MM-DD'};

  static final tools = [
    _tool('set_priority', 'Suggest a main priority for a day', {
      'title': _text,
      'day': _oneOf(['today', 'tomorrow']),
      'place': _oneOf(['first', 'second']),
    }, ['title', 'day', 'place']),
    _tool('add_task', 'Suggest a task', {'title': _text}, ['title']),
    _tool('add_need', 'Suggest something to buy, replace or repair', {
      'title': _text,
      'type': _oneOf([for (final t in NeedType.values) t.name]),
      'urgency': _oneOf([for (final u in NeedUrgency.values) u.name]),
      'reason': _text,
    }, ['title', 'type', 'urgency']),
    _tool('park_idea', 'Suggest saving an idea for later', {'title': _text, 'details': _text}, ['title']),
    _tool('add_commitment', 'Suggest hours to set aside, every week or on one day this week', {
      'title': _text,
      'hours': _number,
      'every_week': {'type': 'boolean'},
      'day': _day,
    }, ['title', 'hours', 'every_week']),
    _tool('log_sleep', 'Suggest logging sleep. The date is the morning the user woke up', {'date': _day, 'hours': _number, 'quality': _whole},
        ['date', 'hours']),
    _tool('save_routine', 'Suggest a workout routine. Using the name of an existing routine replaces it', {
      'name': _text,
      'split': _oneOf(WorkoutService.splits),
      'exercises': _list({'name': _text, 'sets': _whole, 'reps': _whole}),
    }, ['name', 'split', 'exercises']),
    _tool('log_workout', 'Suggest logging a workout the user says they did. Weights in kg, 0 for body weight', {
      'name': _text,
      'date': _day,
      'minutes': _whole,
      'effort': _whole,
      'exercises': _list({
        'name': _text,
        'sets': _list({'weight': _number, 'reps': _whole}),
      }),
    }, ['name', 'date', 'minutes']),
    _tool('remember', 'Suggest a lasting note about the user, such as a goal, injury, equipment or preference', {
      'text': _text,
      'kind': _oneOf([for (final k in NoteKind.values) k.name]),
    }, ['text', 'kind']),
  ];

  static String _string(Map<String, dynamic> a, String key, {int max = 120, bool required = true}) {
    final v = a[key];
    final text = v is String ? v.replaceAll(RegExp(r'\s+'), ' ').trim() : '';
    if (text.isEmpty && required) throw BadAction('$key is missing');
    if (text.length > max) throw BadAction('$key is too long, use at most $max characters');
    return text;
  }

  static double _num(Object? v, String key, double min, double max) {
    if (v is! num || !v.isFinite || v < min || v > max) throw BadAction('$key must be a number from ${plainNumber(min)} to ${plainNumber(max)}');
    return v.toDouble();
  }

  static T _pick<T extends Enum>(List<T> values, Object? v, String key) =>
      values.where((e) => e.name == v).firstOrNull ?? (throw BadAction('$key must be one of ${values.map((e) => e.name).join(', ')}'));

  DateTime get _today {
    final now = clock();
    return DateTime(now.year, now.month, now.day);
  }

  static DateTime _date(Object? v) {
    final m = v is String ? RegExp(r'^(\d{4})-(\d{2})-(\d{2})$').firstMatch(v.trim()) : null;
    if (m == null) throw const BadAction('the day must look like 2026-01-31');
    final day = DateTime(int.parse(m[1]!), int.parse(m[2]!), int.parse(m[3]!));
    if (day.month != int.parse(m[2]!)) throw const BadAction('that day does not exist');
    return day;
  }

  DateTime _recentDay(Object? v) {
    final day = _date(v);
    if (day.isAfter(_today) || day.isBefore(DateTime(_today.year, _today.month, _today.day - 60))) {
      throw const BadAction('the day must be within the last 60 days and not in the future');
    }
    return day;
  }

  static final _dayText = DateFormat('EEE, d MMM');

  Future<ProposedAction> propose(String tool, Map<String, dynamic> a) => switch (tool) {
        'set_priority' => _priority(a),
        'add_task' => _task(a),
        'add_need' => _need(a),
        'park_idea' => _idea(a),
        'add_commitment' => _commitment(a),
        'log_sleep' => _sleep(a),
        'save_routine' => _routine(a),
        'log_workout' => _workout(a),
        'remember' => _note(a),
        _ => throw BadAction('there is no tool called $tool'),
      };

  Future<ProposedAction> _priority(Map<String, dynamic> a) async {
    final title = _string(a, 'title');
    final tomorrow = a['day'] == 'tomorrow', second = a['place'] == 'second';
    final day = tomorrow ? DateTime(_today.year, _today.month, _today.day + 1) : _today;
    final service = DailyPlanService(isar);
    String at(DailyPlan? p) => (second ? p?.peak2Title : p?.peak1Title)?.trim() ?? '';
    final old = at(await service.getPlanFor(day));
    return ProposedAction(
      ActionKind.priority,
      title,
      () async {
        final plan = await service.getPlanFor(day); // It may have changed since this was suggested
        final first = plan?.peak1Title.trim() ?? '';
        // With no first priority there is nothing for a second one to follow
        if (second && first.isNotEmpty) {
          await service.savePlan(priority: first, second: title, day: day);
        } else {
          await service.savePlan(priority: title, second: plan?.peak2Title ?? '', day: day);
        }
      },
      details: ['${second ? 'Second' : 'Main'} priority for ${tomorrow ? 'tomorrow' : 'today'}'],
      replaces: old.isEmpty || old == title ? null : old,
    );
  }

  Future<ProposedAction> _task(Map<String, dynamic> a) async {
    final title = _string(a, 'title');
    return ProposedAction(ActionKind.task, title, () => DailyPlanService(isar).addTask(title), details: const ['New task']);
  }

  Future<ProposedAction> _need(Map<String, dynamic> a) async {
    final title = _string(a, 'title'), reason = _string(a, 'reason', max: 300, required: false);
    final type = _pick(NeedType.values, a['type'], 'type'), urgency = _pick(NeedUrgency.values, a['urgency'], 'urgency');
    return ProposedAction(
      ActionKind.need,
      title,
      () => NeedService(isar).createNeed(title: title, type: type, urgency: urgency, reason: reason, category: 'Other'),
      details: ['New need: ${type.name}, ${urgency.name} urgency', if (reason.isNotEmpty) reason],
    );
  }

  Future<ProposedAction> _idea(Map<String, dynamic> a) async {
    final title = _string(a, 'title'), details = _string(a, 'details', max: 600, required: false);
    return ProposedAction(ActionKind.idea, title, () => OrderService(isar).parkIdea(title: title, content: details),
        details: ['Idea saved for later', if (details.isNotEmpty) details]);
  }

  Future<ProposedAction> _commitment(Map<String, dynamic> a) async {
    final title = _string(a, 'title');
    final weekly = a['every_week'] == true;
    final hours = _num(a['hours'], 'hours', 0.25, weekly ? 100 : 24);
    final service = TimeAuditService();
    if (weekly) {
      return ProposedAction(ActionKind.commitment, title, () => service.addCustomRecurringBlock(title, hours, 'Other', 0xFF8E24AA),
          details: ['${plainNumber(hours)} hours every week']);
    }
    final day = a['day'] == null ? _today : _date(a['day']);
    final end = DateTime(_today.year, _today.month, _today.day + 7 - _today.weekday);
    if (day.isBefore(_today) || day.isAfter(end)) throw const BadAction('the day must be from today to Sunday this week');
    return ProposedAction(ActionKind.commitment, title, () => service.addUrgentOverride(title, hours, day: day),
        details: ['${plainNumber(hours)} hours on ${_dayText.format(day)}']);
  }

  Future<ProposedAction> _sleep(Map<String, dynamic> a) async {
    final day = _recentDay(a['date']);
    final hours = _num(a['hours'], 'hours', 0.5, 20);
    final quality = a['quality'] == null ? null : _num(a['quality'], 'quality', 1, 5).round();
    Future<SleepLog?> logged() => isar.sleepLogs.filter().dateEqualTo(day).findFirst();
    final old = await logged();
    return ProposedAction(
      ActionKind.sleep,
      'Slept ${plainNumber(hours)} hours',
      () async {
        final before = await logged();
        await SleepIntelligenceService(isar).logSleep(
          date: day,
          hours: hours,
          quality: quality ?? before?.qualityRating ?? 3,
          bedTime: before?.bedTime,
          wakeTime: before?.wakeTime,
          notes: before?.notes,
        );
      },
      details: ['Night before ${_dayText.format(day)}', if (quality != null) 'Quality $quality of 5'],
      replaces: old == null ? null : '${plainNumber(old.hoursSlept)} hours',
    );
  }

  static List<Map<String, dynamic>> _maps(Object? v, String key, int max) {
    if (v is! List || v.any((e) => e is! Map<String, dynamic>)) throw BadAction('$key must be a list of objects');
    if (v.length > max) throw BadAction('$key can have at most $max entries');
    return v.cast<Map<String, dynamic>>();
  }

  Future<ProposedAction> _routine(Map<String, dynamic> a) async {
    final name = _string(a, 'name', max: 60);
    if (!WorkoutService.splits.contains(a['split'])) throw BadAction('split must be one of ${WorkoutService.splits.join(', ')}');
    final split = a['split'] as String;
    final exercises = [
      for (final e in _maps(a['exercises'], 'exercises', 15))
        PlannedExercise.tryParse(e) ?? (throw const BadAction('each exercise needs a name, 1 to 12 sets and 1 to 200 reps')),
    ];
    if (exercises.isEmpty) throw const BadAction('a routine needs exercises');
    final service = WorkoutService(isar);
    Future<WorkoutRoutine?> same() async =>
        (await service.routines()).where((r) => LoggedExercise.keyOf(r.name) == LoggedExercise.keyOf(name)).firstOrNull;
    final old = await same();
    return ProposedAction(
      ActionKind.routine,
      name,
      () async => service.saveRoutine((await same() ?? WorkoutRoutine())
        ..name = name
        ..splitType = split
        ..exercises = exercises),
      details: ['Workout routine', for (final e in exercises) '${e.name}, ${e.label}'],
      replaces: old == null ? null : 'your ${old.name} routine',
    );
  }

  Future<ProposedAction> _workout(Map<String, dynamic> a) async {
    final name = _string(a, 'name', max: 60);
    final day = _recentDay(a['date']);
    final minutes = _num(a['minutes'], 'minutes', 1, 600).round();
    final effort = a['effort'] == null ? null : _num(a['effort'], 'effort', 1, 10).round();
    final exercises = [
      for (final e in a['exercises'] == null ? const <Map<String, dynamic>>[] : _maps(a['exercises'], 'exercises', 20))
        LoggedExercise(_string(e, 'name', max: 80), [
          for (final s in _maps(e['sets'], 'sets', 20))
            LoggedSet(_num(s['weight'], 'weight', 0, 600), _num(s['reps'], 'reps', 1, 200).round(), done: true),
        ]),
    ];
    return ProposedAction(
      ActionKind.workout,
      name,
      () async {
        final now = clock();
        final start = day == _today ? now.subtract(Duration(minutes: minutes)) : DateTime(day.year, day.month, day.day, 18);
        final session = WorkoutSession()
          ..title = name
          ..startTime = start.isBefore(day) ? day : start
          ..durationMinutes = minutes
          ..perceivedExertion = effort ?? 7;
        session.endTime = session.startTime.add(Duration(minutes: minutes));
        WorkoutService.setExercises(session, exercises);
        await WorkoutService(isar).saveSession(session);
      },
      details: [
        'Workout on ${_dayText.format(day)}, $minutes min${effort == null ? '' : ', effort $effort of 10'}',
        for (final e in exercises) '${e.name}: ${e.sets.map((s) => s.label).join(', ')}',
      ],
    );
  }

  Future<ProposedAction> _note(Map<String, dynamic> a) async {
    final text = _string(a, 'text', max: KnowledgeService.maxLength);
    final kind = _pick(NoteKind.values, a['kind'], 'kind');
    return ProposedAction(ActionKind.note, text, () => KnowledgeService(isar).save(text, kind), details: ['Note under ${kind.label}']);
  }

  /// The model sends arguments as JSON text.
  static Map<String, dynamic> decode(Object? arguments) {
    if (arguments is Map<String, dynamic>) return arguments;
    try {
      final json = jsonDecode(arguments is String && arguments.trim().isNotEmpty ? arguments : '{}');
      if (json is Map<String, dynamic>) return json;
    } on FormatException {
      // Said below
    }
    throw const BadAction('the arguments must be a JSON object');
  }
}
