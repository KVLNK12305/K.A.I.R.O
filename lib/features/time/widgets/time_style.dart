import 'package:material_ui/material_ui.dart';
import '../../../core/services/ledger_service.dart';
import '../../finance/widgets/money_style.dart';

/// "7h 30m", "7h" or "30m".
String hoursText(double hours) {
  final minutes = (hours * 60).round();
  final (h, m) = (minutes ~/ 60, minutes % 60);
  return h == 0 ? '${m}m' : (m == 0 ? '${h}h' : '${h}h ${m}m');
}

/// Beside the title normally; below it when large text would squeeze the title out.
class HoursRow extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String title;
  final String? subtitle;
  final String value;
  final VoidCallback? onTap;
  const HoursRow(this.icon, this.color, {super.key, required this.title, this.subtitle, required this.value, this.onTap});

  @override
  Widget build(BuildContext context) {
    final large = MediaQuery.textScalerOf(context).scale(10) > 14;
    final figure = Text(value, style: Money.figure);
    return MoneyRow(
      leading: RoundIcon(icon, color),
      title: title,
      subtitle: subtitle,
      below: large ? figure : null,
      trailing: large ? null : figure,
      onTap: onTap,
    );
  }
}

/// Where a week's hours go. Time shares Money's look, so the colours come from there.
enum TimePart {
  sleep('Sleep', Icons.bedtime_outlined),
  upkeep('Meals and upkeep', Icons.restaurant_rounded),
  calendar('Calendar', Icons.event_outlined),
  commitments('Commitments', Icons.repeat_rounded),
  focus('Focus', Icons.adjust_rounded),
  free('Not planned', Icons.wb_sunny_outlined);

  final String label;
  final IconData icon;
  const TimePart(this.label, this.icon);

  Color get color => switch (this) {
        sleep => Money.saved,
        upkeep => Money.neutral,
        calendar => Money.spent,
        commitments => Money.accent,
        focus => Money.received,
        free => Money.hairline,
      };

  double of(LedgerBreakdown week) => switch (this) {
        sleep => week.sleepHours,
        upkeep => week.maintenanceHours,
        calendar => week.calendarHours,
        commitments => week.commitmentHours,
        focus => week.observedFocusHours,
        free => week.unobservedHours,
      };
}
