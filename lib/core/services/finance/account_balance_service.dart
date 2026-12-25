import 'package:isar_community/isar.dart';
import 'paise.dart';
import '../../models/account.dart';
import '../../models/financial_event.dart';

/// Keeps balances tied to the last figure we know is right (quoted by the bank or typed in).
/// Recomputing from that figure means messages can arrive in any order, or twice.
class AccountBalanceService {
  static const _bankNames = {
    'HDFC': 'HDFC Bank',
    'ICICI': 'ICICI Bank',
    'SBI': 'SBI',
    'AXIS': 'Axis Bank',
    'KOTAK': 'Kotak Bank',
    'PNB': 'PNB',
    'CANBNK': 'Canara Bank',
    'CANARA': 'Canara Bank',
    'BOB': 'Bank of Baroda',
    'IDFC': 'IDFC FIRST Bank',
    'YESB': 'Yes Bank',
    'INDUS': 'IndusInd Bank',
    'UNION': 'Union Bank',
    'FEDB': 'Federal Bank',
    'IDBI': 'IDBI Bank',
    'IOB': 'Indian Overseas Bank',
    'AUBANK': 'AU Bank',
  };

  /// "VM-HDFCBK-S" -> "HDFC Bank". Falls back to the sender's own code.
  static String bankNameFromSender(String sender) {
    final parts = sender.toUpperCase().split('-');
    final code = parts.length > 1 ? parts[1] : parts.first;
    for (final entry in _bankNames.entries) {
      if (code.contains(entry.key)) return entry.value;
    }
    return code.isEmpty ? 'Bank' : code;
  }

  /// Records a known balance. Older figures than the current one are ignored.
  /// Must run inside a write transaction.
  static Future<void> setStatedBalance(Isar isar, Account account, double balance, DateTime at) async {
    final previous = account.statedBalanceAt;
    if (previous != null && at.isBefore(previous)) return;
    account
      ..statedBalance = balance
      ..statedBalanceAt = at
      ..lastReconciled = at;
    await isar.accounts.put(account);
  }

  /// Attaches payments that arrived before we knew this account existed.
  /// Must run inside a write transaction.
  static Future<void> linkEarlierPayments(Isar isar, Account account) async {
    final digits = account.accountLast4;
    if (digits == null || digits.isEmpty) return;
    final events = await isar.financialEvents
        .filter()
        .accountLast4EqualTo(digits)
        .sourceAccountIdIsNull()
        .findAll();
    for (final e in events) {
      e.sourceAccountId = account.id;
    }
    await isar.financialEvents.putAll(events);
  }

  /// Recomputes every account that has a known balance. Must run inside a write transaction.
  static Future<void> refresh(Isar isar) async {
    for (final account in await isar.accounts.where().findAll()) {
      final stated = account.statedBalance;
      final at = account.statedBalanceAt;
      if (stated == null || at == null) continue;
      final later = await isar.financialEvents.filter().timestampGreaterThan(at).findAll();
      account.currentBalance = sumMoney([stated, ...later.map((e) => effectOn(account.id, e))]);
      await isar.accounts.put(account);
    }
  }

  static double effectOn(int accountId, FinancialEvent e) {
    var effect = 0.0;
    if (e.sourceAccountId == accountId) {
      effect += e.type == FinancialEventType.inflow ? e.amount : -e.amount;
    }
    if (e.destinationAccountId == accountId &&
        (e.type == FinancialEventType.transfer || e.type == FinancialEventType.investment)) {
      effect += e.amount;
    }
    return effect;
  }
}

/// Without a starting figure, spending alone would show as a debt that isn't real.
bool isUnset(Account a) =>
    a.statedBalanceAt == null && a.currentBalance <= 0 && (a.type != AccountType.creditCard || a.currentBalance == 0);

bool isWallet(Account a) => a.type == AccountType.cash || a.type == AccountType.upiLite;

/// Money that can be spent now: banks and wallets the user counts in the total.
bool isAvailable(Account a) => !a.excluded && !isUnset(a) && (a.type == AccountType.bankSavings || isWallet(a));

double sumOf(Iterable<Account> accounts) => sumMoney(accounts.map((a) => a.currentBalance));
