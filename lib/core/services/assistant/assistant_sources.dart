import 'package:intl/intl.dart';
import 'package:isar_community/isar.dart';
import '../../models/daily_plan.dart';
import '../../models/idea.dart';
import '../../models/knowledge_note.dart';
import '../../models/need.dart';
import '../../models/project.dart';
import '../daily_plan_service.dart';
import '../ledger_service.dart';
import '../sleep_intelligence_service.dart';
import '../time_audit_service.dart';
import '../week_record_service.dart';
import '../workout_service.dart';
import 'knowledge_service.dart';

/// What the assistant may read, each only when a question needs it. This list is the whole of it:
/// money, bank messages, contacts, keys and the hourly rate are in none of these.
enum AssistantSource {
  today('today', 'Today’s plan and tasks', 'priorities for today and tomorrow, open tasks'),
  week('week', 'Your week and calendar', 'free hours left, commitments, calendar event titles and times this week'),
  focus('focus', 'Focus and priorities', 'focus hours and finished priorities, this week and last'),
  sleep('sleep', 'Sleep', 'hours and quality for the last two weeks'),
  workouts('workouts', 'Workouts and routines', 'routines, recent workouts with sets, bests, and notes on goals, injuries and equipment'),
  lists('lists', 'Needs and ideas', 'things to buy or fix, parked ideas'),
  projects('projects', 'Projects', 'project names and status'),
  notes('notes', 'Your notes', 'everything the user asked you to remember');

  final String id;
  final String label;
  final String covers;
  const AssistantSource(this.id, this.label, this.covers);
}

class AssistantReader {
  final Isar isar;
  final DateTime Function() clock;
  AssistantReader(this.isar, {this.clock = DateTime.now});

  static const _maxLength = 4500; // Groq's free plan allows few words a minute

  /// Titles are the user's own words or come from a calendar: one line each, and not too long.
  static String line(String text, [int max = 120]) {
    final flat = text.replaceAll(RegExp(r'\s+'), ' ').trim();
    return flat.length <= max ? flat : '${flat.substring(0, max)}…';
  }

  static String noteLines(Iterable<KnowledgeNote> notes) =>
      notes.map((n) => '- [${n.kind.name}] ${line(n.text, KnowledgeService.maxLength)}').join('\n');

  Future<String> read(AssistantSource source) async {
    final text = await switch (source) {
      AssistantSource.today => _today(),
      AssistantSource.week => _week(),
      AssistantSource.focus => _focus(),
      AssistantSource.sleep => _sleep(),
      AssistantSource.workouts => _workouts(),
      AssistantSource.lists => _lists(),
      AssistantSource.projects => _projects(),
      AssistantSource.notes => _notes(),
    };
    return text.length <= _maxLength ? text : '${text.substring(0, _maxLength)}\n(cut short)';
  }

  static final _date = DateFormat('EEE d MMM');
  static String _hours(double h) => '${plainNumber(h)}h';

  Future<String> _today() async {
    final service = DailyPlanService(isar);
    final now = clock();
    String plan(DailyPlan? p) {
      final items = [
        if (p != null)
          for (final (title, done) in [(p.peak1Title, p.peak1Completed), (p.peak2Title, p.peak2Completed)])
            if (title.trim().isNotEmpty) '${line(title)} (${done ? 'done' : 'not done'})',
      ];
      return items.isEmpty ? 'none set' : items.join('; ');
    }

    final tasks = await service.getOpenTasks();
    return [
      'Priorities today: ${plan(await service.getPlanFor(now))}',
      'Priorities tomorrow: ${plan(await service.getPlanFor(DateTime(now.year, now.month, now.day + 1)))}',
      'Open tasks (${tasks.length}):${tasks.isEmpty ? ' none' : ''}',
      for (final t in tasks.take(25)) '- ${line(t.title)}',
    ].join('\n');
  }

  Future<String> _week() async {
    final now = clock();
    final week = await LedgerService(isar).calculateWeeklyBreakdown();
    final left = week.leftFrom(now);
    final ahead = week.events.where((e) => e.end.isAfter(now)).take(25);
    return [
      'Until Sunday night: ${_hours(left.free)} free, ${_hours(left.booked)} booked.',
      'Every week: ${week.recurring.isEmpty ? 'no commitments' : week.recurring.map((b) => '${line(b.title)} ${_hours(b.hoursPerWeek)}').join('; ')}',
      if (week.oneOff.isNotEmpty) 'This week only: ${week.oneOff.map((o) => '${line(o.title)} ${_hours(o.hours)} on ${o.date}').join('; ')}',
      if (!week.calendarConnected)
        week.calendarFailed ? 'Calendar: could not be read, so events are missing.' : 'Calendar: not connected.'
      else ...[
        'Calendar events still to come:${ahead.isEmpty ? ' none' : ''}',
        for (final e in ahead) '- ${DateFormat('EEE d MMM HH:mm').format(e.start)}–${DateFormat('HH:mm').format(e.end)} ${line(e.title, 80)}',
      ],
    ].join('\n');
  }

