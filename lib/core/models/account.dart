import 'package:isar_community/isar.dart';

part 'account.g.dart';

enum AccountType {
  bankSavings,
  creditCard,
  cash,
  investmentBroker,
  mutualFundFolio,
  upiLite,
}

@collection
class Account {
  Id id = Isar.autoIncrement;

  @Index()
  late String name;

  @enumerated
  AccountType type = AccountType.bankSavings;

  double currentBalance = 0.0;
  String institution = '';

  /// Card colour picked by the user, as ARGB.
  int? colorValue;

  /// Place in the user's own order. Null until they arrange them.
  int? position;

  /// Left out of the total.
  bool excluded = false;

  /// Last 4 digits of this own account / card (used for account matching & self-transfer detection).
  @Index()
  String? accountLast4;

  /// Personal UPI VPA linked to this account (used for self-transfer detection).
  @Index()
  String? vpa;

  /// Last balance known for certain (quoted by the bank or typed in) and when it was true.
  /// [currentBalance] is this plus every later transaction.
  double? statedBalance;
  DateTime? statedBalanceAt;

  DateTime lastReconciled = DateTime.now();

  Account();
}
