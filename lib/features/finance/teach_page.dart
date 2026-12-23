import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import '../../core/services/finance/message_format_service.dart';
import '../../core/services/finance/payment_notification_parser.dart';
import '../../core/services/financial_ledger_service.dart';
import 'widgets/category_style.dart' show inkOn;
import 'widgets/money_sheets.dart';
import 'widgets/money_style.dart';

enum _Kind { spent, received, balance, notPayment }

enum _Part {
  amount('Amount', Money.received),
  payee('Who', Color(0xFFFF6BD6)),
  balance('Balance', Money.saved),
  account('Account', Money.spent);

  final String label;
  final Color color;
  const _Part(this.label, this.color);
}

/// Shows a bank message and asks which part is what. One answer covers every message like it.
class TeachPage extends ConsumerStatefulWidget {
  final String title;
  final String body;

  /// Set when correcting a payment that was read wrongly.
  final int? eventId;
  const TeachPage({super.key, required this.title, required this.body, this.eventId});

  @override
  ConsumerState<TeachPage> createState() => _TeachPageState();
}

class _TeachPageState extends ConsumerState<TeachPage> {
  _Kind? _kind;
  _Part _active = _Part.amount;
  final _parts = <_Part, Span>{};
  bool _ignoreSender = false;
  bool _saving = false;

  /// Numbers stay whole ("1,250.50") so one tap picks the figure; words and UPI IDs are split at spaces.
  late final List<Span> _tokens = [
    for (final m in RegExp(r'\d[\d,]*(?:\.\d+)?(?![\d@A-Za-z])|[^\s\d:()=]+(?:\d[^\s:()=]*)?|\d[^\s:()=]*|[:()=]')
        .allMatches(widget.body))
      (start: m.start, end: m.end),
  ];

  @override
  void initState() {
    super.initState();
    final guess = PaymentNotificationParser.guess(widget.body);
    if (guess.amount != null) _parts[_Part.amount] = guess.amount!;
    if (guess.balance != null) _parts[_Part.balance] = guess.balance!;
    if (guess.account != null) _parts[_Part.account] = guess.account!;
  }

  String _text(Span s) => widget.body.substring(s.start, s.end);

  static bool _touches(Span a, Span b) => a.start < b.end && b.start < a.end;

  void _tap(Span token) {
    setState(() {
      final now = _parts[_active];
      if (_active == _Part.payee) {
        // Names can be several words: tap the first, then the last.
        if (now == null || _touches(now, token)) {
          now == null ? _parts[_active] = _trim(token) : _parts.remove(_active);
        } else {
          _parts[_active] = _trim((
            start: token.start < now.start ? token.start : now.start,
            end: token.end > now.end ? token.end : now.end,
          ));
        }
      } else {
        final number = RegExp(_active == _Part.account ? r'\d{3,}' : r'\d[\d,]*(?:\.\d+)?').firstMatch(_text(token));
        if (number == null) return;
        final span = (start: token.start + number.start, end: token.start + number.end);
        _parts.removeWhere((p, s) => p != _active && _touches(s, span));
        now == span ? _parts.remove(_active) : _parts[_active] = span;
      }
    });
  }

  Span _trim(Span s) {
    final end = _text(s).replaceFirst(RegExp(r'[.,;]+$'), '').length;
    return end == 0 ? s : (start: s.start, end: s.start + end);
  }

  bool get _isPayment => _kind == _Kind.spent || _kind == _Kind.received;

  String? get _missing => switch (_kind) {
        null => 'Choose what this message is',
        _Kind.spent || _Kind.received when !_parts.containsKey(_Part.amount) => 'Tap the amount in the message',
        _Kind.balance when !_parts.containsKey(_Part.balance) => 'Tap the balance in the message',
        _Kind.balance when !_parts.containsKey(_Part.account) => 'Tap the account number in the message',
        _ => null,
      };

