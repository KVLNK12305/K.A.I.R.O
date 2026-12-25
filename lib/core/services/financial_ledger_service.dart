import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';
import 'package:isar_community/isar.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'finance/paise.dart';
import '../models/message_format.dart';
import '../models/money_plan.dart';
import '../models/raw_financial_transaction.dart';
import '../models/financial_event.dart';
import '../models/account.dart';
import '../models/vpa_rule.dart';
import '../../main.dart';
import '../providers/current_day_provider.dart';
import 'finance/account_balance_service.dart';
import 'finance/category_service.dart';
import 'finance/contact_service.dart';
import 'finance/message_format_service.dart';
import 'finance/money_plan_service.dart';
import 'finance/money_settings.dart';
import 'finance/payment_notification_parser.dart';
import 'finance/payment_ingestion_adapter.dart';
import 'finance/payment_resolution_engine.dart';
import 'finance/csv_payment_adapter.dart';
import 'finance/android_notification_adapter.dart';
import 'finance/kairo_node_migrator.dart';
import 'finance/finance_analytics_service.dart';

class CashReconciliationDelta {
  final double delta;
  final FinancialEventType eventType;
  final double absoluteAdjustment;

  const CashReconciliationDelta({
    required this.delta,
    required this.eventType,
    required this.absoluteAdjustment,
  });

  bool get isBalanced => absoluteAdjustment < 0.005;
}

class SmsSyncReport {
  final bool permissionGranted;
  final int daysBack;
  final int scannedMessages;
  final int matchedFinancialSms;
  final int newEventsAdded;
  final int duplicatesMerged;
  final int ignored;
  final DateTime? oldestTimestamp;
  final DateTime? newestTimestamp;
  final String? errorMessage;

  const SmsSyncReport({
    required this.permissionGranted,
    required this.daysBack,
    required this.scannedMessages,
    required this.matchedFinancialSms,
    required this.newEventsAdded,
    required this.duplicatesMerged,
    required this.ignored,
    this.oldestTimestamp,
    this.newestTimestamp,
    this.errorMessage,
  });
}

class FinancialOverview {
  final double todayBurn;
  final double weekBurn;
  final double monthBurn;
  final double totalInvestedMonth;
  final double totalCashBalance;

  const FinancialOverview({
    required this.todayBurn,
    required this.weekBurn,
    required this.monthBurn,
    required this.totalInvestedMonth,
    required this.totalCashBalance,
  });
}

class MonthlyFinancialSummary {
  final int year;
  final int month;
  final double totalInflow;
  final double totalOutflow; // Strictly actual consumption spending
  final double totalCapitalAllocation; // Strictly investments
  final double totalTransfers; // Strictly inter-account movements
  final int transactionCount;
  final Map<String, double> categoryBreakdown;
  final List<FinancialEvent> events;
  final bool hasData;

  const MonthlyFinancialSummary({
    required this.year,
    required this.month,
    required this.totalInflow,
    required this.totalOutflow,
    required this.totalCapitalAllocation,
    required this.totalTransfers,
    required this.transactionCount,
    required this.categoryBreakdown,
    required this.events,
    required this.hasData,
  });

  double get netCashFlow => sumMoney([totalInflow, -totalOutflow, -totalCapitalAllocation]);

  static MonthlyFinancialSummary empty(int year, int month) {
    return MonthlyFinancialSummary(
      year: year,
      month: month,
      totalInflow: 0.0,
      totalOutflow: 0.0,
      totalCapitalAllocation: 0.0,
      totalTransfers: 0.0,
      transactionCount: 0,
      categoryBreakdown: const {},
      events: const [],
      hasData: false,
    );
  }
}

class FinancialLedgerService {
  final Isar isar;
  late final PaymentResolutionEngine resolutionEngine;

  FinancialLedgerService(this.isar) {
    resolutionEngine = PaymentResolutionEngine(isar);
  }

  Future<void> seedDefaultAccountsIfEmpty() async {
    final count = await isar.accounts.count();
    if (count == 0) {
      await isar.writeTxn(() async {
        await isar.accounts.put(
          Account()
            ..name = 'Primary Bank (Savings)'
            ..type = AccountType.bankSavings
            ..currentBalance = 0.0
            ..institution = 'Bank',
        );
        await isar.accounts.put(
          Account()
            ..name = 'Cash / Physical Wallet'
            ..type = AccountType.cash
            ..currentBalance = 0.0
            ..institution = 'Cash',
        );
        await isar.accounts.put(
          Account()
            ..name = 'UPI Lite Wallet'
            ..type = AccountType.upiLite
            ..currentBalance = 0.0
            ..institution = 'UPI Lite',
        );
        await isar.accounts.put(
          Account()
            ..name = 'Investment Broker / Folio'
            ..type = AccountType.investmentBroker
            ..currentBalance = 0.0
            ..institution = 'Broker',
        );
      });
    }
  }

