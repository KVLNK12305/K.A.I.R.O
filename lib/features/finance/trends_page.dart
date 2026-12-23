import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import '../../core/services/finance/finance_analytics_service.dart';
import '../../core/services/financial_ledger_service.dart';
import 'widgets/category_style.dart';
import 'widgets/money_charts.dart';
import 'widgets/money_style.dart';

/// Where the selected month's money went, and how it compares with earlier months.
class TrendsPage extends ConsumerWidget {
  const TrendsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final month = ref.watch(selectedMonthProvider);
    final summary = ref.watch(monthlySummaryProvider(month));
    final window = ref.watch(analyticsWindowMonthsProvider);
    final trends = ref.watch(financeAnalyticsProvider);
    final name = DateFormat('MMMM').format(month);
    final before = ref.watch(monthlySummaryProvider(DateTime(month.year, month.month - 1))).value;
    final styles = ref.watch(categoryStylesProvider).value ?? const CategoryStyles();

    return Scaffold(
      backgroundColor: Money.page,
      appBar: AppBar(
        backgroundColor: Money.page,
        surfaceTintColor: Colors.transparent,
        centerTitle: false,
        title: Text('Trends', style: Money.title),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 48),
        children: [
          MoneyHeading('Where $name’s money went', top: 0),
          summary.when(
            data: (s) {
              final flow = MoneyFlow.of(
                income: s.totalInflow,
                invested: s.totalCapitalAllocation,
                byCategory: s.categoryBreakdown,
                styles: styles,
              );
              return flow.uses.isEmpty
                  ? Text('Nothing recorded in $name', style: Money.caption)
                  : FlowChart(flow);
            },
            loading: () => const SizedBox(height: 264),
            error: (e, _) => Text('Couldn’t load this month: $e', style: Money.caption.copyWith(color: Money.problem)),
          ),
          if (summary.value?.events.any(isSpending) ?? false) ...[
            const MoneyHeading('Spending day by day'),
            SpendChart(
              current: MonthSpending(month, summary.value!.events, DateTime.now()),
              previous: before != null && before.events.any(isSpending)
                  ? MonthSpending(DateTime(month.year, month.month - 1), before.events, DateTime.now())
                  : null,
            ),
          ],
          ...trends.when(
            data: (t) => _months(ref, t, window, month),
            loading: () => const [SizedBox(height: 264)],
            error: (e, _) => [
              const SizedBox(height: 32),
              Text('Couldn’t load earlier months: $e', style: Money.caption.copyWith(color: Money.problem)),
            ],
          ),
        ],
      ),
    );
  }

  List<Widget> _months(WidgetRef ref, FinanceAnalyticsSnapshot t, int window, DateTime month) {
    final other = window == 6 ? 12 : 6;
    final active = t.monthlyTrend.where((m) => m.hasData).length;
    final savings = t.savingsRatePercent;
    return [
      MoneyHeading(
        'Spending by month',
        action: 'Show $other months',
        onAction: () => ref.read(analyticsWindowMonthsProvider.notifier).state = other,
      ),
      if (!t.hasAnyData)
        Text('Import your bank SMS or a statement to see earlier months', style: Money.caption)
      else ...[
        MonthBars(
          months: t.monthlyTrend,
          selected: month,
          onSelect: (m) => ref.read(selectedMonthProvider.notifier).state = m,
        ),
        const SizedBox(height: 20),
        _row('Average per month', Money.rupees(t.averageMonthlyBurn), active == 1 ? 'From 1 month' : 'Over $active months'),
        _row('Average per day', Money.rupees(t.dailyRunRate), DateFormat('MMMM').format(month)),
        if (savings != null) _row('Kept from income', '${savings.round()}%', DateFormat('MMMM').format(month)),
        if (t.topMerchants.isNotEmpty) ...[
          const MoneyHeading('Paid the most'),
          for (final m in t.topMerchants)
            _row(m.merchant, Money.rupees(m.totalSpend), '${m.txnCount} ${m.txnCount == 1 ? 'payment' : 'payments'}'),
        ],
        if (t.channelBreakdown.isNotEmpty) ...[
          const MoneyHeading('How it was recorded'),
          for (final c in t.channelBreakdown)
            _row(_source(c.channel), '${c.sharePercent.round()}%', '${c.txnCount} ${c.txnCount == 1 ? 'payment' : 'payments'}'),
        ],
      ],
    ];
  }

  static String _source(String channel) => switch (channel.toUpperCase()) {
        'SMS' => 'Bank SMS',
        'NOTIFICATION' || 'ANDROID_NOTIFICATION' => 'App notifications',
        'STATEMENT' || 'CSV_IMPORT' => 'Statements',
        'CASH' => 'Cash',
        'MANUAL' => 'Added by hand',
        _ => channel,
      };

  Widget _row(String label, String value, String note) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label, style: Money.body, overflow: TextOverflow.ellipsis),
                  Text(note, style: Money.meta),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Text(value, style: Money.figure),
          ],
        ),
      );
}
