import 'dart:io';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart' show DateFormat;
import 'package:isar_community/isar.dart';
import 'package:kairo/core/models/account.dart';
import 'package:kairo/core/models/financial_event.dart';
import 'package:kairo/core/services/financial_ledger_service.dart';
import 'package:kairo/core/services/kairo_isar.dart';
import 'package:kairo/core/theme/app_theme.dart';
import 'package:kairo/core/services/finance/message_format_service.dart';
import 'package:kairo/features/finance/finance_page.dart';
import 'package:kairo/features/finance/teach_page.dart';
import 'package:kairo/features/finance/transactions_page.dart';
import 'package:kairo/features/finance/widgets/transaction_card.dart';
import 'package:kairo/core/models/money_plan.dart';
import 'package:kairo/core/services/finance/money_plan_service.dart';
import 'package:kairo/core/services/finance/money_settings.dart';
import 'package:kairo/features/finance/widgets/money_lock.dart';
import 'package:kairo/features/finance/widgets/money_motion.dart';
import 'package:kairo/features/finance/widgets/plan_sheets.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:kairo/features/finance/widgets/money_charts.dart';
import 'package:kairo/features/finance/widgets/money_sheets.dart';
import 'package:kairo/features/finance/widgets/money_style.dart';
import 'package:kairo/main.dart' as app;
import 'package:material_ui/material_ui.dart';
import 'support/test_isar.dart';

// Set KAIRO_SHOTS to a folder to also save pictures of each screen.
final _shots = Platform.environment['KAIRO_SHOTS'];

Future<void> _loadFonts() async {
  Future<void> load(String family, List<String> paths) {
    final loader = FontLoader(family);
    for (final p in paths) {
      loader.addFont(Future.value(ByteData.sublistView(File(p).readAsBytesSync())));
    }
    return loader.load();
  }

  await load('Anek Latin', ['assets/fonts/AnekLatin.ttf']);
  final icons = File('${Platform.environment['FLUTTER_ROOT']}/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf');
  if (icons.existsSync()) await load('MaterialIcons', [icons.path]);
}

