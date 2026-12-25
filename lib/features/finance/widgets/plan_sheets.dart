import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart' show DateFormat;
import 'package:material_ui/material_ui.dart';
import '../../../core/models/account.dart';
import '../../../core/models/financial_event.dart';
import '../../../core/models/money_plan.dart';
import '../../../core/services/finance/money_plan_service.dart';
import '../../../core/services/finance/money_settings.dart';
import '../../../core/services/financial_ledger_service.dart';
import 'category_style.dart';
import 'money_motion.dart';
import 'money_sheets.dart';
import 'money_style.dart';

const repeatChoices = <((RepeatUnit, int), String)>[
  ((RepeatUnit.once, 1), 'Once'),
  ((RepeatUnit.week, 1), 'Every week'),
  ((RepeatUnit.week, 2), 'Every 2 weeks'),
  ((RepeatUnit.month, 1), 'Every month'),
  ((RepeatUnit.month, 3), 'Every 3 months'),
  ((RepeatUnit.month, 6), 'Every 6 months'),
  ((RepeatUnit.year, 1), 'Every year'),
];

String repeatLabel(PlannedPayment p) =>
    repeatChoices.where((c) => c.$1 == (p.unit, p.every)).firstOrNull?.$2 ?? 'Every ${p.every} ${p.unit.name}s';

String _figure(double v) => v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(2);

/// Tap an account to use it, tap it again for none.
class AccountPills extends ConsumerWidget {
  final int? selected;
  final ValueChanged<int?> onSelected;
  const AccountPills(this.selected, this.onSelected, {super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final a in ref.watch(accountsProvider).value ?? const <Account>[])
            Semantics(
              selected: a.id == selected,
              child: MoneyPill(a.name, accountIcon(a),
                  color: a.id == selected ? accountColor(a) : null, onTap: () => onSelected(a.id == selected ? null : a.id)),
            ),
        ],
      );
}

class PlannedSheet extends ConsumerStatefulWidget {
  final PlannedPayment? plan;
  const PlannedSheet({super.key, this.plan});

  static Future<void> show(BuildContext context, [PlannedPayment? plan]) => showMoneySheet(context,
      title: plan == null ? 'Plan a payment' : 'Edit planned payment', child: PlannedSheet(plan: plan));

  @override
  ConsumerState<PlannedSheet> createState() => _PlannedSheetState();
}

class _PlannedSheetState extends ConsumerState<PlannedSheet> {
  late final _plan = widget.plan;
  late final _title = TextEditingController(text: _plan?.title ?? '');
  late final _amount = TextEditingController(text: _plan == null ? '' : _figure(_plan.amount));
  late FinancialEventType _type = _plan?.type ?? FinancialEventType.outflow;
  late (RepeatUnit, int) _repeat = _plan == null ? (RepeatUnit.month, 1) : (_plan.unit, _plan.every);
  late DateTime _due = _plan?.nextDue ?? DateUtils.dateOnly(DateTime.now());
  late String? _tag = _plan?.category == 'General' ? null : _plan?.category;
  late int? _account = _plan?.accountId;
  late bool _remind = _plan?.remind ?? true;
  String? _titleError, _amountError;

  @override
  void dispose() {
    _title.dispose();
    _amount.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final amount = parseAmount(_amount.text);
    setState(() {
      _titleError = _title.text.trim().isEmpty ? 'Enter a name' : null;
      _amountError = amount == null || amount <= 0 ? 'Enter an amount above zero' : null;
    });
    if (_titleError != null || _amountError != null) return;
    final p = _plan ?? PlannedPayment();
    if (_plan == null || _due != _plan.nextDue) p.anchorDay = _due.day;
    await ref.read(planServiceProvider).savePlanned(p
      ..title = _title.text.trim()
      ..amount = amount!
      ..type = _type
      ..unit = _repeat.$1
      ..every = _repeat.$2
      ..nextDue = _due
      ..category = _tag ?? (_type == FinancialEventType.inflow ? 'Income' : 'General')
      ..accountId = _account
      ..remind = _remind);
    await ref.read(planServiceProvider).matchPayments();
    refreshMoney(ref);
    if (mounted) Navigator.pop(context);
  }

