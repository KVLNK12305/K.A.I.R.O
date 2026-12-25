import 'package:flutter_test/flutter_test.dart';
import 'package:isar_community/isar.dart';
import 'package:kairo/core/models/account.dart';
import 'package:kairo/core/models/financial_event.dart';
import 'package:kairo/core/models/money_plan.dart';
import 'package:kairo/core/services/backup_export_service.dart';
import 'package:kairo/core/services/finance/account_balance_service.dart';
import 'package:kairo/core/services/finance/android_notification_adapter.dart';
import 'package:kairo/core/services/finance/category_service.dart';
import 'package:kairo/core/services/finance/finance_analytics_service.dart';
import 'package:kairo/core/services/finance/message_format_service.dart';
import 'package:kairo/core/services/finance/money_export.dart';
import 'package:kairo/core/services/finance/money_plan_service.dart';
import 'package:kairo/core/services/finance/money_settings.dart';
import 'package:kairo/core/services/finance/payment_notification_parser.dart';
import 'package:kairo/core/services/financial_ledger_service.dart';
import 'package:kairo/core/services/kairo_isar.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'support/test_isar.dart';

// All names, numbers and messages are invented.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const out = FinancialEventType.outflow, into = FinancialEventType.inflow;
  late Isar db;
  late FinancialLedgerService ledger;
  late MoneyPlanService plans;
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    MoneySettings.current = const MoneySettings();
    db = await openTestIsar(kairoIsarSchemas);
    ledger = FinancialLedgerService(db);
    plans = MoneyPlanService(db, ledger);
  });
  tearDown(() {
    MoneySettings.current = const MoneySettings();
    return db.close(deleteFromDisk: true);
  });

  PlannedPayment plan(String title, double amount, DateTime due,
          {RepeatUnit unit = RepeatUnit.month, int every = 1, FinancialEventType type = out, String tag = 'Bills', int? account}) =>
      PlannedPayment()
        ..title = title
        ..amount = amount
        ..nextDue = due
        ..anchorDay = due.day
        ..unit = unit
        ..every = every
        ..type = type
        ..category = tag
        ..accountId = account;

  Future<void> sms(String body, DateTime at) => AndroidNotificationAdapter(resolutionEngine: ledger.resolutionEngine).record([
        {'source': 'SMS', 'packageName': 'sms:VM-ANYBNK-S', 'title': 'VM-ANYBNK-S', 'body': body, 'postTime': at.millisecondsSinceEpoch},
      ], suppressReviewNotifications: true);

  Future<List<FinancialEvent>> events() => db.financialEvents.where().sortByTimestamp().findAll();

  group('planned payments', () {
    test('repeat on the right days, even past short months', () {
      List<String> next(PlannedPayment p, int times) {
        final days = <String>[];
        var d = p.nextDue;
        for (var i = 0; i < times; i++) {
          d = MoneyPlanService.nextDate(p, d);
          days.add('${d.month}/${d.day}');
        }
        return days;
      }

      expect(next(plan('a', 1, DateTime(2027, 1, 31)), 3), ['2/28', '3/31', '4/30']);
      expect(next(plan('a', 1, DateTime(2026, 11, 30), every: 3), 2), ['2/28', '5/30']);
      expect(next(plan('a', 1, DateTime(2028, 2, 29), unit: RepeatUnit.year), 4), ['2/28', '2/28', '2/28', '2/29']);
      expect(next(plan('a', 1, DateTime(2026, 12, 28), unit: RepeatUnit.week), 2), ['1/4', '1/11']);
      expect(next(plan('a', 1, DateTime(2026, 12, 31), unit: RepeatUnit.day), 1), ['1/1']);
    });

    test('the forecast counts what is due before month end, including what was missed', () {
      final end = DateTime(2027, 1, 1);
      final list = [
        plan('Rent', 10000, DateTime(2026, 11, 28)), // Missed once, due again on the 28th
        plan('Milk', 100, DateTime(2026, 12, 20), unit: RepeatUnit.week), // 20th and 27th
        plan('Salary', 50000, DateTime(2026, 12, 31), type: into),
        plan('Trip', 5000, DateTime(2027, 1, 2), unit: RepeatUnit.once),
        plan('Gift', 700, DateTime(2026, 12, 30), unit: RepeatUnit.once),
      ];
      expect(MoneyPlanService.plannedChange(list, end), 50000 - 20000 - 200 - 700);
    });

    test('a bank message ticks off the right plan and moves it on', () async {
      await plans.savePlanned(plan('Netflix', 199, DateTime(2026, 12, 20), tag: 'Subscriptions'));
      await sms('Rs 199 paid from A/c XX1234 to NETFLIX COM via UPI', DateTime(2026, 12, 21, 9));
      await sms('Rs 199 paid from A/c XX1234 to SOME SHOP via UPI', DateTime(2026, 12, 21, 12));
      expect(await plans.matchPayments(), 1);
      expect((await plans.planned()).single.nextDue, DateTime(2027, 1, 20));
      expect((await events()).map((e) => e.plannedPaymentId != null), [true, false]);
      expect(await plans.matchPayments(), 0, reason: 'one payment settles one time');
    });

    test('does not guess: a different name is only suggested, and then remembered', () async {
      final rent = plan('Rent', 12000, DateTime(2026, 12, 1));
      await plans.savePlanned(rent);
      await sms('Rs 12000 debited from A/c XX1234 to ramesh@okaxis via UPI', DateTime(2026, 12, 2));
      expect(await plans.matchPayments(), 0);
      final match = await plans.suggestionFor((await plans.planned()).single);
      expect(match!.vpaOrMerchant, 'ramesh@okaxis');
      await plans.settleWith((await plans.planned()).single, match);
      expect((await events()).single.category, 'Bills', reason: 'the plan knew the tag');

      await sms('Rs 12500 debited from A/c XX1234 to ramesh@okaxis via UPI', DateTime(2027, 1, 1));
      expect(await plans.matchPayments(), 1, reason: 'the same person, and rent went up a little');
    });

    test('names that only share a word are not the same', () {
      final p = plan('House rent', 100, DateTime(2026, 12, 1));
      expect(MoneyPlanService.isFor(p, FinancialEvent()..merchantOrEntity = 'House Of Shoes'), isFalse);
      expect(MoneyPlanService.isFor(p, FinancialEvent()..merchantOrEntity = 'Rent'), isTrue);
      expect(MoneyPlanService.isFor(plan('Ola', 1, DateTime(2026)), FinancialEvent()..merchantOrEntity = 'Nicolas'), isFalse);
    });

    test('paying here and then hearing from the bank is one payment', () async {
      final bank = await ledger.saveOwnAccount(
          name: 'Bank', type: AccountType.bankSavings, institution: 'ANYBNK', accountLast4: '1234', currentBalance: 1000);
      final at = DateTime.now().add(const Duration(minutes: 5));
      await plans.savePlanned(plan('Gym', 300, DateTime(at.year, at.month, at.day), account: bank.id));
      await plans.pay((await plans.planned()).single, at: at);
      expect((await db.accounts.get(bank.id))!.currentBalance, 700);
      await sms('Rs 300 debited from A/c XX1234 to POWERHOUSE via UPI Ref 612345678901', at.add(const Duration(hours: 2)));
      expect((await db.accounts.get(bank.id))!.currentBalance, 400);
      expect(await plans.matchPayments(), 1);
      expect((await events()).map((e) => (e.merchantOrEntity, e.source)), [('Powerhouse', 'SMS')]);
      expect((await db.accounts.get(bank.id))!.currentBalance, 700);
      expect(await plans.matchPayments(), 0);
    });

    test('skipping moves on without a payment, and one-offs finish', () async {
      await plans.savePlanned(plan('Trip', 500, DateTime(2026, 12, 5), unit: RepeatUnit.once));
      await plans.skip((await plans.planned()).single);
      expect(await plans.planned(), isEmpty);
      expect(await events(), isEmpty);
    });
  });

  test('budgets count only their tags, and share what is left over the days', () {
    FinancialEvent e(double amount, String tag, {FinancialEventType type = out, bool self = false}) => FinancialEvent()
      ..amount = amount
      ..category = tag
      ..type = type
      ..isSelfTransfer = self
      ..timestamp = DateTime(2026, 12, 5);
    final list = [e(100, 'Food'), e(50, 'Chai'), e(900, 'Bills'), e(70, 'Food', type: into), e(80, 'Food', self: true)];
    final month = DateTime(2026, 12);
    final food = BudgetStatus.of(MoneyBudget()..name = 'x'..amount = 350..tags = ['Food', 'Chai'], list, month, DateTime(2026, 12, 22, 18));
    expect((food.spent, food.left, food.daysLeft, food.perDay), (150, 200, 10, 20));
    final all = BudgetStatus.of(MoneyBudget()..name = 'x'..amount = 1000, list, month, DateTime(2027, 2, 1));
    expect((all.left, all.daysLeft, all.perDay), (-50, 0, null));
  });

  test('loans: repayments bring them down, interest does not, and none of it is spending', () async {
    final bank = await ledger.saveOwnAccount(name: 'Bank', type: AccountType.bankSavings, institution: 'B', currentBalance: 10000);
    double balance() => db.accounts.getSync(bank.id)!.currentBalance;
    final now = DateTime.now().add(const Duration(minutes: 1));
    final loan = MoneyLoan()..person = 'Asha'..amount = 3000..lent = true..date = now;
    await plans.saveLoan(loan, accountId: bank.id);
    expect(balance(), 7000);
    await plans.addRepayment(loan, 1000, at: now, accountId: bank.id);
    await plans.addRepayment(loan, 50, at: now, interest: true, accountId: bank.id);
    await plans.addRepayment(loan, 500, at: now);
    var s = (await plans.loans()).single;
    expect((s.left, s.repaid, s.interest, s.settled), (1500, 1500, 50, false));
    expect(balance(), 8050);
    final month = await ledger.getMonthlySummary(now.year, now.month);
    expect((month.totalOutflow, month.totalInflow), (0, 50));

    await plans.deleteRepayment(s.repayments.firstWhere((r) => r.amount == 1000));
    expect(balance(), 7050);
    await plans.addRepayment(loan, 2500, at: now);
    s = (await plans.loans()).single;
    expect(s.settled, isTrue);
    await plans.deleteLoan(loan);
    expect(await plans.loans(), isEmpty);
    expect(await db.loanRepayments.count(), 0);

    await plans.saveLoan(MoneyLoan()..person = 'Ravi'..amount = 200..lent = false..date = now, accountId: bank.id);
    expect(balance(), 7250, reason: 'borrowed money arrives');
  });

  group('a month that starts on payday', () {
    setUp(() => MoneySettings.current = const MoneySettings(monthStart: 25));

    test('has the right edges', () {
      final december = DateTime(2026, 12);
      expect(MoneyMonth.of(DateTime(2026, 12, 25)), december);
      expect(MoneyMonth.of(DateTime(2027, 1, 24, 23, 59)), december);
      expect(MoneyMonth.of(DateTime(2026, 12, 24, 23, 59)), DateTime(2026, 11));
      expect((MoneyMonth.start(december), MoneyMonth.end(december), MoneyMonth.days(december)),
          (DateTime(2026, 12, 25), DateTime(2027, 1, 25), 31));
      expect(MoneyMonth.label(december), '25 Dec – 24 Jan');
      expect((MoneyMonth.dayNumber(december, DateTime(2027, 1, 24)), MoneyMonth.dateOf(december, 31)), (31, DateTime(2027, 1, 24)));
    });

    test('changes summaries, the month list and trends together', () async {
      for (final (day, amount) in [(DateTime(2026, 12, 24, 23), 1.0), (DateTime(2026, 12, 25), 10.0), (DateTime(2027, 1, 24, 23, 59, 59, 999), 100.0), (DateTime(2027, 1, 25), 1000.0)]) {
        await ledger.logTransaction(amount: amount, type: out, timestamp: day);
      }
      expect((await ledger.getMonthlySummary(2026, 12)).totalOutflow, 110);
      expect(await ledger.getAvailableMonths(), containsAll([DateTime(2026, 11), DateTime(2026, 12), DateTime(2027, 1)]));
      final t = FinanceAnalyticsService.compute(await events(), anchorMonth: DateTime(2026, 12), clockNow: DateTime(2027, 1, 3));
      expect(t.monthlyTrend.last.outflow, 110);
      expect((t.dailySpendSeries.first.amount, t.dailySpendSeries.last.amount, t.dailySpendSeries.length), (10, 100, 31));
      expect(t.dailyRunRate, 11, reason: 'ten days in');
    });
  });

  group('payments in another currency', () {
    const body = 'USD 20.00 spent on Card XX9012 at OPENAI. Avl Lmt Rs 50,000';
    final at = DateTime(2026, 12, 20, 10);

    test('are read apart from the card limit', () {
      expect(PaymentNotificationParser.foreignPart(body), ('USD', 20.0));
      expect(PaymentNotificationParser.foreignPart('Paid €1,250.50 at SHOP'), ('EUR', 1250.5));
      expect(PaymentNotificationParser.foreignPart('Rs 20 paid'), isNull);
      expect(PaymentNotificationParser.foreignPayee(body), 'Openai');
    });

    test('are asked about once, and stay answered', () async {
      final messages = MessageFormatService(db);
      await sms(body, at);
      expect(await events(), isEmpty);
      final e = await ledger.logTransaction(amount: 1700, type: out, merchantOrEntity: 'Openai', timestamp: at, foreignAmount: 20, foreignCurrency: 'USD');
      await ledger.settleForeign((await messages.unread()).single, event: e);
      await sms(body, at);
      await sms(body, at.add(const Duration(minutes: 3))); // The inbox can give a slightly different time
      expect(await messages.unread(), isEmpty);
      final saved = (await events()).single;
      expect((saved.amount, saved.foreignAmount, saved.foreignCurrency), (1700, 20, 'USD'));
      await ledger.updateTransaction(eventId: saved.id, amount: 90, foreignAmount: () => null);
      expect((await events()).single.foreignCurrency, isNull);
    });
  });

  test('accounts keep their order, can sit out of the total, and leave payments behind', () async {
    Future<Account> add(String name, double balance) =>
        ledger.saveOwnAccount(name: name, type: AccountType.bankSavings, institution: name, currentBalance: balance);
    final a = await add('A', 100), b = await add('B', 20), c = await add('C', 3);
    await ledger.reorderAccounts([c.id, a.id, b.id]);
    await add('D', 1);
    await ledger.saveOwnAccount(id: a.id, name: 'A', type: a.type, institution: 'A', excluded: true);
    final all = await ledger.getAccounts();
    expect(all.map((x) => x.name), ['C', 'A', 'B', 'D']);
    expect(sumOf(all.where(isAvailable)), 24);
    final e = await ledger.logTransaction(amount: 5, type: out, sourceAccountId: b.id);
    await plans.savePlanned(plan('x', 1, DateTime(2027), account: b.id));
    await ledger.deleteAccount(b.id);
    expect((await db.financialEvents.get(e.id))!.sourceAccountId, isNull);
    expect((await plans.planned()).single.accountId, isNull);
  });

  test('renaming or deleting a tag carries plans and budgets along', () async {
    await plans.savePlanned(plan('Swiggy One', 100, DateTime(2027), tag: 'Food'));
    await plans.saveBudget(MoneyBudget()..name = 'x'..amount = 1..tags = ['Food', 'Chai']);
    final tags = CategoryService(db);
    await tags.save(original: 'Food', name: 'Meals', colorValue: 1, icon: 'food');
    expect((await plans.planned()).single.category, 'Meals');
    expect((await plans.budgets()).single.tags, ['Meals', 'Chai']);
    await tags.remove('Chai', moveTo: 'Meals');
    expect((await plans.budgets()).single.tags, ['Meals']);
  });

  test('the CSV is safe to open and keeps bank messages out', () async {
    final accounts = [Account()..id = 7..name = 'My, bank'];
    final csv = transactionsCsv([
      FinancialEvent()..timestamp = DateTime(2026, 12, 5, 9, 5)..amount = 1234.5..merchantOrEntity = '=HYPERLINK("x")'..category = 'Food'..sourceAccountId = 7..notes = 'line one\nline two',
      FinancialEvent()..timestamp = DateTime(2026, 12, 6)..amount = 50..type = into..merchantOrEntity = 'रवि'..category = 'Income'..sourceAccountId = 7..source = 'SMS'..notes = 'A/c XX1234 Ref 612345678901',
    ], accounts);
    expect(csv, startsWith('\uFEFFDate,Time,Type'));
    expect(csv, contains('2026-12-05,09:05,Spent,"\'=HYPERLINK(""x"")",Food,1234.50,,"My, bank",,"line one\nline two"\r\n'));
    expect(csv, contains('Received,रवि,Income,50.00,,,"My, bank",\r\n'));
    expect(csv, isNot(contains('612345678901')));
  });

  test('settings survive, and bad ones do not stop the app', () async {
    await const MoneySettings(monthStart: 25, goal: 5000, hidden: true, light: true, rates: {'USD': 85.5}).save();
    final s = await MoneySettings.load();
    expect((s.monthStart, s.goal, s.hidden, s.light, s.rates['USD']), (25, 5000, true, true, 85.5));
    for (final bad in [null, '', '[]', '{"monthStart":99,"goal":-1,"rates":{"USD":"x"}}', '{"monthStart":"a"}']) {
      final d = MoneySettings.decode(bad);
      expect(d.monthStart, inInclusiveRange(1, 28), reason: '$bad');
      expect((d.goal, d.locked, d.rates.length), (null, false, 0), reason: '$bad');
    }
  });

  test('a backup brings plans, budgets, loans and settings back, but not the lock', () async {
    await const MoneySettings(monthStart: 10, goal: 9, locked: true).save();
    await plans.savePlanned(plan('Rent', 100, DateTime(2027, 1, 31))..payees = ['ramesh@okaxis']);
    await plans.saveBudget(MoneyBudget()..name = 'Food'..amount = 5..tags = ['Food']);
    final loan = MoneyLoan()..person = 'Asha'..amount = 30..date = DateTime(2026, 12, 1);
    await plans.saveLoan(loan);
    await plans.addRepayment(loan, 10, at: DateTime(2026, 12, 2));
    final backup = BackupExportService(db);
    final json = await backup.buildBackupJson();
    await db.writeTxn(() => db.clear());
    await const MoneySettings().save();
    await backup.restore(backup.parse(json));
    final p = (await plans.planned()).single;
    expect((p.title, p.nextDue, p.anchorDay, p.payees.single), ('Rent', DateTime(2027, 1, 31), 31, 'ramesh@okaxis'));
    expect((await plans.budgets()).single.tags, ['Food']);
    expect((await plans.loans()).single.left, 20);
    final s = MoneySettings.current;
    expect((s.monthStart, s.goal, s.locked), (10, 9, false));
  });
}
