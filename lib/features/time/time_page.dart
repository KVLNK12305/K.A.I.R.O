import 'dart:async';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import '../../core/providers/current_day_provider.dart';
import '../../core/services/ledger_service.dart';
import '../../core/services/week_record_service.dart';
import '../assistant/assistant_page.dart';
import '../finance/widgets/money_motion.dart';
import '../finance/widgets/money_state.dart';
import '../finance/widgets/money_style.dart';
import 'widgets/calendar_card.dart';
import 'widgets/commitments.dart';
import 'widgets/day_chart.dart';
import 'widgets/meters.dart';
import 'widgets/time_style.dart';
import 'widgets/week_bar.dart';
import 'widgets/weekly_review.dart';

/// How much of the week is left, and where the rest went.
class TimePage extends ConsumerStatefulWidget {
  /// Fixed in tests.
  final DateTime Function() clock;
  const TimePage({super.key, this.clock = DateTime.now});

  @override
  ConsumerState<TimePage> createState() => _TimePageState();
}

class _TimePageState extends ConsumerState<TimePage> with WidgetsBindingObserver {
  int _weeksBack = 0;
  late final Timer _tick; // Hours left go down while the page is open

  @override
  void initState() {
    super.initState();
    _tick = Timer.periodic(const Duration(minutes: 1), (_) => setState(() {}));
    WidgetsBinding.instance.addObserver(this);
    // The calendar may have changed since this page was last open
    if (!ref.read(weeklyLedgerProvider).isLoading) Future.microtask(() => mounted ? ref.invalidate(weeklyLedgerProvider) : null);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) ref.invalidate(weeklyLedgerProvider);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _tick.cancel();
    super.dispose();
  }

  Future<void> _refresh() async {
    ref.invalidate(weekRecordProvider);
    ref.invalidate(firstWeekProvider);
    ref.invalidate(weeklyLedgerProvider);
    try {
      await ref.read(weeklyLedgerProvider.future);
    } catch (_) {
      // The page shows the error
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(currentDayProvider);
    final light = ref.watch(moneySettingsProvider).light;
    final thisWeek = WeekRecordService.weekOf(widget.clock());
    final start = DateTime(thisWeek.year, thisWeek.month, thisWeek.day - 7 * _weeksBack);
    final record = ref.watch(weekRecordProvider(start));
    final ledger = ref.watch(weeklyLedgerProvider);
    final first = ref.watch(firstWeekProvider).value;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      key: ValueKey(light), // Colours are read while building, so a change redraws everything
      value: light ? SystemUiOverlayStyle.dark : SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: Money.page,
        body: SafeArea(
          child: Column(
            children: [
              Padding(padding: const EdgeInsets.fromLTRB(16, 8, 16, 8), child: _header(start, first)),
              Expanded(
                child: RefreshIndicator(
                  color: Money.text,
                  backgroundColor: Money.raised,
                  onRefresh: _refresh,
                  child: ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 120), // Clears the dock
                    children: [_weeksBack == 0 ? _current(ledger, record) : _past(record)],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _header(DateTime start, DateTime? first) {
    final end = DateTime(start.year, start.month, start.day + 6);
    final dates = start.month == end.month
        ? '${start.day} – ${DateFormat('d MMM').format(end)}'
        : '${DateFormat('d MMM').format(start)} – ${DateFormat('d MMM').format(end)}';
    return Row(
      children: [
        RoundButton(Icons.chevron_left_rounded, 'Week before',
            onPressed: first != null && first.isBefore(start) ? () => setState(() => _weeksBack++) : null),
        Expanded(
          child: Semantics(
            header: true,
            liveRegion: true,
            child: Column(
              children: [
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(switch (_weeksBack) { 0 => 'This week', 1 => 'Last week', _ => '$_weeksBack weeks ago' },
                      style: Money.heading),
                ),
                Text(dates, style: Money.meta),
              ],
            ),
          ),
        ),
        RoundButton(Icons.chevron_right_rounded, 'Week after', onPressed: _weeksBack == 0 ? null : () => setState(() => _weeksBack--)),
      ],
    );
  }

  Widget _current(AsyncValue<LedgerBreakdown> ledger, AsyncValue<WeekRecord> record) {
    final week = ledger.value;
    return MoneyColumns(
      first: [
        if (ledger.hasError && week == null)
          _problem('Couldn’t work out your week')
        else
          SkeletonHandoff(
            loading: week == null,
            skeleton: const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [SizedBox(height: 20), SkeletonBlock(width: 200, height: 48), SizedBox(height: 48), SkeletonRows(6)],
            ),
            child: week == null
                ? const SizedBox.shrink()
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _hoursLeft(week),
                      const SizedBox(height: 16),
                      CookedMeter(week, week.leftFrom(widget.clock())),
                      const SizedBox(height: 8),
                      StreakMeter(widget.clock()),
                      CalendarCard(week, now: widget.clock()),
                      const MoneyHeading('Where the week goes'),
                      WeekBar(week, record.value?.sessions ?? const []),
                      Commitments(week),
                      const AskRow('What could I move or drop this week?'),
                    ],
                  ),
          ),
      ],
      second: [..._days(record), const WeeklyReview()],
    );
  }

  Widget _hoursLeft(LedgerBreakdown week) {
    final left = week.leftFrom(widget.clock());
    final over = left.tooMuch > 0
        ? 'You’ve planned ${hoursText(left.tooMuch)} more than the time that’s left'
        : week.overbookedHours > 0
            ? 'This week adds up to ${hoursText(week.overbookedHours)} more than its 168 hours'
            : null;
    return _hero(
      'Free until Sunday night',
      left.free,
      '${hoursText(left.hours)} left, ${hoursText(left.taken)} already taken',
      problem: over,
    );
  }

  Widget _hero(String label, double hours, String note, {String? problem}) => Padding(
        padding: const EdgeInsets.fromLTRB(4, 8, 4, 0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: Money.caption),
            FittedBox(fit: BoxFit.scaleDown, child: Text(hoursText(hours), style: Money.number(44, weight: 800))),
            Text(note, style: Money.caption),
            if (problem != null) ...[
              const SizedBox(height: 8),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.error_outline_rounded, size: 20, color: Money.problem),
                  const SizedBox(width: 8),
                  Expanded(child: Text(problem, style: Money.caption.copyWith(color: Money.problem))),
                ],
              ),
            ],
          ],
        ),
      );

  Widget _past(AsyncValue<WeekRecord> record) {
    final week = record.value;
    if (week != null && week.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 48),
        child: Text('Nothing was recorded this week', textAlign: TextAlign.center, style: Money.caption),
      );
    }
    return MoneyColumns(
      first: [if (week != null) _hero('Focus', week.focusTotal, 'Only what was recorded: focus, sleep and priorities')],
      second: _days(record),
    );
  }

  List<Widget> _days(AsyncValue<WeekRecord> record) {
    final week = record.value;
    if (week == null) {
      return [
        const SizedBox(height: 32),
        record.hasError ? _problem('Couldn’t load this week') : const SkeletonRows(3),
      ];
    }
    return [
      const MoneyHeading('Day by day'),
      DayChart(week),
      const MoneyHeading('Priorities'),
      if (week.goalsSet == 0)
        Text(_weeksBack == 0 ? 'None set yet this week. Pick one on Today.' : 'None were set', style: Money.caption)
      else
        MoneyCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('${week.goalsDone} of ${week.goalsSet} done', style: Money.button),
              const SizedBox(height: 8),
              MoneyBar(week.goalsDone / week.goalsSet, Money.received),
            ],
          ),
        ),
    ];
  }

  Widget _problem(String text) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(text, style: Money.caption.copyWith(color: Money.problem)),
          const SizedBox(height: 8),
          MoneyButton('Try again', primary: false, onPressed: _refresh),
        ],
      );
}