  Future<FinancialEvent> logTransaction({
    required double amount,
    required FinancialEventType type,
    String category = 'General',
    String merchantOrEntity = '',
    int? sourceAccountId,
    int? destinationAccountId,
    String notes = '',
    DateTime? timestamp,
    double? foreignAmount,
    String? foreignCurrency,
  }) async {
    amount = roundMoney(amount);
    final event = FinancialEvent()
      ..amount = amount
      ..type = type
      ..category = category
      ..merchantOrEntity = merchantOrEntity
      ..sourceAccountId = sourceAccountId
      ..destinationAccountId = destinationAccountId
      ..notes = notes
      ..timestamp = timestamp ?? DateTime.now()
      ..foreignAmount = foreignAmount
      ..foreignCurrency = foreignCurrency
      ..source = 'manual'
      ..confidence = 'observed';

    await isar.writeTxn(() async {
      await isar.financialEvents.put(event);

      // Adjust account balance if account ID provided
      if (sourceAccountId != null) {
        final source = await isar.accounts.get(sourceAccountId);
        if (source != null) {
          if (type == FinancialEventType.outflow ||
              type == FinancialEventType.transfer ||
              type == FinancialEventType.investment) {
            source.currentBalance = subtractMoney(source.currentBalance, amount);
          } else if (type == FinancialEventType.inflow) {
            source.currentBalance = addMoney(source.currentBalance, amount);
          }
          await isar.accounts.put(source);
        }
      }

      if (destinationAccountId != null &&
          (type == FinancialEventType.transfer || type == FinancialEventType.investment)) {
        final dest = await isar.accounts.get(destinationAccountId);
        if (dest != null) {
          dest.currentBalance = addMoney(dest.currentBalance, amount);
          await isar.accounts.put(dest);
        }
      }
      await AccountBalanceService.refresh(isar);
    });

    return event;
  }

  /// Updates an existing financial event and reconciles affected account balances.
  Future<void> updateTransaction({
    required int eventId,
    double? amount,
    FinancialEventType? type,
    String? category,
    String? merchantOrEntity,
    int? sourceAccountId,
    String? notes,
    DateTime? timestamp,
    double? Function()? foreignAmount,
    String? foreignCurrency,
  }) async {
    final event = await isar.financialEvents.get(eventId);
    if (event == null) return;
    final retagged = category != null && category != event.category;

    await isar.writeTxn(() async {
      // 1. Revert previous account balance adjustments if amount or type or account changed
      final prevAmount = event.amount;
      final prevType = event.type;
      final prevSourceId = event.sourceAccountId;

      final newAmount = amount == null ? prevAmount : roundMoney(amount);
      final newType = type ?? prevType;
      final newSourceId = sourceAccountId ?? prevSourceId;

      if (prevSourceId != null) {
        final prevAccount = await isar.accounts.get(prevSourceId);
        if (prevAccount != null) {
          if (prevType == FinancialEventType.outflow ||
              prevType == FinancialEventType.transfer ||
              prevType == FinancialEventType.investment) {
            prevAccount.currentBalance = addMoney(prevAccount.currentBalance, prevAmount);
          } else if (prevType == FinancialEventType.inflow) {
            prevAccount.currentBalance = subtractMoney(prevAccount.currentBalance, prevAmount);
          }
          await isar.accounts.put(prevAccount);
        }
      }

      // 2. Apply new account balance adjustments
      if (newSourceId != null) {
        final newAccount = await isar.accounts.get(newSourceId);
        if (newAccount != null) {
          if (newType == FinancialEventType.outflow ||
              newType == FinancialEventType.transfer ||
              newType == FinancialEventType.investment) {
            newAccount.currentBalance = subtractMoney(newAccount.currentBalance, newAmount);
          } else if (newType == FinancialEventType.inflow) {
            newAccount.currentBalance = addMoney(newAccount.currentBalance, newAmount);
          }
          await isar.accounts.put(newAccount);
        }
      }

      // The receiving side of a transfer follows too
      bool lands(FinancialEventType t) => t == FinancialEventType.transfer || t == FinancialEventType.investment;
      final dest = event.destinationAccountId == null ? null : await isar.accounts.get(event.destinationAccountId!);
      if (dest != null) {
        if (lands(prevType)) dest.currentBalance = subtractMoney(dest.currentBalance, prevAmount);
        if (lands(newType)) dest.currentBalance = addMoney(dest.currentBalance, newAmount);
        await isar.accounts.put(dest);
      }

      // 3. Update the event fields
      if (amount != null) event.amount = newAmount;
      if (type != null) event.type = type;
      if (newType != prevType && newType != FinancialEventType.transfer) event.isSelfTransfer = false;
      if (category != null) event.category = category;
      if (retagged) event.needsReview = false;
      if (merchantOrEntity != null && merchantOrEntity != event.merchantOrEntity) {
        event.merchantOrEntity = merchantOrEntity;
        event.payeeEdited = merchantOrEntity.isNotEmpty;
      }
      if (sourceAccountId != null) event.sourceAccountId = sourceAccountId;
      if (notes != null) event.notes = notes;
      if (timestamp != null) event.timestamp = timestamp;
      if (foreignAmount != null) {
        event
          ..foreignAmount = foreignAmount()
          ..foreignCurrency = event.foreignAmount == null ? null : foreignCurrency;
      }

      await isar.financialEvents.put(event);
      await AccountBalanceService.refresh(isar);
    });
    if (retagged && event.type == FinancialEventType.outflow) {
      await CategoryService(isar).tag(event.id, category);
    }
  }

