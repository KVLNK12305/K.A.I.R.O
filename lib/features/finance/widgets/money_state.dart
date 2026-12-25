import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:isar_community/isar.dart';
import '../../../core/models/financial_event.dart';
import '../../../core/models/message_format.dart';
import '../../../core/models/money_plan.dart';
import '../../../core/services/finance/contact_service.dart';
import '../../../core/services/finance/message_format_service.dart';
import '../../../core/services/finance/money_plan_service.dart';
import '../../../core/services/finance/money_settings.dart';
import '../../../core/services/financial_ledger_service.dart';
import '../../../core/services/home_widget_sync_service.dart';
import '../../../main.dart' show isar;
import 'category_style.dart';

export '../../../core/services/finance/account_balance_service.dart' show isUnset, isWallet, isAvailable, sumOf;

void refreshMoney(WidgetRef ref) {
  ref.invalidate(monthlySummaryProvider);
  ref.invalidate(availableMonthsProvider);
  ref.invalidate(financialOverviewProvider);
  ref.invalidate(recentFinancialEventsProvider);
  ref.invalidate(accountsProvider);
  ref.invalidate(cashWalletProvider);
  ref.invalidate(upiLiteWalletProvider);
  ref.invalidate(needsReviewEventsProvider);
  ref.invalidate(vpaRulesProvider);
  ref.invalidate(financeAnalyticsProvider);
  ref.invalidate(categoryStylesProvider);
  ref.invalidate(allTransactionsProvider);
  ref.invalidate(unreadMessagesProvider);
  ref.invalidate(plannedProvider);
  ref.invalidate(budgetsProvider);
  ref.invalidate(loansProvider);
  HomeWidgetSyncService.syncMoneyWidget();
}

final allTransactionsProvider = FutureProvider<List<FinancialEvent>>(
    (_) => isar.financialEvents.where().sortByTimestampDesc().findAll());

final unreadMessagesProvider = FutureProvider<List<UnreadMessage>>((_) => MessageFormatService(isar).unread());

final contactsAllowedProvider = FutureProvider<bool>((_) => ContactService.isAllowed());

/// Asks for contacts, then puts names on the payments already recorded.
Future<bool> allowContacts(WidgetRef ref) async {
  final allowed = await ContactService.requestAccess();
  if (allowed) await ContactService(isar).sync();
  ref.invalidate(contactsAllowedProvider);
  refreshMoney(ref);
  return allowed;
}

final planServiceProvider =
    Provider<MoneyPlanService>((ref) => MoneyPlanService(isar, ref.watch(financialLedgerServiceProvider)));

/// Each open planned payment, with a transaction that looks like it when there is one.
final plannedProvider = FutureProvider<List<(PlannedPayment, FinancialEvent?)>>((ref) async {
  final service = ref.watch(planServiceProvider);
  return [for (final p in await service.planned()) (p, await service.suggestionFor(p))];
});

final budgetsProvider = FutureProvider<List<MoneyBudget>>((ref) => ref.watch(planServiceProvider).budgets());

final loansProvider = FutureProvider<List<LoanStatus>>((ref) => ref.watch(planServiceProvider).loans());

class MoneySettingsNotifier extends Notifier<MoneySettings> {
  @override
  MoneySettings build() => MoneySettings.current;

  Future<void> change(MoneySettings next) async {
    MoneySettings.current = next; // Amounts and colours read this while building
    state = next;
    await next.save();
  }
}

final moneySettingsProvider = NotifierProvider<MoneySettingsNotifier, MoneySettings>(MoneySettingsNotifier.new);
