import 'package:isar_community/isar.dart';

part 'raw_financial_transaction.g.dart';

@collection
class RawFinancialTransaction {
  Id id = Isar.autoIncrement;

  @Index()
  late String source; // 'NOTIFICATION', 'SMS', 'STATEMENT', 'CASH', 'android_notification', 'csv_import', 'manual'

  @Index()
  String? sourceTransactionId;

  @Index()
  String fingerprint = '';

  @Index()
  String rawHash = '';

  @Index()
  late DateTime timestamp;

  double amount = 0.0;
  String currency = 'INR';

  /// Account balance quoted by the bank in this message, if any.
  double? statedBalance;

  /// Normalized direction hint: 'DEBIT', 'CREDIT', 'TRANSFER', or '' if unspecified.
  String direction = '';

  String rawTitle = '';
  String rawBody = '';
  String rawMerchant = '';
  String vpa = '';
  String paymentMethod = ''; // 'UPI', 'CARD', 'NETBANKING', 'CASH', 'UNKNOWN'
  String? sourceAccountHint; // 'XX1234', 'HDFC Bank'
  String? accountLast4; // '1234'

  @Index()
  String? referenceNumber; // Generic UTR, UPI Ref, Bank Ref

  @Index()
  String? utrRrn; // Strict 12-digit UTR / RRN

  bool isAtmWithdrawal = false;
  bool isUpiLiteTopup = false;
  bool isUpiLiteSpend = false;

  late DateTime ingestedAt;
  String rawPayload = '';

  bool isResolved = false;
  int? resolvedFinancialEventId;

  RawFinancialTransaction();
}