  /// Deletes a financial event and safely reverts any account balance adjustments.
  Future<void> deleteTransaction(int eventId) async {
    final event = await isar.financialEvents.get(eventId);
    if (event == null) return;

    await isar.writeTxn(() async {
      // Revert source account balance
      if (event.sourceAccountId != null) {
        final account = await isar.accounts.get(event.sourceAccountId!);
        if (account != null) {
          if (event.type == FinancialEventType.outflow ||
              event.type == FinancialEventType.transfer ||
              event.type == FinancialEventType.investment) {
            account.currentBalance = addMoney(account.currentBalance, event.amount);
          } else if (event.type == FinancialEventType.inflow) {
            account.currentBalance = subtractMoney(account.currentBalance, event.amount);
          }
          await isar.accounts.put(account);
        }
      }

      // Revert destination account balance if transfer/investment
      if (event.destinationAccountId != null &&
          (event.type == FinancialEventType.transfer || event.type == FinancialEventType.investment)) {
        final dest = await isar.accounts.get(event.destinationAccountId!);
        if (dest != null) {
          dest.currentBalance = subtractMoney(dest.currentBalance, event.amount);
          await isar.accounts.put(dest);
        }
      }

      // Delete the event
      await isar.financialEvents.delete(eventId);
      await AccountBalanceService.refresh(isar);
    });
  }

  /// Deterministic Monthly Aggregation strictly separating consumption spending,
  /// capital allocations (investments), inter-account transfers, and inflows.
  Future<MonthlyFinancialSummary> getMonthlySummary(int year, int month) async {
    final start = MoneyMonth.start(DateTime(year, month));
    final end = MoneyMonth.end(DateTime(year, month));

    final allEvents = await isar.financialEvents
        .where()
        .sortByTimestampDesc()
        .findAll();

    final monthEvents = allEvents.where((e) {
      return !e.timestamp.isBefore(start) && e.timestamp.isBefore(end);
    }).toList();

    if (monthEvents.isEmpty) {
      return MonthlyFinancialSummary.empty(year, month);
    }

    double totalInflow = 0.0;
    double totalOutflow = 0.0;
    double totalCapitalAllocation = 0.0;
    double totalTransfers = 0.0;
    final categoryMap = <String, double>{};

    for (final e in monthEvents) {
      if (e.isSelfTransfer) {
        totalTransfers = addMoney(totalTransfers, e.amount);
        continue;
      }
      switch (e.type) {
        case FinancialEventType.outflow:
          totalOutflow = addMoney(totalOutflow, e.amount);
          final cat = e.category.isNotEmpty ? e.category : 'General';
          categoryMap[cat] = addMoney(categoryMap[cat] ?? 0, e.amount);
          break;
        case FinancialEventType.inflow:
          totalInflow = addMoney(totalInflow, e.amount);
          break;
        case FinancialEventType.investment:
          totalCapitalAllocation = addMoney(totalCapitalAllocation, e.amount);
          break;
        case FinancialEventType.transfer:
          totalTransfers = addMoney(totalTransfers, e.amount);
          break;
      }
    }

    return MonthlyFinancialSummary(
      year: year,
      month: month,
      totalInflow: totalInflow,
      totalOutflow: totalOutflow,
      totalCapitalAllocation: totalCapitalAllocation,
      totalTransfers: totalTransfers,
      transactionCount: monthEvents.length,
      categoryBreakdown: categoryMap,
      events: monthEvents,
      hasData: true,
    );
  }

  /// Returns list of distinct calendar months that contain financial events,
  /// sorted chronologically descending. Always includes current month.
  Future<List<DateTime>> getAvailableMonths() async {
    final currentMonth = MoneyMonth.of(DateTime.now());

    final events = await isar.financialEvents.where().sortByTimestampDesc().findAll();
    final set = <String, DateTime>{};
    set['${currentMonth.year}-${currentMonth.month}'] = currentMonth;

    for (final e in events) {
      final month = MoneyMonth.of(e.timestamp);
      set['${month.year}-${month.month}'] = month;
    }

    final list = set.values.toList();
    list.sort((a, b) => b.compareTo(a));
    return list;
  }

