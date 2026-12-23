import 'package:flutter_test/flutter_test.dart';
import 'package:kairo/core/models/financial_event.dart';
import 'package:kairo/features/finance/widgets/transaction_filter.dart';

void main() {
  FinancialEvent event(double amount, String payee,
          {FinancialEventType type = FinancialEventType.outflow,
          String tag = 'Food',
          int day = 10,
          int hour = 12,
          String upi = '',
          String? contact,
          int? account,
          String notes = '',
          String source = 'manual',
          bool review = false}) =>
      FinancialEvent()
        ..amount = amount
        ..merchantOrEntity = payee
        ..type = type
        ..category = tag
        ..timestamp = DateTime(2026, 12, day, hour)
        ..vpaOrMerchant = upi
        ..contactName = contact
        ..sourceAccountId = account
        ..notes = notes
        ..source = source
        ..needsReview = review;

  final swiggy = event(340, 'Swiggy', account: 1);
  final ravi = event(20, '9876543210', upi: '9876543210@ybl', contact: 'Ravi Bhai', tag: 'Split', day: 31, hour: 23);
  final stranger = event(75.5, '9123456780', upi: '9123456780@ybl', review: true, tag: 'General', day: 1, hour: 0);
  final salary = event(62000, 'Acme', type: FinancialEventType.inflow, tag: 'Salary', account: 2, day: 5);
  final moved = event(500, 'Own', type: FinancialEventType.outflow, notes: 'Swiggy bank text', source: 'SMS')..isSelfTransfer = true;
  final all = [swiggy, ravi, stranger, salary, moved];

  void finds(TransactionFilter f, List<FinancialEvent> expected) => expect(f.apply(all), unorderedEquals(expected));

  test('searches names, contacts, tags, amounts and phone numbers', () {
    finds(const TransactionFilter(text: 'swig'), [swiggy]);
    finds(const TransactionFilter(text: 'ravi'), [ravi]);
    finds(const TransactionFilter(text: 'split bhai'), [ravi]);
    finds(const TransactionFilter(text: '₹62,000'), [salary]);
    finds(const TransactionFilter(text: '75.5'), [stranger]);
    finds(const TransactionFilter(text: '98765'), [ravi]);
    finds(const TransactionFilter(text: '20'), [ravi]);
    finds(const TransactionFilter(text: 'nobody'), []);
  });

  test('filters combine', () {
    finds(const TransactionFilter(types: {FinancialEventType.inflow}), [salary]);
    finds(const TransactionFilter(types: {FinancialEventType.transfer}), [moved]);
    finds(const TransactionFilter(tags: {'Food', 'Split'}, max: 100), [ravi]);
    finds(const TransactionFilter(accounts: {1, 2}), [swiggy, salary]);
    finds(const TransactionFilter(untagged: true), [stranger]);
    finds(const TransactionFilter(contact: ContactFilter.known), [ravi]);
    finds(const TransactionFilter(contact: ContactFilter.unknown), [stranger]);
    finds(const TransactionFilter(min: 340, max: 500), [swiggy, moved]);
  });

  test('a month includes its first and last moments', () {
    final december = TransactionFilter.month(DateTime(2026, 12));
    expect(december.apply(all).length, all.length);
    expect(TransactionFilter.month(DateTime(2026, 11)).apply(all), isEmpty);
  });

  test('sorts by date or size', () {
    expect(const TransactionFilter().apply(all).first, ravi);
    expect(const TransactionFilter(largestFirst: true).apply(all).first, salary);
  });
}
