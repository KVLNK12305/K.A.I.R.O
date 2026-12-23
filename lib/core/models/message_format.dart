import 'package:isar_community/isar.dart';

part 'message_format.g.dart';

/// How to read one kind of bank message, learned from the user pointing at its parts.
@collection
class MessageFormat {
  Id id = Isar.autoIncrement;

  @Index()
  late String sender;

  /// The fixed words of the message. A message must have exactly these to be read this way,
  /// so anything different is asked about, never guessed.
  List<String> words = [];

  /// Not about a payment. With no [words], nothing from this sender is.
  bool ignore = false;

  /// 'DEBIT', 'CREDIT', or '' when the message only reports a balance.
  String direction = '';

  String? amountPattern;
  String? balancePattern;
  String? accountPattern;
  String? payeePattern;

  DateTime createdAt = DateTime.now();

  MessageFormat();
}

/// A bank message we couldn't read, waiting for the user to explain it.
@collection
class UnreadMessage {
  Id id = Isar.autoIncrement;

  @Index(unique: true, replace: true)
  late String key;

  late String sender;
  late String title;
  late String body;
  late DateTime timestamp;

  UnreadMessage();
}