  /// Running overview for today/week/month (backward compatible with TodayPage)
  Future<FinancialOverview> getOverview() async {
    final now = DateTime.now();
    final todayStart = DateTime(now.year, now.month, now.day);
    final weekStart = DateTime(now.year, now.month, now.day).subtract(Duration(days: now.weekday - 1));
    final monthStart = DateTime(now.year, now.month, 1);

    final allEvents = await isar.financialEvents.where().findAll();

    double todayBurn = 0.0;
    double weekBurn = 0.0;
    double monthBurn = 0.0;
    double monthInvested = 0.0;

    for (final e in allEvents) {
      if (e.isSelfTransfer) continue;
      if (e.type == FinancialEventType.outflow) {
        if (!e.timestamp.isBefore(todayStart)) {
          todayBurn = addMoney(todayBurn, e.amount);
        }
        if (!e.timestamp.isBefore(weekStart)) {
          weekBurn = addMoney(weekBurn, e.amount);
        }
        if (!e.timestamp.isBefore(monthStart)) {
          monthBurn = addMoney(monthBurn, e.amount);
        }
      } else if (e.type == FinancialEventType.investment) {
        if (!e.timestamp.isBefore(monthStart)) {
          monthInvested = addMoney(monthInvested, e.amount);
        }
      }
    }

    final accounts = await isar.accounts.where().findAll();
    double totalCash = 0.0;
    for (final a in accounts) {
      if (a.type == AccountType.bankSavings ||
          a.type == AccountType.cash ||
          a.type == AccountType.upiLite) {
        totalCash = addMoney(totalCash, a.currentBalance);
      }
    }

    return FinancialOverview(
      todayBurn: todayBurn,
      weekBurn: weekBurn,
      monthBurn: monthBurn,
      totalInvestedMonth: monthInvested,
      totalCashBalance: totalCash,
    );
  }

  Future<List<FinancialEvent>> getRecentEvents({int limit = 30}) async {
    return await isar.financialEvents.where().sortByTimestampDesc().limit(limit).findAll();
  }

  Future<List<Account>> getAccounts() async {
    await seedDefaultAccountsIfEmpty();
    final all = await isar.accounts.where().findAll();
    int place(Account a) => a.position ?? 1 << 30;
    return all..sort((a, b) => place(a) != place(b) ? place(a).compareTo(place(b)) : a.id.compareTo(b.id));
  }

  Future<void> reorderAccounts(List<int> ids) async {
    await isar.writeTxn(() async {
      for (final (i, id) in ids.indexed) {
        final account = await isar.accounts.get(id);
        if (account != null) await isar.accounts.put(account..position = i);
      }
    });
  }

  /// Removes an account. Its payments stay, without an account.
  Future<void> deleteAccount(int id) async {
    await isar.writeTxn(() async {
      final events = await isar.financialEvents.filter().sourceAccountIdEqualTo(id).or().destinationAccountIdEqualTo(id).findAll();
      for (final e in events) {
        if (e.sourceAccountId == id) e.sourceAccountId = null;
        if (e.destinationAccountId == id) e.destinationAccountId = null;
      }
      await isar.financialEvents.putAll(events);
      final plans = await isar.plannedPayments.filter().accountIdEqualTo(id).findAll();
      await isar.plannedPayments.putAll([for (final p in plans) p..accountId = null]);
      await isar.accounts.delete(id);
    });
  }

  /// Pure computation helper for pocket cash reconciliation.
  static CashReconciliationDelta computeCashReconciliationDelta(
    double recordedBalance,
    double actualBalance,
  ) {
    final delta = subtractMoney(actualBalance, recordedBalance);
    return CashReconciliationDelta(
      delta: delta,
      eventType: delta < 0 ? FinancialEventType.outflow : FinancialEventType.inflow,
      absoluteAdjustment: delta.abs(),
    );
  }

  /// Returns the single physical Cash Wallet account, creating it if missing.
  Future<Account> getOrCreateCashWallet() async {
    await seedDefaultAccountsIfEmpty();
    final existing = await isar.accounts
        .filter()
        .typeEqualTo(AccountType.cash)
        .findFirst();
    if (existing != null) return existing;

    final created = Account()
      ..name = 'Cash / Physical Wallet'
      ..type = AccountType.cash
      ..currentBalance = 0.0
      ..institution = 'Cash'
      ..lastReconciled = DateTime.now();
    await isar.writeTxn(() async {
      await isar.accounts.put(created);
    });
    return created;
  }

  /// 2-tap Quick Cash Flow outflow deducting directly from the physical cash wallet.
  Future<FinancialEvent> logQuickCashSpend({
    required double amount,
    required String tagId,
    required String emoji,
    String note = '',
  }) async {
    final wallet = await getOrCreateCashWallet();
    final cleanNote = note.trim();
    final event = FinancialEvent()
      ..amount = amount
      ..type = FinancialEventType.outflow
      ..category = tagId
      ..emoji = emoji
      ..merchantOrEntity = cleanNote.isNotEmpty ? cleanNote : '$emoji $tagId (Cash)'
      ..vpaOrMerchant = cleanNote.isNotEmpty ? cleanNote : tagId
      ..sourceAccountId = wallet.id
      ..notes = cleanNote
      ..timestamp = DateTime.now()
      ..source = 'cash'
      ..confidence = 'observed'
      ..needsReview = false
      ..isSelfTransfer = false;

    await isar.writeTxn(() async {
      await isar.financialEvents.put(event);
      wallet.currentBalance = subtractMoney(wallet.currentBalance, amount);
      wallet.lastReconciled = DateTime.now();
      await isar.accounts.put(wallet);
    });

    return event;
  }

