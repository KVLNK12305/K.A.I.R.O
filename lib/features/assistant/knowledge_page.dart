import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import '../../core/models/knowledge_note.dart';
import '../../core/services/assistant/knowledge_service.dart';
import '../finance/widgets/money_motion.dart';
import '../finance/widgets/money_style.dart';

/// Everything the assistant has been asked to remember. All of it can be changed or deleted.
class KnowledgePage extends ConsumerWidget {
  const KnowledgePage({super.key});

  void _edit(BuildContext context, [KnowledgeNote? note]) =>
      showMoneySheet<void>(context, title: note == null ? 'Add note' : 'Edit note', child: _NoteSheet(note));

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final loaded = ref.watch(knowledgeNotesProvider);
    final notes = loaded.value ?? const <KnowledgeNote>[];
    return Scaffold(
      backgroundColor: Money.page,
      appBar: moneyAppBar('Your notes'),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          Text('Notes stay on this phone. The ones that fit a question are sent to Groq with it.', style: Money.caption),
          const SizedBox(height: 16),
          MoneyButton('Add note', icon: Icons.add_rounded, onPressed: () => _edit(context)),
          if (loaded.hasError) ...[
            const SizedBox(height: 24),
            Text('Couldn’t load your notes', style: Money.caption.copyWith(color: Money.problem)),
            const SizedBox(height: 8),
            MoneyButton('Try again', primary: false, onPressed: () => ref.invalidate(knowledgeNotesProvider)),
          ] else if (loaded.hasValue && notes.isEmpty) ...[
            const SizedBox(height: 24),
            Text('Nothing yet. Good first notes are a goal, an old injury, or what equipment you have.', style: Money.caption),
          ],
          for (final kind in NoteKind.values)
            if ([for (final n in notes) if (n.kind == kind) n] case final group when group.isNotEmpty) ...[
              MoneyHeading(kind.label),
              MoneyGroup([
                for (final n in group)
                  InkWell(
                    onTap: () => _edit(context, n),
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Row(children: [
                        Expanded(child: Text(n.text, style: Money.body)),
                        const SizedBox(width: 12),
                        Icon(Icons.chevron_right_rounded, color: Money.muted),
                      ]),
                    ),
                  ),
              ]),
            ],
        ],
      ),
    );
  }
}

class _NoteSheet extends ConsumerStatefulWidget {
  final KnowledgeNote? note;
  const _NoteSheet(this.note);

  @override
  ConsumerState<_NoteSheet> createState() => _NoteSheetState();
}

class _NoteSheetState extends ConsumerState<_NoteSheet> {
  late final _text = TextEditingController(text: widget.note?.text ?? '');
  late NoteKind _kind = widget.note?.kind ?? NoteKind.goal;
  String? _error;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final length = _text.text.trim().length;
    if (length == 0 || length > KnowledgeService.maxLength) {
      setState(() => _error = length == 0 ? 'Write something first' : 'Keep it under ${KnowledgeService.maxLength} letters');
      return;
    }
    await ref.read(knowledgeServiceProvider).save(_text.text, _kind, note: widget.note);
    _close();
  }

  void _close() {
    if (!mounted) return;
    ref.invalidate(knowledgeNotesProvider);
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          MoneyChoices<NoteKind>(
            options: [for (final k in NoteKind.values) (k, k.label)],
            selected: _kind,
            onSelected: (k) => setState(() => _kind = k),
          ),
          const SizedBox(height: 16),
          MoneyField(controller: _text, label: 'Note', maxLines: 6, error: _error),
          const SizedBox(height: 20),
          MoneyButton('Save note', icon: Icons.check_rounded, onPressed: _save),
          if (widget.note case final note?) ...[
            const SizedBox(height: 8),
            HoldToDelete(
              onDelete: () async {
                await ref.read(knowledgeServiceProvider).delete(note.id);
                _close();
              },
              question: 'Delete this note?',
              note: 'The assistant won’t know it any more.',
            ),
          ],
        ],
      );
}
