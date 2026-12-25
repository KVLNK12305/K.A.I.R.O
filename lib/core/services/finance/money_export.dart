import 'package:intl/intl.dart' show DateFormat;
import '../../models/account.dart';
import '../../models/financial_event.dart';
import 'contact_service.dart';

/// Transactions as a CSV that opens cleanly in Excel or Sheets.
String transactionsCsv(List<FinancialEvent> events, List<Account> accounts) {
  final names = {for (final a in accounts) a.id: a.name};
  String cell(String value) {
    // A payee called "=1+1" must stay text, not become a formula.
    final safe = RegExp(r'^[=+\-@\t\r]').hasMatch(value) ? "'$value" : value;
    return RegExp('[",\n\r]').hasMatch(safe) ? '"${safe.replaceAll('"', '""')}"' : safe;
  }

  final rows = [
    ['Date', 'Time', 'Type', 'Name', 'Tag', 'Amount', 'Original amount', 'From', 'To', 'Note'],
    for (final e in events)
      [
        DateFormat('yyyy-MM-dd').format(e.timestamp),
        DateFormat('HH:mm').format(e.timestamp),
        e.isSelfTransfer
            ? 'Moved'
            : switch (e.type) {
                FinancialEventType.outflow => 'Spent',
                FinancialEventType.inflow => 'Received',
                FinancialEventType.transfer => 'Moved',
                FinancialEventType.investment => 'Invested',
              },
        e.payeeName,
        e.category,
        e.amount.toStringAsFixed(2),
        e.foreignAmount == null ? '' : '${e.foreignCurrency} ${e.foreignAmount!.toStringAsFixed(2)}',
        e.type == FinancialEventType.inflow ? '' : names[e.sourceAccountId] ?? '',
        e.type == FinancialEventType.inflow ? names[e.sourceAccountId] ?? '' : names[e.destinationAccountId] ?? '',
        // Bank messages hold account and reference numbers, so they stay out of a file meant for sharing.
        e.source == 'SMS' || e.source == 'NOTIFICATION' ? '' : e.notes,
      ],
  ];
  return '\uFEFF${rows.map((r) => r.map(cell).join(',')).join('\r\n')}\r\n';
}
