import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import '../../../Nav/smooth_page_route.dart';
import '../../../core/models/financial_event.dart';
import '../../../core/services/financial_ledger_service.dart';
import '../transactions_page.dart';
import 'money_sheets.dart';

void openTransactions(BuildContext context, TransactionFilter filter) =>
    Navigator.push(context, SmoothPageRoute(page: TransactionsPage(filter)));

Future<void> editTransaction(BuildContext context, WidgetRef ref, [FinancialEvent? event]) async {
  final accounts = await ref.read(accountsProvider.future);
  if (context.mounted) await TransactionSheet.show(context, event: event, accounts: accounts);
}
