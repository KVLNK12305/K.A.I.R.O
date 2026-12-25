import 'dart:async';
import 'package:flutter_test/flutter_test.dart';
import 'package:kairo/core/models/knowledge_note.dart';
import 'package:kairo/core/models/task.dart';
import 'package:kairo/core/services/ai_service.dart';
import 'package:kairo/core/services/assistant/assistant_actions.dart';
import 'package:kairo/core/services/assistant/assistant_service.dart';
import 'package:kairo/core/services/assistant/knowledge_service.dart';
import 'package:kairo/features/assistant/assistant_page.dart';
import 'package:kairo/features/assistant/knowledge_page.dart';
import 'package:kairo/main.dart' as app;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'support/pages.dart';

class _Assistant implements AssistantService {
  final Future<AssistantReply> Function() answer;
  final asked = <(String, List<(String, String)>)>[];
  _Assistant(this.answer);

  @override
  DateTime Function() get clock => DateTime.now;

  @override
  Future<AssistantReply> ask(String question, {List<(String, String)> history = const []}) {
    asked.add((question, history));
    return answer();
  }
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  Future<_Assistant> open(WidgetTester t, Future<AssistantReply> Function() answer, {String? question, double textScale = 1, Size size = const Size(412, 915)}) async {
    fakeSecrets({'groq_api_key': 'test-key'});
    final assistant = _Assistant(answer);
    final container = ProviderContainer(retry: (_, _) => null, overrides: [assistantServiceProvider.overrideWithValue(assistant)]);
    addTearDown(container.dispose);
    await openPage(t, AssistantPage(question: question), container: container, textScale: textScale, size: size);
    return assistant;
  }

  Future<AssistantReply> suggestions() async => AssistantReply(
        'Your week is full until Thursday, so keep today light. Pull is next, and Friday morning is free.',
        actions: [
          await AssistantActions(app.isar).propose('add_task', {'title': 'Pack the gym bag'}),
          await AssistantActions(app.isar).propose('save_routine', {
            'name': 'Pull',
            'split': 'Pull',
            'exercises': [
              {'name': 'Pull-up', 'sets': 3, 'reps': 8},
              {'name': 'Barbell row', 'sets': 3, 'reps': 10},
            ],
          }),
        ],
        sent: const [('Your week and calendar', '20h free'), ('Workouts and routines', 'Routines: none')],
      );

  testWidgets('asks for a key first', (t) async {
    fakeSecrets();
    await openPage(t, const AssistantPage());
    expect(find.text('Add key'), findsOneWidget);
    expect(find.byType(TextField), findsNothing);
    await shoot('ask_no_key');
    await closePage(t);
  });

  testWidgets('a suggestion is saved once when approved, and never when declined', (t) async {
    final assistant = await open(t, suggestions);
    await shoot('ask_empty');
    await tapOn(t, find.text('Is my week too full?'));
    await shoot('ask_answer');
    expect(await t.runAsync(() => app.isar.tasks.count()), 0);
    await t.ensureVisible(find.text('Save').first);
    await t.pump();
    await t.tap(find.text('Save').first);
    await t.tap(find.text('Save').first, warnIfMissed: false);
    await settlePage(t);
    await tapOn(t, find.text('No thanks'));
    expect(find.text('Saved'), findsOneWidget);
    expect(find.text('Not saved'), findsOneWidget);
    expect(await t.runAsync(() => app.isar.tasks.count()), 1);
    await shoot('ask_decided');

    await t.enterText(find.byType(TextField), 'And tomorrow?');
    await t.pump();
    await tapOn(t, find.byTooltip('Send'));
    final history = assistant.asked.last.$2.single.$2;
    expect(history, allOf(contains('approved'), contains('declined')));
    await closePage(t);
  });

  testWidgets('shows exactly what was sent', (t) async {
    await open(t, suggestions, question: 'What should I train next?');
    await tapOn(t, find.textContaining('Sent: Your week and calendar'));
    expect(find.text('20h free'), findsOneWidget);
    await shoot('ask_sent');
    await closePage(t);
  });

  testWidgets('a problem says what it is and can be tried again', (t) async {
    var tries = 0;
    await open(t, () async => tries++ == 0 ? throw AiServiceException('Groq rate limit reached.') : const AssistantReply('Here you go.'),
        question: 'Hello');
    expect(find.text('Groq rate limit reached.'), findsOneWidget);
    await shoot('ask_problem');
    await tapOn(t, find.text('Try again'));
    expect(find.text('Here you go.'), findsOneWidget);
    expect(find.text('Hello'), findsOneWidget, reason: 'not asked twice on screen');
    await closePage(t);
  });

  testWidgets('waits without letting another question in', (t) async {
    final wait = Completer<AssistantReply>();
    final assistant = await open(t, () => wait.future, question: 'Hello');
    expect(find.text('Reading what it needs'), findsOneWidget);
    await t.enterText(find.byType(TextField), 'Another');
    await t.pump();
    await t.tap(find.byTooltip('Send'));
    expect(assistant.asked, hasLength(1));
    wait.complete(const AssistantReply('Done.'));
    await settlePage(t);
    await closePage(t);
  });

  testWidgets('notes can be added, changed and deleted', (t) async {
    fakeSecrets();
    await openPage(t, const KnowledgePage());
    await tapOn(t, find.text('Add note'));
    await tapOn(t, find.text('Health and injuries'));
    await t.enterText(find.byType(TextField), 'Sore left knee');
    await tapOn(t, find.text('Save note'));
    expect(find.text('Sore left knee'), findsOneWidget);
    await shoot('notes');
    await tapOn(t, find.text('Sore left knee'));
    await t.enterText(find.byType(TextField), 'Knee is better');
    await tapOn(t, find.text('Save note'));
    final notes = await t.runAsync(() => KnowledgeService(app.isar).all());
    expect((notes!.single.text, notes.single.kind), ('Knee is better', NoteKind.health));
    await tapOn(t, find.text('Knee is better'));
    await t.ensureVisible(find.text('Hold to delete'));
    final hold = await t.startGesture(t.getCenter(find.text('Hold to delete')));
    for (var i = 0; i < 12; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
    await hold.up();
    await settlePage(t);
    expect(await t.runAsync(() => app.isar.knowledgeNotes.count()), 0);
    await closePage(t);
  });

  testWidgets('fits a small phone with large text', (t) async {
    await open(t, suggestions, question: 'What should I train next?', textScale: 2, size: smallPhone);
    await shoot('ask_small');
    await scrollThrough(t);
    expect(t.takeException(), isNull);
    await closePage(t);
  });
}
