import 'dart:math' as math;
import 'package:intl/intl.dart' show DateFormat, NumberFormat;
import 'package:material_ui/material_ui.dart';
import '../../../core/models/financial_event.dart';
import '../../../core/services/finance/finance_analytics_service.dart';
import 'category_style.dart';
import 'money_style.dart';

bool isSpending(FinancialEvent e) => e.type == FinancialEventType.outflow && !e.isSelfTransfer;

/// Spending added up day by day for one month.
class MonthSpending {
  final DateTime month;
  final List<double> daily;
  final List<double> running;

  /// Last day with real data: today for the current month, otherwise the month's end.
  final int lastDay;
  final int? biggestDay;
  final int? payday;

  MonthSpending._(this.month, this.daily, this.running, this.lastDay, this.biggestDay, this.payday);

  factory MonthSpending(DateTime month, List<FinancialEvent> events, DateTime now) {
    final days = DateTime(month.year, month.month + 1, 0).day;
    final daily = List.filled(days, 0.0);
    FinancialEvent? pay;
    for (final e in events) {
      if (isSpending(e)) daily[e.timestamp.day - 1] += e.amount;
      if (e.category == 'Salary' && e.type == FinancialEventType.inflow && e.amount > (pay?.amount ?? 0)) pay = e;
    }
    var sum = 0.0;
    final running = [for (final d in daily) sum += d];
    final isCurrent = month.year == now.year && month.month == now.month;
    final peak = daily.reduce(math.max);
    return MonthSpending._(
      month,
      daily,
      running,
      isCurrent ? now.day : days,
      peak > 0 ? daily.indexOf(peak) + 1 : null,
      pay?.timestamp.day,
    );
  }

  double runningOn(int day) => running[math.min(day, running.length) - 1];
}

/// This month's running total against last month's, with the days that mattered marked.
class SpendChart extends StatelessWidget {
  final MonthSpending current;
  final MonthSpending? previous;
  const SpendChart({super.key, required this.current, this.previous});