  Future<void> _delete() async {
    await ref.read(planServiceProvider).deletePlanned(_plan!.id);
    refreshMoney(ref);
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final styles = ref.watch(categoryStylesProvider).value ?? const CategoryStyles();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        MoneyChoices<FinancialEventType>(
          options: const [(FinancialEventType.outflow, 'I pay'), (FinancialEventType.inflow, 'I get')],
          selected: _type,
          onSelected: (t) => setState(() => _type = t),
        ),
        const SizedBox(height: 12),
        MoneyField(controller: _title, label: 'Name', hint: 'Rent, Netflix, Salary', autofocus: _plan == null, error: _titleError),
        const SizedBox(height: 12),
        MoneyField(controller: _amount, label: 'Amount', amount: true, error: _amountError),
        const SizedBox(height: 16),
        Text('Repeats', style: Money.button),
        MoneyChoices<(RepeatUnit, int)>(
          options: [
            ...repeatChoices,
            if (_plan != null && !repeatChoices.any((c) => c.$1 == (_plan.unit, _plan.every))) ((_plan.unit, _plan.every), repeatLabel(_plan)),
          ],
          selected: _repeat,
          onSelected: (r) => setState(() => _repeat = r),
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            MoneyPill('Next on ${DateFormat('d MMM yyyy').format(_due)}', Icons.event_rounded, onTap: () async {
              final day = await pickMoneyDate(context, _due);
              if (day != null && mounted) setState(() => _due = DateUtils.dateOnly(day));
            }),
            if (_type == FinancialEventType.outflow)
              MoneyPill(_tag ?? 'Tag', styles.of(_tag ?? 'General').iconData, color: _tag == null ? null : styles.of(_tag!).color, onTap: () async {
                final tag = await TagPicker.show(context, title: 'Tag');
                if (tag != null && mounted) setState(() => _tag = tag);
              }),
          ],
        ),
        const SizedBox(height: 16),
        Text(_type == FinancialEventType.inflow ? 'Into' : 'Pay with', style: Money.button),
        const SizedBox(height: 8),
        AccountPills(_account, (id) => setState(() => _account = id)),
        const SizedBox(height: 8),
        MoneySwitch('Remind me on the day', _remind, (v) => setState(() => _remind = v)),
        const SizedBox(height: 16),
        MoneyButton('Save', icon: Icons.check_rounded, gradient: Money.green, onPressed: _save),
        if (_plan != null) ...[
          const SizedBox(height: 8),
          HoldToDelete(
            onDelete: _delete,
            question: 'Delete this planned payment?',
            note: 'Payments already recorded stay.',
          ),
        ],
      ],
    );
  }
}

class BudgetSheet extends ConsumerStatefulWidget {
  final MoneyBudget? budget;
  const BudgetSheet({super.key, this.budget});

  static Future<void> show(BuildContext context, [MoneyBudget? budget]) => showMoneySheet(context,
      title: budget == null ? 'New budget' : 'Edit budget',
      note: 'For each month. Pick no tags to cover all spending.',
      child: BudgetSheet(budget: budget));

  @override
  ConsumerState<BudgetSheet> createState() => _BudgetSheetState();
}

class _BudgetSheetState extends ConsumerState<BudgetSheet> {
  late final _amount = TextEditingController(text: widget.budget == null ? '' : _figure(widget.budget!.amount));
  late Set<String> _tags = {...?widget.budget?.tags};
  String? _error;

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final amount = parseAmount(_amount.text);
    if (amount == null || amount <= 0) {
      setState(() => _error = 'Enter an amount above zero');
      return;
    }
    await ref.read(planServiceProvider).saveBudget((widget.budget ?? MoneyBudget())
      ..name = _tags.isEmpty ? 'All spending' : _tags.join(', ')
      ..amount = amount
      ..tags = _tags.toList());
    refreshMoney(ref);
    if (mounted) Navigator.pop(context);
  }

  Future<void> _delete() async {
    await ref.read(planServiceProvider).deleteBudget(widget.budget!.id);
    refreshMoney(ref);
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final styles = ref.watch(categoryStylesProvider).value ?? const CategoryStyles();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        MoneyField(controller: _amount, label: 'Limit for the month', amount: true, autofocus: widget.budget == null, error: _error),
        const SizedBox(height: 16),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final name in {...styles.names, ..._tags})
              Semantics(
                selected: _tags.contains(name),
                child: MoneyPill(name, styles.of(name).iconData,
                    color: _tags.contains(name) ? styles.of(name).color : null,
                    onTap: () => setState(() => _tags = _tags.contains(name) ? ({..._tags}..remove(name)) : {..._tags, name})),
              ),
          ],
        ),
        const SizedBox(height: 24),
        MoneyButton('Save', icon: Icons.check_rounded, gradient: Money.green, onPressed: _save),
        if (widget.budget != null) ...[
          const SizedBox(height: 8),
          HoldToDelete(onDelete: _delete, question: 'Delete this budget?', note: 'Your payments stay as they are.'),
        ],
      ],
    );
  }
}

