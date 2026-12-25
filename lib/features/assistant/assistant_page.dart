import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import '../../Nav/smooth_page_route.dart';
import '../../core/services/assistant/assistant_actions.dart';
import '../../core/services/assistant/assistant_service.dart';
import '../../core/services/secret_store.dart';
import '../finance/widgets/money_state.dart';
import '../finance/widgets/money_style.dart';
import '../profile/key_page.dart';
import 'assistant_state.dart';
import 'knowledge_page.dart';

/// Ask about your plans, week, sleep and training, and approve what it suggests.
class AssistantPage extends ConsumerStatefulWidget {
  /// Asked straight away, for the shortcuts on other pages.
  final String? question;
  const AssistantPage({super.key, this.question});

  static Future<void> open(BuildContext context, [String? question]) =>
      Navigator.push(context, SmoothPageRoute<void>(page: AssistantPage(question: question)));

  @override
  ConsumerState<AssistantPage> createState() => _AssistantPageState();
}

class _AssistantPageState extends ConsumerState<AssistantPage> {
  final _text = TextEditingController();
  final _scroll = ScrollController();

  static const _ideas = [
    'What should I focus on today?',
    'Is my week too full?',
    'What should I train next?',
    'How has my sleep been?',
  ];

  @override
  void initState() {
    super.initState();
    if (widget.question case final q?) {
      Future.microtask(() async {
        if (await ref.read(groqReadyProvider.future).catchError((_) => false) && mounted) _ask(q);
      });
    }
  }

  @override
  void dispose() {
    _text.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _ask(String question) {
    if (question.trim().isEmpty || ref.read(assistantChatProvider.notifier).busy) return;
    _text.clear();
    FocusScope.of(context).unfocus();
    ref.read(assistantChatProvider.notifier).ask(question);
  }

  void _toEnd() => WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_scroll.hasClients) _scroll.jumpTo(_scroll.position.maxScrollExtent);
      });

  Future<void> _addKey() async {
    await Navigator.push(context, SmoothPageRoute<void>(page: const KeyPage(SecretStore.groq)));
    if (mounted) ref.invalidate(groqReadyProvider);
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(moneySettingsProvider); // Colours are read while building
    ref.listen(assistantChatProvider, (before, now) {
      if (before?.length != now.length || before!.last.waiting != now.last.waiting) _toEnd();
    });
    final chat = ref.watch(assistantChatProvider);
    final ready = ref.watch(groqReadyProvider).value;
    final notifier = ref.read(assistantChatProvider.notifier);
    return Scaffold(
      backgroundColor: Money.page,
      appBar: moneyAppBar('Ask', actions: [
        IconButton(
          onPressed: () => Navigator.push(context, SmoothPageRoute<void>(page: const KnowledgePage())),
          tooltip: 'Your notes',
          icon: const Icon(Icons.bookmarks_outlined),
        ),
        if (chat.isNotEmpty)
          IconButton(onPressed: notifier.canClear ? notifier.clear : null, tooltip: 'Start over', icon: const Icon(Icons.refresh_rounded)),
      ]),
      body: ready == null
          ? const SizedBox.shrink()
          : !ready
              ? _needsKey()
              : Column(
                  children: [
                    Expanded(
                      child: ListView(
                        controller: _scroll,
                        padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                        children: [
                          if (chat.isEmpty) ..._welcome(),
                          for (final (i, e) in chat.indexed) _Answer(i, e, onRetry: () => _ask(e.question)),
                        ],
                      ),
                    ),
                    SafeArea(
                      top: false,
                      minimum: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Expanded(
                            child: MoneyField(controller: _text, label: 'Ask or tell it something', maxLines: 5, onChanged: (_) => setState(() {})),
                          ),
                          const SizedBox(width: 8),
                          Padding(
                            padding: const EdgeInsets.only(bottom: 4),
                            child: RoundButton(Icons.arrow_upward_rounded, 'Send',
                                onPressed: _text.text.trim().isEmpty || notifier.busy ? null : () => _ask(_text.text)),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
    );
  }

  Widget _needsKey() => ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text('Add a Groq key to start', style: Money.title),
          const SizedBox(height: 8),
          Text(
            'Answers come from Groq over the internet, using your own key. It only gets what a question needs, and never your money, bank messages or contacts.',
            style: Money.caption,
          ),
          const SizedBox(height: 20),
          MoneyButton('Add key', icon: Icons.key_rounded, onPressed: _addKey),
        ],
      );

  List<Widget> _welcome() => [
        Text('What do you need?', style: Money.number(36, weight: 800)),
        const SizedBox(height: 4),
        Text('It can read your plans, week, sleep, workouts and notes, and suggest changes. Nothing is saved until you approve it. Your money is never sent.',
            style: Money.caption),
        const SizedBox(height: 20),
        MoneyGroup([
          for (final q in _ideas)
            MoneyRow(
              leading: Icon(Icons.arrow_outward_rounded, size: 20, color: Money.accent),
              title: q,
              onTap: () => _ask(q),
            ),
        ]),
      ];
}

class _Answer extends ConsumerWidget {
  final int index;
  final Exchange exchange;
  final VoidCallback onRetry;
  const _Answer(this.index, this.exchange, {required this.onRetry});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final e = exchange;
    return Padding(
      padding: const EdgeInsets.only(bottom: 28),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Align(
            alignment: Alignment.centerRight,
            child: Container(
              margin: const EdgeInsets.only(left: 40),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: BoxDecoration(color: Money.raised, borderRadius: BorderRadius.circular(20)),
              child: Text(e.question, style: Money.body),
            ),
          ),
          const SizedBox(height: 16),
          if (e.waiting)
            Semantics(
              liveRegion: true,
              child: Row(children: [
                SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Money.accent)),
                const SizedBox(width: 12),
                Expanded(child: Text('Reading what it needs', style: Money.caption)),
              ]),
            ),
          if (e.problem case final problem?) ...[
            Semantics(liveRegion: true, child: Text(problem, style: Money.caption.copyWith(color: Money.problem))),
            const SizedBox(height: 8),
            MoneyButton('Try again', primary: false, onPressed: onRetry),
          ],
          if (e.reply case final reply?) ...[
            Semantics(liveRegion: true, child: SelectableText(reply.text, style: Money.body.copyWith(fontWeight: FontWeight.w500, fontVariations: const [FontVariation('wght', 500), FontVariation('wdth', 100)]))),
            for (final (i, action) in reply.actions.indexed) ...[
              const SizedBox(height: 12),
              _Suggestion(
                action,
                e.actions[i],
                onApprove: () => ref.read(assistantChatProvider.notifier).approve(index, i),
                onDecline: () => ref.read(assistantChatProvider.notifier).decline(index, i),
              ),
            ],
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(
                onPressed: () => _showSent(context, reply.sent),
                style: TextButton.styleFrom(
                    foregroundColor: Money.muted, textStyle: Money.meta, padding: EdgeInsets.zero, minimumSize: const Size(48, 48), alignment: Alignment.centerLeft),
                child: Text(reply.sent.isEmpty ? 'Sent: only this conversation' : 'Sent: ${reply.sent.map((s) => s.$1).join(', ')}'),
              ),
            ),
          ],
        ],
      ),
    );
  }

  void _showSent(BuildContext context, List<(String, String)> sent) => showMoneySheet<void>(
        context,
        title: 'What was sent to Groq',
        note: 'Your question and the last few messages here${sent.isEmpty ? '. Nothing else.' : ', and this from your phone:'}',
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final (label, text) in sent) ...[
              Text(label, style: Money.button),
              const SizedBox(height: 4),
              Text(text, style: Money.caption),
              const SizedBox(height: 20),
            ],
          ],
        ),
      );
}

