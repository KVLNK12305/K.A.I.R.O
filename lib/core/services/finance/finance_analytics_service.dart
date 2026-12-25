import 'paise.dart';
import '../../models/financial_event.dart';
import 'contact_service.dart';
import 'money_settings.dart';

class MonthlyTrendPoint {
  final DateTime month;
  final double outflow;
  final double inflow;
  final double invested;
  final double transfers;
  final int transactionCount;
  final bool hasData;

  const MonthlyTrendPoint({
    required this.month,
    required this.outflow,
    required this.inflow,
    required this.invested,
    required this.transfers,
    required this.transactionCount,
    required this.hasData,
  });

  double get netSavings => subtractMoney(inflow, outflow);
}

class DailySpendPoint {
  final int day;
  final double amount;
  final double cumulativeAmount;

  const DailySpendPoint({
    required this.day,
    required this.amount,
    required this.cumulativeAmount,
  });
}

class MerchantSpendSummary {
  final String merchant;
  final String emoji;
  final String category;
  final double totalSpend;
  final int txnCount;
  final double sharePercent;

  const MerchantSpendSummary({
    required this.merchant,
    required this.emoji,
    required this.category,
    required this.totalSpend,
    required this.txnCount,
    required this.sharePercent,
  });
}

class CategoryShare {
  final String category;
  final double amount;
  final double sharePercent;

  const CategoryShare({
    required this.category,
    required this.amount,
    required this.sharePercent,
  });
}

class ChannelSpendSummary {
  final String channel;
  final double amount;
  final int txnCount;
  final double sharePercent;

  const ChannelSpendSummary({
    required this.channel,
    required this.amount,
    required this.txnCount,
    required this.sharePercent,
  });
}

class FinanceAnalyticsSnapshot {
  final DateTime anchorMonth;
  final int monthsCount;
  final bool hasAnyData;
  final List<MonthlyTrendPoint> monthlyTrend;
  final List<DailySpendPoint> dailySpendSeries;
  final List<MerchantSpendSummary> topMerchants;
  final List<CategoryShare> topCategories;
  final List<ChannelSpendSummary> channelBreakdown;
  final double windowTotalOutflow;
  final double windowTotalInflow;
  final double windowTotalInvested;
  final double averageMonthlyBurn;
  final double dailyRunRate;
  final double? savingsRatePercent;
  final double? momBurnDeltaPercent;
  final int? peakSpendDay;
  final double peakSpendAmount;
  final int selfTransfersExcludedCount;

  const FinanceAnalyticsSnapshot({
    required this.anchorMonth,
    required this.monthsCount,
    required this.hasAnyData,
    required this.monthlyTrend,
    required this.dailySpendSeries,
    required this.topMerchants,
    required this.topCategories,
    required this.channelBreakdown,
    required this.windowTotalOutflow,
    required this.windowTotalInflow,
    required this.windowTotalInvested,
    required this.averageMonthlyBurn,
    required this.dailyRunRate,
    this.savingsRatePercent,
    this.momBurnDeltaPercent,
    this.peakSpendDay,
    required this.peakSpendAmount,
    required this.selfTransfersExcludedCount,
  });
}

