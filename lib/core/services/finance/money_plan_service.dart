import 'package:isar_community/isar.dart';
import 'paise.dart';
import '../../models/financial_event.dart';
import '../../models/money_plan.dart';
import '../financial_ledger_service.dart';
import '../notification_service.dart';
import 'contact_service.dart';
import 'money_settings.dart';

/// How a budget stands in one month.
class BudgetStatus {
  final MoneyBudget budget;
  final double spent;

  /// Days left in the month, today included. Zero once it's over.
  final int daysLeft;
  const BudgetStatus(this.budget, this.spent, this.daysLeft);

  double get left => subtractMoney(budget.amount, spent);
  double get share => budget.amount <= 0 ? 0 : spent / budget.amount;
  double? get perDay => left > 0 && daysLeft > 0 ? left / daysLeft : null;

  static BudgetStatus of(MoneyBudget b, List<FinancialEvent> monthEvents, DateTime month, DateTime now) {
    final spent = sumMoney(monthEvents
        .where((e) => e.type == FinancialEventType.outflow && !e.isSelfTransfer)
        .where((e) => b.tags.isEmpty || b.tags.contains(e.category))
        .map((e) => e.amount));
    final left = MoneyMonth.daysBetween(now, MoneyMonth.end(month));
    return BudgetStatus(b, spent, left.clamp(0, MoneyMonth.days(month)));
  }
}

class LoanStatus {
  final MoneyLoan loan;
  final List<LoanRepayment> repayments;
  const LoanStatus(this.loan, this.repayments);

  double get repaid => sumMoney(repayments.where((r) => !r.interest).map((r) => r.amount));
  double get interest => sumMoney(repayments.where((r) => r.interest).map((r) => r.amount));
  double get left => subtractMoney(loan.amount, repaid);
  bool get settled => left < 0.005;
}

/// Planned payments, budgets and loans.
class MoneyPlanService {
  final Isar isar;
  final FinancialLedgerService ledger;
  MoneyPlanService(this.isar, this.ledger);

  /// Payments recorded with the Pay button carry this source until the bank confirms them.
  static const paidByHand = 'planned';

  // --- Planned payments

  Future<List<PlannedPayment>> planned() => isar.plannedPayments.filter().doneEqualTo(false).sortByNextDue().findAll();

  Future<void> savePlanned(PlannedPayment p) async {
    await isar.writeTxn(() => isar.plannedPayments.put(p));
    await updateReminders();
  }

  Future<void> deletePlanned(int id) async {
    await isar.writeTxn(() => isar.plannedPayments.delete(id));
    await updateReminders();
  }

  static DateTime nextDate(PlannedPayment p, DateTime from) {
    DateTime onDay(int year, int month) {
      final last = DateTime(year, month + 1, 0).day;
      return DateTime(year, month, p.anchorDay > last ? last : p.anchorDay);
    }

    final n = p.every < 1 ? 1 : p.every;
    return switch (p.unit) {
      RepeatUnit.once => from,
      RepeatUnit.day => DateTime(from.year, from.month, from.day + n),
      RepeatUnit.week => DateTime(from.year, from.month, from.day + 7 * n),
      RepeatUnit.month => onDay(from.year, from.month + n),
      RepeatUnit.year => onDay(from.year + n, from.month),
    };
  }

  /// Every time [p] falls due before [end], including any already missed.
  static int timesBefore(PlannedPayment p, DateTime end) {
    var count = 0;
    for (var due = p.nextDue; due.isBefore(end) && count < 400; due = nextDate(p, due)) {
      count++;
      if (p.unit == RepeatUnit.once) break;
    }
    return count;
  }

  /// What planned payments add up to before [end]: money in minus money out.
  static double plannedChange(List<PlannedPayment> plans, DateTime end) => sumMoney(
      plans.map((p) => timesBefore(p, end) * (p.type == FinancialEventType.inflow ? p.amount : -p.amount)));

  static void _advance(PlannedPayment p) {
    if (p.unit == RepeatUnit.once) {
      p.done = true;
    } else {
      p.nextDue = nextDate(p, p.nextDue);
    }
  }

  Future<void> skip(PlannedPayment p) async {
    _advance(p);
    await savePlanned(p);
  }

