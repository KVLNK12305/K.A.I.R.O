import 'package:isar_community/isar.dart';
import '../../models/message_format.dart';

/// Part of a message, as positions in its text.
typedef Span = ({int start, int end});

/// What the user pointed at in a message.
class MessageLesson {
  final bool ignore;
  final bool ignoreSender;

  /// 'DEBIT', 'CREDIT' or '' for a balance on its own.
  final String direction;
  final Span? amount;
  final Span? balance;
  final Span? account;
  final Span? payee;

  const MessageLesson({
    this.ignore = false,
    this.ignoreSender = false,
    this.direction = '',
    this.amount,
    this.balance,
    this.account,
    this.payee,
  });
}

class MessageReading {
  final bool ignore;
  final String direction;
  final double? amount;
  final double? balance;
  final String? account;
  final String? payee;
  const MessageReading({this.ignore = false, this.direction = '', this.amount, this.balance, this.account, this.payee});
}

class MessageFormatService {
  final Isar isar;
  MessageFormatService(this.isar);

  /// "VM-ANYBNK-S" and "JD-ANYBNK" come from the same sender.
  static String senderKey(String title) {
    final parts = title.trim().toUpperCase().split('-');
    return parts.length > 1 ? parts[1] : parts.first;
  }

  /// Banks send from a name or a short code. A full phone number is a person.
  static bool isPerson(String title) => RegExp(r'^\+?\d[\d\s-]{8,}$').hasMatch(title.trim());

  static const _calendar = {
    'jan', 'feb', 'mar', 'apr', 'may', 'jun', 'jul', 'aug', 'sep', 'sept', 'oct', 'nov', 'dec', //
    'january', 'february', 'march', 'april', 'june', 'july', 'august', 'september', 'october', 'november', 'december',
    'mon', 'tue', 'wed', 'thu', 'fri', 'sat', 'sun', 'am', 'pm', 'today', 'yesterday',
  };

  /// The words that stay the same from one message to the next: no numbers, UPI IDs, dates or [payee].
  static List<String> fixedWords(String body, {Span? payee}) {
    final text = payee == null ? body : body.replaceRange(payee.start, payee.end, ' ');
    final words = <String>{};
    for (final m in RegExp(r'[A-Za-z0-9._-]+@[A-Za-z0-9]+|[\p{L}\p{M}\p{N}]+', unicode: true).allMatches(text)) {
      final w = m.group(0)!.toLowerCase();
      if (w.contains('@') || w.contains(RegExp(r'\d')) || _calendar.contains(w)) continue;
      words.add(w);
    }
    return words.toList()..sort();
  }

  static String _generalise(String text) => RegExp('$_money|\\s+|[A-Za-z]+|.', dotAll: true).allMatches(text).map((m) {
        final t = m.group(0)!;
        if (RegExp(r'^\d').hasMatch(t)) return _money;
        if (t.trim().isEmpty) return r'\s+';
        if (_calendar.contains(t.toLowerCase())) return '[A-Za-z]+';
        return RegExp.escape(t);
      }).join();

  /// Finds the same part in other messages by the text around it. Uses as little of that text as
  /// still points at the right place.
  static String? _patternFor(String body, Span part, String capture, {Span? payee, bool closed = false}) {
    final value = body.substring(part.start, part.end);
    for (final reach in [12, 24, 48, body.length]) {
      var from = part.start - reach;
      if (from < 0) from = 0;
      while (from > 0 && body[from - 1].trim().isNotEmpty) {
        from--;
      }
      String before;
      if (payee != null && payee.end <= part.start && payee.end > from) {
        // The name in between changes from message to message.
        final lead = payee.start > from ? _generalise(body.substring(from, payee.start)) : '';
        before = '$lead.+?${_generalise(body.substring(payee.end, part.start))}';
      } else {
        before = _generalise(body.substring(from, part.start));
      }
      var after = '';
      if (closed) {
        final until = (part.end + reach).clamp(0, body.length);
        after = part.end >= body.length ? r'\s*$' : _generalise(body.substring(part.end, until));
      }
      final pattern = '${from == 0 ? '^' : ''}$before($capture)$after';
      if (RegExp(pattern, dotAll: true).firstMatch(body)?.group(1) == value) return pattern;
    }
    return null;
  }

  static const _money = r'\d[\d,]*(?:\.\d+)?';

  static MessageFormat learn(String title, String body, MessageLesson lesson) {
    final format = MessageFormat()
      ..sender = senderKey(title)
      ..ignore = lesson.ignore
      ..direction = lesson.direction;
    if (lesson.ignore) return format..words = lesson.ignoreSender ? [] : fixedWords(body);
    String? pattern(Span? s, String capture, {bool closed = false}) =>
        s == null ? null : _patternFor(body, s, capture, payee: s == lesson.payee ? null : lesson.payee, closed: closed);
    return format
      ..words = fixedWords(body, payee: lesson.payee)
      ..amountPattern = pattern(lesson.amount, _money)
      ..balancePattern = pattern(lesson.balance, _money)
      ..accountPattern = pattern(lesson.account, r'\d{3,}')
      ..payeePattern = pattern(lesson.payee, '.+?', closed: true);
  }

  /// Reads a message the way the user taught, or returns null if no lesson fits it exactly.
  static MessageReading? read(List<MessageFormat> formats, String title, String body) {
    final sender = senderKey(title);
    for (final f in formats) {
      if (f.sender != sender) continue;
      if (f.ignore) {
        if (f.words.isEmpty || _same(f.words, fixedWords(body))) return const MessageReading(ignore: true);
        continue;
      }
      Match? find(String? p) => p == null ? null : RegExp(p, dotAll: true).firstMatch(body);
      double? money(String? p) => double.tryParse(find(p)?.group(1)?.replaceAll(',', '') ?? '');

      final payee = find(f.payeePattern)?.group(1);
      if (f.payeePattern != null && payee == null) continue;
      final at = payee == null ? -1 : body.indexOf(payee);
      if (!_same(f.words, fixedWords(body, payee: at < 0 ? null : (start: at, end: at + payee!.length)))) continue;

      final amount = money(f.amountPattern), balance = money(f.balancePattern);
      if ((f.amountPattern != null && amount == null) || (f.balancePattern != null && balance == null)) continue;
      return MessageReading(
        direction: f.direction,
        amount: amount,
        balance: balance,
        account: find(f.accountPattern)?.group(1),
        payee: payee?.trim(),
      );
    }
    return null;
  }

  static bool _same(List<String> a, List<String> b) => a.length == b.length && a.toSet().containsAll(b);

  /// Newest lessons first, so a correction wins over what it corrects.
  Future<List<MessageFormat>> formats() => isar.messageFormats.where().sortByCreatedAtDesc().findAll();

  Future<List<UnreadMessage>> unread() => isar.unreadMessages.where().sortByTimestampDesc().findAll();

  Future<void> saveUnread(List<UnreadMessage> messages) async {
    if (messages.isNotEmpty) await isar.writeTxn(() => isar.unreadMessages.putAllByKey(messages));
  }

  static UnreadMessage unreadFrom(String title, String body, DateTime at) => UnreadMessage()
    ..key = '${senderKey(title)}|$body'
    ..sender = senderKey(title)
    ..title = title
    ..body = body
    ..timestamp = at;
}
