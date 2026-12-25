import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import '../../../core/services/workout_service.dart';
import '../../finance/widgets/money_style.dart';

String _amount(ExerciseProgress p, double v) => p.bodyweight ? '${plainNumber(v)} reps' : '${plainNumber(v)} kg';

/// An exercise's latest best set, and how far it has come.
class ProgressRow extends StatelessWidget {
  final ExerciseProgress progress;
  const ProgressRow(this.progress, {super.key});

  @override
  Widget build(BuildContext context) {
    final p = progress;
    final change = p.change;
    final since = p.days.length < 2
        ? 'First time'
        : change == 0
            ? 'Same as when you started'
            : '${change > 0 ? 'Up' : 'Down'} ${_amount(p, change.abs())} since ${DateFormat('d MMM').format(p.days.first.$1)}';
    return MoneyRow(
      leading: RoundIcon(change > 0 ? Icons.trending_up_rounded : Icons.fitness_center_rounded, change > 0 ? Money.received : Money.raised),
      title: p.name,
      subtitle: '${p.latest.label} · $since',
      trailing: Icon(Icons.chevron_right_rounded, color: Money.muted),
      onTap: () => showMoneySheet<void>(
        context,
        title: p.name,
        note: 'Your best is ${p.best.label}',
        child: ProgressChart(p),
      ),
    );
  }
}

class ProgressChart extends StatelessWidget {
  final ExerciseProgress progress;
  const ProgressChart(this.progress, {super.key});

  @override
  Widget build(BuildContext context) {
    final p = progress;
    final days = p.days.length > 20 ? p.days.sublist(p.days.length - 20) : p.days;
    final values = [for (final d in days) p.valueOf(d.$2)];
    final low = values.reduce((a, b) => a < b ? a : b), high = values.reduce((a, b) => a > b ? a : b);
    final date = DateFormat('d MMM');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(p.bodyweight ? 'Most reps each day' : 'Heaviest set each day', style: Money.caption),
        const SizedBox(height: 12),
        if (days.length < 2)
          Text('Do it once more to see a line here', style: Money.caption)
        else ...[
          Text(_amount(p, high), style: Money.meta),
          Semantics(
            label: 'From ${_amount(p, values.first)} to ${_amount(p, values.last)} over ${days.length} workouts',
            child: SizedBox(height: 120, child: CustomPaint(painter: _Line(values, low, high, Money.received, Money.hairline))),
          ),
          Text(_amount(p, low), style: Money.meta),
          const SizedBox(height: 4),
          Row(children: [
            Expanded(child: Text(date.format(days.first.$1), style: Money.meta)),
            Text(date.format(days.last.$1), style: Money.meta),
          ]),
        ],
        const SizedBox(height: 20),
        MoneyGroup([
          for (final (day, set) in days.reversed.take(8))
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: Row(children: [
                Expanded(child: Text(DateFormat('EEE, d MMM').format(day), style: Money.caption)),
                Text(set.label, style: Money.figure),
              ]),
            ),
        ]),
      ],
    );
  }
}

class _Line extends CustomPainter {
  final List<double> values;
  final double low, high;
  final Color color, grid;
  const _Line(this.values, this.low, this.high, this.color, this.grid);

  @override
  void paint(Canvas canvas, Size size) {
    const inset = 8.0;
    final edge = Paint()..color = grid;
    for (final y in [inset, size.height - inset]) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), edge);
    }
    Offset at(int i) => Offset(
          inset + i / (values.length - 1) * (size.width - 2 * inset),
          high == low ? size.height / 2 : inset + (high - values[i]) / (high - low) * (size.height - 2 * inset),
        );
    final path = Path()..moveTo(at(0).dx, at(0).dy);
    for (var i = 1; i < values.length; i++) {
      path.lineTo(at(i).dx, at(i).dy);
    }
    canvas.drawPath(
        path,
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3
          ..strokeJoin = StrokeJoin.round);
    for (var i = 0; i < values.length; i++) {
      canvas.drawCircle(at(i), 4, Paint()..color = color);
    }
  }

  @override
  bool shouldRepaint(_Line old) => old.values != values || old.color != color;
}
