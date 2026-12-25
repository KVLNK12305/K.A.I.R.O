import 'dart:io';
import 'dart:math';
import 'package:flutter_test/flutter_test.dart';
import 'package:isar_community/isar.dart';
import 'package:kairo/core/models/account.dart';
import 'package:kairo/core/models/financial_event.dart';
import 'package:kairo/core/models/raw_financial_transaction.dart';
import 'package:kairo/core/models/vpa_rule.dart';
import 'package:kairo/core/services/finance/android_notification_adapter.dart';
import 'package:kairo/core/services/finance/auto_tagger_service.dart';
import 'package:kairo/core/services/finance/category_service.dart';
import 'package:kairo/core/services/finance/contact_service.dart';
import 'package:kairo/core/services/finance/message_format_service.dart';
import 'package:kairo/core/services/finance/payment_notification_parser.dart';
import 'package:kairo/core/services/finance/payment_resolution_engine.dart';
import 'package:kairo/core/services/financial_ledger_service.dart';
import 'package:kairo/core/services/kairo_isar.dart';
import 'support/test_isar.dart';

// All messages, names and numbers are invented.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const from = 'VM-ANYBNK-S';
  final parser = PaymentNotificationParser();
  final at = DateTime(2026, 12, 20, 10);
  late Isar db;
  late FinancialLedgerService ledger;
  setUp(() async {
    db = await openTestIsar(kairoIsarSchemas);
    ledger = FinancialLedgerService(db);
  });
  tearDown(() => db.close(deleteFromDisk: true));

  Future<ResolutionOutcome?> receive(String body, {int minute = 0, String sender = from}) async {
    final time = at.add(Duration(minutes: minute));
    final p = AndroidNotificationAdapter.readMessage(parser, const [], sender, body, time).parsed;
    if (p == null || p.status == ParsedPaymentStatus.failed) return null;
    return ledger.resolutionEngine.resolveSingle(AndroidNotificationAdapter.rawFrom(p, 'SMS', sender, body, time));
  }

  Future<List<FinancialEvent>> events() => db.financialEvents.where().sortByTimestamp().findAll();
  Future<Map<String?, double>> balances() async =>
      {for (final a in await db.accounts.where().findAll()) a.accountLast4: a.currentBalance};

  const out = FinancialEventType.outflow, into = FinancialEventType.inflow;

  // message: (amount, which way, payee, tag)
  const cases = <String, (double, FinancialEventType, String, String)>{
    'Rs 500 credited to your account XX1234 by transfer from RAVI KUMAR': (500, into, 'Ravi Kumar', 'Income'),
    'Rs 500 credited to your A/c XX1234 from RAVI KUMAR via UPI': (500, into, 'Ravi Kumar', 'Income'),
    'Your A/c XX1234 is credited with Rs 9000 salary by transfer from ACME LTD': (9000, into, 'Acme', 'Salary'),
    'Refund of Rs 300 for cancelled order credited to A/c XX1234 by AMAZON': (300, into, 'Amazon', 'Refunds'),
    'Rs 500 credited to A/c XX1234 as refund for failed UPI txn 612345678901': (500, into, 'Refund', 'Refunds'),
    'Your txn of Rs 500 debited from A/c XX1234 has been reversed': (500, into, 'Refund', 'Refunds'),
    'Rs 5000 credited to A/c XX1234 from ZERODHA BROKING by NEFT': (5000, into, 'Zerodha', 'Income'),
    'Rs 2000 cash deposited in A/c XX1234 at ATM': (2000, into, 'Income', 'Income'),
    'Rs 100 debited from A/c XX1234 via UPI to RAVI. Queries: care@somebank.com': (100, out, 'Ravi', 'General'),
    'Rs 100 paid from A/c XX1234 to CHOCOLATE HOUSE via UPI': (100, out, 'Chocolate House', 'General'),
    'Rs 100 paid from A/c XX1234 to NICOLAS PAUL via UPI': (100, out, 'Nicolas Paul', 'General'),
    'Rs 100 paid from A/c XX1234 to OLA CABS via UPI': (100, out, 'Ola', 'Transport'),
    'Rs 100 paid from A/c XX1234 to PINEAPPLE TRADERS via UPI': (100, out, 'Pineapple Traders', 'General'),
    'Rs 100 paid from A/c XX1234 to PAWS CLINIC via UPI': (100, out, 'Paws Clinic', 'Health'),
    'Rs 100 debited from A/c XX1234 to RAVI via UPI. For billing help call 1800222243': (100, out, 'Ravi', 'General'),
    'Rs 100 debited from A/c XX1234 to RAVI via UPI. If not you, SMS BLOCK to 9222222222': (100, out, 'Ravi', 'General'),
    'Rs.1,00,000.00 debited from A/c XX1234 by RTGS to RAVI': (100000, out, 'Ravi', 'General'),
    'Rs .50 debited from A/c XX1234 to RAVI': (0.5, out, 'Ravi', 'General'),
    'Rs.50 debited from A/c XX1234 to RAVI': (50, out, 'Ravi', 'General'),
    'Rs 100 debited from A/c XX1234 at 10:15:22 on 20-12-26 to M/S K.S. TRADERS via UPI': (100, out, 'K.S. Traders', 'General'),
    'Rs 100 debited from A/c XX1234 to रवि via UPI Ref 612345678901': (100, out, 'रवि', 'General'),
    'Rs 200 debited from A/c XX1234 for processing fee': (200, out, 'Unknown', 'General'),
    'Rs 40 debited from A/c XX1234 to RAVI. If failed, amount will be refunded': (40, out, 'Ravi', 'General'),
  };

  test('tricky messages read correctly', () async {
    for (final MapEntry(key: body, value: want) in cases.entries) {
      await db.writeTxn(() => db.clear());
      await receive(body);
      final e = (await events()).singleOrNull;
      expect((e?.amount, e?.type, e?.merchantOrEntity, e?.category), want, reason: body);
      final sign = want.$2 == into ? 1 : -1;
      expect((await balances())['1234'], sign * want.$1, reason: body);
    }
  });

  test('no money moved, nothing recorded', () async {
    for (final body in [
      'Cheque of Rs 5000 deposited in A/c XX1234 returned unpaid',
      'Rs 500 to RAVI from A/c XX1234 failed. Amount will be refunded in 3 days',
      'UPI txn of Rs 500 from A/c XX1234 declined. If debited, it will be reversed',
      'Txn of Rs 500 failed. Beneficiary A/c XX9999 not credited',
      'You have won Rs 5000! Credited to your UPI. Click http://x.example',
      'Beneficiary RAVI A/c XX9999 added. You can transfer up to Rs 50,000',
      '',
      '   ',
      'Rs',
    ]) {
      expect(await receive(body), isNull, reason: body);
    }
  });

  test('a reference has digits, and is never a word, date or phone', () {
    String? ref(String body) => parser.parse(packageName: 'sms:$from', title: from, body: body)!.referenceNumber;
    for (final body in [
      'UPI payment of Rs 20 debited from A/c XX1234 to shop@ybl',
      'Rs 20 debited from A/c XX1234 at Refreshments Corner',
      'Rs 20 debited from A/c XX1234 via UPI 20Dec2026',
      'Rs 20 debited from A/c XX1234 via UPI 9876543210@ybl',
    ]) {
      expect(ref(body), isNull, reason: body);
    }
    for (final label in ['Ref', 'Ref:', 'Ref No ', 'Ref No. ', 'UPI Ref ', 'UPI:', 'UTR ', 'RRN ', 'UPI Ref No ', 'Refno ', 'reference number ']) {
      expect(ref('Rs 20 debited from A/c XX1234. ${label}612345678901'), '612345678901', reason: label);
    }
  });

  group('separate payments stay separate', () {
    for (final (name, a, b) in [
      ('two chais in a minute', 'Rs 20 debited from A/c XX1234 to chai@ybl. Ref 612345678901', 'Rs 20 debited from A/c XX1234 to chai@ybl. Ref 612345678902'),
      ('two payees, no reference', 'Rs 20 debited from A/c XX1234 to chai@ybl', 'Rs 20 debited from A/c XX1234 to auto@ybl'),
      ('two accounts', 'Rs 20 debited from A/c XX1234 to chai@ybl', 'Rs 20 debited from A/c XX5678 to chai@ybl'),
      ('a refund under the same reference', 'Rs 20 debited from A/c XX1234 to chai@ybl. Ref 612345678901', 'Rs 20 credited to A/c XX1234 from chai@ybl. Ref 612345678901'),
    ]) {
      test(name, () async {
        await receive(a);
        await receive(b, minute: 1);
        expect(await events(), hasLength(2));
      });
    }

    test('same wording on other days', () async {
      await receive('UPI payment of Rs 20 debited from A/c XX1234 to chai@ybl');
      await receive('UPI payment of Rs 20 debited from A/c XX1234 to chai@ybl', minute: 3000);
      expect(await events(), hasLength(2));
    });
  });

  test('one payment told twice is recorded once', () async {
    const body = 'Rs 20 debited from A/c XX1234 to chai@ybl. Ref 612345678901. Avl Bal Rs 80';
    await receive(body);
    await receive(body, minute: 9); // Live, then from the inbox with a later time
    final time = at.add(const Duration(minutes: 1));
    final app = parser.parse(
        packageName: 'com.phonepe.app', title: 'PhonePe', body: 'Paid ₹20 to Chai Point. Txn ID T2612201001', timestamp: time)!;
    await ledger.resolutionEngine.resolveSingle(AndroidNotificationAdapter.rawFrom(app, 'NOTIFICATION', 'PhonePe', 'Paid ₹20', time));
    expect(await events(), hasLength(1));
    expect(await balances(), containsPair('1234', 80));
  });

  test('a deleted payment does not come back from the inbox', () async {
    const body = 'Rs 20 debited from A/c XX1234 to chai@ybl. Ref 612345678901';
    await receive(body);
    await ledger.deleteTransaction((await events()).single.id);
    await receive(body, minute: 9);
    expect(await events(), isEmpty);
  });

  test('money between your own accounts is one transfer, whichever message comes first', () async {
    const sent = 'Rs 500 debited from A/c XX1234 by IMPS. Ref 612345678901';
    const got = 'Rs 500 credited to A/c XX5678 by IMPS. Ref 612345678901';
    for (final order in [[sent, got], [got, sent]]) {
      await db.writeTxn(() => db.clear());
      for (final (i, body) in order.indexed) {
        await receive(body, minute: i);
      }
      final e = (await events()).single;
      expect((e.type, e.isSelfTransfer), (FinancialEventType.transfer, true));
      expect(await balances(), {'1234': -500.0, '5678': 500.0});
      final month = await ledger.getMonthlySummary(2026, 12);
      expect((month.totalInflow, month.totalOutflow), (0.0, 0.0));
    }
  });

  test('the final balance does not depend on the order messages arrive in', () async {
    final messages = <(int, String)>[];
    var balance = 1000.0;
    final random = Random(7);
    for (var i = 0; i < 12; i++) {
      final amount = 1 + random.nextInt(90);
      final credit = random.nextBool();
      balance += credit ? amount : -amount;
      final quoted = random.nextBool() || i == 0 ? '. Avl Bal Rs ${balance.toStringAsFixed(2)}' : '';
      messages.add((i * 7, credit
          ? 'Rs $amount credited to A/c XX1234 from p$i@ybl. Ref ${612345678900 + i}$quoted'
          : 'Rs $amount debited from A/c XX1234 to p$i@ybl. Ref ${612345678900 + i}$quoted'));
    }
    for (var round = 0; round < 25; round++) {
      await db.writeTxn(() => db.clear());
      for (final (minute, body) in [...messages]..shuffle(random)) {
        await receive(body, minute: minute);
      }
      expect(await events(), hasLength(12));
      expect((await balances())['1234'], closeTo(balance, 0.001), reason: 'round $round');
    }
  });

  test('balances add up after any mix of adding, editing and deleting', () async {
    final random = Random(11);
    final accounts = [
      for (final (i, opening) in [1000.0, 250.0, 0.0].indexed)
        Account()
          ..name = 'A$i'
          ..type = AccountType.bankSavings
          ..currentBalance = opening,
    ];
    await db.writeTxn(() => db.accounts.putAll(accounts));
    final opening = {for (final a in accounts) a.id: a.currentBalance};
    for (var step = 0; step < 300; step++) {
      final all = await events();
      final amount = (1 + random.nextInt(99999)) / 100;
      final type = FinancialEventType.values[random.nextInt(FinancialEventType.values.length)];
      final action = all.isEmpty ? 0 : random.nextInt(4);
      if (action <= 1) {
        final moves = type == FinancialEventType.transfer || type == FinancialEventType.investment;
        await ledger.logTransaction(
            amount: amount, type: type, merchantOrEntity: 'x', sourceAccountId: accounts[0].id,
            destinationAccountId: moves ? accounts[1].id : null, timestamp: at);
      } else if (action == 2) {
        await ledger.updateTransaction(
            eventId: all[random.nextInt(all.length)].id,
            amount: random.nextBool() ? amount : null,
            type: random.nextBool() ? type : null,
            sourceAccountId: random.nextBool() ? accounts[random.nextBool() ? 0 : 2].id : null);
      } else {
        await ledger.deleteTransaction(all[random.nextInt(all.length)].id);
      }
    }
    final after = await events();
    for (final a in await db.accounts.where().findAll()) {
      double effect(FinancialEvent e) {
        final lands = e.type == FinancialEventType.transfer || e.type == FinancialEventType.investment;
        return (e.sourceAccountId == a.id ? (e.type == into ? e.amount : -e.amount) : 0) +
            (lands && e.destinationAccountId == a.id ? e.amount : 0);
      }

      expect(a.currentBalance, closeTo(after.fold(opening[a.id]!, (s, e) => s + effect(e)), 0.01), reason: a.name);
    }
  });

  const limits = {
    'USD 20.00 spent on Card XX9012 at OPENAI. Avl Lmt Rs 50,000': null,
    r'$ 20 spent on Credit Card XX9012 at OPENAI. Available limit: INR 50,000.00': null,
    'Avl Lmt Rs 50,000 after Rs 900 spent on Credit Card XX9012 at AMAZON': 900.0,
    'Rs 900 spent on Credit Card XX9012 at AMAZON. Total credit limit Rs 1,00,000. Avl limit Rs 50,000': 900.0,
    'USD 20.00 (Rs 1,700.50) spent on Card XX9012 at OPENAI. Avl Lmt Rs 50,000': 1700.5,
    'Rs 5 Lakh credited to A/c XX1234 by NEFT': 500000.0,
    'Rs 1.25 lakhs credited to A/c XX1234 by NEFT': 125000.0,
    'Rs 2 crore credited to A/c XX1234 by RTGS': 20000000.0,
    'Rs 2.5k debited from A/c XX1234 to RAVI': 2500.0,
    'Rs 500 K S TRADERS paid from A/c XX1234 via UPI': 500.0,
    'Rs 500 Cr. to A/C XX1234 from ravi@ybl': 500.0,
  };
  test('a limit is never the amount, and lakhs count', () {
    limits.forEach((body, amount) {
      final r = AndroidNotificationAdapter.readMessage(parser, const [], from, body, at);
      expect(r.parsed?.amount, amount, reason: body);
      expect(r.askUser, amount == null, reason: '$body: foreign payments need a rate');
    });
  });

  test('asks about messages in other languages, and learns only that message', () {
    const hindi = 'आपके खाते XX1234 से ₹500 डेबिट हुए';
    expect(AndroidNotificationAdapter.readMessage(parser, const [], from, hindi, at).askUser, isTrue);
    final ignore = MessageFormatService.learn(from, hindi, const MessageLesson(ignore: true));
    ({ParsedPaymentInfo? parsed, bool askUser}) again(String body) =>
        AndroidNotificationAdapter.readMessage(parser, [ignore], from, body, at);
    expect(again(hindi.replaceFirst('500', '75')).askUser, isFalse);
    expect(again(hindi.replaceFirst('डेबिट', 'क्रेडिट')).askUser, isTrue);
    expect(again('Rs 20 debited from A/c XX1234 to RAVI').parsed?.amount, 20, reason: 'the bank itself is not silenced');
  });

  group('a card bill is one transfer', () {
    const bank = 'Rs 900 debited from A/c XX1234 towards Credit Card XX9012 bill payment. UPI Ref 612345678901. Avl Bal Rs 19,100';
    const card = 'Payment of Rs 900 received towards your Credit Card XX9012. Thank you';
    const spend = 'Rs 900 spent on Credit Card XX9012 at AMAZON. Avl Lmt Rs 50,000';

    test('whichever message comes first, even a day apart', () async {
      for (final order in [[bank, card], [card, bank]]) {
        for (final gap in [1, 1500]) {
          await db.writeTxn(() => db.clear());
          await receive(spend, minute: -3000);
          await receive(order.first);
          await receive(order.last, minute: gap);
          expect((await events()).map((e) => e.type), [out, FinancialEventType.transfer], reason: '$order $gap');
          expect(await balances(), {'1234': 19100.0, '9012': 0.0}, reason: '$order $gap');
          final month = await ledger.getMonthlySummary(2026, 12);
          expect((month.totalInflow, month.totalOutflow), (0.0, 900.0));
        }
      }
    });

    test('two bills of the same size stay two', () async {
      await receive(bank);
      await receive(card, minute: 5);
      await receive(bank.replaceFirst('678901', '678902').replaceFirst('19,100', '18,200'), minute: 60);
      await receive('$card.', minute: 65);
      expect((await events()).map((e) => e.type), [FinancialEventType.transfer, FinancialEventType.transfer]);
      expect(await balances(), {'1234': 18200.0, '9012': 1800.0});
    });

    test('an app payment that does not name the card lands on the right one', () async {
      await receive('Rs 50 spent on Credit Card XX3333 at SHOP', minute: -20);
      await receive(spend, minute: -10);
      await receive('Rs 900 debited from A/c XX1234 to cred@axisb via UPI. Avl Bal Rs 100');
      await receive(card, minute: 30);
      expect(await balances(), {'3333': -50.0, '9012': 0.0, '1234': 100.0});
    });

    test('a refund to a card is still a refund', () async {
      await receive('Refund of Rs 300 credited to your Credit Card XX9012 for payment at AMAZON');
      final e = (await events()).single;
      expect((e.type, e.category), (into, 'Refunds'));
    });
  });

  test('cash and UPI Lite follow withdrawals, top-ups, spends and counting', () async {
    await ledger.getAccounts();
    Future<double> held(AccountType t) async => (await db.accounts.filter().typeEqualTo(t).findFirst())!.currentBalance;
    await receive('Rs 100 debited from A/c XX1234 via UPI to RAVI. Avl Bal Rs 20,000');
    await receive('Rs 2000 withdrawn from A/c XX1234 at ATM. Avl Bal Rs 18,000', minute: 10);
    expect(await held(AccountType.cash), 2000);
    expect((await ledger.reconcileCashBalance(actualBalance: 1500))!.type, out);
    expect(await ledger.reconcileCashBalance(actualBalance: 1500), isNull, reason: 'nothing to adjust');
    expect(await held(AccountType.cash), 1500);

    await receive('Rs 500 transferred from A/c XX1234 to UPI Lite wallet', minute: 30);
    await receive('Rs 40 paid to CHAI via UPI Lite', minute: 40);
    expect((await held(AccountType.upiLite), (await balances())['1234']), (460.0, 17500.0));
    expect((await ledger.reconcileUpiLiteBalance(actualBalance: 500))!.type, into);
    expect(await held(AccountType.upiLite), 500);
    final spent = (await events()).where((e) => e.type == out).map((e) => e.amount);
    expect(spent, unorderedEquals([100.0, 40.0, 500.0]), reason: 'missing cash was spent; moved money was not');
  });

  test('takes whatever Android hands over', () async {
    final adapter = AndroidNotificationAdapter(resolutionEngine: ledger.resolutionEngine);
    Map<String, Object?> item(String source, String app, String title, String body, [Object? when]) => {
          'source': source, 'packageName': app, 'title': title, 'body': body, 'postTime': when ?? at.millisecondsSinceEpoch};
    final list = [
      item('SMS', 'sms:$from', from, 'Rs 20 debited from A/c XX1234 to chai@ybl. Avl Bal Rs 80'),
      item('SMS', 'sms:$from', from, 'Rs 20 debited from A/c XX1234 to chai@ybl. Avl Bal Rs 80'),
      item('SMS', 'sms:$from', from, 'Mandate of Rs 499 executed on A/c XX1234'),
      item('SMS', 'sms:+919876543210', '+919876543210', 'Rs 500 debited from A/c XX1234 to me'),
      item('NOTIFICATION', 'com.whatsapp', 'Ravi', 'Rs 700 debited from A/c XX1234'),
      item('NOTIFICATION', 'com.phonepe.app', 'PhonePe', 'Paid Rs 60 to Auto via UPI', at.add(const Duration(hours: 1)).millisecondsSinceEpoch),
      'junk', null, 7, <String, Object?>{}, {'source': 'SMS'}, {'title': null, 'body': null, 'postTime': 'soon'},
    ];
    await adapter.record(list, suppressReviewNotifications: true);
    expect((await events()).map((e) => e.amount), [20.0, 60.0]);
    expect((await MessageFormatService(db).unread()).map((m) => m.body), ['Mandate of Rs 499 executed on A/c XX1234']);
    expect((await balances())['1234'], 80);
    await adapter.record(list, suppressReviewNotifications: true);
    expect(await events(), hasLength(2), reason: 'the same hand-over twice adds nothing');
  });

  // The phone filters first, in Kotlin. Anything it drops never reaches the reader, so run its rules here too.
  test('the Android filter lets through every message the reader wants', () {
    final kotlin = File('android/app/src/main/kotlin/com/kairo/app/KairoFinanceInbox.kt').readAsStringSync();
    final rules = {
      for (final m in RegExp(r'private val (\w+Regex)\s*=\s*Regex\(\s*"""(.*?)"""(.*?)\n\n', dotAll: true).allMatches(kotlin))
        m[1]!: RegExp(m[2]!, caseSensitive: false, dotAll: m[3]!.contains('DOT_MATCHES_ALL')),
    };
    bool has(String rule, String text) => rules[rule]!.hasMatch(text);
    bool dropped(String text) =>
        has('otpRegex', text) ||
        (has('otpWarningRegex', text) && !has('movedRegex', text)) ||
        (has('failedRegex', text.replaceAll(rules['ifFailedRegex']!, ' ')) && !has('returnedRegex', text)) ||
        (has('promoOrReminderRegex', text) && !has('txnVerbRegex', text));

    final messages = <String>{};
    for (final file in ['money_edge_cases', 'bank_sms', 'finance_ingestion', 'message_teaching']) {
      final source = File('test/${file}_test.dart').readAsStringSync();
      messages.addAll(RegExp(r"'((?:[^'\\\n]|\\.){20,})'").allMatches(source).map((m) => m[1]!.replaceAll(r'\n', '\n')));
    }
    var wanted = 0;
    for (final body in messages) {
      final r = AndroidNotificationAdapter.readMessage(parser, const [], from, body, at);
      if (!r.askUser && (r.parsed == null || r.parsed!.status == ParsedPaymentStatus.failed)) continue;
      wanted++;
      expect(dropped('$from $body'), isFalse, reason: body);
      expect(body.contains('₹') || has('moneyRegex', body) || has('txnVerbRegex', body), isTrue, reason: body);
    }
    expect(wanted, greaterThan(100));
  });

  test('nonsense never crashes the reader or stalls it', () {
    final random = Random(3);
    const pieces = ['Rs', '.', ',', '₹', ' ', 'A/c', 'XX', '1234', '@', 'ybl', 'debited', 'credited', 'to', 'from', 'Bal', ':', '-',
      '\n', 'OTP', 'UPI', '/', '(', '0', '99999999999999999999', 'रवि', '😀', '*', r'\', 'Ref', 'if', 'reversed', '%', '\u0000'];
    final clock = Stopwatch()..start();
    for (var i = 0; i < 20000; i++) {
      final body = [for (var n = random.nextInt(30); n >= 0; n--) pieces[random.nextInt(pieces.length)]].join(random.nextBool() ? ' ' : '');
      final p = AndroidNotificationAdapter.readMessage(parser, const [], from, body, at).parsed;
      if (p != null) expect(p.amount.isFinite && p.amount >= 0, isTrue, reason: body);
    }
    for (final long in ['to a ' * 1500, 'if Rs 5 ' * 1000, 'bal ' * 1500, '${'9' * 5000}@', 'Ref ' * 1500, 'a.' * 3000]) {
      final one = Stopwatch()..start();
      AndroidNotificationAdapter.readMessage(parser, const [], from, 'Rs 5 debited from A/c XX1234 $long', at);
      expect(one.elapsedMilliseconds, lessThan(2000), reason: long.substring(0, 8));
    }
    expect(clock.elapsed.inSeconds, lessThan(40));
  });

  group('payments saved by an older reader', () {
    // As version 2 saved them.
    Future<FinancialEvent> old(String body, {required String direction, required FinancialEventType type, required String name,
        String tag = 'General', String? ref, bool self = false, double amount = 20, int minute = 0}) async {
      final time = at.add(Duration(minutes: minute));
      final hash = PaymentNotificationParser.computeRawHash(packageName: 'sms:$from', title: from, body: body, timestamp: time);
      final e = FinancialEvent()
        ..amount = amount ..type = type ..category = tag ..merchantOrEntity = name ..vpaOrMerchant = name
        ..referenceNumber = ref ..isSelfTransfer = self ..timestamp = time ..rawHash = hash ..source = 'SMS' ..accountLast4 = '1234';
      final raw = RawFinancialTransaction()
        ..source = 'SMS' ..rawTitle = from ..rawBody = body ..direction = direction ..rawMerchant = name ..amount = amount
        ..referenceNumber = ref ..timestamp = time ..rawHash = hash ..ingestedAt = time;
      await db.writeTxn(() async {
        await db.financialEvents.put(e);
        await db.rawFinancialTransactions.put(raw..resolvedFinancialEventId = e.id);
      });
      return e;
    }

    test('are repaired, and lost ones come back', () async {
      const first = 'UPI payment of Rs 20 debited from A/c XX1234 to chai@ybl';
      const lost = 'UPI payment of Rs 75 debited from A/c XX1234 to auto@ybl';
      final kept = await old(first, direction: 'DEBIT', type: out, name: 'Chai', ref: 'payment', tag: 'Split');
      await db.writeTxn(() => db.rawFinancialTransactions.put(RawFinancialTransaction()
        ..source = 'SMS' ..rawTitle = from ..rawBody = lost ..direction = 'DEBIT' ..amount = 75 ..referenceNumber = 'payment'
        ..timestamp = at.add(const Duration(days: 2)) ..rawHash = 'raw_lost' ..ingestedAt = at ..resolvedFinancialEventId = kept.id));
      await old('Rs 500 credited to your account XX1234 by transfer from RAVI KUMAR',
          direction: 'CREDIT', type: FinancialEventType.transfer, name: 'Self-Transfer', self: true, amount: 500, minute: 5);
      await old('Rs 100 paid from A/c XX1234 to CHOCOLATE HOUSE via UPI', direction: 'DEBIT', type: out, name: 'Ola', amount: 100, minute: 9);

      await ledger.rereadSaved();
      final now = {for (final e in await events()) e.amount: e};
      expect(now.keys, unorderedEquals([20, 75, 500, 100]));
      expect((now[20]!.category, now[20]!.referenceNumber), ('Split', null), reason: 'the chosen tag stays');
      expect((now[500]!.type, now[500]!.merchantOrEntity), (into, 'Ravi Kumar'));
      expect(now[100]!.merchantOrEntity, 'Chocolate House');

      expect(await ledger.rereadSaved(), 0, reason: 'a second look changes nothing');
      expect(await events(), hasLength(4));
    });

    test('lose card limits and card bills counted as income', () async {
      await old('USD 20.00 spent on Card XX9012 at OPENAI. Avl Lmt Rs 50,000', direction: 'DEBIT', type: out, name: 'Openai', amount: 50000);
      final fixed = await old('USD 9.00 spent on Card XX9012 at OPENAI. Avl Lmt Rs 49,000', direction: 'DEBIT', type: out, name: 'Openai', amount: 49000, minute: 5);
      await ledger.updateTransaction(eventId: fixed.id, amount: 790);
      await old('Payment of Rs 900 received towards your Credit Card XX9012. Thank you', direction: 'CREDIT', type: into, name: 'Income', tag: 'Income', amount: 900, minute: 9);
      await ledger.rereadSaved();
      expect((await events()).map((e) => (e.amount, e.type)), [(790.0, out), (900.0, FinancialEventType.transfer)]);
    });

    test('keep what the user changed or deleted', () async {
      final typed = await old('Rs 100 paid from A/c XX1234 to CHOCOLATE HOUSE via UPI', direction: 'DEBIT', type: out, name: 'Ola', amount: 100);
      await ledger.updateTransaction(eventId: typed.id, merchantOrEntity: 'Birthday cake');
      final misread = await old('Rs 40 paid from A/c XX1234 to NICOLAS PAUL via UPI', direction: 'DEBIT', type: out, name: 'Ola', amount: 4, minute: 20);
      await ledger.updateTransaction(eventId: misread.id, merchantOrEntity: 'Nico', category: 'Split');
      final gone = await old('Rs 60 paid from A/c XX1234 to NICOLAS PAUL via UPI', direction: 'DEBIT', type: out, name: 'Ola', amount: 60, minute: 9);
      await ledger.deleteTransaction(gone.id);
      await ledger.rereadSaved();
      expect((await events()).map((e) => (e.merchantOrEntity, e.amount, e.category)), [('Birthday cake', 100.0, 'General'), ('Nico', 40.0, 'Split')]);
    });
  });

  test('a remembered name only matches whole words', () {
    final rule = VpaRule()
      ..pattern = 'raj'
      ..matchType = VpaRuleMatchType.keyword
      ..tagId = 'Food';
    AutoTagMatch? match(String merchant) => AutoTaggerService.matchRules(
        rules: [rule], vpa: '', merchant: merchant, body: '', amount: 500, timestamp: at);
    expect(match('Raj Stores'), isNotNull);
    expect(match('Rajesh'), isNull);
  });

  test('only payment apps can report a payment, and only bank SMS sets a balance', () {
    for (final app in ['com.google.android.apps.nbu.paisa.user', 'com.phonepe.app', 'net.one97.paytm', 'in.org.npci.upiapp']) {
      expect(AndroidNotificationAdapter.isPaymentApp(app), isTrue, reason: app);
    }
    for (final app in ['com.whatsapp', 'org.telegram.messenger', 'com.google.android.gm', 'com.google.android.apps.messaging', 'com.okcupid.okcupid', 'com.example.bank', 'com.phonepe.app.fake', '']) {
      expect(AndroidNotificationAdapter.isPaymentApp(app), isFalse, reason: app);
    }
    const body = 'Rs 20 debited from A/c XX1234 to chai@ybl. Avl Bal Rs 80';
    final p = parser.parse(packageName: 'com.example.anybank', title: 'Bank', body: body, timestamp: at)!;
    expect(AndroidNotificationAdapter.rawFrom(p, 'NOTIFICATION', 'Bank', body, at).statedBalance, isNull);
    expect(AndroidNotificationAdapter.rawFrom(p, 'SMS', from, body, at).statedBalance, 80);
  });

  test('the Android filter lists the same payment apps', () {
    final kotlin = File('android/app/src/main/kotlin/com/kairo/app/KairoFinanceInbox.kt').readAsStringSync();
    final list = RegExp(r'paymentApps = setOf\(([^)]*)\)').firstMatch(kotlin)!.group(1)!;
    final names = RegExp('"([^"]+)"').allMatches(list).map((m) => m.group(1)!).toList();
    expect(names, hasLength(AndroidNotificationAdapter.paymentAppCount));
    expect(names.every(AndroidNotificationAdapter.isPaymentApp), isTrue);
  });

  test('small things', () async {
    expect(ContactService.phoneIn('09876543210@ybl'), '9876543210');
    for (final name in ['Other', 'other', 'GENERAL', '  ']) {
      expect(CategoryService(db).save(name: name, colorValue: 1, icon: 'food'), throwsA(isA<CategoryException>()), reason: name);
    }
  });
}
