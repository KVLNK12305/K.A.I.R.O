import 'package:flutter_test/flutter_test.dart';
import 'package:isar_community/isar.dart';
import 'package:kairo/core/models/financial_event.dart';
import 'package:kairo/core/services/finance/contact_service.dart';
import 'package:kairo/core/services/finance/payment_notification_parser.dart';
import 'package:kairo/core/services/financial_ledger_service.dart';
import 'package:kairo/core/services/kairo_isar.dart';
import 'support/test_isar.dart';

// Every name and number here is invented.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('finds the phone number in a UPI ID', () {
    const cases = {
      '9876543210@ybl': '9876543210',
      '9876543210-2@ybl': '9876543210',
      '919876543210@okaxis': '9876543210',
      '+919876543210@upi': '9876543210',
      'paytmqr2810050501@paytm': null,
      'ramesh.9876543210@okaxis': null,
      '98765@ybl': null,
      '9876543210': null,
    };
    cases.forEach((id, phone) => expect(ContactService.phoneIn(id), phone, reason: id));
  });

  test('reads the Bank of Baroda message', () {
    final p = PaymentNotificationParser().parse(
      packageName: 'sms:VM-BOBSMS-S',
      title: 'VM-BOBSMS-S',
      body: 'Rs.20.00 Dr. from A/C XXXXXX1234 and Cr. to 9876543210@ybl. Ref:612345678901. '
          'AvlBal:Rs512.30(2026:12:20 10:11:12).',
    )!;
    expect((p.amount, p.statedBalance, p.accountLast4, p.direction), (20.0, 512.30, '1234', ParsedPaymentDirection.outflow));
    expect(ContactService.phoneIn(p.vpa!), '9876543210');
  });

  group('with payments', () {
    late Isar db;
    var contacts = <String, String>{};
    var asked = <String>[];
    late ContactService service;
    setUp(() async {
      db = await openTestIsar(kairoIsarSchemas);
      contacts = {'9876543210': 'Ravi Bhai'};
      asked = [];
      service = ContactService(db, lookup: (numbers) async {
        asked = numbers;
        return contacts;
      });
    });
    tearDown(() => db.close(deleteFromDisk: true));

    Future<int> pay(String vpa, String name) => db.writeTxn(() => db.financialEvents.put(FinancialEvent()
      ..timestamp = DateTime(2026, 12, 22)
      ..amount = 20
      ..merchantOrEntity = name
      ..vpaOrMerchant = vpa));
    Future<String> shown(int id) async => (await db.financialEvents.get(id))!.payeeName;

    test('shows the contact, or the number when there is none', () async {
      final known = await pay('9876543210-2@ybl', '9876543210 2');
      final unknown = await pay('9123456780@ybl', '9123456780');
      final shop = await pay('paytmqr12@paytm', 'Chai Point');
      expect(await service.sync(), 1);
      expect(asked, unorderedEquals(['9876543210', '9123456780']), reason: 'only numbers from payments are looked up');
      expect(await shown(known), 'Ravi Bhai');
      expect(await shown(unknown), '91234 56780');
      expect(await shown(shop), 'Chai Point');
    });

    test('follows contacts that are renamed or deleted', () async {
      final id = await pay('9876543210@ybl', '9876543210');
      await service.sync();
      contacts = {'9876543210': 'Ravi Office'};
      await service.sync();
      expect(await shown(id), 'Ravi Office');
      contacts = {};
      await service.sync();
      expect(await shown(id), '98765 43210');
    });

    test('without access nothing changes', () async {
      final id = await pay('9876543210@ybl', '9876543210');
      await service.sync();
      expect(await ContactService(db, lookup: (_) async => null).sync(), 0);
      expect(await shown(id), 'Ravi Bhai');
    });

    test('a name the user typed wins over the contact', () async {
      final id = await pay('9876543210@ybl', '9876543210');
      await service.sync();
      final ledger = FinancialLedgerService(db);
      await ledger.updateTransaction(eventId: id, notes: 'lunch');
      expect(await shown(id), 'Ravi Bhai');
      await ledger.updateTransaction(eventId: id, merchantOrEntity: 'Landlord');
      await service.sync();
      expect(await shown(id), 'Landlord');
    });
  });
}