  /// Records the payment now. If the bank reports the same one later, [matchPayments] joins them.
  Future<FinancialEvent> pay(PlannedPayment p, {DateTime? at}) async {
    final event = await ledger.logTransaction(
      amount: p.amount,
      type: p.type,
      category: p.category,
      merchantOrEntity: p.title,
      sourceAccountId: p.accountId,
      timestamp: at,
    );
    await isar.writeTxn(() => isar.financialEvents.put(event
      ..source = paidByHand
      ..plannedPaymentId = p.id));
    await skip(p);
    return event;
  }

  /// [event] is this planned payment. Its payee is remembered for next time.
  Future<void> settleWith(PlannedPayment p, FinancialEvent event) async {
    _advance(p);
    await _link(p, event);
    await updateReminders();
  }

  Future<void> _link(PlannedPayment p, FinancialEvent event) async {
    final key = _payeeKey(event);
    if (key.isNotEmpty && !p.payees.contains(key)) p.payees = [...p.payees, key];
    if (event.needsReview && p.category != 'General') {
      event
        ..category = p.category
        ..needsReview = false;
    }
    await isar.writeTxn(() async {
      await isar.financialEvents.put(event..plannedPaymentId = p.id);
      await isar.plannedPayments.put(p);
    });
  }

  static String _payeeKey(FinancialEvent e) {
    final key = (e.vpaOrMerchant.isNotEmpty ? e.vpaOrMerchant : e.merchantOrEntity).trim().toLowerCase();
    return key == 'unknown' ? '' : key;
  }

  /// Whether [e] went to who [p] is for: someone it was paid to before, or a name that holds the other whole.
  static bool isFor(PlannedPayment p, FinancialEvent e) {
    final key = _payeeKey(e);
    if (key.isNotEmpty && p.payees.contains(key)) return true;
    bool holds(String a, String b) =>
        b.length >= 3 && RegExp('(?<![\\p{L}\\p{N}])${RegExp.escape(b)}(?![\\p{L}\\p{N}])', unicode: true).hasMatch(a);
    final title = p.title.trim().toLowerCase();
    return [e.merchantOrEntity, e.payeeName].map((n) => n.trim().toLowerCase()).any((name) =>
        name.isNotEmpty && name != 'unknown' && (holds(title, name) || holds(name, title)));
  }

  static ({DateTime from, DateTime to}) _window(PlannedPayment p) {
    final period = switch (p.unit) {
      RepeatUnit.day => p.every,
      RepeatUnit.week => 7 * p.every,
      _ => 30,
    };
    final near = (period ~/ 3).clamp(0, 5);
    final d = p.nextDue;
    return (from: DateTime(d.year, d.month, d.day - near), to: DateTime(d.year, d.month, d.day + near + 1));
  }

  Future<List<FinancialEvent>> _unlinkedNear(PlannedPayment p) async {
    final w = _window(p);
    final near = await isar.financialEvents
        .filter()
        .timestampBetween(w.from, w.to, includeUpper: false)
        .typeEqualTo(p.type)
        .plannedPaymentIdIsNull()
        .sortByTimestamp()
        .findAll();
    return near.where((e) => !e.isSelfTransfer).toList();
  }

  /// A payment of exactly this amount around the due date, to someone we can't tie to [p] ourselves.
  Future<FinancialEvent?> suggestionFor(PlannedPayment p) async =>
      (await _unlinkedNear(p)).where((e) => (e.amount - p.amount).abs() < 0.5).firstOrNull;

  /// Ticks off planned payments the bank has reported. Returns how many.
  Future<int> matchPayments() async {
    final all = await isar.plannedPayments.where().findAll();
    if (all.isEmpty) return 0;
    var matched = await _joinConfirmed({for (final p in all) p.id: p});
    for (final p in all.where((p) => !p.done)) {
      for (var i = 0; i < 24 && !p.done; i++) {
        final paid = (await _unlinkedNear(p))
            .where((e) => (e.amount - p.amount).abs() <= p.amount * 0.25 && isFor(p, e))
            .firstOrNull;
        if (paid == null) break;
        _advance(p);
        await _link(p, paid);
        matched++;
      }
    }
    if (matched > 0) await updateReminders();
    return matched;
  }

