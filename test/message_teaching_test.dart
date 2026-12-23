import 'package:flutter_test/flutter_test.dart';
import 'package:isar_community/isar.dart';
import 'package:kairo/core/models/account.dart';
import 'package:kairo/core/models/financial_event.dart';
import 'package:kairo/core/models/message_format.dart';
import 'package:kairo/core/models/raw_financial_transaction.dart';
import 'package:kairo/core/services/finance/android_notification_adapter.dart';
import 'package:kairo/core/services/finance/message_format_service.dart';
import 'package:kairo/core/services/finance/payment_notification_parser.dart';
import 'package:kairo/core/services/financial_ledger_service.dart';
import 'package:kairo/core/services/kairo_isar.dart';
import 'support/test_isar.dart';

// All messages are invented.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const from = 'VM-ANYBNK-S';
  final at = DateTime(2026, 12, 20, 10);
  final parser = PaymentNotificationParser();

  Span part(String body, String value) => (start: body.indexOf(value), end: body.indexOf(value) + value.length);
  ({ParsedPaymentInfo? parsed, bool askUser}) read(String body, [List<MessageFormat> f = const [], String title = from]) =>
      AndroidNotificationAdapter.readMessage(parser, f, title, body, at);

  const mandate = 'Mandate of Rs.499.00 executed on A/c XX1234 for NETFLIX COM on 20-Dec-26. Avl Bal Rs.1,200.50';
  MessageLesson lesson(String body, String payee, {String direction = 'DEBIT'}) => MessageLesson(
        direction: direction,
        amount: part(body, '499.00'),
        payee: part(body, payee),
        balance: part(body, '1,200.50'),
        account: part(body, '1234'),
      );

  test('asks only about messages that could be payments', () {
    expect(read(mandate).askUser, isTrue);
    for (final body in [
      '482910 is your OTP for Rs 500 on A/c XX1234',
      'Rs 199 will be debited from A/c XX1234 on 25-12-26',
      'Get a loan of Rs 5,00,000 today. Apply now',
      'Txn of Rs 500 on A/c XX1234 failed',
      'Recharge with the Rs 299 plan via UPI',
    ]) {
      expect(read(body).askUser, isFalse, reason: body);
    }
    expect(read(mandate, const [], '+91 98765 43210').askUser, isFalse, reason: 'people are not banks');
    expect(read('Rs 50 debited from A/c XX1234 via UPI', const [], '9876543210').parsed, isNull);
  });

  test('one lesson reads other amounts, names, dates and accounts', () {
    final f = [MessageFormatService.learn(from, mandate, lesson(mandate, 'NETFLIX COM'))];
    final p = read('Mandate of Rs.1,149 executed on A/c XX5678 for JIO on 3-Jan-27. Avl Bal Rs.88', f, 'JD-ANYBNK-T').parsed!;
    expect((p.amount, p.statedBalance, p.sourceAccountHint, p.merchantOrEntity, p.direction),
        (1149.0, 88.0, 'XX5678', 'Jio', ParsedPaymentDirection.outflow));
  });

  test('a message that differs in any fixed word is asked about, not guessed', () {
    final f = [MessageFormatService.learn(from, mandate, lesson(mandate, 'NETFLIX COM'))];
    expect(read(mandate.replaceFirst('executed', 'refused'), f).askUser, isTrue);
    expect(read(mandate, f, 'VM-OTHERB-S').askUser, isTrue, reason: 'other senders are separate');
  });

  test('works wherever the parts are', () {
    for (final (body, amount, payee) in [
      ('499.00 INR moved out, A/c XX1234, for RAVI KUMAR', '499.00', 'RAVI KUMAR'),
      ('RAVI KUMAR collected Rs 499.00 on your A/c XX1234', '499.00', 'RAVI KUMAR'),
      ('A/c XX1234: RAVI KUMAR/499.00/UPI', '499.00', 'RAVI KUMAR'),
    ]) {
      final f = [
        MessageFormatService.learn(from, body,
            MessageLesson(direction: 'DEBIT', amount: part(body, amount), payee: part(body, payee))),
      ];
      final other = body.replaceFirst(amount, '75').replaceFirst(payee, 'ASHA');
      final r = MessageFormatService.read(f, from, other);
      expect((r?.amount, r?.payee), (75.0, 'ASHA'), reason: other);
    }
  });

  test('guesses point at the right text', () {
    final g = PaymentNotificationParser.guess(mandate);
    String at(Span? s) => mandate.substring(s!.start, s.end);
    expect((at(g.amount), at(g.balance), at(g.account)), ('499.00', '1,200.50', '1234'));
  });

  group('saved', () {
    late Isar db;
    late FinancialLedgerService ledger;
    late MessageFormatService messages;
    setUp(() async {
      db = await openTestIsar(kairoIsarSchemas);
      ledger = FinancialLedgerService(db);
      messages = MessageFormatService(db);
    });
    tearDown(() => db.close(deleteFromDisk: true));

    test('teaching once settles every waiting message like it', () async {
      final jio = mandate.replaceFirst('499.00', '299.00').replaceFirst('NETFLIX COM', 'JIO').replaceFirst('1,200.50', '901.50');
      const notice = 'Your A/c XX1234 KYC for Rs 0.00 is pending review';
      await messages.saveUnread([
        MessageFormatService.unreadFrom(from, mandate, at),
        MessageFormatService.unreadFrom(from, jio, at.add(const Duration(days: 1))),
        MessageFormatService.unreadFrom(from, notice, at),
        MessageFormatService.unreadFrom(from, notice, at),
      ]);
      expect((await messages.unread()).length, 3, reason: 'the same message waits once');

      expect(await ledger.teach(from, mandate, lesson(mandate, 'NETFLIX COM')), 2);
      expect((await db.financialEvents.where().findAll()).map((e) => e.amount), unorderedEquals([499.0, 299.0]));
      final account = (await db.accounts.where().findAll()).single;
      expect((account.accountLast4, account.type, account.currentBalance), ('1234', AccountType.bankSavings, 901.5));

      expect(await ledger.teach(from, notice, const MessageLesson(ignore: true)), 1);
      expect(await messages.unread(), isEmpty);
      expect(await db.financialEvents.count(), 2);
    });

    test('a whole sender can be ignored', () async {
      await ledger.teach(from, mandate, const MessageLesson(ignore: true, ignoreSender: true));
      final f = await messages.formats();
      expect(read('Rs 50 debited from A/c XX1234 via UPI', f).parsed, isNull);
      expect(read('Rs 50 debited from A/c XX1234 via UPI', f, 'VM-OTHERB-S').parsed, isNotNull);
    });

    test('a wrong reading can be corrected, keeping the tag', () async {
      const body = 'Rs 40 paid as fee. Rs 500 paid to ASHA from A/c XX1234 via UPI';
      final parsed = read(body).parsed!;
      expect(parsed.amount, 40, reason: 'the first amount is the general rule');
      await ledger.resolutionEngine.resolveSingle(AndroidNotificationAdapter.rawFrom(parsed, 'SMS', from, body, at));
      final event = (await db.financialEvents.where().findAll()).single;
      await ledger.updateTransaction(eventId: event.id, category: 'Split');

      await ledger.correctReading(
          event.id, MessageLesson(direction: 'DEBIT', amount: part(body, '500'), payee: part(body, 'ASHA')));
      final fixed = (await db.financialEvents.where().findAll()).single;
      expect((fixed.amount, fixed.category, fixed.merchantOrEntity), (500.0, 'Split', 'Asha'));
      expect(await db.rawFinancialTransactions.count(), 1);
    });

    test('without an account number, the only account at that bank is used', () async {
      Future<void> receive(String body, int hour) async {
        final time = at.add(Duration(hours: hour));
        final r = AndroidNotificationAdapter.readMessage(parser, const [], from, body, time).parsed!;
        await ledger.resolutionEngine.resolveSingle(AndroidNotificationAdapter.rawFrom(r, 'SMS', from, body, time));
      }

      await receive('Rs 100 debited from A/c XX1234 via UPI. Avl Bal Rs 900', 0);
      await receive('Rs 50 debited from your account via UPI to shop@ybl', 1);
      expect((await db.accounts.where().findAll()).single.currentBalance, 850);
    });
  });
}
