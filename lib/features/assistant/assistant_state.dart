import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/providers/needs_provider.dart';
import '../../core/services/ai_service.dart';
import '../../core/services/assistant/assistant_actions.dart';
import '../../core/services/assistant/assistant_service.dart';
import '../../core/services/assistant/knowledge_service.dart';
import '../../core/services/daily_plan_service.dart';
import '../../core/services/ledger_service.dart';
import '../../core/services/order_service.dart';
import '../../core/services/sleep_intelligence_service.dart';
import '../../core/services/workout_service.dart';

enum ActionState { waiting, saving, saved, declined, failed }

/// A question with its answer, or what went wrong.
class Exchange {
  final String question;
  final AssistantReply? reply;
  final String? problem;
  final List<ActionState> actions;
  const Exchange(this.question, {this.reply, this.problem, this.actions = const []});

  bool get waiting => reply == null && problem == null;

  /// What the model is told about it later, including what the user decided.
  String get remembered {
    final r = reply!;
    return [
      r.text,
      for (final (i, a) in r.actions.indexed)
        '(Suggested ${a.kind.name} “${a.title}”: ${switch (actions[i]) {
          ActionState.saved => 'the user approved it',
          ActionState.declined => 'the user declined it',
          _ => 'not decided',
        }})',
    ].join('\n');
  }
}

/// The conversation. Only kept while the app is open.
class AssistantChat extends Notifier<List<Exchange>> {
  @override
  List<Exchange> build() => const [];

  bool get busy => state.isNotEmpty && state.last.waiting;

  Future<void> ask(String question) async {
    final text = question.trim();
    if (text.isEmpty || busy) return;
    final history = [for (final e in state) if (e.reply != null) (e.question, e.remembered)];
    // A question that failed is replaced when it's asked again
    final before = [for (final e in state) if (e.problem == null || e.question != text) e];
    final waiting = Exchange(text);
    state = [...before, waiting];
    Exchange answer;
    try {
      final reply = await ref.read(assistantServiceProvider).ask(text, history: history);
      answer = Exchange(text, reply: reply, actions: List.filled(reply.actions.length, ActionState.waiting));
    } on AiServiceException catch (e) {
      answer = Exchange(text, problem: e.message);
    } catch (_) {
      answer = Exchange(text, problem: 'Something went wrong. Try again.');
    }
    // Cleared while waiting: leave it cleared
    if (ref.mounted) state = [for (final e in state) identical(e, waiting) ? answer : e];
  }

  void _mark(int exchange, int action, ActionState to) => state = [
        for (final (i, e) in state.indexed)
          i != exchange
              ? e
              : Exchange(e.question, reply: e.reply, actions: [for (final (j, s) in e.actions.indexed) j == action ? to : s]),
      ];

  Future<void> approve(int exchange, int action) async {
    final now = state[exchange].actions[action];
    if (now != ActionState.waiting && now != ActionState.failed) return; // A second tap must not save twice
    _mark(exchange, action, ActionState.saving);
    final proposal = state[exchange].reply!.actions[action];
    try {
      await proposal.save();
      if (!ref.mounted) return;
      _mark(exchange, action, ActionState.saved);
      _refresh(proposal.kind);
    } catch (_) {
      if (ref.mounted) _mark(exchange, action, ActionState.failed);
    }
  }

  void decline(int exchange, int action) => _mark(exchange, action, ActionState.declined);

  /// Not while something is being saved or answered.
  bool get canClear => state.isNotEmpty && !busy && !state.any((e) => e.actions.contains(ActionState.saving));
  void clear() {
    if (canClear) state = const [];
  }

  void _refresh(ActionKind kind) {
    switch (kind) {
      case ActionKind.priority:
        ref.invalidate(todayPlanProvider);
        ref.invalidate(tomorrowPlanProvider);
      case ActionKind.task:
        ref.invalidate(openTasksProvider);
      case ActionKind.need:
        ref.invalidate(needsSummaryProvider);
        ref.invalidate(filteredNeedsProvider);
      case ActionKind.idea:
        ref.invalidate(orderDiagnosticsProvider);
      case ActionKind.commitment:
        ref.invalidate(weeklyLedgerProvider);
      case ActionKind.sleep:
        ref.invalidate(todaySleepLogProvider);
        ref.invalidate(sleepIntelligenceProvider);
        ref.invalidate(weeklyLedgerProvider);
      case ActionKind.routine || ActionKind.workout:
        ref.invalidate(recentWorkoutsProvider);
        ref.invalidate(weeklyWorkoutStatsProvider);
        ref.invalidate(routinesProvider);
        ref.invalidate(nextRoutineProvider);
        ref.invalidate(exerciseProgressProvider);
      case ActionKind.note:
        ref.invalidate(knowledgeNotesProvider);
    }
  }
}

final assistantChatProvider = NotifierProvider<AssistantChat, List<Exchange>>(AssistantChat.new);
