import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import '../../../core/models/account.dart';
import '../../../core/models/financial_event.dart';
import '../../../core/models/message_format.dart';
import '../../../core/services/finance/android_notification_adapter.dart';
import '../../../core/services/finance/category_service.dart';
import '../../../core/services/finance/money_settings.dart';
import '../../../core/services/finance/payment_notification_parser.dart';
import '../../../core/services/finance/contact_service.dart';
import '../../../core/services/financial_ledger_service.dart';
import '../../../Nav/smooth_page_route.dart';
import '../teach_page.dart';
import '../transactions_page.dart';
import 'category_style.dart';
import 'money_charts.dart' show CategoryIcon;
import 'money_state.dart';
import 'money_style.dart';

export 'money_state.dart';

const moneyCurrencies = ['INR', 'USD', 'EUR', 'GBP', 'AED', 'SGD', 'AUD', 'CAD', 'JPY', 'CHF', 'THB', 'MYR', 'HKD', 'SAR', 'QAR', 'NZD'];

Future<DateTime?> pickMoneyDate(BuildContext context, DateTime initial, {DateTime? first, DateTime? last}) => showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: first ?? DateTime(2015),
      lastDate: last ?? DateTime(DateTime.now().year + 10),
    );

double? parseAmount(String text) => double.tryParse(text.replaceAll(',', '').trim());

const _typeLabels = [
  (FinancialEventType.outflow, 'Spent'),
  (FinancialEventType.inflow, 'Received'),
  (FinancialEventType.transfer, 'Moved'),
  (FinancialEventType.investment, 'Invested'),
];

/// Add a transaction, or edit [event].
class TransactionSheet extends ConsumerStatefulWidget {
  final FinancialEvent? event;
  final List<Account> accounts;

  /// A card payment in another currency, waiting for its rate.
  final UnreadMessage? foreign;
  const TransactionSheet({super.key, this.event, required this.accounts, this.foreign});

  static Future<void> show(BuildContext context,
      {FinancialEvent? event, required List<Account> accounts, UnreadMessage? foreign}) {
    return showMoneySheet(
      context,
      title: foreign != null ? 'Paid in another currency' : (event == null ? 'Add transaction' : 'Edit transaction'),
      note: foreign?.body,
      child: TransactionSheet(event: event, accounts: accounts, foreign: foreign),
    );
  }

  @override
  ConsumerState<TransactionSheet> createState() => _TransactionSheetState();
}

class _TransactionSheetState extends ConsumerState<TransactionSheet> {
  late final _event = widget.event;
  late final _foreignPart = widget.foreign == null ? null : PaymentNotificationParser.foreignPart(widget.foreign!.body);

  /// In [_currency], which is rupees unless the user says otherwise.
  late String _amount = switch (_event?.foreignAmount ?? _event?.amount ?? _foreignPart?.$2) { final v? => _plain(v), null => '' };
  late String _currency = _event?.foreignCurrency ?? _foreignPart?.$1 ?? 'INR';
  late final _rate = TextEditingController(text: _startingRate);
  late DateTime _when = _event?.timestamp ?? widget.foreign?.timestamp ?? DateTime.now();
  bool _whenChosen = false;
  late String? _category = _event?.category;
  late final _payee = TextEditingController(
      text: _event?.payeeName ?? (widget.foreign == null ? '' : PaymentNotificationParser.foreignPayee(widget.foreign!.body)));
  late final _notes = TextEditingController(text: _event?.notes ?? '');
  late FinancialEventType _type = _event?.type ?? FinancialEventType.outflow;
  late int? _from = _event == null ? _likelyAccount : _event.sourceAccountId;
  int? _to;
  String? _error;
  bool _saving = false;

  String get _startingRate {
    final e = _event;
    if (e?.foreignAmount != null && e!.foreignAmount! > 0) return _trim(e.amount / e.foreignAmount!);
    final known = MoneySettings.current.rates[_currency];
    return known == null ? '' : _trim(known);
  }

  static String _trim(double v) => v.toStringAsFixed(4).replaceFirst(RegExp(r'\.?0+$'), '');

  int? get _likelyAccount {
    final digits = widget.foreign == null ? null : PaymentNotificationParser.ownAccount(widget.foreign!.body)?.digits;
    return (widget.accounts.where((a) => digits != null && a.accountLast4 == digits).firstOrNull ?? widget.accounts.firstOrNull)?.id;
  }

  bool get _isForeign => _currency != 'INR';

