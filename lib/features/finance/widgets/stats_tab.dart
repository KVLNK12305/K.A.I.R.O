import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import '../../../Nav/smooth_page_route.dart';
import '../../../core/services/finance/finance_analytics_service.dart';
import '../../../core/services/finance/money_settings.dart';
import '../../../core/services/financial_ledger_service.dart';
import '../tags_page.dart';
import 'category_style.dart';
import 'money_actions.dart';
import 'money_charts.dart';
import 'money_style.dart';
import 'transaction_filter.dart';

/// Where the selected month's money went, and how it compares with earlier months.
class StatsTab extends ConsumerWidget {
  const StatsTab({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final month = ref.watch(selectedMonthProvider);
    final summary = ref.watch(monthlySummaryProvider(month));
    final window = ref.watch(analyticsWindowMonthsProvider);
    final trends = ref.watch(financeAnalyticsProvider);
    final before = ref.watch(monthlySummaryProvider(DateTime(month.year, month.month - 1))).value;
    final styles = ref.watch(categoryStylesProvider).value ?? const CategoryStyles();
    final data = summary.value;
    final now = DateTime.now();
    final spent = data?.events.any(isSpending) ?? false;
    final current = spent ? MonthSpending(month, data!.events, now) : null;
    final previous = before != null && before.events.any(isSpending)
        ? MonthSpending(DateTime(month.year, month.month - 1), before.events, now)
        : null;
    final flow = data == null
        ? null
        : MoneyFlow.of(
            income: data.totalInflow, invested: data.totalCapitalAllocation, byCategory: data.categoryBreakdown, styles: styles);

    return MoneyColumns(
      first: [
        if (summary.hasError)
          Text('Couldn’t load this month: ${summary.error}', style: Money.caption.copyWith(color: Money.problem))
        else if (data == null)
          const SizedBox(height: 264)
        else if (current == null)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 24),
            child: Text('Nothing spent in ${MoneyMonth.label(month)}', style: Money.heading),
          )
        else ...[
          MonthDial(spending: current, events: data.events, styles: styles, note: _comparison(current, previous)),
          MoneyHeading('Tags',
              action: 'Edit', onAction: () => Navigator.push(context, SmoothPageRoute(page: const TagsPage())), top: 8),
          CategoryList(data.categoryBreakdown,
              styles: styles, onOpen: (name) => openTransactions(context, TransactionFilter.month(month, tags: {name}))),
        ],
        const SizedBox(height: 12),
        MoneyButton('Make a report',
            icon: Icons.summarize_outlined, primary: false, onPressed: () => openTransactions(context, TransactionFilter.month(month))),
      ],
      second: [
        if (flow != null && flow.uses.isNotEmpty) ...[const MoneyHeading('Where it went', top: 12), FlowChart(flow)],
        if (current != null) ...[
          const MoneyHeading('Spending day by day', top: 12),
          SpendChart(current: current, previous: previous),
        ],
        ...trends.when(
          data: (t) => _months(ref, t, window, month),
          loading: () => const [SizedBox(height: 264)],
          error: (e, _) => [Text('Couldn’t load earlier months: $e', style: Money.caption.copyWith(color: Money.problem))],
        ),
      ],
    );
  }

  static String _comparison(MonthSpending current, MonthSpending? previous) {
    final isCurrent = current.lastDay < current.daily.length;
    if (previous == null) return isCurrent ? 'so far' : 'in all';
    final gap = current.runningOn(current.lastDay) - (isCurrent ? previous.runningOn(current.lastDay) : previous.running.last);
    final name = MoneySettings.current.monthStart == 1 ? MoneyMonth.label(previous.month) : 'last month';
    if (gap.abs() < 1) return 'the same as $name';
    return '${Money.rupees(gap.abs())} ${gap < 0 ? 'less' : 'more'} than $name${isCurrent ? ' by now' : ''}';
  }

  List<Widget> _months(WidgetRef ref, FinanceAnalyticsSnapshot t, int window, DateTime month) {
    final other = window == 6 ? 12 : 6;
    final active = t.monthlyTrend.where((m) => m.hasData).length;
    final savings = t.savingsRatePercent;
    return [
      MoneyHeading(
        'Spending by month',
        top: 12,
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
        _row('Average per day', Money.rupees(t.dailyRunRate), MoneyMonth.label(month)),
        if (savings != null) _row('Kept from income', '${savings.round()}%', MoneyMonth.label(month)),
        if (t.topMerchants.isNotEmpty) ...[
          const MoneyHeading('Paid the most', top: 12),
          for (final m in t.topMerchants)
            _row(m.merchant, Money.rupees(m.totalSpend), '${m.txnCount} ${m.txnCount == 1 ? 'payment' : 'payments'}'),
        ],
        if (t.channelBreakdown.isNotEmpty) ...[
          const MoneyHeading('How it was recorded', top: 12),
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
        padding: const EdgeInsets.symmetric(vertical: 4),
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