Future<void> _addSampleData() async {
  final ledger = FinancialLedgerService(app.isar);
  final now = DateTime.now();
  final bank = await ledger.saveOwnAccount(
      name: 'HDFC Bank', type: AccountType.bankSavings, institution: 'HDFC Bank', accountLast4: '1234', currentBalance: 48210);
  await ledger.saveOwnAccount(name: 'Cash', type: AccountType.cash, institution: 'Cash', currentBalance: 1350);
  await ledger.saveOwnAccount(name: 'ICICI card', type: AccountType.creditCard, institution: 'ICICI Bank', currentBalance: -6240);
  await ledger.saveOwnAccount(name: 'Zerodha', type: AccountType.investmentBroker, institution: 'Zerodha');
  const payees = [
    ('Swiggy', 'Food', 340.0), ('Uber', 'Transport', 215.0), ('Netflix', 'Subscriptions', 199.0),
    ('Blinkit', 'Groceries', 612.0), ('Airtel', 'Bills', 799.0), ('Apollo Pharmacy', 'Health', 430.0),
    ('Myntra', 'Shopping', 1899.0), ('Chai Point', 'Chai', 60.0),
  ];
  Future<void> add(FinancialEventType type, String payee, String category, double amount, DateTime at) => ledger.logTransaction(
      amount: amount, type: type, category: category, merchantOrEntity: payee, sourceAccountId: bank.id, timestamp: at);
  for (var i = 0; i < 90; i++) {
    final (payee, category, amount) = payees[(i * 5) % payees.length];
    await add(FinancialEventType.outflow, payee, category, amount + (i * 37) % 90, now.subtract(Duration(hours: 15 * i + 1)));
  }
  for (final m in [now.month, now.month - 1]) {
    await add(FinancialEventType.inflow, 'Acme Ltd', 'Salary', 62000, DateTime(now.year, m, 1, 0, 1));
    await add(FinancialEventType.investment, 'Index fund', 'Investments', 10000, DateTime(now.year, m, 1, 0, 2));
  }
  await app.isar.writeTxn(() => app.isar.financialEvents.put(FinancialEvent()
    ..timestamp = now
    ..amount = 180
    ..merchantOrEntity = 'Ramesh K'
    ..needsReview = true
    ..source = 'SMS'));
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    MoneySettings.current = const MoneySettings();
    MoneyLock.isOpen = false;
  });

  Future<void> settle(WidgetTester t) async {
    for (var i = 0; i < 24; i++) {
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 25)));
      await t.pump(const Duration(milliseconds: 200));
    }
  }

  Future<void> open(WidgetTester t, Widget page,
      {bool sample = true, bool contacts = false, Future<void> Function()? seed, double textScale = 1, Size size = const Size(412, 915), String? shot}) async {
    await t.runAsync(() async {
      await _loadFonts();
      app.isar = await openTestIsar(kairoIsarSchemas);
      if (sample) await _addSampleData();
      await seed?.call();
    });
    t.view.devicePixelRatio = 2;
    t.view.physicalSize = size * 2;
    t.platformDispatcher.textScaleFactorTestValue = textScale;
    addTearDown(t.view.reset);
    addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
    await t.pumpWidget(ProviderScope(
      overrides: [contactsAllowedProvider.overrideWith((_) async => contacts)],
      child: MaterialApp(debugShowCheckedModeBanner: false, theme: AppTheme.brutalist, home: page),
    ));
    await settle(t);
    if (_shots != null && shot != null) {
      await expectLater(find.byType(MaterialApp), matchesGoldenFile('$_shots/$shot.png'));
    }
  }

  Future<void> close(WidgetTester t) async {
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 1));
  }

  testWidgets('home shows the total split, the month, tags and the latest payments', (t) async {
    await open(t, const FinancePage(), size: const Size(412, 1500), shot: 'home');
    for (final text in ['Available', 'Needs a tag', 'Latest', 'Income', 'Expenses']) {
      expect(find.text(text), findsOneWidget, reason: text);
    }
    expect(find.bySemanticsLabel(RegExp('₹49,560.00')), findsOneWidget, reason: 'bank plus cash, without the card or investments');
    expect(find.text('Bank ₹48,210  +  Wallet ₹1,350'), findsOneWidget);
    expect(find.byType(TransactionCard), findsNWidgets(5));
    await close(t);
  });

  Future<void> payPeople() => app.isar.writeTxn(() => app.isar.financialEvents.putAll([
        for (final (i, (vpa, name)) in [('9876543210@ybl', 'Ravi Bhai'), ('9123456780@ybl', null)].indexed)
          FinancialEvent()
            ..timestamp = DateTime.now().subtract(Duration(seconds: i))
            ..amount = 20
            ..category = 'Split'
            ..source = 'SMS'
            ..merchantOrEntity = vpa.split('@').first
            ..vpaOrMerchant = vpa
            ..contactName = name,
      ]));

  Future<void> tapOn(WidgetTester t, Finder f) async {
    await t.ensureVisible(f);
    await t.tap(f);
    await settle(t);
  }

  Finder field(String label) =>
      find.byWidgetPredicate((w) => w is TextField && w.decoration?.labelText == label);

  testWidgets('plan: add, pay and skip a payment, set a budget, track a loan', (t) async {
    await open(t, const FinancePage(tab: MoneyTab.plan), size: const Size(412, 2200));
    expect(find.textContaining('you’ll have'), findsOneWidget);
    Future<void> add(String section) => tapOn(
        t, find.descendant(of: find.ancestor(of: find.text(section), matching: find.byType(MoneyHeading)), matching: find.text('Add')));
    Finder save() => find.widgetWithText(MoneyButton, 'Save');

    await add('Planned payments');
    await tapOn(t, save());
    expect(find.text('Enter a name'), findsOneWidget);
    await t.enterText(field('Name'), 'Broadband');
    await t.enterText(field('Amount'), '999');
    await tapOn(t, save());
    expect(find.text('Broadband'), findsOneWidget);
    expect(find.textContaining('Today'), findsOneWidget);
    await tapOn(t, find.text('Pay'));
    expect(find.text('Pay'), findsNothing, reason: 'the next one is a month away');
    final paid = await t.runAsync(() => app.isar.financialEvents.filter().merchantOrEntityEqualTo('Broadband').findAll());
    expect(paid!.map((e) => (e.amount, e.source)), [(999.0, MoneyPlanService.paidByHand)]);

    await add('Budgets');
    await t.enterText(field('Limit for the month'), '100');
    await tapOn(t, find.widgetWithText(MoneyPill, 'Shopping'));
    await tapOn(t, save());
    expect(find.text('over'), findsOneWidget);

    await add('Loans');
    await t.enterText(field('Who owes you'), 'Asha');
    await t.enterText(field('Amount'), '500');
    await tapOn(t, save());
    await tapOn(t, find.text('Asha'));
    await t.enterText(field('They paid you'), '600');
    await tapOn(t, find.widgetWithText(MoneyButton, 'Add repayment'));
    expect(find.textContaining('Only ₹500 is left'), findsOneWidget);
    await t.enterText(field('They paid you'), '200');
    await tapOn(t, find.widgetWithText(MoneyButton, 'Add repayment'));
    expect(find.text('₹200 of ₹500 paid back'), findsOneWidget);
    if (_shots != null) await expectLater(find.byType(MaterialApp), matchesGoldenFile('$_shots/loan.png'));
    await t.tapAt(const Offset(200, 20));
    await settle(t);

    await tapOn(t, find.text('Set'));
    await t.enterText(field('Goal'), '100000');
    await tapOn(t, save());
    expect(find.textContaining('to go'), findsOneWidget);
    if (_shots != null) await expectLater(find.byType(MaterialApp), matchesGoldenFile('$_shots/plan.png'));
    await close(t);
  });

  testWidgets('with a screen reader, delete asks instead of being held', (t) async {
    var deleted = 0;
    await t.pumpWidget(MaterialApp(
      home: MediaQuery(
        data: const MediaQueryData(accessibleNavigation: true),
        child: Scaffold(body: HoldToDelete(onDelete: () async => deleted++, question: 'Delete this?', note: 'Really')),
      ),
    ));
    await t.tap(find.byType(HoldToDelete));
    await t.pumpAndSettle();
    await t.tap(find.text('Keep it'));
    await t.pumpAndSettle();
    expect(deleted, 0);
    await t.tap(find.byType(HoldToDelete));
    await t.pumpAndSettle();
    await t.tap(find.widgetWithText(TextButton, 'Delete'));
    await t.pumpAndSettle();
    expect(deleted, 1);
  });

  testWidgets('loading never claims there is no balance', (t) async {
    await t.runAsync(() async {
      app.isar = await openTestIsar(kairoIsarSchemas);
      await _addSampleData();
    });
    await t.pumpWidget(ProviderScope(child: MaterialApp(theme: AppTheme.brutalist, home: const FinancePage())));
    expect(find.text('No balance yet'), findsNothing);
    expect(find.byType(SkeletonRows), findsOneWidget);
    if (_shots != null) await expectLater(find.byType(MaterialApp), matchesGoldenFile('$_shots/loading.png'));
    await settle(t);
    expect(find.byType(SkeletonRows), findsNothing);
    expect(find.byType(TransactionCard), findsWidgets);
    await close(t);
  });

  testWidgets('the tab highlight glides, and jumps when animations are off', (t) async {
    Widget tabs(int selected, {bool still = false}) => MaterialApp(
          home: MediaQuery(
            data: MediaQueryData(size: const Size(400, 800), disableAnimations: still),
            child: Center(child: GlideSwitch<int>(options: const [(0, 'A'), (1, 'B')], selected: selected, onSelected: (_) {})),
          ),
        );
    double x() => t.getTopLeft(find.byKey(const ValueKey('glide highlight'))).dx;
    await t.pumpWidget(tabs(0));
    final start = x();
    await t.pumpWidget(tabs(1));
    await t.pump(const Duration(milliseconds: 60));
    final middle = x();
    await t.pumpAndSettle();
    expect(middle, inExclusiveRange(start, x()));
    await t.pumpWidget(tabs(0, still: true));
    await t.pump();
    await t.pump();
    expect(x(), start);
  });

  testWidgets('the import button shrinks to a spinner and back without jumping in height', (t) async {
    await t.runAsync(_loadFonts);
    var pressed = 0;
    Widget button(bool busy) => MaterialApp(
          theme: AppTheme.brutalist,
          home: Scaffold(
            body: Center(
              child: SizedBox(
                width: 320,
                child: ProgressButton('Import again', busyLabel: 'Importing', busy: busy, onPressed: () => pressed++),
              ),
            ),
          ),
        );
    Size size() => t.getSize(find.byType(AnimatedContainer));
    await t.pumpWidget(button(false));
    await t.tap(find.text('Import again'));
    expect(pressed, 1);
    final full = size();
    for (final busy in [true, false]) {
      await t.pumpWidget(button(busy));
      for (var i = 0; i < 20; i++) {
        await t.pump(const Duration(milliseconds: 16));
        expect(size().height, full.height, reason: 'busy $busy, frame $i');
      }
      expect(size().width, busy ? 52 : full.width);
      expect(find.bySemanticsLabel('Importing'), busy ? findsOneWidget : findsNothing);
    }
    expect(t.takeException(), isNull);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('hiding amounts hides all of them, everywhere', (t) async {
    await open(t, const FinancePage(), size: const Size(412, 1500));
    await tapOn(t, find.byTooltip('Hide amounts'));
    for (final tab in ['Home', 'Accounts', 'Plan', 'Stats']) {
      await tapOn(t, find.text(tab));
      final shown = [for (final w in t.widgetList<Text>(find.byType(Text))) w.data ?? w.textSpan?.toPlainText() ?? ''];
      expect(shown.where((s) => RegExp(r'₹\s?\d').hasMatch(s)), isEmpty, reason: tab);
    }
    expect(MoneySettings.current.hidden, isTrue);
    await tapOn(t, find.byTooltip('Show amounts'));
    await tapOn(t, find.text('Home'));
    expect(find.textContaining('₹48,210'), findsOneWidget);
    await close(t);
  });

  testWidgets('a locked page shows nothing until the phone confirms', (t) async {
    MoneySettings.current = const MoneySettings(locked: true);
    final answers = [UnlockResult.cancelled, UnlockResult.ok];
    await open(t, MoneyLock(ask: () async => answers.removeAt(0), child: const Text('Secret')), sample: false);
    expect(find.text('Secret'), findsNothing);
    await tapOn(t, find.text('Unlock'));
    expect(find.text('Secret'), findsOneWidget);
    await close(t);
  });

  testWidgets('Money locks after a minute away, even from another page', (t) async {
    MoneySettings.current = const MoneySettings(locked: true);
    var now = DateTime(2026, 12, 25, 10);
    MoneyLock.now = () => now;
    addTearDown(() => MoneyLock.now = DateTime.now);
    await open(t, MoneyLock(ask: () async => UnlockResult.ok, child: const Text('Secret')), sample: false);
    expect(MoneyLock.isOpen, isTrue);
    await t.pumpWidget(const MaterialApp(home: Text('Another page')));
    Future<void> away(Duration time) async {
      for (final s in [AppLifecycleState.inactive, AppLifecycleState.hidden, AppLifecycleState.paused]) {
        t.binding.handleAppLifecycleStateChanged(s);
      }
      now = now.add(time);
      for (final s in [AppLifecycleState.hidden, AppLifecycleState.inactive, AppLifecycleState.resumed]) {
        t.binding.handleAppLifecycleStateChanged(s);
      }
      await t.pump();
    }

    await away(const Duration(seconds: 30));
    expect(MoneyLock.isOpen, isTrue);
    await away(const Duration(minutes: 2));
    expect(MoneyLock.isOpen, isFalse);
    await close(t);
  });

  testWidgets('a payment in another currency is saved in rupees', (t) async {
    const body = 'USD 20.00 spent on Card XX9012 at OPENAI. Avl Lmt Rs 50,000';
    await open(t, const FinancePage(),
        size: const Size(412, 1500),
        seed: () => MessageFormatService(app.isar).saveUnread([MessageFormatService.unreadFrom('VM-ANYBNK-S', body, DateTime.now())]));
    await tapOn(t, find.text('Paid in another currency'));
    await tapOn(t, find.widgetWithText(MoneyButton, 'Save'));
    expect(find.text('Enter how many rupees one USD is'), findsOneWidget);
    await t.enterText(field('One USD in rupees'), '85.5');
    await t.pump();
    expect(find.text('That’s ₹1,710'), findsOneWidget);
    if (_shots != null) await expectLater(find.byType(MaterialApp), matchesGoldenFile('$_shots/foreign.png'));
    await tapOn(t, find.widgetWithText(MoneyButton, 'Save'));
    expect(find.text('Paid in another currency'), findsNothing);
    final e = (await t.runAsync(() => app.isar.financialEvents.filter().merchantOrEntityEqualTo('Openai').findFirst()))!;
    expect((e.amount, e.foreignAmount), (1710.0, 20.0));
    expect(MoneySettings.current.rates['USD'], 85.5, reason: 'offered next time');
    await close(t);
  });

  Future<void> addPlans() async {
    final now = DateTime.now();
    final plans = MoneyPlanService(app.isar, FinancialLedgerService(app.isar));
    PlannedPayment plan(String title, double amount, int days, String tag, {FinancialEventType type = FinancialEventType.outflow}) {
      final due = DateTime(now.year, now.month, now.day + days);
      return PlannedPayment()..title = title..amount = amount..nextDue = due..anchorDay = due.day..category = tag..type = type;
    }

    await plans.savePlanned(plan('House rent', 12000, -2, 'Bills'));
    await plans.savePlanned(plan('Spotify', 119, 2, 'Subscriptions'));
    await plans.savePlanned(plan('Salary', 62000, 12, 'Income', type: FinancialEventType.inflow));
    await plans.saveBudget(MoneyBudget()..name = 'All spending'..amount = 30000);
    await plans.saveBudget(MoneyBudget()..name = 'Food'..amount = 2000..tags = ['Food', 'Chai']);
    await plans.saveLoan(MoneyLoan()..person = 'Asha'..amount = 5000..date = now);
    await plans.saveLoan(MoneyLoan()..person = 'Ravi'..amount = 1200..lent = false..date = now);
  }

  testWidgets('every tab fits small phones with large text, tablets, and phones on their side', (t) async {
    for (final (name, size, scale) in [('small', const Size(320, 2600), 1.6), ('tablet', const Size(1000, 1300), 1.0), ('side', const Size(915, 412), 1.0)]) {
      for (final tab in MoneyTab.values) {
        MoneySettings.current = const MoneySettings(goal: 100000);
        await open(t, FinancePage(tab: tab), seed: addPlans, size: size, textScale: scale, shot: '${name}_${tab.name}');
        expect(t.takeException(), isNull, reason: '$name ${tab.name}');
        await close(t);
      }
    }
  });

  testWidgets('sheets fit a small phone with large text', (t) async {
    for (final Widget sheet in const [PlannedSheet(), BudgetSheet(), LoanSheet(), GoalSheet()]) {
      await open(t, Scaffold(body: SingleChildScrollView(child: sheet)), sample: false, size: const Size(320, 700), textScale: 1.6);
      expect(t.takeException(), isNull, reason: '$sheet');
      await close(t);
    }
  });

  testWidgets('works in the light theme', (t) async {
    MoneySettings.current = const MoneySettings(light: true, goal: 100000);
    for (final tab in MoneyTab.values) {
      await open(t, FinancePage(tab: tab), seed: addPlans, size: const Size(412, 1500), shot: 'light_${tab.name}');
      expect(t.takeException(), isNull);
      await close(t);
    }
  });

  testWidgets('a payment can be corrected, then deleted', (t) async {
    await open(t, const FinancePage(), size: const Size(412, 2600));
    final total = await t.runAsync(() => app.isar.financialEvents.count());
    await tapOn(t, find.text('Search'));
    await tapOn(t, find.descendant(of: find.byType(TransactionCard), matching: find.text('Swiggy')).first);
    expect(find.text('Edit transaction'), findsOneWidget);
    await tapOn(t, find.byKey(const ValueKey('key <')));
    await t.enterText(field('Paid to'), 'Office lunch');
    await tapOn(t, find.widgetWithText(MoneyButton, 'Save'));
    final edited = (await t.runAsync(() => app.isar.financialEvents.filter().merchantOrEntityEqualTo('Office lunch').findFirst()))!;
    expect((edited.amount, edited.payeeEdited), (34.0, true), reason: '340 with one digit removed');

    await tapOn(t, find.text('Office lunch'));
    Future<void> hold(Duration time) async {
      await t.ensureVisible(find.byType(HoldToDelete));
      final finger = await t.startGesture(t.getCenter(find.byType(HoldToDelete)));
      await t.pump(const Duration(milliseconds: 150));
      await t.pump(time);
      if (_shots != null && time < HoldToDelete.holdFor) {
        await expectLater(find.byType(MaterialApp), matchesGoldenFile('$_shots/hold.png'));
      }
      await finger.up();
      await settle(t);
    }

    await hold(const Duration(milliseconds: 400));
    expect(await t.runAsync(() => app.isar.financialEvents.count()), total, reason: 'let go too early');
    await hold(const Duration(milliseconds: 900));
    expect(await t.runAsync(() => app.isar.financialEvents.count()), total! - 1);
    expect(find.text('Office lunch'), findsNothing);
    await close(t);
  });

  testWidgets('an account can be edited, and bad entries are explained', (t) async {
    await open(t, const FinancePage(tab: MoneyTab.accounts), size: const Size(412, 1800), shot: 'accounts');
    expect(find.text('Owed'), findsOneWidget);
    expect(find.text('Set balance'), findsOneWidget);
    await tapOn(t, find.text('HDFC Bank').first);
    await t.enterText(field('Name'), '');
    await t.enterText(field('Balance right now'), 'lots');
    await tapOn(t, find.widgetWithText(MoneyButton, 'Save'));
    expect(find.text('Enter a name'), findsOneWidget);
    expect(find.text('Enter a number'), findsOneWidget);
    await t.enterText(field('Name'), 'Main');
    await t.enterText(field('Balance right now'), '1,00,000.50');
    await tapOn(t, find.widgetWithText(MoneyButton, 'Save'));
    final a = (await t.runAsync(() => app.isar.accounts.filter().accountLast4EqualTo('1234').findFirst()))!;
    expect((a.name, a.currentBalance), ('Main', 100000.5));
    await close(t);
  });

  testWidgets('counting cash records the difference', (t) async {
    await open(t, const FinancePage(tab: MoneyTab.accounts), size: const Size(412, 1800));
    await tapOn(t, find.text('Cash').first);
    await tapOn(t, find.text('Count cash'));
    await tapOn(t, find.widgetWithText(MoneyButton, 'Save'));
    expect(find.text('Enter the amount you have'), findsOneWidget);
    await t.enterText(field('What you have now'), '1000');
    await t.pump();
    expect(find.text('Adds ₹350 as spent'), findsOneWidget);
    await tapOn(t, find.widgetWithText(MoneyButton, 'Save'));
    final cash = (await t.runAsync(() => app.isar.accounts.filter().typeEqualTo(AccountType.cash).findFirst()))!;
    expect(cash.currentBalance, 1000);
    await close(t);
  });

  testWidgets('every filter opens, narrows the list and clears', (t) async {
    await open(t, const TransactionsPage(TransactionFilter()), contacts: true, seed: payPeople, size: const Size(1400, 1200));
    String count() => (t.widgetList<Text>(find.textContaining(RegExp(r'^\d+ transactions?$'))).single).data!;
    Finder pill(String label) => find.widgetWithText(MoneyPill, label);
    final row = find.byWidgetPredicate((w) => w is Scrollable && w.axisDirection == AxisDirection.right).first;
    Future<void> tapFilter(String label) async {
      t.state<ScrollableState>(row).position.jumpTo(0);
      await t.pump();
      await t.scrollUntilVisible(pill(label), 100, scrollable: row);
      await tapOn(t, pill(label));
    }

    final all = count();
    Future<void> clear() async {
      await tapFilter('Clear');
      expect(count(), all);
    }

    await tapFilter('Amount');
    await t.enterText(field('From'), '500');
    await t.enterText(field('To'), '100');
    await tapOn(t, find.widgetWithText(MoneyButton, 'Done'));
    expect(find.text('This is less than the lowest amount'), findsOneWidget);
    await t.enterText(field('To'), '70000');
    await tapOn(t, find.widgetWithText(MoneyButton, 'Done'));
    expect(pill('₹500 – ₹70,000'), findsOneWidget);
    expect(count(), isNot(all));
    await clear();

    await tapFilter('Contacts');
    await tapOn(t, pill('Not in contacts'));
    await tapOn(t, find.widgetWithText(MoneyButton, 'Done'));
    expect(count(), '1 transaction');
    await clear();

    await tapFilter('Account');
    await tapOn(t, pill('ICICI card'));
    await tapOn(t, find.widgetWithText(MoneyButton, 'Done'));
    expect(find.text('Nothing matches'), findsOneWidget);
    await clear();

    await tapFilter('Tag');
    await tapOn(t, pill('No tag').last);
    await tapOn(t, find.widgetWithText(MoneyButton, 'Done'));
    expect(count(), '1 transaction');
    expect(find.text('Ramesh K'), findsOneWidget);
    await clear();

    await tapFilter('All dates');
    await tapOn(t, find.text('This month'));
    expect(count(), isNot(all));
    await clear();

    await tapFilter('Newest first');
    expect(t.widget<TransactionCard>(find.byType(TransactionCard).first).event.amount, 62000);
    await close(t);
  });

  testWidgets('says who is in contacts and who is not', (t) async {
    await open(t, const FinancePage(),
        sample: false, contacts: true, seed: payPeople, size: const Size(412, 1700), shot: 'contacts');
    expect(find.text('Ravi Bhai'), findsOneWidget);
    expect(find.text('In contacts, 98765 43210'), findsOneWidget);
    expect(find.text('91234 56780'), findsOneWidget);
    expect(find.text('Not in contacts'), findsOneWidget);
    await close(t);
  });

  testWidgets('offers contact names only when there are numbers to name', (t) async {
    const offer = 'Show contact names instead of phone numbers';
    await open(t, const FinancePage(), sample: false, seed: payPeople);
    expect(find.text(offer), findsOneWidget);
    expect(find.text('Not in contacts'), findsNothing, reason: 'unknown until contacts can be read');
    await close(t);
    await open(t, const FinancePage(), sample: false);
    expect(find.text(offer), findsNothing);
    await close(t);
  });

  testWidgets('keeps the page short and finds the rest by filtering', (t) async {
    await open(t, const FinancePage(), size: const Size(412, 2600));
    expect(find.byType(TransactionCard), findsNWidgets(5));
    await t.tap(find.text('Search'));
    await settle(t);
    if (_shots != null) await expectLater(find.byType(MaterialApp), matchesGoldenFile('$_shots/list.png'));

    await t.enterText(find.byType(TextField), 'uber');
    await t.pump();
    expect(find.text('Uber'), findsWidgets);
    expect(find.text('Swiggy'), findsNothing);
    await t.enterText(find.byType(TextField), 'nothing like this');
    await t.pump();
    expect(find.text('Nothing matches'), findsOneWidget);
    await t.tap(find.text('Search all dates'));
    await t.pump();
    await t.tap(find.text('Clear filters'));
    await t.pump();

    await t.tap(find.text('Type'));
    await settle(t);
    await t.tap(find.text('Received'));
    await t.tap(find.widgetWithText(MoneyButton, 'Done'));
    await settle(t);
    expect(find.text('2 transactions'), findsOneWidget);
    expect(find.text('Acme Ltd'), findsNWidgets(2));
    await close(t);
  });

  testWidgets('a tag on the page opens its payments', (t) async {
    await open(t, const FinancePage(tab: MoneyTab.stats), size: const Size(412, 2600));
    await t.tap(find.descendant(of: find.byType(CategoryList), matching: find.text('Shopping')));
    await settle(t);
    expect(find.byType(TransactionsPage), findsOneWidget);
    expect(find.text('Myntra'), findsWidgets);
    expect(find.text('Netflix'), findsNothing);
    await close(t);
  });

  testWidgets('asks about an unclear message and learns from the answer', (t) async {
    const body = 'Mandate of Rs.499.00 executed on A/c XX1234 for NETFLIX COM on 20-Dec-26. Avl Bal Rs.1,200.50';
    await open(t, const FinancePage(),
        sample: false,
        size: const Size(412, 1100),
        seed: () => MessageFormatService(app.isar).saveUnread([
              MessageFormatService.unreadFrom('VM-ANYBNK-S', body, DateTime.now()),
              MessageFormatService.unreadFrom('VM-ANYBNK-S', body.replaceFirst('NETFLIX COM', 'JIO').replaceFirst('499', '299'),
                  DateTime.now().subtract(const Duration(minutes: 30))),
            ]));
    await t.tap(find.text('Is this a payment?'));
    await settle(t);
    await t.tap(find.text('I spent money'));
    await t.pump();
    await t.tap(find.text('NETFLIX').first);
    await t.pump();
    await t.tap(find.text('COM').first);
    await t.pump(const Duration(milliseconds: 300));
    expect(find.text('NETFLIX COM'), findsOneWidget);
    if (_shots != null) await expectLater(find.byType(MaterialApp), matchesGoldenFile('$_shots/teach.png'));
    await t.tap(find.widgetWithText(MoneyButton, 'Save'));
    for (var i = 0; i < 5 && find.byType(TeachPage).evaluate().isNotEmpty; i++) {
      await settle(t);
    }
    expect(find.byType(TeachPage), findsNothing);
    expect(find.text('Is this a payment?'), findsNothing);
    final amounts = await t.runAsync(() => app.isar.financialEvents.where().amountProperty().findAll());
    expect(amounts, unorderedEquals([499.0, 299.0]));
    await close(t);
  });

  testWidgets('teaching and filtering fit a small phone with large text', (t) async {
    await open(t, const TransactionsPage(TransactionFilter()), size: const Size(320, 700), textScale: 1.6);
    expect(t.takeException(), isNull);
    await close(t);
    await open(t, const TeachPage(title: 'VM-ANYBNK-S', body: 'Mandate of Rs.499.00 executed on A/c XX1234 for NETFLIX'),
        sample: false, size: const Size(320, 700), textScale: 1.6);
    await t.tap(find.text('I spent money'));
    await t.pump();
    expect(t.takeException(), isNull);
    await close(t);
  });

  testWidgets('trends show the flow and earlier months', (t) async {
    await open(t, const FinancePage(tab: MoneyTab.stats), size: const Size(412, 2600), shot: 'stats');
    expect(find.byType(MonthDial), findsOneWidget);
    expect(find.byType(FlowChart), findsOneWidget);
    expect(find.byType(SpendChart), findsOneWidget);
    expect(find.text('Spending by month'), findsOneWidget);
    await t.tap(find.text('Show 12 months'));
    await settle(t);
    expect(find.text('Show 6 months'), findsOneWidget);
    await close(t);
  });

  testWidgets('an empty month offers a way to fill it', (t) async {
    await open(t, const FinancePage(), sample: false, shot: 'empty');
    expect(find.textContaining('Nothing recorded in'), findsOneWidget);
    expect(find.text('Import bank SMS'), findsOneWidget);
    await close(t);
  });

  testWidgets('fits a small phone with large text', (t) async {
    await open(t, const FinancePage(), size: const Size(320, 4000), textScale: 1.6, shot: 'large_text');
    expect(t.takeException(), isNull);
    expect(t.getSize(find.text(DateFormat('MMMM').format(DateTime.now())).first).width, greaterThan(80));
    await close(t);
  });

  testWidgets('trends fit a small phone with large text', (t) async {
    await open(t, const FinancePage(tab: MoneyTab.stats), size: const Size(320, 3000), textScale: 1.6, shot: 'trends_large_text');
    expect(t.takeException(), isNull);
    await close(t);
  });

  testWidgets('adding a payment saves it and moves the balance', (t) async {
    await open(t, const FinancePage(), sample: false);
    final before = (await t.runAsync(() => FinancialLedgerService(app.isar).getAccounts()))!.first;
    await t.tap(find.byKey(const ValueKey('add transaction')));
    await settle(t);
    final save = find.widgetWithText(MoneyButton, 'Save');
    await t.ensureVisible(save);
    await t.tap(save);
    await settle(t);
    expect(find.text('Enter an amount above zero'), findsOneWidget);
    if (_shots != null) await expectLater(find.byType(MaterialApp), matchesGoldenFile('$_shots/add.png'));
    for (final key in '1250.509'.split('')) {
      await t.ensureVisible(find.byKey(ValueKey('key $key')));
      await t.tap(find.byKey(ValueKey('key $key')));
    }
    await t.pump();
    expect(find.text('1,250.50'), findsOneWidget, reason: 'a third decimal is ignored');
    await t.tap(find.text('Food'));
    await t.ensureVisible(save);
    await t.tap(save);
    await settle(t);
    expect(find.byType(TransactionSheet), findsNothing);
    final (event, after) = (await t.runAsync(() async => (
          await app.isar.financialEvents.get(1),
          await app.isar.accounts.get(before.id),
        )))!;
    expect(event!.amount, 1250.50);
    expect(event.category, 'Food');
    expect(after!.currentBalance, -1250.50);
    await close(t);
  });

  testWidgets('tags can be made, renamed and used on a waiting payment', (t) async {
    await open(t, const FinancePage(), size: const Size(412, 2600));
    Future<void> tap(Finder f) async {
      await t.ensureVisible(f);
      await t.tap(f);
      await settle(t);
    }

    await tap(find.text('More'));
    await tap(find.text('New'));
    await t.enterText(find.byType(TextField).first, 'food');
    await tap(find.widgetWithText(MoneyButton, 'Save'));
    expect(find.text('You already have food'), findsOneWidget);
    await t.enterText(find.byType(TextField).first, 'Books');
    await t.tap(find.bySemanticsLabel('Color 3'));
    await t.tap(find.bySemanticsLabel('book icon'));
    await tap(find.widgetWithText(MoneyButton, 'Save'));
    expect(find.text('Needs a tag'), findsNothing, reason: 'the new tag is applied straight away');

    await tap(find.byTooltip('More'));
    await tap(find.text('Edit tags'));
    if (_shots != null) await expectLater(find.byType(MaterialApp), matchesGoldenFile('$_shots/tags.png'));
    await tap(find.text('Books').last);
    await t.enterText(find.byType(TextField).first, 'Reading');
    await tap(find.widgetWithText(MoneyButton, 'Save'));
    expect(find.text('Reading'), findsWidgets);
    final event = await t.runAsync(() => app.isar.financialEvents.filter().merchantOrEntityEqualTo('Ramesh K').findFirst());
    expect(event!.category, 'Reading');
    await close(t);
  });

  test('keeps five categories and gathers the rest', () {
    final rows = Money.topCategories({'A': 60, 'B': 50, 'C': 40, 'D': 30, 'E': 20, 'F': 10, 'Other': 5, 'G': 0});
    expect(rows.length, 6);
    expect(rows.last, ('Other', 15.0));
  });

  test('money flow always balances', () {
    double sum(List<(String, double, Color)> l) => l.fold(0, (s, r) => s + r.$2);
    final saved = MoneyFlow.of(income: 1000, invested: 200, byCategory: {'Food': 300});
    expect(saved.uses.last.$1, 'Left over');
    expect(sum(saved.sources), sum(saved.uses));
    final over = MoneyFlow.of(income: 100, invested: 0, byCategory: {'Food': 300});
    expect(over.sources.last, ('From balance', 200.0, Money.muted));
    expect(sum(over.sources), sum(over.uses));
  });
}