class _Suggestion extends StatelessWidget {
  final ProposedAction action;
  final ActionState state;
  final VoidCallback onApprove, onDecline;
  const _Suggestion(this.action, this.state, {required this.onApprove, required this.onDecline});

  static IconData _icon(ActionKind kind) => switch (kind) {
        ActionKind.priority => Icons.flag_outlined,
        ActionKind.task => Icons.check_box_outlined,
        ActionKind.need => Icons.inventory_2_outlined,
        ActionKind.idea => Icons.lightbulb_outline_rounded,
        ActionKind.commitment => Icons.repeat_rounded,
        ActionKind.sleep => Icons.bedtime_outlined,
        ActionKind.routine || ActionKind.workout => Icons.fitness_center_rounded,
        ActionKind.note => Icons.bookmark_border_rounded,
      };

  @override
  Widget build(BuildContext context) {
    final open = state == ActionState.waiting || state == ActionState.saving || state == ActionState.failed;
    return MoneyCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              RoundIcon(_icon(action.kind), open ? Money.accent : Money.raised),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(action.title, style: Money.body),
                    for (final d in action.details) Text(d, style: Money.caption),
                    if (action.replaces case final old?) Text('Replaces $old', style: Money.caption.copyWith(color: Money.accent)),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (state == ActionState.failed)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text('That couldn’t be saved', style: Money.caption.copyWith(color: Money.problem)),
            ),
          if (open)
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                MoneyButton(action.replaces == null ? 'Save' : 'Replace',
                    icon: Icons.check_rounded, onPressed: state == ActionState.saving ? null : onApprove),
                MoneyButton('No thanks', primary: false, onPressed: state == ActionState.saving ? null : onDecline),
              ],
            )
          else
            Semantics(
              liveRegion: true,
              child: Text(state == ActionState.saved ? 'Saved' : 'Not saved',
                  style: Money.button.copyWith(color: state == ActionState.saved ? Money.received : Money.muted)),
            ),
        ],
      ),
    );
  }
}

/// A line on another page that opens the assistant with a question.
class AskRow extends StatelessWidget {
  final String question;
  const AskRow(this.question, {super.key});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 16),
        child: MoneyGroup([
          MoneyRow(
            leading: Icon(Icons.auto_awesome_outlined, size: 20, color: Money.accent),
            title: question,
            subtitle: 'Ask Groq',
            trailing: Icon(Icons.chevron_right_rounded, color: Money.muted),
            onTap: () => AssistantPage.open(context, question),
          ),
        ]),
      );
}
