import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import '../../../core/services/google_api_service.dart';
import '../../../core/services/ledger_service.dart';
import '../../finance/widgets/money_motion.dart';
import '../../finance/widgets/money_style.dart';
import '../../profile/providers/auth_provider.dart';
import 'time_style.dart';

/// What's next on Google Calendar, or a way to connect it.
class CalendarCard extends ConsumerStatefulWidget {
  final LedgerBreakdown week;
  final DateTime now;
  const CalendarCard(this.week, {super.key, required this.now});

  @override
  ConsumerState<CalendarCard> createState() => _CalendarCardState();
}

class _CalendarCardState extends ConsumerState<CalendarCard> {
  bool _busy = false;
  String? _problem;

  Future<void> _connect() async {
    setState(() {
      _busy = true;
      _problem = null;
    });
    final connected = await ref.read(googleConnectionProvider.notifier).connect();
    if (!mounted) return;
    if (connected) await _sync();
    if (!mounted) return;
    setState(() {
      _busy = false;
      _problem = connected ? null : GoogleApiService().problem;
    });
  }

  Future<void> _sync() async {
    ref.invalidate(weeklyLedgerProvider);
    try {
      await ref.read(weeklyLedgerProvider.future);
    } catch (_) {
      // The page shows the error
    }
  }

  @override
  Widget build(BuildContext context) {
    final week = widget.week;
    final next = week.events.where((e) => e.end.isAfter(widget.now)).take(3).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        MoneyHeading('Next on your calendar', action: week.calendarConnected ? 'Sync' : null, onAction: _sync),
        if (!week.calendarConnected)
          MoneyCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  week.calendarFailed
                      ? 'Google Calendar couldn’t be read, so your events aren’t counted.'
                      : 'Connect Google Calendar to count your classes, meetings and plans.',
                  style: Money.caption,
                ),
                if (_problem != null) ...[
                  const SizedBox(height: 8),
                  Semantics(liveRegion: true, child: Text(_problem!, style: Money.caption.copyWith(color: Money.problem))),
                ],
                const SizedBox(height: 12),
                ProgressButton(week.calendarFailed ? 'Connect again' : 'Connect Google Calendar',
                    busyLabel: 'Connecting', busy: _busy, onPressed: _connect),
              ],
            ),
          )
        else if (next.isEmpty)
          Text('Nothing more this week', style: Money.caption)
        else
          MoneyGroup([
            for (final e in next)
              HoursRow(TimePart.calendar.icon, TimePart.calendar.color,
                  title: e.title,
                  subtitle: e.start.isAfter(widget.now) ? DateFormat('EEE, h:mm a').format(e.start) : 'Now, until ${DateFormat('h:mm a').format(e.end)}',
                  value: hoursText(e.hoursAfter(e.start))),
          ]),
      ],
    );
  }
}
