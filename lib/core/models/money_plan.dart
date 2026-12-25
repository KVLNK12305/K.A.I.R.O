import 'package:isar_community/isar.dart';
import 'financial_event.dart';

part 'money_plan.g.dart';

enum RepeatUnit { once, day, week, month, year }

/// A payment that is coming: rent, a subscription, a salary.
@collection
class PlannedPayment {
  Id id = Isar.autoIncrement;

  late String title;
  double amount = 0;

  @enumerated
  FinancialEventType type = FinancialEventType.outflow;

  String category = 'General';
  int? accountId;

  late DateTime nextDue;

  /// The day it was first set for, so "every 31st" returns to the 31st after February.
  int anchorDay = 1;

  @enumerated
  RepeatUnit unit = RepeatUnit.month;
  int every = 1;

  bool remind = true;

  /// Paid once and finished, or stopped by the user.
  bool done = false;

  /// Names this was paid to before, in lower case, so the bank's message can settle it by itself.
  List<String> payees = [];

  PlannedPayment();
}

/// A monthly limit for some tags, or for everything when [tags] is empty.
@collection
class MoneyBudget {
  Id id = Isar.autoIncrement;

  late String name;
  double amount = 0;
  List<String> tags = [];

  MoneyBudget();
}

/// Money lent to someone, or borrowed from them.
@collection
class MoneyLoan {
  Id id = Isar.autoIncrement;

  late String person;
  double amount = 0;

  /// True when they owe the user.
  bool lent = true;
  late DateTime date;
  String note = '';

  MoneyLoan();
}

/// One repayment of a loan.
@collection
class LoanRepayment {
  Id id = Isar.autoIncrement;

  @Index()
  late int loanId;
  double amount = 0;
  late DateTime date;

  /// Interest is paid on top; it doesn't bring the loan down.
  bool interest = false;

  /// The transaction this was also recorded as, if any.
  int? eventId;

  LoanRepayment();
}