  /// What was typed, in rupees. Null until it makes sense.
  double? get _inRupees {
    final typed = parseAmount(_amount);
    if (typed == null || !_isForeign) return typed;
    final rate = parseAmount(_rate.text);
    return rate == null || rate <= 0 ? null : (typed * rate * 100).round() / 100;
  }

  static String _plain(double v) => v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(2);

  @override
  void dispose() {
    for (final c in [_payee, _notes, _rate]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    final typed = parseAmount(_amount), amount = _inRupees;
    if (typed == null || typed <= 0 || amount == null || amount <= 0) {
      setState(() => _error = typed == null || typed <= 0 ? 'Enter an amount above zero' : 'Enter how many rupees one $_currency is');
      return;
    }
    setState(() => _saving = true);
    final ledger = ref.read(financialLedgerServiceProvider);
    final category = _category ??
        switch (_type) {
          FinancialEventType.inflow => 'Income',
          FinancialEventType.transfer => 'Transfers',
          FinancialEventType.investment => 'Investments',
          FinancialEventType.outflow => 'General',
        };
    if (_isForeign) {
      final rates = {...MoneySettings.current.rates, _currency: parseAmount(_rate.text)!};
      await ref.read(moneySettingsProvider.notifier).change(MoneySettings.current.copyWith(rates: rates));
    }
    if (_event == null) {
      final added = await ledger.logTransaction(
        amount: amount,
        type: _type,
        category: category,
        merchantOrEntity: _payee.text.trim(),
        sourceAccountId: _from,
        destinationAccountId: _hasDestination ? _to : null,
        notes: _notes.text.trim(),
        timestamp: _whenChosen || widget.foreign != null ? _when : null,
        foreignAmount: _isForeign ? typed : null,
        foreignCurrency: _isForeign ? _currency : null,
      );
      if (widget.foreign != null) await ledger.settleForeign(widget.foreign!, event: added);
    } else {
      await ledger.updateTransaction(
        eventId: _event.id,
        amount: amount,
        type: _type,
        category: category,
        merchantOrEntity: _payee.text.trim() == _event.payeeName ? null : _payee.text.trim(),
        sourceAccountId: _from,
        notes: _notes.text.trim(),
        timestamp: _whenChosen ? _when : null,
        foreignAmount: () => _isForeign ? typed : null,
        foreignCurrency: _isForeign ? _currency : null,
      );
    }
    refreshMoney(ref);
    if (mounted) Navigator.pop(context);
  }

  Future<void> _correct() async {
    final raw = await ref.read(financialLedgerServiceProvider).messageBehind(_event!.id);
    if (!mounted) return;
    if (raw == null) {
      showMoneyMessage(context, 'The original message isn’t saved for this payment');
      return;
    }
    final done = await Navigator.push<bool>(
        context, SmoothPageRoute(page: TeachPage(title: raw.rawTitle, body: raw.rawBody, eventId: _event.id)));
    if (done == true && mounted) Navigator.pop(context);
  }

  Future<void> _delete() async {
    final sure = await confirmMoney(context,
        title: 'Delete this transaction?', note: 'Your account balance will be adjusted to match.');
    if (!sure) return;
    await ref.read(financialLedgerServiceProvider).deleteTransaction(_event!.id);
    refreshMoney(ref);
    if (mounted) Navigator.pop(context);
  }

  Future<void> _dismissForeign() async {
    await ref.read(financialLedgerServiceProvider).settleForeign(widget.foreign!);
    refreshMoney(ref);
    if (mounted) Navigator.pop(context);
  }

  Future<void> _pickWhen() async {
    final day = await pickMoneyDate(context, _when, last: DateTime.now());
    if (day == null || !mounted) return;
    final time = await showTimePicker(context: context, initialTime: TimeOfDay.fromDateTime(_when));
    if (!mounted) return;
    setState(() {
      _when = DateTime(day.year, day.month, day.day, time?.hour ?? _when.hour, time?.minute ?? _when.minute);
      _whenChosen = true;
    });
  }

  Future<void> _pickCurrency() async {
    final picked = await showMoneySheet<String>(
      context,
      title: 'Currency',
      child: Builder(
        builder: (ctx) => MoneyChoices<String>(
          options: [for (final c in moneyCurrencies) (c, c == 'INR' ? '₹ Rupees' : c)],
          selected: _currency,
          onSelected: (c) => Navigator.pop(ctx, c),
        ),
      ),
    );
    if (picked == null || !mounted) return;
    setState(() {
      _currency = picked;
      final known = MoneySettings.current.rates[picked];
      _rate.text = known == null ? '' : _trim(known);
    });
  }

  bool get _hasDestination => _type == FinancialEventType.transfer || _type == FinancialEventType.investment;

  void _press(String key) {
    setState(() {
      _error = null;
      if (key == '<') {
        if (_amount.isNotEmpty) _amount = _amount.substring(0, _amount.length - 1);
      } else if (key == '.') {
        if (!_amount.contains('.')) _amount = '${_amount.isEmpty ? '0' : _amount}.';
      } else {
        final dot = _amount.indexOf('.');
        final full = dot < 0 ? _amount.length >= 9 : _amount.length - dot > 2;
        if (!full) _amount = _amount == '0' ? key : '$_amount$key';
      }
    });
  }

  String get _shown {
    final parts = _amount.split('.');
    final whole = NumberFormat.decimalPattern('en_IN').format(int.tryParse(parts.first) ?? 0);
    return parts.length > 1 ? '$whole.${parts[1]}' : whole;
  }

  @override
  Widget build(BuildContext context) {
    final spending = _type == FinancialEventType.outflow;
    final styles = ref.watch(categoryStylesProvider).value ?? const CategoryStyles();
    final names = [
      ...styles.names,
      if (_category != null && !styles.names.contains(_category)) _category!,
    ];
    final accounts = widget.accounts;
    Widget pills(List<Widget> children) => SizedBox(
          height: 52,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: children.length,
            separatorBuilder: (_, _) => const SizedBox(width: 8),
            itemBuilder: (_, i) => Center(child: children[i]),
          ),
        );
    Widget accountPills(int? selected, ValueChanged<int> onTap, {int? without}) => pills([
          for (final a in accounts)
            if (a.id != without)
              Semantics(
                selected: a.id == selected,
                child: MoneyPill(a.name, accountIcon(a), color: a.id == selected ? accountColor(a) : null, onTap: () => onTap(a.id)),
              ),
        ]);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _TypeSwitch(_type, (t) => setState(() => _type = t)),
        const SizedBox(height: 16),
        Semantics(
          label: 'Amount ${_isForeign ? '$_currency ' : '₹'}$_shown',
          excludeSemantics: true,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(
              children: [
                Text(_isForeign ? '$_currency ' : '₹ ', style: Money.number(_isForeign ? 28 : 40, weight: 300)),
                Text(_shown, style: Money.number(40, weight: 800, color: _amount.isEmpty ? Money.muted : Money.text)),
              ],
            ),
          ),
        ),
        if (_error != null)
          Text(_error!, textAlign: TextAlign.center, style: Money.caption.copyWith(color: Money.problem)),
        const SizedBox(height: 4),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 8,
          runSpacing: 8,
          children: [
            MoneyPill(_whenChosen || _event != null || widget.foreign != null ? DateFormat('d MMM, h:mm a').format(_when) : 'Now',
                Icons.schedule_rounded, onTap: _pickWhen),
            MoneyPill(_currency, Icons.currency_exchange_rounded, color: _isForeign ? Money.accent : null, onTap: _pickCurrency),
          ],
        ),
        if (_isForeign) ...[
          const SizedBox(height: 8),
          MoneyField(
            controller: _rate,
            label: 'One $_currency in rupees',
            amount: true,
            onChanged: (_) => setState(() => _error = null),
          ),
          if (_inRupees != null)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text('That’s ${Money.rupees(_inRupees!)}', textAlign: TextAlign.center, style: Money.caption),
            ),
        ],
        const SizedBox(height: 8),
        if (spending) ...[
          pills([
            MoneyPill('New', Icons.add_rounded, onTap: () async {
              final name = await CategorySheet.show(context);
              if (name != null && mounted) setState(() => _category = name);
            }),
            for (final name in names)
              Semantics(
                selected: name == _category,
                child: MoneyPill(
                  name,
                  styles.of(name).iconData,
                  color: name == _category ? styles.of(name).color : null,
                  onTap: () => setState(() => _category = name == _category ? null : name),
                ),
              ),
          ]),
          const SizedBox(height: 8),
        ],
        if (accounts.isNotEmpty) ...[
          Text(
            _type == FinancialEventType.inflow ? 'Into' : (spending ? 'Pay with' : 'From'),
            style: Money.button,
          ),
          accountPills(_from, (id) => setState(() => _from = id)),
        ],
        if (_event == null && _hasDestination && accounts.length > 1) ...[
          Text('To', style: Money.button),
          accountPills(_to, (id) => setState(() => _to = id), without: _from),
        ],
        const SizedBox(height: 8),
        _NumberPad(_press),
        const SizedBox(height: 12),
        MoneyField(
          controller: _payee,
          label: _type == FinancialEventType.inflow ? 'From' : (spending ? 'Paid to' : 'What for'),
        ),
        const SizedBox(height: 8),
        MoneyField(controller: _notes, label: _isMessage ? 'Bank message' : 'Note', maxLines: 5),
        if (_event?.source == 'SMS')
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton(
              onPressed: _correct,
              style: TextButton.styleFrom(
                foregroundColor: Money.received,
                textStyle: Money.button,
                minimumSize: const Size(48, 48),
                padding: EdgeInsets.zero,
              ),
              child: const Text('Read wrong? Show how to read it'),
            ),
          ),
        const SizedBox(height: 16),
        Row(
          children: [
            if (widget.foreign != null) ...[
              Expanded(
                  child: MoneyButton('Not a payment', primary: false, onPressed: _saving ? null : _dismissForeign)),
              const SizedBox(width: 12),
            ],
            if (_event != null) ...[
              Expanded(child: MoneyButton('Delete', primary: false, danger: true, onPressed: _saving ? null : _delete)),
              const SizedBox(width: 12),
            ],
            Expanded(
              flex: 2,
              child: MoneyButton('Save', icon: Icons.check_rounded, gradient: Money.green, onPressed: _saving ? null : _save),
            ),
          ],
        ),
      ],
    );
  }

  bool get _isMessage => _event != null && (_event.source == 'SMS' || _event.source == 'NOTIFICATION');
}