  /// Paid with the button, then reported by the bank: one payment, kept as the bank tells it.
  Future<int> _joinConfirmed(Map<int, PlannedPayment> plans) async {
    var joined = 0;
    final byHand = await isar.financialEvents.filter().sourceEqualTo(paidByHand).plannedPaymentIdIsNotNull().findAll();
    for (final hand in byHand) {
      final plan = plans[hand.plannedPaymentId];
      if (plan == null) continue;
      const days = Duration(days: 3);
      final near = await isar.financialEvents
          .filter()
          .timestampBetween(hand.timestamp.subtract(days), hand.timestamp.add(days))
          .typeEqualTo(hand.type)
          .plannedPaymentIdIsNull()
          .anyOf(const ['SMS', 'NOTIFICATION'], (q, s) => q.sourceEqualTo(s))
          .findAll();
      final bank = near
          .where((e) => !e.isSelfTransfer && (e.amount - hand.amount).abs() < 0.005)
          .where((e) => isFor(plan, e) || (e.sourceAccountId != null && e.sourceAccountId == hand.sourceAccountId))
          .firstOrNull;
      if (bank == null) continue;
      await ledger.deleteTransaction(hand.id);
      final fresh = await isar.financialEvents.get(bank.id);
      if (fresh != null) await _link(plan, fresh);
      joined++;
    }
    return joined;
  }

  Future<void> updateReminders() async {
    try {
      await NotificationService().schedulePlannedReminders(await planned());
    } catch (_) {} // Reminders are extra; saving the plan is what matters
  }

  // --- Budgets

  Future<List<MoneyBudget>> budgets() => isar.moneyBudgets.where().findAll();
  Future<void> saveBudget(MoneyBudget b) => isar.writeTxn(() => isar.moneyBudgets.put(b));
  Future<void> deleteBudget(int id) => isar.writeTxn(() => isar.moneyBudgets.delete(id));

  // --- Loans

  Future<List<LoanStatus>> loans() async {
    final all = await isar.moneyLoans.where().findAll();
    final paid = await isar.loanRepayments.where().sortByDateDesc().findAll();
    final list = [for (final l in all) LoanStatus(l, paid.where((r) => r.loanId == l.id).toList())];
    // Open ones first, newest first.
    return list
      ..sort((a, b) => a.settled != b.settled ? (a.settled ? 1 : -1) : b.loan.date.compareTo(a.loan.date));
  }

  /// With [accountId], the money also leaves or enters that account. Lending isn't spending, so it counts as moved.
  Future<void> saveLoan(MoneyLoan loan, {int? accountId}) async {
    await isar.writeTxn(() => isar.moneyLoans.put(loan));
    if (accountId != null) {
      await _move(loan.person, loan.amount, accountId, incoming: !loan.lent, at: loan.date);
    }
  }

  Future<void> addRepayment(MoneyLoan loan, double amount, {required DateTime at, bool interest = false, int? accountId}) async {
    FinancialEvent? event;
    if (accountId != null) {
      event = interest
          ? await ledger.logTransaction(
              amount: amount,
              type: loan.lent ? FinancialEventType.inflow : FinancialEventType.outflow,
              category: 'Interest',
              merchantOrEntity: loan.person,
              sourceAccountId: accountId,
              timestamp: at)
          : await _move(loan.person, amount, accountId, incoming: loan.lent, at: at);
    }
    await isar.writeTxn(() => isar.loanRepayments.put(LoanRepayment()
      ..loanId = loan.id
      ..amount = amount
      ..date = at
      ..interest = interest
      ..eventId = event?.id));
  }

  Future<FinancialEvent> _move(String person, double amount, int accountId, {required bool incoming, required DateTime at}) =>
      ledger.logTransaction(
        amount: amount,
        type: FinancialEventType.transfer,
        category: 'Loan',
        merchantOrEntity: person,
        sourceAccountId: incoming ? null : accountId,
        destinationAccountId: incoming ? accountId : null,
        timestamp: at,
      );

  Future<void> deleteRepayment(LoanRepayment r) async {
    if (r.eventId != null) await ledger.deleteTransaction(r.eventId!);
    await isar.writeTxn(() => isar.loanRepayments.delete(r.id));
  }

  /// Transactions already recorded for the loan stay: that money did move.
  Future<void> deleteLoan(MoneyLoan loan) => isar.writeTxn(() async {
        await isar.loanRepayments.filter().loanIdEqualTo(loan.id).deleteAll();
        await isar.moneyLoans.delete(loan.id);
      });
}