  /// One-step pocket cash reconciliation adjusting cash wallet to actual counted balance.
  Future<FinancialEvent?> reconcileCashBalance({
    required double actualBalance,
    String note = 'Pocket cash reconciliation',
  }) async {
    final wallet = await getOrCreateCashWallet();
    final recorded = wallet.currentBalance;
    final result = computeCashReconciliationDelta(recorded, actualBalance);
    final now = DateTime.now();

    if (result.isBalanced) {
      await isar.writeTxn(() async {
        wallet.currentBalance = actualBalance;
        wallet.lastReconciled = now;
        await isar.accounts.put(wallet);
      });
      return null;
    }

    final event = FinancialEvent()
      ..amount = result.absoluteAdjustment
      ..type = result.eventType
      ..category = result.delta < 0 ? 'Cash Adjustment' : 'Cash In'
      ..emoji = '🪙'
      ..merchantOrEntity = 'Pocket Cash Reconciliation'
      ..vpaOrMerchant = 'cash_reconcile'
      ..sourceAccountId = wallet.id
      ..notes =
          '$note (₹${recorded.toStringAsFixed(0)} → ₹${actualBalance.toStringAsFixed(0)})'
      ..timestamp = now
      ..source = 'cash'
      ..confidence = 'observed'
      ..needsReview = false
      ..isSelfTransfer = false;

    await isar.writeTxn(() async {
      await isar.financialEvents.put(event);
      wallet.currentBalance = actualBalance;
      wallet.lastReconciled = now;
      await isar.accounts.put(wallet);
    });

    return event;
  }

  /// Returns the virtual UPI Lite Wallet account, creating it if missing.
  Future<Account> getOrCreateUpiLiteWallet() async {
    await seedDefaultAccountsIfEmpty();
    final existing = await isar.accounts
        .filter()
        .typeEqualTo(AccountType.upiLite)
        .findFirst();
    if (existing != null) return existing;

    final created = Account()
      ..name = 'UPI Lite Wallet'
      ..type = AccountType.upiLite
      ..currentBalance = 0.0
      ..institution = 'UPI Lite'
      ..lastReconciled = DateTime.now();
    await isar.writeTxn(() async {
      await isar.accounts.put(created);
    });
    return created;
  }

  /// One-step UPI Lite wallet reconciliation so uncaptured small-ticket spends do not disappear.
  Future<FinancialEvent?> reconcileUpiLiteBalance({
    required double actualBalance,
    String note = 'UPI Lite balance reconciliation',
  }) async {
    final wallet = await getOrCreateUpiLiteWallet();
    final recorded = wallet.currentBalance;
    final result = computeCashReconciliationDelta(recorded, actualBalance);
    final now = DateTime.now();

    if (result.isBalanced) {
      await isar.writeTxn(() async {
        wallet.currentBalance = actualBalance;
        wallet.lastReconciled = now;
        await isar.accounts.put(wallet);
      });
      return null;
    }

    final event = FinancialEvent()
      ..amount = result.absoluteAdjustment
      ..type = result.eventType
      ..category = result.delta < 0 ? 'UPI Lite Adjustment' : 'UPI Lite Top-Up'
      ..emoji = '⚡'
      ..merchantOrEntity = 'UPI Lite Reconciliation'
      ..vpaOrMerchant = 'upilite_reconcile'
      ..sourceAccountId = wallet.id
      ..notes =
          '$note (₹${recorded.toStringAsFixed(0)} → ₹${actualBalance.toStringAsFixed(0)})'
      ..timestamp = now
      ..source = 'UPI_LITE'
      ..confidence = 'observed'
      ..needsReview = false
      ..isSelfTransfer = false;

    await isar.writeTxn(() async {
      await isar.financialEvents.put(event);
      wallet.currentBalance = actualBalance;
      wallet.lastReconciled = now;
      await isar.accounts.put(wallet);
    });

    return event;
  }

  /// Unknown transactions flagged during Stage-3 ingestion awaiting user emoji/tag confirmation.
  Future<List<FinancialEvent>> getNeedsReviewEvents({int limit = 20}) async {
    return await isar.financialEvents
        .filter()
        .needsReviewEqualTo(true)
        .sortByTimestampDesc()
        .limit(limit)
        .findAll();
  }