class _TypeSwitch extends StatelessWidget {
  final FinancialEventType selected;
  final ValueChanged<FinancialEventType> onSelected;
  const _TypeSwitch(this.selected, this.onSelected);

  @override
  Widget build(BuildContext context) => Material(
        color: Money.raised,
        shape: const StadiumBorder(),
        clipBehavior: Clip.antiAlias,
        child: Padding(
          padding: const EdgeInsets.all(4),
          child: Row(
            children: [
              for (final (type, label) in _typeLabels)
                Expanded(
                  child: Semantics(
                    button: true,
                    selected: type == selected,
                    child: Ink(
                      decoration: ShapeDecoration(
                        shape: const StadiumBorder(),
                        gradient: type == selected ? Money.purple : null,
                      ),
                      child: InkWell(
                        customBorder: const StadiumBorder(),
                        onTap: () => onSelected(type),
                        child: SizedBox(
                          height: 48,
                          child: Center(
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(label,
                                  style: Money.button.copyWith(
                                      fontSize: 14, color: type == selected ? Colors.white : Money.secondary)),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      );
}

class _NumberPad extends StatelessWidget {
  final ValueChanged<String> onKey;
  const _NumberPad(this.onKey);

  @override
  Widget build(BuildContext context) => Column(
        children: [
          for (final row in const ['123', '456', '789', '.0<'])
            Row(
              children: [
                for (final key in row.split(''))
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.all(4),
                      child: Material(
                        color: Money.card,
                        shape: const StadiumBorder(),
                        clipBehavior: Clip.antiAlias,
                        child: InkWell(
                          key: ValueKey('key $key'),
                          onTap: () => onKey(key),
                          onLongPress: key == '<' ? () => List.filled(12, key).forEach(onKey) : null,
                          child: SizedBox(
                            height: 52,
                            child: Center(
                              child: key == '<'
                                  ? Icon(Icons.backspace_outlined, size: 22, color: Money.text, semanticLabel: 'Delete digit')
                                  : FittedBox(child: Text(key, style: Money.number(22))),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
        ],
      );
}

/// Add a category, or change [name]. Returns its new name, or null if closed or deleted.
class CategorySheet extends ConsumerStatefulWidget {
  final String? name;
  final CategoryStyle style;
  const CategorySheet({super.key, this.name, required this.style});

  static Future<String?> show(BuildContext context, {String? name, CategoryStyle? style}) => showMoneySheet<String>(
        context,
        title: name == null ? 'New tag' : 'Edit tag',
        child: CategorySheet(name: name, style: style ?? CategoryStyle(moneyPalette.first, 'tag')),
      );

  @override
  ConsumerState<CategorySheet> createState() => _CategorySheetState();
}

class _CategorySheetState extends ConsumerState<CategorySheet> {
  late final _name = TextEditingController(text: widget.name ?? '');
  late Color _color = widget.style.color;
  late String _icon = widget.style.icon;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    try {
      await ref.read(categoryServiceProvider).save(
            original: widget.name,
            name: _name.text,
            colorValue: _color.toARGB32(),
            icon: _icon,
          );
      refreshMoney(ref);
      if (mounted) Navigator.pop(context, _name.text.trim());
    } on CategoryException catch (e) {
      setState(() => _error = e.message);
    }
  }

  Future<void> _delete() async {
    final name = widget.name!;
    final service = ref.read(categoryServiceProvider);
    final count = await service.countPayments(name);
    if (!mounted) return;
    final moveTo = await TagPicker.show(
      context,
      title: 'Delete $name?',
      note: count == 0
          ? 'Pick the tag to use for this kind of payment from now on'
          : 'Pick where its $count ${count == 1 ? 'payment goes' : 'payments go'}',
      without: name,
      allowNone: true,
    );
    if (moveTo == null) return;
    await service.remove(name, moveTo: moveTo);
    refreshMoney(ref);
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              CategoryIcon(CategoryStyle(_color, _icon)),
              const SizedBox(width: 12),
              Expanded(
                child: MoneyField(
                  controller: _name,
                  label: 'Name',
                  autofocus: widget.name == null,
                  error: _error,
                  onChanged: (_) {
                    if (_error != null) setState(() => _error = null);
                  },
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          Text('Color', style: Money.button),
          const SizedBox(height: 8),
          ColorChoices(_color, (c) => setState(() => _color = c)),
          const SizedBox(height: 20),
          Text('Icon', style: Money.button),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final MapEntry(:key, :value) in moneyIcons.entries)
                Semantics(
                  button: true,
                  selected: key == _icon,
                  label: '$key icon',
                  child: Material(
                    color: key == _icon ? _color : Money.raised,
                    shape: const CircleBorder(),
                    clipBehavior: Clip.antiAlias,
                    child: InkWell(
                      onTap: () => setState(() => _icon = key),
                      child: SizedBox.square(
                        dimension: 48,
                        child: Icon(value, size: 22, color: key == _icon ? inkOn(_color) : Money.text),
                      ),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 24),
          MoneyButton('Save', icon: Icons.check_rounded, gradient: Money.green, onPressed: _save),
          if (widget.name != null) ...[
            const SizedBox(height: 8),
            MoneyButton('Delete', primary: false, danger: true, onPressed: _delete),
          ],
        ],
      );
}

/// Pick one of the user's tags, or make a new one on the spot.
class TagPicker extends ConsumerWidget {
  final String? without;
  final bool allowNone;
  const TagPicker({super.key, this.without, this.allowNone = false});

  static Future<String?> show(BuildContext context,
          {required String title, String? note, String? without, bool allowNone = false}) =>
      showMoneySheet<String>(context, title: title, note: note, child: TagPicker(without: without, allowNone: allowNone));

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final styles = ref.watch(categoryStylesProvider).value ?? const CategoryStyles();
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final name in styles.names)
          if (name != without)
            MoneyPill(name, styles.of(name).iconData,
                color: styles.of(name).color, onTap: () => Navigator.pop(context, name)),
        if (allowNone) MoneyPill('No tag', Icons.sell_outlined, onTap: () => Navigator.pop(context, 'General')),
        MoneyPill('New', Icons.add_rounded, onTap: () async {
          final name = await CategorySheet.show(context);
          if (name != null && context.mounted) Navigator.pop(context, name);
        }),
      ],
    );
  }
}

class ColorChoices extends StatelessWidget {
  final Color selected;
  final ValueChanged<Color> onSelected;
  const ColorChoices(this.selected, this.onSelected, {super.key});

  @override
  Widget build(BuildContext context) => Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final (i, c) in moneyPalette.indexed)
            Semantics(
              button: true,
              selected: c == selected,
              label: 'Color ${i + 1}',
              child: Material(
                color: c,
                shape: const CircleBorder(),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: () => onSelected(c),
                  child: SizedBox.square(
                    dimension: 48,
                    child: c == selected ? Icon(Icons.check_rounded, color: inkOn(c)) : null,
                  ),
                ),
              ),
            ),
        ],
      );
}

/// Add an account, or edit [account].
class AccountSheet extends ConsumerStatefulWidget {
  final Account? account;
  const AccountSheet({super.key, this.account});

  static Future<void> show(BuildContext context, {Account? account}) => showMoneySheet(
        context,
        title: account == null ? 'Add account' : 'Edit account',
        note: 'The last digits and UPI ID link your bank messages to this account',
        child: AccountSheet(account: account),
      );

  @override
  ConsumerState<AccountSheet> createState() => _AccountSheetState();
}

class _AccountSheetState extends ConsumerState<AccountSheet> {
  late final _account = widget.account;
  late final _name = TextEditingController(text: _account?.name ?? '');
  late final _balance = TextEditingController(text: _account == null ? '' : _account.currentBalance.toStringAsFixed(2));
  late final _digits = TextEditingController(text: _account?.accountLast4 ?? '');
  late final _upi = TextEditingController(text: _account?.vpa ?? '');
  late final _bank = TextEditingController(text: _account?.institution ?? '');
  late AccountType _type = _account?.type ?? AccountType.bankSavings;
  late Color _color = _account == null ? moneyPalette[5] : accountColor(_account);
  late bool _counted = !(_account?.excluded ?? false);
  String? _nameError, _balanceError;

  @override
  void dispose() {
    for (final c in [_name, _balance, _digits, _upi, _bank]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    final balance = _balance.text.trim().isEmpty ? null : parseAmount(_balance.text);
    setState(() {
      _nameError = _name.text.trim().isEmpty ? 'Enter a name' : null;
      _balanceError = _balance.text.trim().isNotEmpty && balance == null ? 'Enter a number' : null;
    });
    if (_nameError != null || _balanceError != null) return;
    await ref.read(financialLedgerServiceProvider).saveOwnAccount(
          id: _account?.id,
          name: _name.text,
          type: _type,
          institution: _bank.text.trim().isEmpty ? 'Bank' : _bank.text,
          accountLast4: _digits.text,
          vpa: _upi.text,
          currentBalance: balance,
          colorValue: _color.toARGB32(),
          excluded: !_counted,
        );
    refreshMoney(ref);
    if (mounted) Navigator.pop(context);
  }

  Future<void> _delete() async {
    final sure = await confirmMoney(context,
        title: 'Delete ${_account!.name}?',
        note: 'Its payments stay in your history. A new bank message for this account adds it again.');
    if (!sure) return;
    await ref.read(financialLedgerServiceProvider).deleteAccount(_account.id);
    refreshMoney(ref);
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_account != null) ...[
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                MoneyPill('Payments', Icons.receipt_long_outlined, onTap: () {
                  Navigator.pop(context);
                  Navigator.push(context, SmoothPageRoute(page: TransactionsPage(TransactionFilter(accounts: {_account.id}))));
                }),
                if (isWallet(_account))
                  MoneyPill(_account.type == AccountType.cash ? 'Count cash' : 'Check balance', Icons.calculate_outlined, onTap: () {
                    final navigator = Navigator.of(context);
                    navigator.pop();
                    CountSheet.show(navigator.context, _account);
                  }),
              ],
            ),
            const SizedBox(height: 16),
          ],
          MoneyField(controller: _name, label: 'Name', hint: 'HDFC savings', error: _nameError),
          const SizedBox(height: 12),
          MoneyField(controller: _balance, label: 'Balance right now', amount: true, error: _balanceError),
          const SizedBox(height: 12),
          MoneyChoices(
            options: const [
              (AccountType.bankSavings, 'Bank'),
              (AccountType.creditCard, 'Credit card'),
              (AccountType.cash, 'Cash'),
              (AccountType.upiLite, 'UPI Lite'),
              (AccountType.investmentBroker, 'Investments'),
              (AccountType.mutualFundFolio, 'Mutual funds'),
            ],
            selected: _type,
            onSelected: (t) => setState(() => _type = t),
          ),
          const SizedBox(height: 20),
          Text('Color', style: Money.button),
          const SizedBox(height: 8),
          ColorChoices(_color, (c) => setState(() => _color = c)),
          const SizedBox(height: 20),
          MoneyField(controller: _digits, label: 'Last 4 digits', hint: '1234', keyboard: TextInputType.number),
          const SizedBox(height: 12),
          MoneyField(controller: _upi, label: 'Your UPI ID', hint: 'name@okicici'),
          const SizedBox(height: 12),
          MoneyField(controller: _bank, label: 'Bank', hint: 'HDFC Bank'),
          const SizedBox(height: 24),
          MoneySwitch('Count in my total', _counted, (v) => setState(() => _counted = v)),
          const SizedBox(height: 16),
          MoneyButton('Save', icon: Icons.check_rounded, gradient: Money.green, onPressed: _save),
          if (_account != null) ...[
            const SizedBox(height: 8),
            MoneyButton('Delete', primary: false, danger: true, onPressed: _delete),
          ],
        ],
      );
}

/// Corrects cash or UPI Lite to what is really there; the difference is logged.
class CountSheet extends ConsumerStatefulWidget {
  final Account wallet;
  const CountSheet({super.key, required this.wallet});

  static Future<void> show(BuildContext context, Account wallet) => showMoneySheet(
        context,
        title: wallet.type == AccountType.cash ? 'Count your cash' : 'Check UPI Lite',
        note: 'Recorded balance: ${Money.rupees(wallet.currentBalance)}',
        child: CountSheet(wallet: wallet),
      );

  @override
  ConsumerState<CountSheet> createState() => _CountSheetState();
}

class _CountSheetState extends ConsumerState<CountSheet> {
  final _actual = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _actual.dispose();
    super.dispose();
  }

  String get _effect {
    final actual = parseAmount(_actual.text);
    if (actual == null) return 'Any difference is added as a transaction';
    final gap = actual - widget.wallet.currentBalance;
    if (gap.abs() < 0.005) return 'This matches, so nothing changes';
    return gap < 0 ? 'Adds ${Money.rupees(-gap)} as spent' : 'Adds ${Money.rupees(gap)} as received';
  }

  Future<void> _save() async {
    final actual = parseAmount(_actual.text);
    if (actual == null || actual < 0) {
      setState(() => _error = 'Enter the amount you have');
      return;
    }
    final ledger = ref.read(financialLedgerServiceProvider);
    if (widget.wallet.type == AccountType.cash) {
      await ledger.reconcileCashBalance(actualBalance: actual);
    } else {
      await ledger.reconcileUpiLiteBalance(actualBalance: actual);
    }
    refreshMoney(ref);
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          MoneyField(
            controller: _actual,
            label: 'What you have now',
            amount: true,
            autofocus: true,
            error: _error,
            onChanged: (_) => setState(() => _error = null),
          ),
          const SizedBox(height: 8),
          Text(_effect, style: Money.caption),
          const SizedBox(height: 24),
          MoneyButton('Save', icon: Icons.check_rounded, gradient: Money.green, onPressed: _save),
        ],
      );
}

class SmsSyncSheet extends ConsumerStatefulWidget {
  const SmsSyncSheet({super.key});

  static Future<void> show(BuildContext context) => showMoneySheet(
        context,
        title: 'Import bank SMS',
        note: 'Messages are read and stored only on this phone. OTPs and offers are skipped.',
        child: const SmsSyncSheet(),
      );

  @override
  ConsumerState<SmsSyncSheet> createState() => _SmsSyncSheetState();
}

class _SmsSyncSheetState extends ConsumerState<SmsSyncSheet> {
  int _days = 180;
  bool _busy = false;
  SmsSyncReport? _report;
  String? _failure;

  Future<void> _run() async {
    setState(() {
      _busy = true;
      _failure = null;
    });
    try {
      final report = await ref.read(financialLedgerServiceProvider).syncMobileSmsHistory(daysBack: _days);
      refreshMoney(ref);
      if (mounted) setState(() => _report = report);
    } catch (e) {
      if (mounted) setState(() => _failure = 'Import failed: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final report = _report;
    final failure = _failure ?? report?.errorMessage;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('How far back', style: Money.caption),
        const SizedBox(height: 4),
        MoneyChoices<int>(
          options: const [(90, '3 months'), (180, '6 months'), (365, '1 year'), (730, '2 years')],
          selected: _days,
          onSelected: _busy ? null : (d) => setState(() => _days = d),
        ),
        if (failure != null) ...[
          const SizedBox(height: 16),
          Text(failure, style: Money.caption.copyWith(color: Money.problem)),
        ],
        if (report != null && !report.permissionGranted) ...[
          const SizedBox(height: 16),
          Text(
            'Android blocked SMS access. Open app info, tap ⋮, then Allow restricted settings, and try again.',
            style: Money.caption,
          ),
          const SizedBox(height: 12),
          const MoneyButton('Open app info', primary: false, onPressed: AndroidNotificationAdapter.openAppInfoSettings),
        ] else if (report != null) ...[
          const SizedBox(height: 16),
          _Fact('Messages read', '${report.scannedMessages}'),
          _Fact('From banks and UPI', '${report.matchedFinancialSms}'),
          _Fact('Transactions added', '${report.newEventsAdded}'),
          _Fact('Already recorded', '${report.duplicatesMerged}'),
          _Fact('Not payments', '${report.ignored}'),
        ],
        const SizedBox(height: 24),
        MoneyButton(_busy ? 'Importing' : (report == null ? 'Import' : 'Import again'), onPressed: _busy ? null : _run),
      ],
    );
  }
}

class _Fact extends StatelessWidget {
  final String label;
  final String value;
  final Color? color;
  const _Fact(this.label, this.value, {this.color});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: Text(label, style: Money.caption)),
            const SizedBox(width: 12),
            Text(value, style: Money.caption.copyWith(color: color ?? Money.text)),
          ],
        ),
      );
}

