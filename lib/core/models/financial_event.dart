import 'package:isar_community/isar.dart';

part 'financial_event.g.dart';

enum FinancialEventType {
  inflow,
  outflow,
  transfer,
  investment,
}

@collection
class FinancialEvent {
  Id id = Isar.autoIncrement;

  @Index()
  late DateTime timestamp;

  @enumerated
  FinancialEventType type = FinancialEventType.outflow;

  double amount = 0.0;
  String currency = 'INR';

  @Index()
  String category = 'General';

  /// What was paid in another currency, when [amount] is that turned into rupees.
  double? foreignAmount;
  String? foreignCurrency;

  /// The planned payment this settled.
  int? plannedPaymentId;

  String merchantOrEntity = '';
  int? sourceAccountId;
  int? destinationAccountId;

  String notes = '';
  bool isRecurring = false;

  int? rawTransactionId;

  @Index()
  String? referenceNumber;

  /// Canonical 12-digit UPI UTR / RRN when extracted.
  @Index()
  String? utrRrn;

  /// Preserved VPA (e.g. `chai@okicici`) or merchant identifier.
  String vpaOrMerchant = '';

  /// Name in the phone's contacts for the number in the UPI ID, when there is one.
  String? contactName;

  /// The user typed the payee themselves, so nothing should replace it.
  bool payeeEdited = false;

  /// Last 4 digits of bank account or card (e.g. `1234`).
  @Index()
  String? accountLast4;

  /// Display emoji for tag/category (e.g. `🍔`, `☕`, `🔄`).
  String emoji = '';

  /// True for inter-account self-transfers and UPI Lite loads (excluded from expenses).
  bool isSelfTransfer = false;

  /// Deterministic hash of the raw ingestion payload for idempotency.
  @Index()
  String rawHash = '';

  /// True when no auto-tag rule matched and user quick-tag review is helpful.
  bool needsReview = false;

  /// Ingestion source: `'SMS'`, `'NOTIFICATION'`, `'CASH'`, `'STATEMENT'`, `'manual'`, etc.
  String source = 'manual';
  String confidence = 'observed';

  FinancialEvent();
}
