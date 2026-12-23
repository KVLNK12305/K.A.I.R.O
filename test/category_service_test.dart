import 'package:flutter_test/flutter_test.dart';
import 'package:isar_community/isar.dart';
import 'package:kairo/core/models/financial_event.dart';
import 'package:kairo/core/models/raw_financial_transaction.dart';
import 'package:kairo/core/services/finance/category_service.dart';
import 'package:kairo/core/services/finance/payment_resolution_engine.dart';
import 'package:kairo/core/services/finance/review_action_handler.dart';
import 'package:kairo/core/services/financial_ledger_service.dart';
import 'package:kairo/core/services/kairo_isar.dart';
import 'support/test_isar.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Isar db;
  late CategoryService tags;
  setUp(() async {
    db = await openTestIsar(kairoIsarSchemas);
    tags = CategoryService(db);
  });
  tearDown(() => db.close(deleteFromDisk: true));

  var minute = 0;
  Future<FinancialEvent> pay(String payee, {String? vpa}) async {
    final at = DateTime(2026, 12, 1).add(Duration(minutes: 10 * minute++));
    await PaymentResolutionEngine(db).resolveSingle(RawFinancialTransaction()
      ..source = 'SMS'
      ..timestamp = at
      ..amount = 200
      ..direction = 'DEBIT'
      ..rawMerchant = payee
      ..vpa = vpa ?? ''
      ..rawBody = 'paid $payee $minute'
      ..ingestedAt = at);
    return (await db.financialEvents.where().sortByTimestampDesc().findFirst())!;
  }

  Future<List<String>> names() async => [for (final c in await tags.all()) c.name];

  test('a renamed tag keeps its payments and catches new ones', () async {
    final old = await pay('Swiggy');
    expect(old.category, 'Food');
    await tags.save(original: 'Food', name: 'Meals', colorValue: 1, icon: 'cup');
    expect((await db.financialEvents.get(old.id))!.category, 'Meals');
    expect((await pay('Zomato')).category, 'Meals');
    expect((await names()).first, 'Meals', reason: 'it keeps its place');
    expect(await names(), isNot(contains('Food')));

    await tags.save(original: 'Meals', name: 'Food', colorValue: 1, icon: 'cup');
    expect((await pay('Swiggy')).category, 'Food', reason: 'renaming back works');
  });

  test('a deleted tag moves its payments and stays deleted', () async {
    final e = await pay('Swiggy');
    await tags.remove('Food', moveTo: 'Groceries');
    expect((await db.financialEvents.get(e.id))!.category, 'Groceries');
    expect((await pay('Zomato')).category, 'Groceries');
    expect(await names(), isNot(contains('Food')));
  });

  test('names must be new, and not ones the app uses', () async {
    for (final bad in ['', ' food ', 'Other']) {
      await expectLater(tags.save(name: bad, colorValue: 1, icon: 'tag'), throwsA(isA<CategoryException>()));
    }
  });

  test('order is kept, and the first three go on notifications', () async {
    await tags.save(name: 'Books', colorValue: 1, icon: 'book');
    final order = await names();
    await tags.reorder(['Books', ...order.where((n) => n != 'Books')]);
    expect((await names()).first, 'Books');
    final buttons = await ReviewActionHandler.tagsForNotification(db);
    expect(buttons.map((b) => b.tagId), ['Books', 'Food', 'Groceries']);
    expect(ReviewActionHandler.resolveQuickTag(buttons.first.actionId)!.tagId, 'Books');
  });

  test('tagging one payment tags the same payee, now and later', () async {
    final first = await pay('Ramesh K', vpa: 'ramesh@okaxis');
    await pay('Ramesh K', vpa: 'ramesh@okaxis');
    final other = await pay('Suresh P', vpa: 'suresh@okaxis');
    expect(first.needsReview, isTrue);
    expect(await tags.tag(first.id, 'Split'), 2);
    expect((await db.financialEvents.get(other.id))!.needsReview, isTrue);
    final next = await pay('Ramesh K', vpa: 'ramesh@okaxis');
    expect((next.category, next.needsReview), ('Split', false));
  });

  test('changing the tag while editing is remembered too', () async {
    final e = await pay('Ramesh K', vpa: 'ramesh@okaxis');
    await FinancialLedgerService(db).updateTransaction(eventId: e.id, category: 'Bills');
    expect((await db.financialEvents.get(e.id))!.needsReview, isFalse);
    expect((await pay('Ramesh K', vpa: 'ramesh@okaxis')).category, 'Bills');
  });
}