  Future<String> _focus() async {
    final service = WeekRecordService(isar);
    final start = WeekRecordService.weekOf(clock());
    String words(WeekRecord w) => '${_hours(w.focusTotal)} focus, ${w.goalsDone} of ${w.goalsSet} priorities done'
        '${w.sessions.isEmpty ? '' : ', mostly ${w.sessions.take(4).map((s) => '${line(s.$1, 60)} ${_hours(s.$2)}').join('; ')}'}';
    return 'This week so far: ${words(await service.load(start))}\n'
        'Last week: ${words(await service.load(DateTime(start.year, start.month, start.day - 7)))}';
  }

  Future<String> _sleep() async {
    final logs = await SleepIntelligenceService(isar).getRecentLogs();
    final usual = await TimeAuditService().getSleepBaseline();
    return [
      'Usual sleep set by the user: ${_hours(usual)}',
      if (logs.isEmpty) 'No sleep logged in the last two weeks',
      for (final l in logs) '- ${_date.format(l.date)}: ${_hours(l.hoursSlept)}, quality ${l.qualityRating} of 5',
    ].join('\n');
  }

  Future<String> _workouts() async {
    final service = WorkoutService(isar);
    final routines = await service.routines();
    final next = await service.nextRoutine();
    final sessions = await service.getRecentSessions(limit: 6);
    final progress = await service.progress();
    final notes = [
      for (final n in await KnowledgeService(isar).all())
        if (n.kind == NoteKind.health || n.kind == NoteKind.equipment || n.kind == NoteKind.goal) n,
    ];
    return [
      if (notes.isNotEmpty) 'Notes to respect:\n${noteLines(notes.take(12))}',
      'Goal: ${await service.weeklyGoal()} workouts a week. Done this week: ${(await service.getWeeklyStats(clock())).sessionsCount}',
      'Routines:${routines.isEmpty ? ' none' : ''}',
      for (final r in routines.take(8))
        '- ${line(r.name, 60)}${r.id == next?.id ? ' (next)' : ''}: ${r.exercises.map((e) => '${line(e.name, 60)} ${e.label}').join(', ')}',
      'Last workouts, newest first:${sessions.isEmpty ? ' none' : ''}',
      for (final s in sessions)
        '- ${_date.format(s.startTime)} ${line(s.title, 60)}, ${s.durationMinutes} min, effort ${s.perceivedExertion} of 10'
            '${s.exercises.isEmpty ? '' : ': ${s.exercises.map((e) => '${line(e.name, 60)} ${e.done.map((x) => x.label).join('/')}').join('; ')}'}'
            '${s.notes.trim().isEmpty ? '' : '. Note: ${line(s.notes)}'}',
      if (progress.isNotEmpty) 'Bests: ${progress.take(12).map((p) => '${line(p.name, 60)} ${p.best.label}').join('; ')}',
    ].join('\n');
  }

  Future<String> _lists() async {
    // What things cost is money, so it stays here
    final needs = [
      for (final n in await isar.needs.where().sortByUpdatedAtDesc().findAll())
        if (n.status != NeedStatus.bought && n.status != NeedStatus.dropped) n,
    ];
    final ideas = await isar.ideas.filter().statusEqualTo('Parked').sortByCreatedAtDesc().findAll();
    return [
      'Needs:${needs.isEmpty ? ' none' : ''}',
      for (final n in needs.take(20)) '- ${line(n.title)} (${n.type.name}, ${n.urgency.name})',
      'Parked ideas:${ideas.isEmpty ? ' none' : ''}',
      for (final i in ideas.take(20)) '- ${line(i.title)}',
    ].join('\n');
  }

  Future<String> _projects() async {
    final projects = await isar.projects.where().sortByCreatedAtDesc().findAll();
    if (projects.isEmpty) return 'No projects';
    return [
      for (final p in projects.take(12))
        '- ${line(p.title, 60)} (${p.status}): ${line(p.description)}'
            '${p.plannedCapabilities.isEmpty ? '' : '. Planned: ${p.plannedCapabilities.take(5).map((c) => line(c, 60)).join(', ')}'}',
    ].join('\n');
  }

  Future<String> _notes() async {
    final notes = await KnowledgeService(isar).all();
    return notes.isEmpty ? 'No notes yet' : noteLines(notes.take(40));
  }
}
