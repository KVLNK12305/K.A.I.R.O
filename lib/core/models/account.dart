import 'package:isar/isar.dart';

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

  /// Last 4 digits of this own account / card (used for account matching & self-transfer detection).
  @Index()
  String? accountLast4;

  /// Personal UPI VPA linked to this account (used for self-transfer detection).
  @Index()
  String? vpa;

  DateTime lastReconciled = DateTime.now();

  Account();
}
