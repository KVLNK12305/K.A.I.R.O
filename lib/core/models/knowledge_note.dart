import 'package:isar_community/isar.dart';

part 'knowledge_note.g.dart';

enum NoteKind { goal, health, equipment, preference, about }

/// Something the user wants the assistant to know. They can read, change and delete every one.
@collection
class KnowledgeNote {
  Id id = Isar.autoIncrement;

  late String text;

  @Enumerated(EnumType.name)
  NoteKind kind = NoteKind.about;

  DateTime createdAt = DateTime.now();
  DateTime updatedAt = DateTime.now();

  KnowledgeNote();
}