  @override
  Widget build(BuildContext context) {
    final month = DateFormat('MMMM').format(current.month);
    final before = previous;
    return Semantics(
      label: '$month spending reached ${Money.rupees(current.runningOn(current.lastDay))} by day ${current.lastDay}.'
          '${before == null ? '' : ' It was ${Money.rupees(before.runningOn(current.lastDay))} on the same day of the month before.'}'
          '${current.biggestDay == null ? '' : ' The biggest day was the ${current.biggestDay}, at ${Money.rupees(current.daily[current.biggestDay! - 1])}.'}',
      child: ExcludeSemantics(
        child: Column(
          children: [
            SizedBox(height: 208, width: double.infinity, child: CustomPaint(painter: _SpendPainter(current, before))),
            const SizedBox(height: 12),
            Row(
              children: [
                _Key(Money.spent, month),
                if (before != null) ...[
                  const SizedBox(width: 16),
                  _Key(Money.muted, DateFormat('MMMM').format(before.month)),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _Key extends StatelessWidget {
  final Color color;
  final String label;
  const _Key(this.color, this.label);

  @override
  Widget build(BuildContext context) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(width: 12, height: 2, color: color),
          const SizedBox(width: 8),
          Text(label, style: Money.meta),
        ],
      );
}

TextPainter _label(String text, TextStyle style, {double maxWidth = double.infinity}) =>
    TextPainter(text: TextSpan(text: text, style: style), textDirection: TextDirection.ltr, maxLines: 1, ellipsis: '…')
      ..layout(maxWidth: maxWidth);

/// A round number just above [value] that splits evenly in two.
double _ceiling(double value) {
  if (value <= 0) return 1000;
  final step = math.pow(10, (math.log(value) / math.ln10).floor()).toDouble();
  for (final m in [1, 2, 3, 4, 5, 6, 8, 10]) {
    if (value <= m * step) return m * step;
  }
  return 10 * step;
}

String _short(double v) => NumberFormat.compactCurrency(locale: 'en_IN', symbol: '₹', decimalDigits: 0).format(v);

class _SpendPainter extends CustomPainter {
  final MonthSpending current;
  final MonthSpending? previous;
  _SpendPainter(this.current, this.previous);

  @override
  void paint(Canvas canvas, Size size) {
    const top = 24.0, bottom = 24.0;
    final plot = Rect.fromLTRB(0, top, size.width, size.height - bottom);
    final highest = math.max(current.running.last, previous?.running.last ?? 0);
    final max = _ceiling(highest * 1.02);
    double x(int day) => plot.left + (day - 1) / 30 * plot.width;
    double y(double v) => plot.bottom - v / max * plot.height;

    final grid = Paint()..color = Money.hairline;
    for (final v in [0.0, max / 2, max]) {
      canvas.drawLine(Offset(0, y(v)), Offset(size.width, y(v)), grid);
      if (v > 0) _label(_short(v), Money.meta).paint(canvas, Offset(0, y(v) + 4));
    }
    for (final day in [1, 10, 20, 30]) {
      final t = _label('$day', Money.meta);
      t.paint(canvas, Offset((x(day) - t.width / 2).clamp(0, size.width - t.width), plot.bottom + 8));
    }

    Path line(MonthSpending m, int until) {
      final path = Path()..moveTo(x(1), y(m.running.first));
      for (var d = 2; d <= until; d++) {
        path.lineTo(x(d), y(m.running[d - 1]));
      }
      return path;
    }

    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeJoin = StrokeJoin.round
      ..strokeCap = StrokeCap.round;
    if (previous != null) {
      canvas.drawPath(line(previous!, previous!.lastDay), stroke..color = Money.muted..strokeWidth = 1.5);
    }
    canvas.drawPath(line(current, current.lastDay), stroke..color = Money.spent..strokeWidth = 2.5);

    void dot(int day, {bool filled = false}) {
      final p = Offset(x(day), y(current.running[day - 1]));
      canvas.drawCircle(p, 4, Paint()..color = filled ? Money.spent : Money.page);
      canvas.drawCircle(p, 4, Paint()..color = Money.spent..style = PaintingStyle.stroke..strokeWidth = 2);
    }

    // Payday sits on the top edge; the biggest day is labelled beside its point.
    final pay = current.payday;
    if (pay != null) {
      canvas.drawLine(Offset(x(pay), plot.top), Offset(x(pay), plot.bottom), Paint()..color = Money.received.withValues(alpha: 0.4));
      final t = _label('Payday', Money.meta.copyWith(color: Money.received));
      t.paint(canvas, Offset((x(pay) - t.width / 2).clamp(0, size.width - t.width), 4));
    }
    final peak = current.biggestDay;
    if (peak != null && peak <= current.lastDay) {
      dot(peak);
      final t = _label('Biggest day ${Money.rupees(current.daily[peak - 1])}', Money.meta.copyWith(color: Money.text));
      final p = Offset(x(peak), y(current.running[peak - 1]));
      final left = p.dx + 12 + t.width <= size.width ? p.dx + 12 : p.dx - 12 - t.width;
      final at = Offset(math.max(0, left), (p.dy + 8).clamp(plot.top, plot.bottom - t.height));
      canvas.drawRect((at & t.size).inflate(2), Paint()..color = Money.page);
      t.paint(canvas, at);
    }
    dot(current.lastDay, filled: true);
  }

  @override
  bool shouldRepaint(_SpendPainter old) => old.current != current || old.previous != previous;
}

/// The month as a ring: one spoke per day, as long as the day's spending and coloured by category.
class MonthDial extends StatelessWidget {
  final MonthSpending spending;
  final List<FinancialEvent> events;
  final CategoryStyles styles;
  final String note;
  const MonthDial({super.key, required this.spending, required this.events, required this.styles, required this.note});

  @override
  Widget build(BuildContext context) {
    final days = List.generate(spending.daily.length, (_) => <String, double>{});
    for (final e in events.where(isSpending)) {
      days[e.timestamp.day - 1].update(e.category, (v) => v + e.amount, ifAbsent: () => e.amount);
    }
    final total = spending.running.last;
    final peak = spending.biggestDay;
    return Semantics(
      label: 'Spent ${Money.rupees(total)}. $note.'
          '${peak == null ? '' : ' The biggest day was the $peak, at ${Money.rupees(spending.daily[peak - 1])}.'}',
      excludeSemantics: true,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 380),
          child: AspectRatio(
            aspectRatio: 1,
            child: LayoutBuilder(
              builder: (_, box) => Stack(
                alignment: Alignment.center,
                children: [
                  Positioned.fill(child: CustomPaint(painter: _DialPainter(spending, days, styles))),
                  SizedBox(
                    width: box.maxWidth * 0.36,
                    height: box.maxWidth * 0.36,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Column(
                        children: [
                          Text('Spent', style: Money.caption),
                          Text(Money.rupees(total), style: Money.number(32, weight: 800)),
                          const SizedBox(height: 4),
                          SizedBox(width: 128, child: Text(note, textAlign: TextAlign.center, style: Money.meta)),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _DialPainter extends CustomPainter {
  final MonthSpending spending;
  final List<Map<String, double>> days;
  final CategoryStyles styles;
  _DialPainter(this.spending, this.days, this.styles);

  @override
  void paint(Canvas canvas, Size size) {
    final centre = size.center(Offset.zero);
    final inner = size.width * 0.29, reach = size.width * 0.19;
    final highest = math.max(1.0, spending.daily.reduce(math.max));
    final width = 2 * math.pi * inner / days.length * 0.66;
    final paint = Paint()..strokeWidth = width;

    for (var i = 0; i < days.length; i++) {
      final angle = i / days.length * 2 * math.pi - math.pi / 2;
      final direction = Offset(math.cos(angle), math.sin(angle));
      void bar(double from, double to, Color color) => canvas.drawLine(
          centre + direction * (inner + from), centre + direction * (inner + to), paint..color = color..strokeCap = StrokeCap.butt);

      if (spending.daily[i] <= 0) {
        bar(0, 4, i < spending.lastDay ? Money.muted : Money.raised);
      } else {
        // A square root keeps small days visible beside a very large one.
        final length = 8 + (reach - 8) * math.sqrt(spending.daily[i] / highest);
        final parts = days[i].entries.toList()..sort((a, b) => b.value.compareTo(a.value));
        var at = 0.0;
        for (final part in parts) {
          final next = at + length * part.value / spending.daily[i];
          bar(at, next, styles.of(part.key).color);
          at = next;
        }
      }
      final day = i + 1;
      final isLast = day == spending.lastDay && spending.lastDay < days.length;
      if (isLast) canvas.drawCircle(centre + direction * (inner - 10), 3, Paint()..color = Money.text);
      if (day == 1 || (day % 10 == 0 && day < 30)) {
        final t = _label('$day', Money.meta);
        t.paint(canvas, centre + direction * (inner - 24) - Offset(t.width / 2, t.height / 2));
      }
    }
  }

  @override
  bool shouldRepaint(_DialPainter old) => old.spending != spending || old.styles != styles;
}

/// The top five categories, then the rest. Tapping one lists its payments.
class CategoryList extends StatelessWidget {
  final Map<String, double> byCategory;
  final CategoryStyles styles;
  final ValueChanged<String> onOpen;
  const CategoryList(this.byCategory, {super.key, required this.styles, required this.onOpen});

  @override
  Widget build(BuildContext context) {
    final rows = Money.topCategories(byCategory);
    final total = rows.fold<double>(0, (s, r) => s + r.$2);
    return Column(
      children: [
        for (final (name, amount) in rows)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: MoneyCard(
              padding: EdgeInsets.zero,
              child: InkWell(
                onTap: name == 'Other' ? null : () => onOpen(name),
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Row(
                    children: [
                      CategoryIcon(styles.of(name)),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(name, style: Money.button, maxLines: 1, overflow: TextOverflow.ellipsis),
                            Text(Money.rupees(amount), style: Money.number(18)),
                          ],
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: Text('${(amount / total * 100).round()}%', style: Money.number(14, weight: 600, color: Money.secondary)),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class CategoryIcon extends StatelessWidget {
  final CategoryStyle style;
  const CategoryIcon(this.style, {super.key});

  @override
  Widget build(BuildContext context) => Container(
        width: 48,
        height: 48,
        decoration: BoxDecoration(color: style.color, shape: BoxShape.circle),
        child: Icon(style.iconData, size: 22, color: inkOn(style.color)),
      );
}

/// Where a month's money came from and went, as one flow.
class MoneyFlow {
  final List<(String, double, Color)> sources;
  final List<(String, double, Color)> uses;
  const MoneyFlow(this.sources, this.uses);

  factory MoneyFlow.of({required double income, required double invested, required Map<String, double> byCategory, CategoryStyles styles = const CategoryStyles()}) {
    final categories = Money.topCategories(byCategory);
    final used = categories.fold<double>(invested, (s, c) => s + c.$2);
    final left = income - used;
    return MoneyFlow([
      if (income > 0) ('Received', income, Money.received),
      if (left < 0) ('From balance', -left, Money.muted),
    ], [
      for (final (name, amount) in categories) (name, amount, styles.of(name).color),
      if (invested > 0) ('Invested', invested, Money.saved),
      if (left > 0) ('Left over', left, Money.received),
    ]);
  }
}

class FlowChart extends StatelessWidget {
  final MoneyFlow flow;
  const FlowChart(this.flow, {super.key});

  @override
  Widget build(BuildContext context) => Semantics(
        label: 'Money in: ${flow.sources.map((s) => '${s.$1} ${Money.rupees(s.$2)}').join(', ')}. '
            'Money out: ${flow.uses.map((s) => '${s.$1} ${Money.rupees(s.$2)}').join(', ')}.',
        child: ExcludeSemantics(
          child: SizedBox(
            height: 232 + flow.uses.length * 40,
            width: double.infinity,
            child: CustomPaint(painter: _FlowPainter(flow)),
          ),
        ),
      );
}

class _FlowPainter extends CustomPainter {
  final MoneyFlow flow;
  _FlowPainter(this.flow);

  @override
  void paint(Canvas canvas, Size size) {
    const node = 8.0, slot = 40.0, labelGap = 12.0, head = 24.0;
    final total = flow.uses.fold<double>(0, (s, u) => s + u.$2);
    if (total <= 0) return;
    final height = size.height - head;
    // Small flows keep a readable row; the bands themselves stay to scale.
    final free = math.max(0.0, height - slot * flow.uses.length);
    final scale = free / total;
    final labelWidth = math.min(128.0, size.width * 0.36);
    final rightX = size.width - labelWidth - labelGap - node;

    // Starting at the top keeps every band flowing down, clear of the labels.
    var leftY = head;
    var labelX = 0.0;
    final starts = <(double, double, Color)>[];
    for (final (name, amount, color) in flow.sources) {
      final h = amount * scale;
      canvas.drawRect(Rect.fromLTWH(0, leftY, node, h), Paint()..color = color);
      final t = _label('$name ${Money.rupees(amount)}', Money.meta.copyWith(color: color), maxWidth: size.width - labelX);
      t.paint(canvas, Offset(labelX, 0));
      labelX += t.width + 16;
      starts.add((leftY, h, color));
      leftY += h;
    }

    var source = 0, usedInSource = 0.0;
    var rightY = head;
    for (final (name, amount, color) in flow.uses) {
      final h = amount * scale;
      final y = rightY + slot / 2;
      var remaining = h, target = y;
      while (remaining > 0.01 && source < starts.length) {
        final (sy, sh, _) = starts[source];
        final part = math.min(remaining, sh - usedInSource);
        final a = sy + usedInSource;
        final mid = (node + rightX) / 2;
        canvas.drawPath(
          Path()
            ..moveTo(node, a)
            ..cubicTo(mid, a, mid, target, rightX, target)
            ..lineTo(rightX, target + part)
            ..cubicTo(mid, target + part, mid, a + part, node, a + part)
            ..close(),
          Paint()..color = color.withValues(alpha: 0.4),
        );
        remaining -= part;
        target += part;
        usedInSource += part;
        if (sh - usedInSource < 0.01) {
          source++;
          usedInSource = 0;
        }
      }
      canvas.drawRect(Rect.fromLTWH(rightX, y, node, math.max(h, 1)), Paint()..color = color);
      final x = rightX + node + labelGap;
      final centre = y + h / 2;
      _label(name, Money.caption.copyWith(color: Money.text), maxWidth: labelWidth).paint(canvas, Offset(x, centre - 20));
      _label(Money.rupees(amount), Money.number(13, weight: 600, color: Money.secondary), maxWidth: labelWidth)
          .paint(canvas, Offset(x, centre));
      rightY += h + slot;
    }
  }

  @override
  bool shouldRepaint(_FlowPainter old) => old.flow != flow;
}

/// Spending per month. The selected month is highlighted; tap another to select it.
class MonthBars extends StatelessWidget {
  final List<MonthlyTrendPoint> months;
  final DateTime selected;
  final ValueChanged<DateTime> onSelect;
  const MonthBars({super.key, required this.months, required this.selected, required this.onSelect});

  @override
  Widget build(BuildContext context) {
    final highest = months.fold<double>(1, (m, p) => math.max(m, p.outflow));
    final dense = months.length > 6;
    return SizedBox(
      height: 136 + MediaQuery.textScalerOf(context).scale(16) * 2,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          for (final p in months)
            Expanded(
              child: Semantics(
                button: true,
                selected: p.month == selected,
                label: '${DateFormat('MMMM yyyy').format(p.month)}, ${p.hasData ? '${Money.rupees(p.outflow)} spent' : 'nothing recorded'}',
                child: ExcludeSemantics(
                  child: InkWell(
                    onTap: () => onSelect(p.month),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        if (p.hasData && (!dense || p.month == selected))
                          Text(_short(p.outflow), style: Money.meta, maxLines: 1, softWrap: false, overflow: TextOverflow.visible),
                        const SizedBox(height: 4),
                        Container(
                          height: p.hasData ? math.max(2, p.outflow / highest * 120) : 1,
                          margin: const EdgeInsets.symmetric(horizontal: 4),
                          decoration: BoxDecoration(
                            gradient: p.month == selected ? Money.orange : null,
                            color: p.month == selected ? null : Money.raised,
                            borderRadius: BorderRadius.circular(p.hasData ? 8 : 0),
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(DateFormat(dense ? 'MMMMM' : 'MMM').format(p.month),
                            style: Money.meta.copyWith(color: p.month == selected ? Money.text : Money.muted)),
                      ],
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
