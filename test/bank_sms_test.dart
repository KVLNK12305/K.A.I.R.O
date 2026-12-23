import 'package:flutter_test/flutter_test.dart';
import 'package:isar_community/isar.dart';
import 'package:kairo/core/models/account.dart';
import 'package:kairo/core/models/financial_event.dart';
import 'package:kairo/core/models/raw_financial_transaction.dart';
import 'package:kairo/core/services/finance/account_balance_service.dart';
import 'package:kairo/core/services/finance/payment_notification_parser.dart';
import 'package:kairo/core/services/finance/payment_resolution_engine.dart';
import 'package:kairo/core/services/financial_ledger_service.dart';
import 'package:kairo/core/services/kairo_isar.dart';
import 'support/test_isar.dart';

// All messages here are invented.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final parser = PaymentNotificationParser();
  final noon = DateTime(2026, 12, 20, 12);

  ParsedPaymentInfo? sms(String body, {String from = 'VM-HDFCBK-S', DateTime? at}) =>
      parser.parse(packageName: 'sms:$from', title: from, body: body, timestamp: at ?? noon);

  group('parsing', () {
    test('reads the balance and never mistakes it for the amount', () {
      final cases = {
        'Rs.250.00 debited from A/c XX1234 on 20-12-26 to VPA shop@ybl. Avl Bal: Rs.10,750.50': (250.0, 10750.5),
        'Avl Bal Rs 9,000 after Rs 500 debited from A/c XX1234 via UPI': (500.0, 9000.0),
        'INR 1,200 credited to A/c no. XX1234 by NEFT. Available Balance is INR 21,200.00': (1200.0, 21200.0),
        'A/c X1234 debited by 40.0 on 20Dec26 trf to CHAI POINT Refno 612345678901. Bal 960.00': (40.0, 960.0),
      };
      cases.forEach((body, expected) {
        final p = sms(body);
        expect((p?.amount, p?.statedBalance), expected, reason: body);
      });
    });

    test('reads amount, balance and account digits across bank formats', () {
      const formats = {
        'Your A/C XXXXX561234 Debited INR 500.00 on 20/12/26 -Transferred to Mr. RAVI. Avl Balance INR 4,500.00-SBI': (500.0, 4500.0, 'XX1234'),
        'Dear Customer, Your A/C ending with 1234 has been credited by Rs.900.00 on 20-12-26. Avl Bal Rs 5,400.00 -SBI': (900.0, 5400.0, 'XX1234'),
        'Rs.50.00 Dr. from A/C XXXXXX1234 and Cr. to shop@ybl. Ref:612345678901. AvlBal:Rs4500.00(2026:12:20 10:11:12)-BOB': (50.0, 4500.0, 'XX1234'),
        'A/c *1234 Debited for Rs:50.00 on 20-12-2026 10:11:12 by Mob Bk ref no 612345678901 Avl Bal Rs:4500.00.If not you, Call 1800222243': (50.0, 4500.0, 'XX1234'),
        'An amount of INR 500.00 has been DEBITED to your account XXX234 on 20/12/2026. Total Avail.bal INR 4,500.00': (500.0, 4500.0, 'XX234'),
        'Ac XXXXXXXX00001234 Debited with Rs.50.00, 20-12-2026 thru UPI:612345678901. Aval Bal Rs.4500.00 CR. -PNB': (50.0, 4500.0, 'XX1234'),
        'A/c No:XX1234 debited Rs. 50.00 on 20-12-26 to RAVI. UPI:612345678901. Bal: Rs 4500 -Indian Bank': (50.0, 4500.0, 'XX1234'),
        'Rs 50 debited from a/c ...1234 on 20Dec via UPI. Clr Bal Rs 4,500.00': (50.0, 4500.0, 'XX1234'),
        'Rs 50 debited from A/c XX1234 via UPI. Avl Bal Rs 4,500. Never share OTP or PIN with anyone': (50.0, 4500.0, 'XX1234'),
        'Rs 50 sent to A/c XX9999 from A/c XX1234 via IMPS': (50.0, null, 'XX1234'),
        'Sent Rs.50.00\nFrom HDFC Bank A/C *1234\nTo RAVI KUMAR\nOn 20/12/26\nRef 612345678901': (50.0, null, 'XX1234'),
      };
      formats.forEach((body, expected) {
        final p = sms(body);
        expect((p?.amount, p?.statedBalance, p?.sourceAccountHint), expected, reason: body);
      });
    });

    test('still drops real OTPs', () {
      for (final body in [
        '123456 is the OTP for your purchase of INR 500 at SHOP on card XX1234. Valid for 10 min',
        'OTP is 482910 for txn of Rs 500 from A/c XX1234. Do not share',
        'Use OTP 482910 to pay Rs 500 sent from A/c XX1234',
      ]) {
        expect(sms(body), isNull, reason: body);
      }
    });

    test('a balance-only message is not a payment', () {
      final p = sms('Available Bal in HDFC Bank A/c XX1234 as on 19-DEC-26 is INR 12,345.67.')!;
      expect(p.amount, 0);
      expect(p.statedBalance, 12345.67);
      expect(p.accountLast4, '1234');
    });

    test('ignores card limits, minimum balances and wallet balances', () {
      expect(sms('Rs 900 spent on Credit Card XX9012 at AMAZON. Avl Lmt Rs 50,000')!.statedBalance, isNull);
      expect(sms('Rs 100 debited from A/c XX1234 via UPI. Maintain minimum balance of Rs 5,000')!.statedBalance, isNull);
      expect(sms('Rs 20 paid via UPI Lite. UPI Lite balance Rs 480')?.statedBalance, isNull);
    });

    test('direction follows this account, not the payee', () {
      expect(sms('ICICI Bank Acct XX123 debited for Rs 250.00 on 20-Dec-26; SWIGGY credited. UPI:612345678902')!.direction,
          ParsedPaymentDirection.outflow);
      expect(sms('Paid Rs 840 to Swiggy via UPI. You won cashback!')!.direction, ParsedPaymentDirection.outflow);
      expect(sms('Refund of Rs 300 credited to A/c XX1234')!.direction, ParsedPaymentDirection.refund);
    });

    test('money that has not moved is not recorded', () {
      for (final body in [
        'Rs 199 will be debited from A/c XX1234 on 25-12-26 for NETFLIX autopay.',
        'Ravi has requested Rs 500 via UPI. On approval Rs 500 will be debited from A/c XX1234.',
        "Congratulations! You've received a voucher worth Rs 500. Shop now",
        'Recharge your number with the Rs 299 plan for 28 days via UPI',
      ]) {
        expect(sms(body), isNull, reason: body);
      }
    });

    test('a debit that mentions a later credit is still recorded', () {
      expect(sms('Rs 500 debited from A/c XX1234. Amount will be credited to the beneficiary by NEFT.')!.amount, 500);
    });
  });

  group('balances', () {
    late Isar db;
    late PaymentResolutionEngine engine;
    setUp(() async {
      db = await openTestIsar(kairoIsarSchemas);
      engine = PaymentResolutionEngine(db);
    });
    tearDown(() => db.close(deleteFromDisk: true));

    RawFinancialTransaction raw(String body, DateTime at, {String source = 'SMS', String from = 'VM-HDFCBK-S'}) {
      final p = parser.parse(packageName: source == 'SMS' ? 'sms:$from' : from, title: from, body: body, timestamp: at)!;
      return RawFinancialTransaction()
        ..source = source
        ..timestamp = at
        ..amount = p.amount
        ..direction = p.canonicalDirection
        ..rawTitle = from
        ..rawBody = body
        ..rawMerchant = p.merchantOrEntity
        ..vpa = p.vpa ?? ''
        ..sourceAccountHint = p.sourceAccountHint
        ..accountLast4 = p.accountLast4
        ..referenceNumber = p.referenceNumber
        ..utrRrn = p.utrRrn
        ..rawHash = p.rawHash
        ..statedBalance = p.statedBalance
        ..ingestedAt = at;
    }

    Future<Account> bank() async =>
        (await db.accounts.where().findAll()).singleWhere((a) => a.accountLast4 == '1234');

    final messages = [
      ('Rs 500 debited from A/c XX1234 to VPA a@ybl. UPI Ref 612345678911. Avl Bal Rs 9,500', noon),
      ('Rs 300 debited from A/c XX1234 to VPA b@ybl. UPI Ref 612345678912. Avl Bal Rs 9,200', noon.add(const Duration(hours: 1))),
      ('Rs 200 debited from A/c XX1234 to VPA c@ybl. UPI Ref 612345678913', noon.add(const Duration(hours: 2))),
    ];

    test('come out the same whichever order messages arrive in, and on a repeat sync', () async {
      await FinancialLedgerService(db).seedDefaultAccountsIfEmpty();
      final before = await db.accounts.count();
      for (final list in [messages.reversed, messages]) {
        await engine.resolveBatch([for (final (b, t) in list) raw(b, t)], sourceName: 'SMS');
        expect((await bank()).currentBalance, 9000);
        expect(await db.financialEvents.count(), 3);
      }
      expect((await bank()).name, 'HDFC Bank');
      expect(await db.accounts.count(), before, reason: 'the empty starter account is reused');
    });

    test('app alert plus bank SMS for one payment counts once', () async {
      await engine.resolveBatch([raw(messages.first.$1, noon.subtract(const Duration(days: 1)))], sourceName: 'SMS');
      final at = noon.add(const Duration(hours: 5));
      await engine.resolveBatch([
        raw('Paid Rs 100 to Chai Point via UPI. Ref 612345678920', at.add(const Duration(seconds: 20)),
            source: 'NOTIFICATION', from: 'com.phonepe.app'),
        raw('Rs 100 debited from A/c XX1234 to VPA chaipoint@ybl. UPI Ref 612345678920. Avl Bal Rs 9,400', at),
      ], sourceName: 'mixed');
      expect(await db.financialEvents.count(), 2);
      expect((await bank()).currentBalance, 9400);
    });

    test('an account appears with its digits even when the bank never quotes a balance', () async {
      await engine.resolveBatch([
        raw('Sent Rs.50.00 From HDFC Bank A/C *1234 To RAVI Ref 612345678931', noon),
        raw('Rs 900 spent on Credit Card XX9012 at AMAZON', noon.add(const Duration(hours: 1))),
        raw('Rs 70 spent on Debit Card XX5678 at SHOP', noon.add(const Duration(hours: 2))),
      ], sourceName: 'SMS');
      final found = {for (final a in await db.accounts.where().findAll()) a.accountLast4: a.type};
      expect(found, {'1234': AccountType.bankSavings, '9012': AccountType.creditCard});
    });

    test('payee marked as credited is still spending', () async {
      await engine.resolveBatch(
          [raw('ICICI Bank Acct XX123 debited for Rs 250.00; SWIGGY credited. UPI:612345678902. Avl Bal Rs 750', noon, from: 'AD-ICICIT-S')],
          sourceName: 'SMS');
      final e = (await db.financialEvents.where().findAll()).single;
      expect(e.type, FinancialEventType.outflow);
      expect((await db.accounts.where().findAll()).single.currentBalance, 750);
    });

    test('a typed-in balance is kept, and later edits build on it', () async {
      final ledger = FinancialLedgerService(db);
      final acc = await ledger.saveOwnAccount(
          name: 'Bank', type: AccountType.bankSavings, institution: 'HDFC', accountLast4: '1234', currentBalance: 1000);
      final later = DateTime.now().add(const Duration(minutes: 5));
      final e = await ledger.logTransaction(
          amount: 100, type: FinancialEventType.outflow, sourceAccountId: acc.id, timestamp: later);
      expect((await bank()).currentBalance, 900);
      await ledger.updateTransaction(eventId: e.id, amount: 150);
      expect((await bank()).currentBalance, 850);
      await ledger.logTransaction(amount: 70, type: FinancialEventType.outflow, sourceAccountId: acc.id, timestamp: noon);
      expect((await bank()).currentBalance, 850, reason: 'older spending is already in the known balance');
      await ledger.deleteTransaction(e.id);
      expect((await bank()).currentBalance, 1000);
    });
  });

  test('bank names come from the SMS sender', () {
    expect(AccountBalanceService.bankNameFromSender('VM-HDFCBK-S'), 'HDFC Bank');
    expect(AccountBalanceService.bankNameFromSender('JD-XYZBNK'), 'XYZBNK');
  });
}
