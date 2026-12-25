import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart' show DateFormat;
import 'package:material_ui/material_ui.dart';
import '../../../core/models/account.dart';
import '../../../core/models/financial_event.dart';
import '../../../core/models/money_plan.dart';
import '../../../core/services/finance/contact_service.dart';
import '../../../core/services/finance/money_plan_service.dart';
import '../../../core/services/finance/paise.dart';
import '../../../core/services/finance/money_settings.dart';
import '../../../core/services/financial_ledger_service.dart';
import 'category_style.dart';
import 'money_sheets.dart';
import 'money_style.dart';
import 'plan_sheets.dart';

/// What's ahead: month end, planned payments, budgets, loans and a savings goal.
class PlanTab extends ConsumerWidget {
  const PlanTab({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final now = DateTime.now();
    final month = MoneyMonth.of(now); // Plans look forward, whichever month is being viewed
    final accounts = (ref.watch(accountsProvider).value ?? const <Account>[]).where(isAvailable);
    final planned = ref.watch(plannedProvider);
    final plans = planned.value ?? const [];
    final budgets = ref.watch(budgetsProvider).value ?? const <MoneyBudget>[];
    final loans = ref.watch(loansProvider).value ?? const <LoanStatus>[];
    final events = ref.watch(monthlySummaryProvider(month)).value?.events ?? const <FinancialEvent>[];
    final goal = ref.watch(moneySettingsProvider).goal;
    final available = sumOf(accounts);

    return MoneyColumns(
      first: [
        if (accounts.isNotEmpty) _forecast(available, [for (final (p, _) in plans) p], month),
        MoneyHeading('Planned payments', action: 'Add', onAction: () => PlannedSheet.show(context), top: 12),
        if (planned.hasError)
          Text('Couldn’t load planned payments: ${planned.error}', style: Money.caption.copyWith(color: Money.problem))
        else if (plans.isEmpty)
          Text('Add rent, subscriptions or your salary. They’re ticked off when your bank reports them.', style: Money.caption)
        else
          MoneyGroup([for (final (p, match) in plans) PlannedRow(p, match)]),
      ],
      second: [
        MoneyHeading('Budgets', action: 'Add', onAction: () => BudgetSheet.show(context), top: 12),
        if (budgets.isEmpty)
          Text('Set a monthly limit for everything, or for a few tags', style: Money.caption)
        else
          MoneyGroup([for (final b in budgets) _BudgetRow(BudgetStatus.of(b, events, month, now))]),
        MoneyHeading('Loans', action: 'Add', onAction: () => LoanSheet.show(context), top: 12),
        if (loans.isEmpty)
          Text('Keep track of who owes you, and whom you owe', style: Money.caption)
        else
          MoneyGroup([for (final l in loans) _LoanRow(l)]),
        MoneyHeading('Savings goal', action: goal == null ? 'Set' : 'Edit', onAction: () => GoalSheet.show(context), top: 12),
        if (goal == null)
          Text('Pick an amount you want to have, and see how close you are', style: Money.caption)
        else
          MoneyCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(available >= goal ? 'Reached' : '${Money.rupees(goal - available)} to go', style: Money.button),
                const SizedBox(height: 8),
                MoneyBar(available / goal, Money.received),
                const SizedBox(height: 4),
                Text('${Money.rupees(available)} of ${Money.rupees(goal)}', style: Money.meta),
              ],
            ),
          ),
      ],
    );
  }

  Widget _forecast(double available, List<PlannedPayment> plans, DateTime month) {
    final change = MoneyPlanService.plannedChange(plans, MoneyMonth.end(month));
    return MoneyCard(
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('On ${DateFormat('d MMMM').format(MoneyMonth.lastDay(month))} you’ll have', style: Money.caption),
                BigAmount(addMoney(available, change), size: 28, color: addMoney(available, change) < 0 ? Money.problem : null),
                Text(
                  change == 0
                      ? 'Before anything you haven’t planned'
                      : 'After ${Money.rupees(change.abs())} ${change < 0 ? 'in planned payments' : 'more coming in than going out'}',
                  style: Money.meta,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// A planned payment. Pay and Skip appear once it's due or close.
class PlannedRow extends ConsumerStatefulWidget {
  final PlannedPayment plan;
  final FinancialEvent? match;
  const PlannedRow(this.plan, this.match, {super.key});

  @override
  ConsumerState<PlannedRow> createState() => _PlannedRowState();
}

class _PlannedRowState extends ConsumerState<PlannedRow> {
  bool _busy = false;

  /// One tap, one payment, however fast the finger.
  Future<void> _do(Future<void> Function() action) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await action();
      refreshMoney(ref);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.plan, match = widget.match;
    final styles = ref.watch(categoryStylesProvider).value ?? const CategoryStyles();
    final service = ref.read(planServiceProvider);
    final days = MoneyMonth.daysBetween(DateTime.now(), p.nextDue);
    final when = switch (days) {
      0 => 'Today',
      1 => 'Tomorrow',
      < 0 => 'Late since ${DateFormat('d MMM').format(p.nextDue)}',
      _ => DateFormat(p.nextDue.year == DateTime.now().year ? 'd MMM' : 'd MMM yyyy').format(p.nextDue),
    };
    final incoming = p.type == FinancialEventType.inflow;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        MoneyRow(
          leading: RoundIcon(styles.of(p.category).iconData, styles.of(p.category).color),
          title: p.title,
          below: Text.rich(
            TextSpan(children: [
              TextSpan(text: when, style: TextStyle(color: days < 0 ? Money.problem : null)),
              TextSpan(text: ' · ${repeatLabel(p)}'),
            ]),
            style: Money.meta,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          trailing: Text('${incoming ? '+' : ''}${Money.rupees(p.amount)}',
              style: Money.figure.copyWith(color: incoming ? Money.received : null)),
          onTap: () => PlannedSheet.show(context, p),
        ),
        if (days <= 3 || match != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(68, 0, 16, 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (match != null) ...[
                  Text('Was this it? ${match.payeeName}, ${DateFormat('d MMM').format(match.timestamp)}', style: Money.meta),
                  const SizedBox(height: 4),
                ],
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    if (match != null)
                      MoneyPill('Yes, that’s it', Icons.check_rounded,
                          color: const Color(0xFF14CC9E), onTap: () => _do(() => service.settleWith(p, match))),
                    MoneyPill(incoming ? 'Got it' : 'Pay', incoming ? Icons.south_west_rounded : Icons.north_east_rounded,
                        color: match == null ? const Color(0xFF14CC9E) : null, onTap: () => _do(() => service.pay(p))),
                    MoneyPill('Skip', Icons.skip_next_rounded, onTap: () => _do(() => service.skip(p))),
                  ],
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class _BudgetRow extends ConsumerWidget {
  final BudgetStatus status;
  const _BudgetRow(this.status);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = status;
    final styles = ref.watch(categoryStylesProvider).value ?? const CategoryStyles();
    final over = s.left < 0;
    final style = s.budget.tags.isEmpty ? null : styles.of(s.budget.tags.first);
    return MoneyRow(
      leading: RoundIcon(style?.iconData ?? Icons.donut_large_rounded, style?.color ?? Money.accent),
      title: s.budget.tags.isEmpty ? 'All spending' : s.budget.tags.join(', '),
      below: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: 4),
          MoneyBar(s.share, over ? Money.problem : (s.share > 0.85 ? Money.spent : Money.received)),
          const SizedBox(height: 4),
          Text(
            over
                ? '${Money.rupees(s.spent)} of ${Money.rupees(s.budget.amount)}'
                : (s.perDay == null ? 'All used' : '${Money.rupees(s.perDay!)} a day for ${s.daysLeft} ${s.daysLeft == 1 ? 'day' : 'days'}'),
            style: Money.meta,
          ),
        ],
      ),
      trailing: Column(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Text(Money.rupees(s.left.abs()), style: Money.figure.copyWith(color: over ? Money.problem : null)),
          Text(over ? 'over' : 'left', style: Money.meta),
        ],
      ),
      onTap: () => BudgetSheet.show(context, s.budget),
    );
  }
}

class _LoanRow extends StatelessWidget {
  final LoanStatus status;
  const _LoanRow(this.status);

  @override
  Widget build(BuildContext context) {
    final lent = status.loan.lent;
    return MoneyRow(
      leading: RoundIcon(lent ? Icons.call_made_rounded : Icons.call_received_rounded, lent ? const Color(0xFF14CC9E) : const Color(0xFFF29F30)),
      title: status.loan.person,
      subtitle: status.settled ? 'Settled' : (lent ? 'Owes you' : 'You owe'),
      trailing: Text(Money.rupees(status.settled ? status.loan.amount : status.left),
          style: Money.figure.copyWith(color: status.settled ? Money.muted : (lent ? Money.received : Money.spent))),
      onTap: () => LoanDetailsSheet.show(context, status.loan),
    );
  }
}
