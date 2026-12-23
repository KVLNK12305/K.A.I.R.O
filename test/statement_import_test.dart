import 'package:flutter_test/flutter_test.dart';
import 'package:isar_community/isar.dart';
import 'package:kairo/core/models/financial_event.dart';
import 'package:kairo/core/services/financial_ledger_service.dart';
import 'package:kairo/core/services/kairo_isar.dart';
import 'support/test_isar.dart';

// All rows are invented.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Isar db;
  late FinancialLedgerService ledger;
  setUp(() async {
    db = await openTestIsar(kairoIsarSchemas);
    ledger = FinancialLedgerService(db);
  });
  tearDown(() => db.close(deleteFromDisk: true));

  Future<List<double>> import(String csv) async {
    await db.writeTxn(() => db.clear());
    await ledger.ingestCsv(csv);
    // Money out is negative
    return [
      for (final e in await db.financialEvents.where().findAll()) e.type == FinancialEventType.inflow ? e.amount : -e.amount,
    ];
  }

  test('reads amounts however the bank writes them', () async {
    expect(await import('Date,Narration,Debit,Credit\n20/12/2026,CHAI,"1,250.50",\n21/12/26,ACME,,99.99'), [-1250.5, 99.99]);
    expect(await import('Date,Narration,Debit,Credit\n20/12/2026,CHAI,-20.50,0.00'), [-20.5]);
    expect(await import('Date,Narration,Amount,Dr/Cr\n20/12/2026,CHAI,20.00,DR\n20/12/2026,ACME,9000.00,CR'), [-20, 9000]);
    expect(await import('Date,Narration,Amount\n20/12/2026,CHAI,₹20.25 Dr\n20/12/2026,ACME,"Rs. 9,000.00 Cr"'), [-20.25, 9000]);
    expect(await import('Date,Narration,Amount\n20/12/2026,CHAI,(20.25)\n20/12/2026,TEA,-5.5\n20/12/2026,JAM,7'), [-20.25, -5.5, -7]);
    expect(await import('Date,Narration,Withdrawal Amt.,Deposit Amt.,Closing Balance\n20/12/26,CHAI,20.00,,980.00'), [-20]);
  });

  test('reads dates however the bank writes them', () async {
    for (final (text, want) in [
      ('20/12/2026', DateTime(2026, 12, 20)),
      ('20-12-26', DateTime(2026, 12, 20)),
      ('20.12.2026', DateTime(2026, 12, 20)),
      ('2026-12-20', DateTime(2026, 12, 20)),
      ('05/06/2026', DateTime(2026, 6, 5)),
      ('20 Dec 2026', DateTime(2026, 12, 20)),
      ('20-Dec-26', DateTime(2026, 12, 20)),
      ('12/20/2026', DateTime(2026, 12, 20)),
      ('20/12/2026 02:30 PM', DateTime(2026, 12, 20, 14, 30)),
      ('2026-12-20T09:05:07', DateTime(2026, 12, 20, 9, 5, 7)),
    ]) {
      await import('Date,Narration,Amount\n$text,CHAI,20');
      expect((await db.financialEvents.where().findFirst())?.timestamp, want, reason: text);
    }
    expect(await import('Date,Narration,Amount\n31/02/2026,CHAI,20\nTotal,,20\n,,'), isEmpty);
  });

  test('keeps rows apart, and importing twice adds nothing', () async {
    const csv = '\uFEFFDate,Narration,Debit,Credit\r\n'
        '20/12/2026,CHAI POINT,20.00,\r\n20/12/2026,CHAI POINT,20.00,\r\n20/12/2026,AUTO RAM,20.00,\r\n'
        '20/12/2026,"SHOP ""A"",\nMG ROAD",20.00,\r\n';
    expect(await import(csv), [-20, -20, -20, -20]);
    expect((await ledger.ingestCsv(csv)).duplicatesSkipped, 4);
    expect(await db.financialEvents.count(), 4);
  });

  test('bad files are refused, not guessed', () async {
    for (final csv in ['', 'hello', 'a,b,c\n1,2,3', 'Date,Narration\n20/12/2026,CHAI', '"never closed\n1,2']) {
      expect(await import(csv), isEmpty, reason: csv);
    }
  });
}