  /// Creates or updates an own account (used for self-transfer detection & balances).
  Future<Account> saveOwnAccount({
    int? id,
    required String name,
    required AccountType type,
    required String institution,
    String? accountLast4,
    String? vpa,
    double? currentBalance,
    int? colorValue,
    bool? excluded,
  }) async {
    final existing = id != null ? await isar.accounts.get(id) : null;
    final acc = existing ?? Account();
    final cleanLast4 = accountLast4?.trim() ?? '';
    final cleanVpa = vpa?.trim().toLowerCase() ?? '';

    acc.colorValue = colorValue ?? acc.colorValue;
    acc.excluded = excluded ?? acc.excluded;
    acc.name = name.trim();
    acc.type = type;
    acc.institution = institution.trim();
    acc.accountLast4 = cleanLast4.isEmpty ? null : cleanLast4;
    acc.vpa = cleanVpa.isEmpty ? null : cleanVpa;
    if (currentBalance != null && (existing == null || currentBalance != existing.currentBalance)) {
      acc
        ..currentBalance = currentBalance
        ..statedBalance = currentBalance
        ..statedBalanceAt = DateTime.now();
    }

    await isar.writeTxn(() async {
      await isar.accounts.put(acc);
      await AccountBalanceService.linkEarlierPayments(isar, acc);
      await AccountBalanceService.refresh(isar);
    });
    return (await isar.accounts.get(acc.id))!;
  }

  Future<bool> hasAnyTransactions() async {
    final count = await isar.financialEvents.count();
    return count > 0;
  }

  // --- Ingestion Pipelines ---

  Future<IngestionResult> ingestCsv(String csvContent) async {
    final adapter = CsvPaymentAdapter(
      csvContent: csvContent,
      resolutionEngine: resolutionEngine,
    );
    return await adapter.ingest();
  }

  Future<IngestionResult> syncAndroidNotifications({
    bool suppressReviewNotifications = false,
  }) async {
    final adapter = AndroidNotificationAdapter(
      resolutionEngine: resolutionEngine,
    );
    final result = await adapter.ingest(suppressReviewNotifications: suppressReviewNotifications);
    // Names are a nicety; never let them get in the way of recording a payment.
    await ContactService(isar).sync().catchError((_) => 0);
    await MoneyPlanService(isar, this).matchPayments().catchError((_) => 0);
    return result;
  }

  /// Scrapes local Android SMS inbox across [daysBack] days (default 180 = 6 months),
  /// runs parser + 2-tier deduplication + 3-stage auto-tagger, and suppresses notification
  /// floods so older unknown items land quietly in the in-app NEEDS TAG queue.
  Future<SmsSyncReport> syncMobileSmsHistory({int daysBack = 180}) async {
    final scan = await AndroidNotificationAdapter.scanSmsInbox(daysBack: daysBack);
    if (!scan.permissionGranted) {
      return SmsSyncReport(
        permissionGranted: false,
        daysBack: daysBack,
        scannedMessages: 0,
        matchedFinancialSms: 0,
        newEventsAdded: 0,
        duplicatesMerged: 0,
        ignored: 0,
      );
    }

    final ingestion = await syncAndroidNotifications(suppressReviewNotifications: true);
    return SmsSyncReport(
      permissionGranted: true,
      daysBack: scan.daysBack,
      scannedMessages: scan.scanned,
      matchedFinancialSms: scan.matched,
      newEventsAdded: ingestion.resolvedEventsCreated,
      duplicatesMerged: ingestion.duplicatesSkipped,
      ignored: ingestion.ignoredOrFailed,
      oldestTimestamp: scan.oldestTimestamp,
      newestTimestamp: scan.newestTimestamp,
      errorMessage: scan.errorMessage,
    );
  }

  /// Raise when the reader improves, so messages it skipped before get another look.
  static const _readerVersion = 5;
  static const _readerVersionKey = 'kairo_sms_reader_version';

  /// Catches up on bank SMS since the last look: six months the first time, then only what's new.
  Future<void> syncNewSms() async {
    final status = await AndroidNotificationAdapter.getDiagnostics();
    if (!status.isSmsGranted) {
      await syncAndroidNotifications();
      return;
    }
    final prefs = await SharedPreferences.getInstance();
    final last = prefs.getInt(_readerVersionKey) == _readerVersion ? status.lastSmsSyncTime : null;
    if (last == null) await rereadSaved();
    final days = last == null ? 180 : DateTime.now().difference(last).inDays + 1;
    final report = await syncMobileSmsHistory(daysBack: days);
    if (report.permissionGranted && report.errorMessage == null) await prefs.setInt(_readerVersionKey, _readerVersion);
  }

