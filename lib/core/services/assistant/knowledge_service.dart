import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:isar_community/isar.dart';
import '../../models/knowledge_note.dart';
import '../../../main.dart';

extension NoteKindText on NoteKind {
  String get label => switch (this) {
        NoteKind.goal => 'Goals',
        NoteKind.health => 'Health and injuries',
        NoteKind.equipment => 'Equipment',
        NoteKind.preference => 'Preferences',
        NoteKind.about => 'About you',
      };
}

/// What the user has told the assistant to remember.
class KnowledgeService {
  final Isar isar;
  KnowledgeService(this.isar);

  static const maxLength = 500;

  Future<List<KnowledgeNote>> all() => isar.knowledgeNotes.where().sortByUpdatedAtDesc().findAll();

  Future<KnowledgeNote> save(String text, NoteKind kind, {KnowledgeNote? note}) async {
    final clean = text.trim();
    if (clean.isEmpty) throw ArgumentError('A note needs some text');
    final saved = (note ?? KnowledgeNote())
      ..text = clean.length > maxLength ? clean.substring(0, maxLength) : clean
      ..kind = kind
      ..updatedAt = DateTime.now();
    await isar.writeTxn(() => isar.knowledgeNotes.put(saved));
    return saved;
  }

  Future<void> delete(Id id) => isar.writeTxn(() => isar.knowledgeNotes.delete(id));

  static const _common = {
    'the', 'and', 'for', 'what', 'should', 'how', 'can', 'you', 'with', 'this', 'that', 'have', 'today', 'week', 'about', 'are',
    'my', 'me', 'do', 'is', 'it', 'to', 'of', 'in', 'on', 'at', 'be', 'or', 'an', 'as', 'so', 'we', 'not', 'was', 'will', 'from',
  };

  static Set<String> _words(String text) => {
        for (final m in RegExp(r'[\p{L}\p{M}\p{N}]+', unicode: true).allMatches(text.toLowerCase()))
          if (m[0]!.length > 1 && !_common.contains(m[0])) _stem(m[0]!),
      };

  static String _stem(String w) => w.length > 5 && w.endsWith('ing')
      ? w.substring(0, w.length - 3)
      : (w.length > 3 && w.endsWith('s') ? w.substring(0, w.length - 1) : w);

  /// The notes that share words with [question], best first. Chosen on the phone.
  static List<KnowledgeNote> matching(List<KnowledgeNote> notes, String question, {int limit = 6}) {
    final wanted = _words(question);
    final scored = [
      for (final n in notes)
        if (_words('${n.text} ${n.kind.label}').intersection(wanted).length case final score when score > 0) (n, score),
    ]..sort((a, b) => b.$2.compareTo(a.$2));
    return [for (final (n, _) in scored.take(limit)) n];
  }
}

final knowledgeServiceProvider = Provider((_) => KnowledgeService(isar));
final knowledgeNotesProvider = FutureProvider<List<KnowledgeNote>>((ref) => ref.watch(knowledgeServiceProvider).all());
