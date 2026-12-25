import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart' show DateFormat;
import 'package:material_ui/material_ui.dart';
import '../../../core/services/finance/paise.dart';
import '../../../core/models/account.dart';
import '../../../core/models/financial_event.dart';
import '../../../core/services/finance/account_balance_service.dart' show AccountBalanceService;
import '../../../core/services/financial_ledger_service.dart';
import 'category_style.dart';
import 'money_sheets.dart';
import 'money_style.dart';

/// Every account on one line each, in the user's order.
class AccountsTab extends ConsumerStatefulWidget {
  const AccountsTab({super.key});

  @override
  ConsumerState<AccountsTab> createState() => _AccountsTabState();
}

class _AccountsTabState extends ConsumerState<AccountsTab> {
  /// The order just dropped, shown until it has been saved.
  List<Account>? _dropped;

  Future<void> _move(List<Account> all, int from, int to) async {
    final next = [...all];
    next.insert(to, next.removeAt(from));
    setState(() => _dropped = next);
    await ref.read(financialLedgerServiceProvider).reorderAccounts([for (final a in next) a.id]);
    ref.invalidate(accountsProvider);
    await ref.read(accountsProvider.future);
    if (mounted) setState(() => _dropped = null);
  }

  @override
  Widget build(BuildContext context) {
    final loaded = ref.watch(accountsProvider);
    final accounts = _dropped ?? loaded.value ?? const <Account>[];
    final events = ref.watch(monthlySummaryProvider(ref.watch(selectedMonthProvider))).value?.events ?? const <FinancialEvent>[];
    final known = accounts.where(isAvailable);
    final owed = accounts.where((a) => a.type == AccountType.creditCard && a.currentBalance < 0);

    Widget total(String label, double amount, Color? color) => Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: Money.meta),
              FittedBox(fit: BoxFit.scaleDown, child: Text(Money.rupees(amount), style: Money.number(18, weight: 800, color: color))),
            ],
          ),
        );

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 720),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            MoneyCard(
              child: Row(
                children: [
                  total('Bank', sumOf(known.where((a) => !isWallet(a))), null),
                  total('Wallet', sumOf(known.where(isWallet)), null),
                  total('Card owed', -sumOf(owed), owed.isEmpty ? null : Money.problem),
                ],
              ),
            ),
            MoneyHeading('Accounts', action: 'Add', onAction: () => AccountSheet.show(context), top: 12),
            if (loaded.hasError) Text('Couldn’t load accounts: ${loaded.error}', style: Money.caption.copyWith(color: Money.problem)),
            MoneyCard(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: ReorderableListView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                buildDefaultDragHandles: false,
                proxyDecorator: (child, _, _) => Material(color: Money.raised, child: child),
                itemCount: accounts.length,
                onReorderItem: (from, to) => _move(accounts, from, to),
                itemBuilder: (_, i) => KeyedSubtree(key: ValueKey(accounts[i].id), child: _row(accounts[i], i, events)),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _row(Account a, int index, List<FinancialEvent> events) {
    var income = 0.0, spent = 0.0;
    for (final e in events) {
      final effect = AccountBalanceService.effectOn(a.id, e);
      effect > 0 ? income = addMoney(income, effect) : spent = subtractMoney(spent, effect);
    }
    final owed = a.type == AccountType.creditCard && a.currentBalance < 0;
    final details = [
      if (a.accountLast4 != null) '•• ${a.accountLast4}',
      if (a.excluded) 'Not in total' else if (a.statedBalanceAt != null) 'Checked ${DateFormat('d MMM').format(a.statedBalanceAt!)}',
    ];
    return Row(
      children: [
        Expanded(
          child: MoneyRow(
            leading: RoundIcon(accountIcon(a), accountColor(a)),
            title: a.name,
            subtitle: details.isEmpty ? null : details.join(' · '),
            below: income + spent == 0
                ? null
                : Text('In ${Money.short(income)}, out ${Money.short(spent)}', style: Money.meta, maxLines: 1, overflow: TextOverflow.ellipsis),
            trailing: Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                if (isUnset(a))
                  Text('Set balance', style: Money.caption.copyWith(color: Money.received))
                else
                  Text(Money.rupees(owed ? -a.currentBalance : a.currentBalance),
                      style: Money.figure.copyWith(color: owed || a.currentBalance < 0 ? Money.problem : null)),
                if (owed) Text('Owed', style: Money.meta),
              ],
            ),
            onTap: () => AccountSheet.show(context, account: a),
          ),
        ),
        ReorderableDragStartListener(
          index: index,
          child: SizedBox.square(
            dimension: 48,
            child: Icon(Icons.drag_handle_rounded, size: 20, color: Money.muted, semanticLabel: 'Drag to reorder'),
          ),
        ),
      ],
    );
  }
}