  /// Reads saved bank SMS again with today's reader and repairs payments it now reads differently.
  /// Payments the user deleted stay deleted, and names, tags and types they chose are kept.
  Future<int> rereadSaved() async {
    final formats = await MessageFormatService(isar).formats();
    final parser = PaymentNotificationParser();
    final again = <RawFinancialTransaction>[];
    final before = <String, FinancialEvent>{};
    var repaired = 0;
    final raws = await isar.rawFinancialTransactions.filter().sourceEqualTo('SMS').sortByTimestamp().findAll();
    for (final raw in raws) {
      final event = raw.resolvedFinancialEventId == null ? null : await isar.financialEvents.get(raw.resolvedFinancialEventId!);
      if (event == null) continue;
      final parsed = AndroidNotificationAdapter.readMessage(parser, formats, raw.rawTitle, raw.rawBody, raw.timestamp).parsed;
      if (parsed == null && PaymentNotificationParser.isForeign(raw.rawBody) && event.amount == raw.amount && event.rawHash == raw.rawHash) {
        // An older reader took the card's limit for the amount.
        await deleteTransaction(event.id);
        await isar.writeTxn(() => isar.rawFinancialTransactions.delete(raw.id));
        repaired++;
        continue;
      }
      if (parsed == null || parsed.status == ParsedPaymentStatus.failed || parsed.amount <= 0) continue;
      final fresh = AndroidNotificationAdapter.rawFrom(parsed, 'SMS', raw.rawTitle, raw.rawBody, raw.timestamp)
        ..rawPayload = raw.rawPayload;

      if (event.rawHash != raw.rawHash) {
        // Folded into another payment. Have the current rules decide whether that was right.
        await isar.writeTxn(() => isar.rawFinancialTransactions.delete(raw.id));
        again.add(fresh);
        continue;
      }

      final readAs = raw.direction == 'CREDIT' ? FinancialEventType.inflow : FinancialEventType.outflow;
      final wrongWay = fresh.direction != raw.direction &&
          (event.type == readAs || event.type == FinancialEventType.investment || event.type == FinancialEventType.transfer);
      final notATransfer = raw.direction == 'CREDIT' && event.isSelfTransfer && event.destinationAccountId == null;
      final cardBill = event.type == FinancialEventType.inflow && PaymentResolutionEngine.isCardPaymentReceived(fresh);
      if (wrongWay || notATransfer || cardBill || (fresh.amount != raw.amount && event.amount == raw.amount)) {
        await deleteTransaction(event.id);
        await isar.writeTxn(() => isar.rawFinancialTransactions.delete(raw.id));
        again.add(fresh);
        before[fresh.rawHash] = event;
        repaired++;
        continue;
      }

      final renamed = fresh.rawMerchant != raw.rawMerchant && !event.payeeEdited && !event.isSelfTransfer && !raw.isAtmWithdrawal;
      if (!renamed && fresh.referenceNumber == raw.referenceNumber && fresh.utrRrn == raw.utrRrn && fresh.vpa == raw.vpa) continue;
      event
        ..referenceNumber = fresh.referenceNumber ?? fresh.utrRrn
        ..utrRrn = fresh.utrRrn;
      if (renamed) {
        event
          ..merchantOrEntity = fresh.rawMerchant
          ..vpaOrMerchant = fresh.vpa.isNotEmpty ? fresh.vpa : fresh.rawMerchant;
      }
      raw
        ..referenceNumber = fresh.referenceNumber
        ..utrRrn = fresh.utrRrn
        ..rawMerchant = fresh.rawMerchant
        ..vpa = fresh.vpa;
      await isar.writeTxn(() async {
        await isar.financialEvents.put(event);
        await isar.rawFinancialTransactions.put(raw);
      });
      repaired++;
    }
    await resolutionEngine.resolveBatch(again, sourceName: 'SMS');
    for (final MapEntry(key: hash, value: old) in before.entries) {
      final fresh = await isar.financialEvents.filter().rawHashEqualTo(hash).findFirst();
      if (fresh == null) continue;
      if (old.payeeEdited) {
        fresh
          ..merchantOrEntity = old.merchantOrEntity
          ..payeeEdited = true;
      }
      if (fresh.type == old.type && !old.needsReview) {
        fresh
          ..category = old.category
          ..needsReview = false;
      }
      await isar.writeTxn(() => isar.financialEvents.put(fresh));
    }
    return repaired;
  }

  /// Learns how to read a kind of message, then reads every waiting one like it.
  /// Returns how many messages that settled.
  Future<int> teach(String title, String body, MessageLesson lesson) async {
    final messages = MessageFormatService(isar);
    await isar.writeTxn(() => isar.messageFormats.put(MessageFormatService.learn(title, body, lesson)));
    final formats = await messages.formats();
    final parser = PaymentNotificationParser();
    final settled = <Id>[];
    final raws = <RawFinancialTransaction>[];
    for (final m in await messages.unread()) {
      final reading = AndroidNotificationAdapter.readMessage(parser, formats, m.title, m.body, m.timestamp);
      if (reading.askUser) continue;
      settled.add(m.id);
      final parsed = reading.parsed;
      if (parsed != null) raws.add(AndroidNotificationAdapter.rawFrom(parsed, 'SMS', m.title, m.body, m.timestamp));
    }
    await resolutionEngine.resolveBatch(raws, sourceName: 'SMS');
    await isar.writeTxn(() => isar.unreadMessages.deleteAll(settled));
    await ContactService(isar).sync().catchError((_) => 0);
    await MoneyPlanService(isar, this).matchPayments().catchError((_) => 0);
    return settled.length;
  }

