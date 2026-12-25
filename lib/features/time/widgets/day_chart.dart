import 'dart:math' as math;
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import '../../../core/services/week_record_service.dart';
import '../../finance/widgets/money_motion.dart';
import '../../finance/widgets/money_style.dart';
import 'time_style.dart';

/// Focus or sleep for each day of a week.
class DayChart extends StatefulWidget {
  final WeekRecord record;
  const DayChart(this.record, {super.key});

  @override
  State<DayChart> createState() => _DayChartState();
}

class _DayChartState extends State<DayChart> {
  bool _sleep = false;
  static const _height = 120.0;

  @override
  Widget build(BuildContext context) {
    final record = widget.record;
    final values = _sleep ? record.sleep : [for (final h in record.focus) h == 0 ? null : h];
    final known = values.nonNulls.toList();
    final top = known.fold<double>(1, math.max);
    final total = known.fold<double>(0, (s, h) => s + h);
    return MoneyCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          GlideSwitch<bool>(
            options: const [(false, 'Focus'), (true, 'Sleep')],
            selected: _sleep,
            background: Money.raised,
            onSelected: (v) => setState(() => _sleep = v),
          ),
          const SizedBox(height: 16),
          Text(
            known.isEmpty
                ? (_sleep ? 'No sleep logged. Add last night from Today.' : 'No focus sessions. Start one from Today.')
                : _sleep
                    ? '${hoursText(total / known.length)} a night on average'
                    : '${hoursText(total)} in total',
            style: Money.caption,
          ),
          if (known.isNotEmpty) const SizedBox(height: 12),
          if (known.isNotEmpty) Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              for (var i = 0; i < 7; i++)
                Expanded(child: _day(context, DateTime(record.start.year, record.start.month, record.start.day + i), values[i], top)),
            ],
          ),
        ],
      ),
    );
  }

  // One height for every day, so the bars share a baseline. Seven columns leave no room for text to grow.
  Widget _label(String text, {Color? color}) => SizedBox(
        height: 18,
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(text, textScaler: TextScaler.noScaling, style: Money.meta.copyWith(color: color)),
        ),
      );

  Widget _day(BuildContext context, DateTime day, double? hours, double top) {
    final isToday = DateUtils.isSameDay(day, DateTime.now());
    return Semantics(
      label: '${DateFormat('EEEE').format(day)}, ${hours == null ? 'nothing logged' : hoursText(hours)}',
      excludeSemantics: true,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 3),
        child: Column(
          children: [
            _label(hours == null ? '–' : hoursText(hours)),
            const SizedBox(height: 4),
            SizedBox(
              height: _height,
              child: Align(
                alignment: Alignment.bottomCenter,
                child: AnimatedContainer(
                  duration: motion(context, 240),
                  curve: Curves.easeOutCubic,
                  height: hours == null ? 4 : math.max(4, _height * hours / top),
                  decoration: BoxDecoration(
                    color: hours == null ? Money.raised : (_sleep ? TimePart.sleep : TimePart.focus).color,
                    borderRadius: BorderRadius.circular(6),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 8),
            _label(DateFormat('EEE').format(day), color: isToday ? Money.text : null),
            // Today is marked by more than its colour
            Container(
              width: 16,
              height: 3,
              margin: const EdgeInsets.only(top: 4),
              decoration: BoxDecoration(color: isToday ? Money.text : Colors.transparent, borderRadius: BorderRadius.circular(2)),
            ),
          ],
        ),
      ),
    );
  }
}
