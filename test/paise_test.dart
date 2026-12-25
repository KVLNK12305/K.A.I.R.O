import 'package:flutter_test/flutter_test.dart';
import 'package:isar_community/isar.dart';
import 'package:kairo/core/models/account.dart';
import 'package:kairo/core/models/financial_event.dart';
import 'package:kairo/core/models/money_plan.dart';
import 'package:kairo/core/services/finance/account_balance_service.dart';
import 'package:kairo/core/services/finance/money_plan_service.dart';
import 'package:kairo/core/services/financial_ledger_service.dart';
import 'package:kairo/core/services/kairo_isar.dart';
import 'support/test_isar.dart';

/// Exact comparisons on purpose: 0.1 + 0.2 must be 0.3, not 0.30000000000000004.
void main() {
  late Isar db;
  late FinancialLedgerService ledger;
  setUp(() async {
    db = await openTestIsar(kairoIsarSchemas);
    ledger = FinancialLedgerService(db);
  });
  tearDown(() => db.close(deleteFromDisk: true));

  Future<FinancialEvent> spend(int account, double amount) =>
      ledger.logTransaction(amount: amount, type: FinancialEventType.outflow, category: 'Food', sourceAccountId: account);

  for (final stated in [true, false]) {
    test('a balance is exact after adding, editing and deleting (${stated ? 'known' : 'no'} starting balance)', () async {
      final account = await ledger.saveOwnAccount(
          name: 'Test', type: AccountType.creditCard, institution: 'Test', currentBalance: stated ? 0 : null);
      Future<double> balance() async => (await db.accounts.get(account.id))!.currentBalance;

      final a = await spend(account.id, 0.1);
      final b = await spend(account.id, 0.2);
      expect(await balance(), -0.3);
      await ledger.updateTransaction(eventId: b.id, amount: 0.7);
      expect(await balance(), -0.8);
      await ledger.deleteTransaction(b.id);
      await ledger.deleteTransaction(a.id);
      expect(await balance(), 0);
      if (!stated) expect(isUnset((await db.accounts.get(account.id))!), isTrue, reason: 'back to nothing, not a tiny debt');
    });
  }

  test('monthly, overview and tag totals are exact', () async {
    final account = await ledger.saveOwnAccount(name: 'Test', type: AccountType.cash, institution: 'Cash', currentBalance: 100);
    for (var i = 0; i < 30; i++) {
      await spend(account.id, i.isEven ? 0.1 : 0.2);
    }
    final now = DateTime.now();
    final month = await ledger.getMonthlySummary(now.year, now.month);
    expect((month.totalOutflow, month.categoryBreakdown['Food']), (4.5, 4.5));
    final overview = await ledger.getOverview();
    expect((overview.monthBurn, overview.totalCashBalance), (4.5, 95.5));
  });

  test('an amount with extra decimals is saved as whole paise', () async {
    final account = await ledger.saveOwnAccount(name: 'Test', type: AccountType.cash, institution: 'Cash', currentBalance: 10);
    final event = await spend(account.id, 1.23456);
    expect((await db.financialEvents.get(event.id))!.amount, 1.23);
    expect((await db.accounts.get(account.id))!.currentBalance, 8.77);
  });

  test('a balance that already drifted is put right by the next payment, and saved amounts stay as they were', () async {
    final account = await ledger.saveOwnAccount(name: 'Test', type: AccountType.cash, institution: 'Cash');
    final old = FinancialEvent()
      ..timestamp = DateTime.now()
      ..amount = 1234567.89;
    await db.writeTxn(() async {
      await db.accounts.put(account..currentBalance = 0.1 + 0.2);
      await db.financialEvents.put(old);
    });
    await spend(account.id, 0.1);
    expect((await db.accounts.get(account.id))!.currentBalance, 0.2);
    expect((await db.financialEvents.get(old.id))!.amount, 1234567.89);
  });

  test('a loan repaid in parts comes to exactly nothing left', () {
    final loan = MoneyLoan()..amount = 0.3;
    expect(LoanStatus(loan, [for (final a in [0.1, 0.1, 0.1]) LoanRepayment()..amount = a]).left, 0);
  });
}