class LoanSheet extends ConsumerStatefulWidget {
  final MoneyLoan? loan;
  const LoanSheet({super.key, this.loan});

  static Future<void> show(BuildContext context, [MoneyLoan? loan]) =>
      showMoneySheet(context, title: loan == null ? 'New loan' : 'Edit loan', child: LoanSheet(loan: loan));

  @override
  ConsumerState<LoanSheet> createState() => _LoanSheetState();
}

class _LoanSheetState extends ConsumerState<LoanSheet> {
  late final _loan = widget.loan;
  late final _person = TextEditingController(text: _loan?.person ?? '');
  late final _amount = TextEditingController(text: _loan == null ? '' : _figure(_loan.amount));
  late final _note = TextEditingController(text: _loan?.note ?? '');
  late bool _lent = _loan?.lent ?? true;
  late DateTime _date = _loan?.date ?? DateTime.now();
  int? _account;
  String? _personError, _amountError;

  @override
  void dispose() {
    for (final c in [_person, _amount, _note]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    final amount = parseAmount(_amount.text);
    setState(() {
      _personError = _person.text.trim().isEmpty ? 'Enter a name' : null;
      _amountError = amount == null || amount <= 0 ? 'Enter an amount above zero' : null;
    });
    if (_personError != null || _amountError != null) return;
    await ref.read(planServiceProvider).saveLoan(
        (_loan ?? MoneyLoan())
          ..person = _person.text.trim()
          ..amount = amount!
          ..lent = _lent
          ..date = _date
          ..note = _note.text.trim(),
        accountId: _account);
    refreshMoney(ref);
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          MoneyChoices<bool>(
            options: const [(true, 'I lent'), (false, 'I borrowed')],
            selected: _lent,
            onSelected: (v) => setState(() => _lent = v),
          ),
          const SizedBox(height: 12),
          MoneyField(controller: _person, label: _lent ? 'Who owes you' : 'Who you owe', autofocus: _loan == null, error: _personError),
          const SizedBox(height: 12),
          MoneyField(controller: _amount, label: 'Amount', amount: true, error: _amountError),
          const SizedBox(height: 12),
          Align(
            alignment: Alignment.centerLeft,
            child: MoneyPill(DateFormat('d MMM yyyy').format(_date), Icons.event_rounded, onTap: () async {
              final day = await pickMoneyDate(context, _date, last: DateTime.now());
              if (day != null && mounted) setState(() => _date = day);
            }),
          ),
          const SizedBox(height: 12),
          MoneyField(controller: _note, label: 'Note'),
          if (_loan == null) ...[
            const SizedBox(height: 16),
            Text(_lent ? 'Take it out of' : 'Add it to', style: Money.button),
            Text('Leave this empty if your bank already reported it', style: Money.meta),
            const SizedBox(height: 8),
            AccountPills(_account, (id) => setState(() => _account = id)),
          ],
          const SizedBox(height: 24),
          MoneyButton('Save', icon: Icons.check_rounded, gradient: Money.green, onPressed: _save),
        ],
      );
}

/// One loan: what's left, its repayments, and adding another.
class LoanDetailsSheet extends ConsumerStatefulWidget {
  final int loanId;
  const LoanDetailsSheet({super.key, required this.loanId});

  static Future<void> show(BuildContext context, MoneyLoan loan) => showMoneySheet(context,
      title: loan.person, note: loan.note.isEmpty ? null : loan.note, child: LoanDetailsSheet(loanId: loan.id));

  @override
  ConsumerState<LoanDetailsSheet> createState() => _LoanDetailsSheetState();
}

class _LoanDetailsSheetState extends ConsumerState<LoanDetailsSheet> {
  final _amount = TextEditingController();
  bool _interest = false;
  int? _account;
  String? _error;

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  Future<void> _add(LoanStatus s) async {
    final amount = parseAmount(_amount.text);
    final tooMuch = amount != null && !_interest && amount > s.left + 0.005;
    if (amount == null || amount <= 0 || tooMuch) {
      setState(() => _error = tooMuch ? 'Only ${Money.rupees(s.left)} is left. Mark the rest as interest.' : 'Enter an amount above zero');
      return;
    }
    await ref.read(planServiceProvider).addRepayment(s.loan, amount, at: DateTime.now(), interest: _interest, accountId: _account);
    _amount.clear();
    refreshMoney(ref);
  }