/// What lets payments be recorded by themselves, and how to switch each part on.
class CaptureSheet extends ConsumerStatefulWidget {
  const CaptureSheet({super.key});

  static Future<void> show(BuildContext context) => showMoneySheet(
        context,
        title: 'Automatic recording',
        note: 'Payments are picked up from bank SMS and payment app notifications',
        child: const CaptureSheet(),
      );

  @override
  ConsumerState<CaptureSheet> createState() => _CaptureSheetState();
}

class _CaptureSheetState extends ConsumerState<CaptureSheet> with WidgetsBindingObserver {
  NotificationObserverDiagnostics? _status;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _load();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  // The switches live in Android settings, so check again on the way back.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _load();
  }

  Future<void> _load() async {
    final status = await AndroidNotificationAdapter.getDiagnostics();
    if (mounted) setState(() => _status = status);
  }

  Future<void> _then(Future<bool> Function() action) async {
    await action();
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    final s = _status;
    if (s == null) return SizedBox(height: 160, child: Center(child: CircularProgressIndicator(color: Money.muted)));
    final last = s.lastConnectedTime;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Switch('Bank SMS', s.isSmsGranted, 'Allow', () => _then(AndroidNotificationAdapter.requestSmsPermission)),
        _Switch('Payment notifications', s.isPermissionGranted, 'Allow',
            () => _then(AndroidNotificationAdapter.requestPermission)),
        if (s.isPermissionGranted)
          _Switch('Listening now', s.isConnected, 'Reconnect', () => _then(AndroidNotificationAdapter.rebindService)),
        _Switch('Runs in the background', s.isBatteryUnrestricted, 'Allow',
            () => _then(AndroidNotificationAdapter.openBatterySettings)),
        _Switch('Names from contacts', ref.watch(contactsAllowedProvider).value ?? false, 'Allow',
            () => allowContacts(ref)),
        const SizedBox(height: 16),
        Text(
          'If Android greys out a permission, open app info, tap ⋮, then Allow restricted settings.',
          style: Money.caption,
        ),
        const SizedBox(height: 12),
        const MoneyButton('Open app info', primary: false, onPressed: AndroidNotificationAdapter.openAppInfoSettings),
        const SizedBox(height: 20),
        _Fact('Last connected', last == null ? 'Never' : DateFormat('d MMM, h:mm a').format(last)),
        _Fact('Messages seen since the app started', '${s.totalObserved}'),
        _Fact('Payments found', '${s.totalFinancial}'),
        if (s.recentLogs.isNotEmpty)
          Theme(
            data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
            child: ExpansionTile(
              tilePadding: EdgeInsets.zero,
              title: Text('Recent activity', style: Money.body),
              iconColor: Money.muted,
              collapsedIconColor: Money.muted,
              children: [
                for (final log in s.recentLogs.reversed.take(20))
                  _Fact(
                    (log['packageName'] ?? '').toString().replaceFirst('sms:', ''),
                    '${log['isFinancial'] == true ? 'Payment' : 'Skipped'}, '
                        '${log['timestamp'] is int ? DateFormat('h:mm a').format(DateTime.fromMillisecondsSinceEpoch(log['timestamp'] as int)) : ''}',
                    color: log['isFinancial'] == true ? Money.received : Money.muted,
                  ),
              ],
            ),
          ),
      ],
    );
  }
}

class _Switch extends StatelessWidget {
  final String label;
  final bool on;
  final String action;
  final VoidCallback onTap;
  const _Switch(this.label, this.on, this.action, this.onTap);

  @override
  Widget build(BuildContext context) => ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 48),
        child: Row(
          children: [
            Expanded(child: Text(label, style: Money.body)),
            if (on)
              Text('On', style: Money.body.copyWith(color: Money.received))
            else
              TextButton(
                onPressed: onTap,
                style: TextButton.styleFrom(
                  foregroundColor: Money.received,
                  textStyle: Money.button,
                  minimumSize: const Size(48, 48),
                  padding: const EdgeInsets.only(left: 12),
                ),
                child: Text(action),
              ),
          ],
        ),
      );
}
