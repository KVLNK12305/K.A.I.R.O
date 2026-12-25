import 'dart:math' as math;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import '../../../core/services/ledger_service.dart';
import '../../../core/services/streak_service.dart';
import '../../finance/widgets/category_style.dart';
import '../../finance/widgets/money_motion.dart';
import '../../finance/widgets/money_style.dart';
import 'time_style.dart';

/// How full the rest of the week is, from Raw to Burnt.
class CookedMeter extends StatelessWidget {
  final LedgerBreakdown week;
  final TimeLeft left;
  const CookedMeter(this.week, this.left, {super.key});

  static Color colorOf(CookedLevel level) => switch (level) {
        CookedLevel.raw => Money.neutral,
        CookedLevel.simmering || CookedLevel.wellDone => Money.accent,
        CookedLevel.cooked || CookedLevel.burnt => Money.problem,
      };

  @override
  Widget build(BuildContext context) {
    final level = left.level;
    final percent = left.waking <= 0 && left.booked > 0 ? 'No waking hours left' : '${(left.share * 100).round()}% booked';
    final large = MediaQuery.textScalerOf(context).scale(10) > 14;
    final gauge = SizedBox(
      width: 112,
      height: 64,
      child: TweenAnimationBuilder<double>(
        tween: Tween(end: left.share.clamp(0, 1).toDouble()),
        duration: motion(context, 300),
        curve: Curves.easeOutCubic,
        builder: (_, share, _) => CustomPaint(painter: _Gauge(share, colorOf(level), Money.hairline)),
      ),
    );
    final words = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('How cooked are you?', style: Money.meta),
        Text(level.label, style: Money.number(28, weight: 800)),
        Text('$percent. ${level.meaning}.', style: Money.caption),
      ],
    );
    return Semantics(
      button: true,
      child: MoneyCard(
        padding: EdgeInsets.zero,
        child: InkWell(
          onTap: () => _explain(context),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: large
                ? Column(crossAxisAlignment: CrossAxisAlignment.start, children: [gauge, const SizedBox(height: 12), words])
                : Row(children: [gauge, const SizedBox(width: 16), Expanded(child: words)]),
          ),
        ),
      ),
    );
  }

  void _explain(BuildContext context) => showMoneySheet<void>(
        context,
        title: 'How this is worked out',
        note: 'Of the waking hours left until Sunday night, how many are already booked. Sleep and meals come out first.'
            '${week.calendarConnected ? '' : ' Your calendar isn’t counted right now.'}',
        child: MoneyGroup([
          HoursRow(Icons.wb_sunny_outlined, Money.neutral, title: 'Waking hours left', value: hoursText(left.waking)),
          HoursRow(TimePart.calendar.icon, TimePart.calendar.color, title: 'Calendar and commitments', value: hoursText(left.booked)),
        ]),
      );
}

/// A half circle in four parts, one for each level up to full.
class _Gauge extends CustomPainter {
  final double share;
  final Color color;
  final Color track;
  const _Gauge(this.share, this.color, this.track);

  static const _gap = 0.06;

  @override
  void paint(Canvas canvas, Size size) {
    const width = 12.0;
    final radius = math.min(size.width / 2, size.height) - width / 2;
    final box = Rect.fromCircle(center: Offset(size.width / 2, size.height - 2), radius: radius);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = width;
    const part = math.pi / 4;
    for (var i = 0; i < 4; i++) {
      final from = math.pi + i * part + _gap / 2;
      canvas.drawArc(box, from, part - _gap, false, paint..color = track);
      final filled = (share * 4 - i).clamp(0.0, 1.0);
      if (filled > 0) canvas.drawArc(box, from, (part - _gap) * filled, false, paint..color = color);
    }
  }

  @override
  bool shouldRepaint(_Gauge old) => old.share != share || old.color != color || old.track != track;
}

/// Days in a row with everything planned done, this week's days, and the next length to reach.
class StreakMeter extends ConsumerWidget {
  final DateTime now;
  const StreakMeter(this.now, {super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final loaded = ref.watch(streakRecordProvider);
    final streak = loaded.value;
    if (streak == null) {
      return MoneyCard(
        child: loaded.hasError
            ? Text('Couldn’t load your streak', style: Money.caption.copyWith(color: Money.problem))
            : const SkeletonBlock(width: 160, height: 28),
      );
    }
    final done = streak.isDone(now);
    final toGo = streak.next - streak.current;
    return MoneyCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Streak', style: Money.meta),
          Text(streak.current == 1 ? '1 day' : '${streak.current} days', style: Money.number(28, weight: 800)),
          Text(
            done
                ? 'Today is done. Your best is ${streak.best}.'
                : streak.current == 0
                    ? 'Finish today’s priorities to start one'
                    : 'Finish today’s priorities to make it ${streak.current + 1}',
            style: Money.caption,
          ),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [for (var i = 1; i <= 7; i++) _day(streak, DateTime(now.year, now.month, now.day + i - now.weekday))],
          ),
          const SizedBox(height: 12),
          MoneyBar(streak.current / streak.next, Money.accent),
          const SizedBox(height: 4),
          Text('$toGo more to reach ${streak.next} days', style: Money.meta),
        ],
      ),
    );
  }

  Widget _day(StreakRecord streak, DateTime day) {
    final today = DateTime(now.year, now.month, now.day);
    final done = streak.isDone(day);
    final state = done ? 'done' : (day.isBefore(today) ? 'missed' : (day == today ? 'not done yet' : 'still to come'));
    return Semantics(
      label: '${DateFormat('EEEE').format(day)}, $state',
      excludeSemantics: true,
      child: Column(
        children: [
          Container(
            width: 28,
            height: 28,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: done ? Money.accent : null,
              border: done ? null : Border.all(color: day == today ? Money.accent : Money.hairline, width: 2),
            ),
            child: done
                ? Icon(Icons.check_rounded, size: 18, color: inkOn(Money.accent))
                : day.isBefore(today)
                    ? Icon(Icons.close_rounded, size: 14, color: Money.muted)
                    : null,
          ),
          const SizedBox(height: 4),
          Text(DateFormat('EEEEE').format(day),
              textScaler: TextScaler.noScaling, style: Money.meta.copyWith(color: day == today ? Money.text : null)),
        ],
      ),
    );
  }
}
