import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import '../../../core/services/ledger_service.dart';
import '../../finance/widgets/money_style.dart';
import 'time_style.dart';

/// The whole week as one bar, with a row for each part that opens what is in it.
class WeekBar extends StatelessWidget {
  final LedgerBreakdown week;
  final List<(String, double)> sessions;
  const WeekBar(this.week, this.sessions, {super.key});

  @override
  Widget build(BuildContext context) {
    final shown = [for (final p in TimePart.values) if (p.of(week) > 0) p];
    return MoneyCard(
      padding: const EdgeInsets.only(top: 16, bottom: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            child: Text('All 168 hours, Monday to Sunday', style: Money.caption),
          ),
          ExcludeSemantics(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: SizedBox(
                  height: 24,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (final (i, p) in shown.indexed) ...[
                        if (i > 0) const SizedBox(width: 2),
                        Expanded(flex: (p.of(week) * 60).ceil(), child: ColoredBox(color: p.color)),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          for (final p in TimePart.values)
            HoursRow(
              p.icon,
              p.color,
              title: p.label,
              value: p == TimePart.calendar && !week.calendarConnected ? (week.calendarFailed ? 'Not counted' : 'Not connected') : hoursText(p.of(week)),
              onTap: () => _open(context, p),
            ),
        ],
      ),
    );
  }

  void _open(BuildContext context, TimePart part) {
    final (note, rows) = _details(part);
    showMoneySheet<void>(
      context,
      title: part == TimePart.calendar && !week.calendarConnected ? part.label : '${part.label}, ${hoursText(part.of(week))}',
      note: note,
      child: rows.isEmpty
          ? const SizedBox.shrink()
          : MoneyGroup([
              for (final (title, day, hours) in rows)
                HoursRow(part.icon, part.color, title: title, subtitle: day, value: hoursText(hours)),
            ]),
    );
  }

  (String, List<(String, String?, double)>) _details(TimePart part) {
    final each = hoursText(week.sleepPerNight);
    return switch (part) {
      TimePart.sleep => (
          week.nightsLogged == 0
              ? 'No nights logged this week, so this uses your usual $each a night. You can change that in Settings.'
              : '${week.nightsLogged} ${week.nightsLogged == 1 ? 'night' : 'nights'} logged, $each on average. The other nights are counted the same.',
          const [],
        ),
      TimePart.upkeep => ('${hoursText(LedgerService.maintenanceHoursPerDay)} a day for meals, washing and getting ready', const []),
      TimePart.calendar => (
          !week.calendarConnected
              ? (week.calendarFailed
                  ? 'Google Calendar couldn’t be read, so its events aren’t counted'
                  : 'Connect Google Calendar and your events are counted here')
              : week.events.isEmpty
                  ? 'Nothing on your calendar this week'
                  : 'Events on your calendar this week. All-day events aren’t counted.',
          [for (final e in week.events) (e.title, DateFormat('EEE d MMM, h:mm a').format(e.start), e.hoursAfter(e.start))],
        ),
      TimePart.commitments => (
          week.commitmentHours == 0 ? 'Nothing added yet. Use Add beside Commitments.' : 'Time you’ve set aside',
          [
            for (final b in week.recurring) (b.title, 'Every week', b.hoursPerWeek),
            for (final o in week.oneOff) (o.title, 'This week only', o.hours),
          ],
        ),
      TimePart.focus => (
          sessions.isEmpty ? 'No focus sessions yet this week. Start one from Today.' : 'Focus sessions so far this week',
          [for (final (title, hours) in sessions) (title, null, hours)],
        ),
      TimePart.free => ('What’s left of the week’s 168 hours after everything else', const []),
    };
  }
}