/// Pure, zero-fabrication multi-month financial analytics calculator.
class FinanceAnalyticsService {
  static FinanceAnalyticsSnapshot compute(
    List<FinancialEvent> allEvents, {
    required DateTime anchorMonth,
    int monthsCount = 6,
    DateTime? clockNow,
  }) {
    final safeMonths = monthsCount < 1 ? 6 : monthsCount;
    final normAnchor = DateTime(anchorMonth.year, anchorMonth.month);
    final now = clockNow ?? DateTime.now();

    // Build chronological window [anchor - (N-1) months .. anchorMonth]
    final months = <DateTime>[];
    for (int i = safeMonths - 1; i >= 0; i--) {
      months.add(DateTime(normAnchor.year, normAnchor.month - i));
    }
    final windowStart = MoneyMonth.start(months.first);
    final windowEnd = MoneyMonth.end(normAnchor);

    final monthlyBuckets = <String, _MonthMutable>{
      for (final m in months) _monthKey(m): _MonthMutable(m),
    };

    final daysInAnchor = MoneyMonth.days(normAnchor);
    final dailyTotals = List<double>.filled(daysInAnchor + 1, 0.0);

    final categoryTotals = <String, double>{};
    final merchantBuckets = <String, _MerchantMutable>{};
    final channelBuckets = <String, _ChannelMutable>{};

    double windowOutflow = 0.0;
    double windowInflow = 0.0;
    double windowInvested = 0.0;
    int selfTransferCount = 0;

    for (final e in allEvents) {
      if (e.timestamp.isBefore(windowStart) || !e.timestamp.isBefore(windowEnd)) {
        continue;
      }

      final month = MoneyMonth.of(e.timestamp);
      final key = _monthKey(month);
      final bucket = monthlyBuckets[key];
      if (bucket == null) continue;

      bucket.txnCount++;
      final isAnchorMonth =
          month.year == normAnchor.year && month.month == normAnchor.month;

      if (e.isSelfTransfer || e.type == FinancialEventType.transfer) {
        bucket.transfers = addMoney(bucket.transfers, e.amount);
        if (e.isSelfTransfer) selfTransferCount++;
        continue;
      }

      switch (e.type) {
        case FinancialEventType.outflow:
          bucket.outflow = addMoney(bucket.outflow, e.amount);
          windowOutflow = addMoney(windowOutflow, e.amount);

          if (isAnchorMonth) {
            final day = MoneyMonth.dayNumber(normAnchor, e.timestamp);
            dailyTotals[day] = addMoney(dailyTotals[day], e.amount);
          }

          final cat = e.category.trim().isNotEmpty ? e.category.trim() : 'General';
          categoryTotals[cat] = addMoney(categoryTotals[cat] ?? 0, e.amount);

          final merchName = e.payeeName;
          final mKey = merchName.toLowerCase();
          final mb = merchantBuckets.putIfAbsent(
            mKey,
            () => _MerchantMutable(
              displayName: merchName,
              emoji: e.emoji,
              category: cat,
            ),
          );
          mb.total = addMoney(mb.total, e.amount);
          mb.count++;
          if (mb.emoji.isEmpty && e.emoji.isNotEmpty) mb.emoji = e.emoji;

          final chLabel = _channelLabel(e.source);
          final cb = channelBuckets.putIfAbsent(chLabel, () => _ChannelMutable(chLabel));
          cb.amount = addMoney(cb.amount, e.amount);
          cb.count++;
          break;

        case FinancialEventType.inflow:
          bucket.inflow = addMoney(bucket.inflow, e.amount);
          windowInflow = addMoney(windowInflow, e.amount);
          break;

        case FinancialEventType.investment:
          bucket.invested = addMoney(bucket.invested, e.amount);
          windowInvested = addMoney(windowInvested, e.amount);
          break;

        case FinancialEventType.transfer:
          bucket.transfers = addMoney(bucket.transfers, e.amount);
          break;
      }
    }

    final trend = months.map((m) {
      final b = monthlyBuckets[_monthKey(m)]!;
      return MonthlyTrendPoint(
        month: m,
        outflow: b.outflow,
        inflow: b.inflow,
        invested: b.invested,
        transfers: b.transfers,
        transactionCount: b.txnCount,
        hasData: b.txnCount > 0,
      );
    }).toList();

    final activeMonths = trend.where((t) => t.hasData).toList();
    final hasAnyData = activeMonths.isNotEmpty;
    final avgMonthlyBurn = activeMonths.isEmpty
        ? 0.0
        : sumMoney(activeMonths.map((t) => t.outflow)) / activeMonths.length;

    final anchorPoint = trend.last;
    final prevPoint = trend.length >= 2 ? trend[trend.length - 2] : null;

    double? savingsRate;
    if (anchorPoint.inflow > 0) {
      savingsRate = ((anchorPoint.inflow - anchorPoint.outflow) / anchorPoint.inflow) * 100.0;
    }

    double? momDelta;
    if (prevPoint != null && prevPoint.outflow > 0) {
      momDelta = ((anchorPoint.outflow - prevPoint.outflow) / prevPoint.outflow) * 100.0;
    }

    // Daily spend curve + cumulative line + peak day
    final dailySeries = <DailySpendPoint>[];
    double cumulative = 0.0;
    int? peakDay;
    double peakAmt = 0.0;
    for (int d = 1; d <= daysInAnchor; d++) {
      final amt = dailyTotals[d];
      cumulative = addMoney(cumulative, amt);
      if (amt > peakAmt) {
        peakAmt = amt;
        peakDay = d;
      }
      dailySeries.add(
        DailySpendPoint(day: d, amount: amt, cumulativeAmount: cumulative),
      );
    }

    final elapsedDays = MoneyMonth.of(now) == normAnchor ? MoneyMonth.dayNumber(normAnchor, now) : daysInAnchor;
    final dailyRunRate = anchorPoint.outflow / elapsedDays;

    // Ranked categories (window)
    final catEntries = categoryTotals.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final denomOutflow = windowOutflow > 0 ? windowOutflow : 1.0;
    final topCategories = catEntries
        .map((e) => CategoryShare(
              category: e.key,
              amount: e.value,
              sharePercent: (e.value / denomOutflow) * 100.0,
            ))
        .toList();

    // Ranked merchants (window)
    final merchList = merchantBuckets.values.toList()
      ..sort((a, b) => b.total.compareTo(a.total));
    final topMerchants = merchList
        .take(8)
        .map((m) => MerchantSpendSummary(
              merchant: m.displayName,
              emoji: m.emoji,
              category: m.category,
              totalSpend: m.total,
              txnCount: m.count,
              sharePercent: (m.total / denomOutflow) * 100.0,
            ))
        .toList();

    // Channels breakdown
    final chanList = channelBuckets.values.toList()
      ..sort((a, b) => b.amount.compareTo(a.amount));
    final channelBreakdown = chanList
        .map((c) => ChannelSpendSummary(
              channel: c.label,
              amount: c.amount,
              txnCount: c.count,
              sharePercent: (c.amount / denomOutflow) * 100.0,
            ))
        .toList();

    return FinanceAnalyticsSnapshot(
      anchorMonth: normAnchor,
      monthsCount: safeMonths,
      hasAnyData: hasAnyData,
      monthlyTrend: trend,
      dailySpendSeries: dailySeries,
      topMerchants: topMerchants,
      topCategories: topCategories,
      channelBreakdown: channelBreakdown,
      windowTotalOutflow: windowOutflow,
      windowTotalInflow: windowInflow,
      windowTotalInvested: windowInvested,
      averageMonthlyBurn: avgMonthlyBurn,
      dailyRunRate: dailyRunRate,
      savingsRatePercent: savingsRate,
      momBurnDeltaPercent: momDelta,
      peakSpendDay: peakDay,
      peakSpendAmount: peakAmt,
      selfTransfersExcludedCount: selfTransferCount,
    );
  }

  static String _monthKey(DateTime dt) => '${dt.year}-${dt.month}';

  static String _channelLabel(String source) {
    final s = source.trim().toUpperCase();
    if (s == 'NOTIFICATION' || s == 'ANDROID_NOTIFICATION') return 'UPI / APPS';
    if (s == 'SMS') return 'BANK SMS';
    if (s == 'STATEMENT' || s == 'CSV_IMPORT') return 'STATEMENT';
    if (s == 'CASH') return 'CASH';
    return 'MANUAL';
  }
}

class _MonthMutable {
  final DateTime month;
  double outflow = 0.0;
  double inflow = 0.0;
  double invested = 0.0;
  double transfers = 0.0;
  int txnCount = 0;

  _MonthMutable(this.month);
}

class _MerchantMutable {
  final String displayName;
  String emoji;
  final String category;
  double total = 0.0;
  int count = 0;

  _MerchantMutable({
    required this.displayName,
    required this.emoji,
    required this.category,
  });
}

class _ChannelMutable {
  final String label;
  double amount = 0.0;
  int count = 0;

  _ChannelMutable(this.label);
}