  Future<void> _save() async {
    setState(() => _saving = true);
    final lesson = MessageLesson(
      ignore: _kind == _Kind.notPayment,
      ignoreSender: _ignoreSender,
      direction: switch (_kind) { _Kind.spent => 'DEBIT', _Kind.received => 'CREDIT', _ => '' },
      amount: _isPayment ? _parts[_Part.amount] : null,
      payee: _isPayment ? _parts[_Part.payee] : null,
      balance: _parts[_Part.balance],
      account: _parts[_Part.account],
    );
    final ledger = ref.read(financialLedgerServiceProvider);
    try {
      var settled = 1;
      if (widget.eventId != null) {
        await ledger.correctReading(widget.eventId!, lesson);
      } else {
        settled = await ledger.teach(widget.title, widget.body, lesson);
      }
      refreshMoney(ref);
      if (!mounted) return;
      if (settled > 1) showMoneyMessage(context, 'Got it. That sorted out $settled messages.');
      Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      showMoneyMessage(context, 'Couldn’t save that: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final sender = MessageFormatService.senderKey(widget.title);
    final shown = _kind == _Kind.balance ? const [_Part.balance, _Part.account] : _Part.values;
    final active = shown.contains(_active) ? _active : shown.first;
    final marking = _kind != null && _kind != _Kind.notPayment;
    return Scaffold(
      backgroundColor: Money.page,
      appBar: AppBar(
        backgroundColor: Money.page,
        surfaceTintColor: Colors.transparent,
        centerTitle: false,
        title: Text('Read this message', style: Money.title),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          MoneyCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(sender, style: Money.meta),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 4,
                  runSpacing: 4,
                  children: [for (final t in _tokens) _token(t, marking ? shown : const [], marking)],
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          Text('What is it?', style: Money.heading),
          const SizedBox(height: 8),
          MoneyChoices<_Kind>(
            options: const [
              (_Kind.spent, 'I spent money'),
              (_Kind.received, 'I got money'),
              (_Kind.balance, 'Just a balance'),
              (_Kind.notPayment, 'Not a payment'),
            ],
            selected: _kind,
            onSelected: (k) => setState(() {
              _kind = k;
              _active = k == _Kind.balance
                  ? _Part.balance
                  : (_parts.containsKey(_Part.amount) ? _Part.payee : _Part.amount);
            }),
          ),
          if (marking) ...[
            const SizedBox(height: 24),
            Text('Check the parts', style: Money.heading),
            const SizedBox(height: 4),
            Text(
              active == _Part.payee
                  ? 'Tap the name in the message. For several words, tap the first and the last.'
                  : 'Pick a part here, then tap it in the message',
              style: Money.caption,
            ),
            const SizedBox(height: 12),
            for (final p in shown) _partRow(p, active == p),
          ],
          if (_kind == _Kind.notPayment) ...[
            const SizedBox(height: 16),
            MoneyChoices<bool>(
              options: [(false, 'Only messages like this'), (true, 'Everything from $sender')],
              selected: _ignoreSender,
              onSelected: (v) => setState(() => _ignoreSender = v),
            ),
          ],
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                _missing ?? 'Messages like this will be read the same way from now on',
                textAlign: TextAlign.center,
                style: Money.caption,
              ),
              const SizedBox(height: 8),
              MoneyButton('Save',
                  icon: Icons.check_rounded,
                  gradient: Money.green,
                  onPressed: _missing != null || _saving ? null : _save),
            ],
          ),
        ),
      ),
    );
  }

  Widget _token(Span t, List<_Part> shown, bool tappable) {
    final part = shown.where((p) => _parts[p] != null && _touches(_parts[p]!, t)).firstOrNull;
    return Semantics(
      button: tappable,
      selected: part != null,
      child: Material(
        color: part?.color ?? (tappable ? Money.raised : Colors.transparent),
        borderRadius: BorderRadius.circular(8),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: tappable ? () => _tap(t) : null,
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: tappable ? 8 : 0, vertical: tappable ? 12 : 2),
            child: Text(_text(t), style: Money.number(15, weight: 600, color: part == null ? Money.text : inkOn(part.color))),
          ),
        ),
      ),
    );
  }

  Widget _partRow(_Part p, bool active) {
    final value = _parts[p];
    final needed = p == _Part.amount || _kind == _Kind.balance;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: Money.card,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: active ? p.color : Colors.transparent, width: 2),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => setState(() => _active = p),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 4, 4),
            child: Row(
              children: [
                Container(width: 12, height: 12, decoration: BoxDecoration(color: p.color, shape: BoxShape.circle)),
                const SizedBox(width: 12),
                Text(p.label, style: Money.button),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    value == null ? (needed ? 'Tap it above' : 'Not in this message') : _text(value),
                    textAlign: TextAlign.right,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: value == null ? Money.caption : Money.number(16),
                  ),
                ),
                if (value == null)
                  const SizedBox.square(dimension: 48)
                else
                  IconButton(
                    onPressed: () => setState(() {
                      _parts.remove(p);
                      _active = p;
                    }),
                    tooltip: 'Clear ${p.label.toLowerCase()}',
                    icon: const Icon(Icons.close_rounded, size: 20, color: Money.muted),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