  /// Finishes with a card payment in another currency: [event] is what the user entered for it, or null for "not a payment".
  /// The message is kept, so reading the inbox again doesn't bring it back.
  Future<void> settleForeign(UnreadMessage m, {FinancialEvent? event}) async {
    final hash = PaymentNotificationParser.computeRawHash(
        packageName: 'sms:${m.title}', title: m.title, body: m.body, timestamp: m.timestamp);
    await isar.writeTxn(() async {
      await isar.rawFinancialTransactions.put(RawFinancialTransaction()
        ..source = 'SMS'
        ..rawTitle = m.title
        ..rawBody = m.body
        ..timestamp = m.timestamp
        ..amount = event?.amount ?? 0
        ..rawHash = hash
        ..ingestedAt = DateTime.now()
        ..isResolved = event != null
        ..resolvedFinancialEventId = event?.id);
      if (event != null) await isar.financialEvents.put(event..rawHash = hash);
      await isar.unreadMessages.delete(m.id);
    });
  }

  /// The original SMS behind a payment, if it came from one.
  Future<RawFinancialTransaction?> messageBehind(int eventId) =>
      isar.rawFinancialTransactions.filter().sourceEqualTo('SMS').resolvedFinancialEventIdEqualTo(eventId).findFirst();

  /// Reads a payment's message again the way the user explains it. The user's tag is kept.
  Future<void> correctReading(int eventId, MessageLesson lesson) async {
    final raw = await messageBehind(eventId);
    final old = await isar.financialEvents.get(eventId);
    if (raw == null || old == null) return;
    await deleteTransaction(eventId);
    await isar.writeTxn(() => isar.rawFinancialTransactions.delete(raw.id));
    await MessageFormatService(isar).saveUnread([MessageFormatService.unreadFrom(raw.rawTitle, raw.rawBody, raw.timestamp)]);
    await teach(raw.rawTitle, raw.rawBody, lesson);
    if (lesson.ignore || old.needsReview) return;
    final fresh = await isar.financialEvents.filter().rawHashEqualTo(raw.rawHash).findFirst();
    if (fresh != null && fresh.type == old.type) {
      await isar.writeTxn(() => isar.financialEvents.put(fresh
        ..category = old.category
        ..needsReview = false));
    }
  }

  /// Computes multi-month trends, daily spend rhythm, merchant ranking, and ratios.
  Future<FinanceAnalyticsSnapshot> getAnalyticsSnapshot({
    required DateTime anchorMonth,
    int monthsCount = 6,
  }) async {
    final events = await isar.financialEvents.where().sortByTimestampDesc().findAll();
    return FinanceAnalyticsService.compute(
      events,
      anchorMonth: anchorMonth,
      monthsCount: monthsCount,
    );
  }

  Future<IngestionResult> migrateKairoNodeIfPresent() async {
    final migrator = KairoNodeMigrator(resolutionEngine);
    return await migrator.ingest();
  }
}

final financialLedgerServiceProvider = Provider<FinancialLedgerService>((ref) {
  return FinancialLedgerService(isar);
});

final financialOverviewProvider = FutureProvider<FinancialOverview>((ref) async {
  ref.watch(currentDayProvider);
  final service = ref.watch(financialLedgerServiceProvider);
  return await service.getOverview();
});

final recentFinancialEventsProvider = FutureProvider<List<FinancialEvent>>((ref) async {
  final service = ref.watch(financialLedgerServiceProvider);
  return await service.getRecentEvents();
});

final selectedMonthProvider = StateProvider<DateTime>((ref) {
  return MoneyMonth.of(DateTime.now());
});

final monthlySummaryProvider = FutureProvider.family<MonthlyFinancialSummary, DateTime>((ref, month) async {
  final service = ref.watch(financialLedgerServiceProvider);
  return await service.getMonthlySummary(month.year, month.month);
});

final availableMonthsProvider = FutureProvider<List<DateTime>>((ref) async {
  final service = ref.watch(financialLedgerServiceProvider);
  return await service.getAvailableMonths();
});

final accountsProvider = FutureProvider<List<Account>>((ref) async {
  final service = ref.watch(financialLedgerServiceProvider);
  return await service.getAccounts();
});

final cashWalletProvider = FutureProvider<Account>((ref) async {
  final service = ref.watch(financialLedgerServiceProvider);
  return await service.getOrCreateCashWallet();
});

final upiLiteWalletProvider = FutureProvider<Account>((ref) async {
  final service = ref.watch(financialLedgerServiceProvider);
  return await service.getOrCreateUpiLiteWallet();
});

final needsReviewEventsProvider = FutureProvider<List<FinancialEvent>>((ref) async {
  final service = ref.watch(financialLedgerServiceProvider);
  return await service.getNeedsReviewEvents();
});

final vpaRulesProvider = FutureProvider<List<VpaRule>>((ref) async {
  return await isar.vpaRules.where().sortByHitCountDesc().findAll();
});

final analyticsWindowMonthsProvider = StateProvider<int>((ref) => 6);

final financeAnalyticsProvider = FutureProvider<FinanceAnalyticsSnapshot>((ref) async {
  final service = ref.watch(financialLedgerServiceProvider);
  final selectedMonth = ref.watch(selectedMonthProvider);
  final monthsCount = ref.watch(analyticsWindowMonthsProvider);
  return await service.getAnalyticsSnapshot(
    anchorMonth: selectedMonth,
    monthsCount: monthsCount,
  );
});