  @override
  Widget build(BuildContext context) {
    final s = (ref.watch(loansProvider).value ?? const <LoanStatus>[]).where((l) => l.loan.id == widget.loanId).firstOrNull;
    if (s == null) return const SizedBox(height: 120);
    final day = DateFormat('d MMM yyyy');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(s.settled ? 'All settled' : (s.loan.lent ? 'Still owed to you' : 'You still owe'), style: Money.caption),
        BigAmount(s.settled ? s.loan.amount : s.left, size: 32),
        const SizedBox(height: 8),
        MoneyBar(s.repaid / s.loan.amount, Money.received),
        const SizedBox(height: 4),
        Text(
          '${Money.rupees(s.repaid)} of ${Money.rupees(s.loan.amount)} paid back'
          '${s.interest > 0 ? ', plus ${Money.rupees(s.interest)} interest' : ''}',
          style: Money.meta,
        ),
        const SizedBox(height: 16),
        if (!s.settled || _interest) ...[
          MoneyField(
            controller: _amount,
            label: s.loan.lent ? 'They paid you' : 'You paid',
            amount: true,
            error: _error,
            onChanged: (_) {
              if (_error != null) setState(() => _error = null);
            },
          ),
          MoneySwitch('This is interest', _interest, (v) => setState(() => _interest = v)),
          AccountPills(_account, (id) => setState(() => _account = id)),
          const SizedBox(height: 4),
          Text('Pick an account only if your bank didn’t report it', style: Money.meta),
          const SizedBox(height: 12),
          MoneyButton('Add repayment', icon: Icons.add_rounded, gradient: Money.green, onPressed: () => _add(s)),
        ],
        if (s.repayments.isNotEmpty) ...[
          const SizedBox(height: 16),
          MoneyGroup([
            for (final r in s.repayments)
              MoneyRow(
                leading: RoundIcon(r.interest ? Icons.percent_rounded : Icons.check_rounded, r.interest ? Money.spent : Money.received),
                title: Money.rupees(r.amount),
                subtitle: '${r.interest ? 'Interest, ' : ''}${day.format(r.date)}',
                trailing: IconButton(
                  tooltip: 'Remove',
                  icon: Icon(Icons.close_rounded, size: 20, color: Money.muted),
                  onPressed: () async {
                    await ref.read(planServiceProvider).deleteRepayment(r);
                    refreshMoney(ref);
                  },
                ),
              ),
          ]),
        ],
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(
              child: MoneyButton('Delete', primary: false, danger: true, onPressed: () async {
                final sure = await confirmMoney(context,
                    title: 'Delete this loan?', note: 'Payments already recorded in your accounts stay.');
                if (!sure) return;
                await ref.read(planServiceProvider).deleteLoan(s.loan);
                refreshMoney(ref);
                if (context.mounted) Navigator.pop(context);
              }),
            ),
            const SizedBox(width: 12),
            Expanded(child: MoneyButton('Edit', primary: false, onPressed: () => LoanSheet.show(context, s.loan))),
          ],
        ),
      ],
    );
  }
}

class GoalSheet extends ConsumerStatefulWidget {
  const GoalSheet({super.key});

  static Future<void> show(BuildContext context) => showMoneySheet(context,
      title: 'Savings goal', note: 'An amount you want to have, such as six months of expenses', child: const GoalSheet());

  @override
  ConsumerState<GoalSheet> createState() => _GoalSheetState();
}

class _GoalSheetState extends ConsumerState<GoalSheet> {
  late final _amount = TextEditingController(text: switch (MoneySettings.current.goal) { final g? => _figure(g), null => '' });
  String? _error;

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  Future<void> _set(double? goal) async {
    await ref.read(moneySettingsProvider.notifier).change(MoneySettings.current.copyWith(goal: () => goal));
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          MoneyField(controller: _amount, label: 'Goal', amount: true, autofocus: true, error: _error),
          const SizedBox(height: 24),
          MoneyButton('Save', icon: Icons.check_rounded, gradient: Money.green, onPressed: () {
            final goal = parseAmount(_amount.text);
            goal == null || goal <= 0 ? setState(() => _error = 'Enter an amount above zero') : _set(goal);
          }),
          if (MoneySettings.current.goal != null) ...[
            const SizedBox(height: 8),
            MoneyButton('Remove goal', primary: false, danger: true, onPressed: () => _set(null)),
          ],
        ],
      );
}
