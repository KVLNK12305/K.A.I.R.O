import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart' show DateFormat;
import 'package:material_ui/material_ui.dart';
import '../../../core/models/account.dart';
import '../../../core/models/financial_event.dart';
import '../../../core/services/finance/contact_service.dart';
import '../../../core/services/finance/money_settings.dart';
import '../../../core/services/financial_ledger_service.dart';
import 'category_style.dart';
import 'money_actions.dart';
import 'money_motion.dart';
import 'money_sheets.dart';
import 'money_style.dart';
import 'plan_tab.dart';
import 'transaction_card.dart';
import 'transaction_filter.dart';

/// What the user has, what's due, and what just happened.
class HomeTab extends ConsumerWidget {
  /// Things that need the user first, such as a missing permission.
  final List<Widget> notices;
  final VoidCallback onImport;
  final VoidCallback onAccounts;
  final VoidCallback onPlan;
  const HomeTab({super.key, required this.notices, required this.onImport, required this.onAccounts, required this.onPlan});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final month = ref.watch(selectedMonthProvider);
    final summary = ref.watch(monthlySummaryProvider(month));
    final loadedAccounts = ref.watch(accountsProvider);
    final accounts = loadedAccounts.value ?? const <Account>[];
    final untagged = ref.watch(needsReviewEventsProvider).value ?? const <FinancialEvent>[];
    final styles = ref.watch(categoryStylesProvider).value ?? const CategoryStyles();
    final contacts = ref.watch(contactsAllowedProvider).value ?? false;
    final today = DateUtils.dateOnly(DateTime.now());
    final soon = (ref.watch(plannedProvider).value ?? const [])
        .where((p) => p.$1.nextDue.isBefore(DateTime(today.year, today.month, today.day + 4)))
        .take(3)
        .toList();
    final byId = {for (final a in accounts) a.id: a};
    final data = summary.value;

    return MoneyColumns(
      first: [
        _balance(context, accounts, data, month, loading: !loadedAccounts.hasValue && !loadedAccounts.hasError),
        ...notices,
        if (soon.isNotEmpty) ...[
          MoneyHeading('Due soon', action: 'See all', onAction: onPlan, top: 12),
          MoneyGroup([for (final (p, match) in soon) PlannedRow(p, match)]),
        ],
        if (untagged.isNotEmpty) ...[
          MoneyHeading(untagged.length == 1 ? 'Needs a tag' : 'Need a tag (${untagged.length})', top: 12),
          for (final e in untagged.take(2)) _Untagged(e, styles: styles, contactsRead: contacts),
        ],
      ],
      second: [
        if (summary.hasError)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 24),
            child: Text('Couldn’t load this month: ${summary.error}', style: Money.caption.copyWith(color: Money.problem)),
          )
        else
          SkeletonHandoff(
            loading: data == null,
            skeleton: const Column(children: [SizedBox(height: 64), SkeletonRows(5)]),
            child: data == null
                ? const SizedBox.shrink()
                : !data.hasData
                    ? _empty(month)
                    : Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
          MoneyHeading('Latest', action: 'Search', onAction: () => openTransactions(context, TransactionFilter.month(month)), top: 12),
          MoneyGroup([
            for (final e in data.events.take(5))
              TransactionCard(
                e,
                style: styles.of(e.category),
                account: byId[e.sourceAccountId] ?? byId[e.destinationAccountId],
                contactsRead: contacts,
                showDate: true,
                onTap: () => editTransaction(context, ref, e),
              ),
          ]),
                        ],
                      ),
          ),
      ],
    );
  }

  Widget _balance(BuildContext context, List<Account> accounts, MonthlyFinancialSummary? data, DateTime month, {required bool loading}) {
    final known = accounts.where(isAvailable).toList();
    final bank = known.where((a) => !isWallet(a)), wallet = known.where(isWallet);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onAccounts,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(4, 4, 4, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Available', style: Money.caption),
                SkeletonHandoff(
                  loading: loading,
                  skeleton: const Padding(
                    padding: EdgeInsets.symmetric(vertical: 8),
                    child: SkeletonBlock(width: 200, height: 34),
                  ),
                  child: known.isEmpty
                      ? Text('No balance yet', style: Money.title.copyWith(fontSize: 28))
                      : BigAmount(sumOf(known), size: 40),
                ),
                if (bank.isNotEmpty && wallet.isNotEmpty)
                  Text('Bank ${Money.rupees(sumOf(bank))}  +  Wallet ${Money.rupees(sumOf(wallet))}', style: Money.caption),
              ],
            ),
          ),
        ),
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(child: _flow(context, 'Income', Icons.south_west_rounded, data?.totalInflow, Money.green, FinancialEventType.inflow, month)),
              const SizedBox(width: 8),
              Expanded(child: _flow(context, 'Expenses', Icons.north_east_rounded, data?.totalOutflow, Money.plain, FinancialEventType.outflow, month)),
            ],
          ),
        ),
      ],
    );
  }

  Widget _flow(BuildContext context, String label, IconData icon, double? amount, Gradient gradient, FinancialEventType type, DateTime month) {
    final ink = inkOn(gradient.colors.first);
    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(16),
      clipBehavior: Clip.antiAlias,
      child: Ink(
        decoration: BoxDecoration(gradient: gradient),
        child: InkWell(
          onTap: () => openTransactions(context, TransactionFilter.month(month, types: {type})),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                Icon(icon, size: 20, color: ink),
                const SizedBox(width: 8),
                Expanded(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(label, style: Money.meta.copyWith(color: ink)),
                        Text(amount == null ? '' : Money.rupees(amount), style: Money.number(20, weight: 800, color: ink)),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _empty(DateTime month) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Nothing recorded in ${MoneyMonth.label(month)}', style: Money.heading),
            const SizedBox(height: 4),
            Text('Import your bank SMS to fill in the past few months, or add a transaction yourself.', style: Money.caption),
            const SizedBox(height: 16),
            MoneyButton('Import bank SMS', icon: Icons.sms_outlined, onPressed: onImport),
          ],
        ),
      );
}

/// A payment the app couldn't categorise. One tap tags it and remembers the payee.
class _Untagged extends ConsumerWidget {
  final FinancialEvent event;
  final CategoryStyles styles;
  final bool contactsRead;
  const _Untagged(this.event, {required this.styles, required this.contactsRead});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    Future<void> tag(String category) async {
      final count = await ref.read(categoryServiceProvider).tag(event.id, category);
      refreshMoney(ref);
      if (context.mounted && count > 1) showMoneyMessage(context, 'Tagged $count payments to the same payee as $category');
    }

    final pills = [
      for (final name in styles.names.take(5))
        MoneyPill(name, styles.of(name).iconData, color: styles.of(name).color, onTap: () => tag(name)),
      MoneyPill('More', Icons.more_horiz_rounded, onTap: () async {
        final name = await TagPicker.show(context, title: 'Tag ${event.payeeName}');
        if (name != null) await tag(name);
      }),
    ];
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: MoneyCard(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(event.payeeName, style: Money.button, maxLines: 1, overflow: TextOverflow.ellipsis),
                        ContactLine(event, contactsRead: contactsRead),
                        Text(DateFormat('d MMM, h:mm a').format(event.timestamp), style: Money.meta),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  Text(Money.rupees(event.amount), style: Money.figure),
                ],
              ),
            ),
            const SizedBox(height: 8),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(children: [for (final (i, p) in pills.indexed) ...[if (i > 0) const SizedBox(width: 8), p]]),
            ),
          ],
        ),
      ),
    );
  }
}
