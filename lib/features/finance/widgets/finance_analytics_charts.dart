import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../../core/services/finance/finance_analytics_service.dart';
import '../../../core/theme/kairo_design_system.dart';

class FinanceAnalyticsSection extends StatelessWidget {
  final FinanceAnalyticsSnapshot snapshot;
  final int windowMonths;
  final ValueChanged<int> onChangeWindowMonths;
  final ValueChanged<DateTime> onSelectMonth;
  final NumberFormat currencyFormat;

  const FinanceAnalyticsSection({
    super.key,
    required this.snapshot,
    required this.windowMonths,
    required this.onChangeWindowMonths,
    required this.onSelectMonth,
    required this.currencyFormat,
  });

  static const List<Color> _donutPalette = [
    KairoTheme.warning,
    KairoTheme.recommended,
    KairoTheme.observed,
    KairoTheme.success,
    KairoTheme.inferred,
    KairoTheme.textMuted,
  ];

  @override
  Widget build(BuildContext context) {
    final titleMonth = DateFormat('MMM yyyy').format(snapshot.anchorMonth).toUpperCase();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        KairoSectionHeader(
          title: "ANALYSES & GRAPHS ($windowMonths M)",
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              _windowChip(6),
              const SizedBox(width: 6),
              _windowChip(12),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: KairoTheme.xl),
          child: !snapshot.hasAnyData
              ? const KairoCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        "NO MULTI-MONTH DATA YET",
                        style: TextStyle(
                          color: KairoTheme.textMuted,
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                          fontFamily: 'monospace',
                        ),
                      ),
                      SizedBox(height: 4),
                      Text(
                        "Tap SYNC SMS (6M+) or IMPORT CSV above to scrape bank/UPI history and render trend graphs.",
                        style: TextStyle(color: KairoTheme.textFaint, fontSize: 11),
                      ),
                    ],
                  ),
                )
              : Column(
                  children: [
                    // 1. Quantitative Ratios Strip
                    _buildInsightsStrip(),
                    const SizedBox(height: KairoTheme.md),

                    // 2. 6M / 12M Cash Flow Trend Bar Graph
                    KairoCard(
                      padding: const EdgeInsets.all(KairoTheme.md),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                "${windowMonths}M CASH FLOW TREND",
                                style: const TextStyle(
                                  color: KairoTheme.textMuted,
                                  fontSize: 9,
                                  fontWeight: FontWeight.w800,
                                  fontFamily: 'monospace',
                                  letterSpacing: 0.9,
                                ),
                              ),
                              Row(
                                children: [
                                  _legendDot(KairoTheme.success, "IN"),
                                  const SizedBox(width: 8),
                                  _legendDot(KairoTheme.warning, "OUT"),
                                  const SizedBox(width: 8),
                                  _legendDot(KairoTheme.observed, "INV"),
                                ],
                              ),
                            ],
                          ),
                          const SizedBox(height: KairoTheme.md),
                          SizedBox(
                            height: 155,
                            width: double.infinity,
                            child: CustomPaint(
                              painter: _CashFlowBarPainter(
                                points: snapshot.monthlyTrend,
                                anchorMonth: snapshot.anchorMonth,
                                averageBurn: snapshot.averageMonthlyBurn,
                              ),
                            ),
                          ),
                          const SizedBox(height: KairoTheme.sm),
                          // Tap-to-jump month strip matching the chart columns
                          Row(
                            children: snapshot.monthlyTrend.map((pt) {
                              final isSelected = pt.month.year == snapshot.anchorMonth.year &&
                                  pt.month.month == snapshot.anchorMonth.month;
                              final label = DateFormat('MMM').format(pt.month).toUpperCase();
                              return Expanded(
                                child: GestureDetector(
                                  onTap: () => onSelectMonth(pt.month),
                                  behavior: HitTestBehavior.opaque,
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(vertical: 4),
                                    child: Text(
                                      label,
                                      textAlign: TextAlign.center,
                                      style: TextStyle(
                                        color: isSelected
                                            ? KairoTheme.recommended
                                            : (pt.hasData ? KairoTheme.textSecondary : KairoTheme.textFaint),
                                        fontSize: windowMonths > 6 ? 8 : 9,
                                        fontWeight: isSelected ? FontWeight.w900 : FontWeight.w700,
                                        fontFamily: 'monospace',
                                      ),
                                    ),
                                  ),
                                ),
                              );
                            }).toList(),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: KairoTheme.md),

                    // 3. Daily Burn Rhythm & Cumulative Curve for Selected Month
                    KairoCard(
                      padding: const EdgeInsets.all(KairoTheme.md),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                "DAILY BURN CURVE • $titleMonth",
                                style: const TextStyle(
                                  color: KairoTheme.textMuted,
                                  fontSize: 9,
                                  fontWeight: FontWeight.w800,
                                  fontFamily: 'monospace',
                                  letterSpacing: 0.9,
                                ),
                              ),
                              if (snapshot.peakSpendDay != null && snapshot.peakSpendAmount > 0)
                                Text(
                                  "PEAK D${snapshot.peakSpendDay}: ${currencyFormat.format(snapshot.peakSpendAmount)}",
                                  style: const TextStyle(
                                    color: KairoTheme.recommended,
                                    fontSize: 9,
                                    fontWeight: FontWeight.w800,
                                    fontFamily: 'monospace',
                                  ),
                                ),
                            ],
                          ),
                          const SizedBox(height: KairoTheme.md),
                          SizedBox(
                            height: 115,
                            width: double.infinity,
                            child: CustomPaint(
                              painter: _DailySpendPainter(
                                series: snapshot.dailySpendSeries,
                              ),
                            ),
                          ),
                          const SizedBox(height: 6),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              const Text(
                                "DAY 1",
                                style: TextStyle(color: KairoTheme.textFaint, fontSize: 8, fontFamily: 'monospace'),
                              ),
                              Text(
                                "CUMULATIVE: ${currencyFormat.format(snapshot.dailySpendSeries.isNotEmpty ? snapshot.dailySpendSeries.last.cumulativeAmount : 0)}",
                                style: const TextStyle(
                                  color: KairoTheme.textSecondary,
                                  fontSize: 8,
                                  fontWeight: FontWeight.w700,
                                  fontFamily: 'monospace',
                                ),
                              ),
                              Text(
                                "DAY ${snapshot.dailySpendSeries.length}",
                                style: const TextStyle(color: KairoTheme.textFaint, fontSize: 8, fontFamily: 'monospace'),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: KairoTheme.md),

                    // 4. Category Ring Donut + Window Spend Mix
                    if (snapshot.topCategories.isNotEmpty) ...[
                      _buildCategoryDonutCard(),
                      const SizedBox(height: KairoTheme.md),
                    ],

                    // 5. Top Merchants / Payees + Channel Mix
                    if (snapshot.topMerchants.isNotEmpty) _buildMerchantsAndChannelsCard(),
                  ],
                ),
        ),
      ],
    );
  }

  Widget _windowChip(int months) {
    final active = windowMonths == months;
    return GestureDetector(
      onTap: () => onChangeWindowMonths(months),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
          color: active ? KairoTheme.textPrimary : KairoTheme.surfaceElevated,
          borderRadius: BorderRadius.circular(4),
          border: Border.all(color: active ? KairoTheme.textPrimary : KairoTheme.border),
        ),
        child: Text(
          "${months}M",
          style: TextStyle(
            color: active ? Colors.black : KairoTheme.textMuted,
            fontSize: 9,
            fontWeight: FontWeight.w900,
            fontFamily: 'monospace',
          ),
        ),
      ),
    );
  }

  Widget _legendDot(Color color, String label) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 6,
          height: 6,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 4),
        Text(
          label,
          style: const TextStyle(
            color: KairoTheme.textMuted,
            fontSize: 8,
            fontWeight: FontWeight.w700,
            fontFamily: 'monospace',
          ),
        ),
      ],
    );
  }

  Widget _buildInsightsStrip() {
    final savingsStr = snapshot.savingsRatePercent != null
        ? "${snapshot.savingsRatePercent!.toStringAsFixed(0)}%"
        : "—";
    final savingsColor = snapshot.savingsRatePercent == null
        ? KairoTheme.textMuted
        : (snapshot.savingsRatePercent! >= 0 ? KairoTheme.success : KairoTheme.warning);

    String momStr = "—";
    Color momColor = KairoTheme.textMuted;
    if (snapshot.momBurnDeltaPercent != null) {
      final d = snapshot.momBurnDeltaPercent!;
      final sign = d >= 0 ? "+" : "";
      momStr = "$sign${d.toStringAsFixed(0)}%";
      momColor = d <= 0 ? KairoTheme.success : KairoTheme.warning;
    }

    return Row(
      children: [
        Expanded(
          child: _metricTile(
            label: "AVG BURN/MO",
            value: currencyFormat.format(snapshot.averageMonthlyBurn),
            color: KairoTheme.textPrimary,
          ),
        ),
        const SizedBox(width: KairoTheme.sm),
        Expanded(
          child: _metricTile(
            label: "DAILY RUN",
            value: currencyFormat.format(snapshot.dailyRunRate),
            color: KairoTheme.recommended,
          ),
        ),
        const SizedBox(width: KairoTheme.sm),
        Expanded(
          child: _metricTile(
            label: "SAVINGS",
            value: savingsStr,
            color: savingsColor,
          ),
        ),
        const SizedBox(width: KairoTheme.sm),
        Expanded(
          child: _metricTile(
            label: "MoM BURN",
            value: momStr,
            color: momColor,
          ),
        ),
      ],
    );
  }

  Widget _metricTile({
    required String label,
    required String value,
    required Color color,
  }) {
    return KairoCard(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(
              color: KairoTheme.textMuted,
              fontSize: 7,
              fontWeight: FontWeight.w800,
              fontFamily: 'monospace',
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              style: TextStyle(
                color: color,
                fontSize: 13,
                fontWeight: FontWeight.w900,
                fontFamily: 'monospace',
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCategoryDonutCard() {
    final top = snapshot.topCategories.take(6).toList();
    return KairoCard(
      padding: const EdgeInsets.all(KairoTheme.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            "${windowMonths}M CATEGORY MIX • TOTAL ${currencyFormat.format(snapshot.windowTotalOutflow)}",
            style: const TextStyle(
              color: KairoTheme.textMuted,
              fontSize: 9,
              fontWeight: FontWeight.w800,
              fontFamily: 'monospace',
              letterSpacing: 0.9,
            ),
          ),
          const SizedBox(height: KairoTheme.md),
          Row(
            children: [
              SizedBox(
                width: 96,
                height: 96,
                child: CustomPaint(
                  painter: _CategoryDonutPainter(
                    slices: top,
                    palette: _donutPalette,
                  ),
                ),
              ),
              const SizedBox(width: KairoTheme.lg),
              Expanded(
                child: Column(
                  children: List.generate(top.length, (i) {
                    final cat = top[i];
                    final color = _donutPalette[i % _donutPalette.length];
                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 2),
                      child: Row(
                        children: [
                          Container(
                            width: 7,
                            height: 7,
                            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              cat.category.toUpperCase(),
                              style: const TextStyle(
                                color: KairoTheme.textPrimary,
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                                fontFamily: 'monospace',
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Text(
                            "${cat.sharePercent.toStringAsFixed(0)}%",
                            style: const TextStyle(
                              color: KairoTheme.textMuted,
                              fontSize: 9,
                              fontFamily: 'monospace',
                            ),
                          ),
                          const SizedBox(width: 6),
                          Text(
                            currencyFormat.format(cat.amount),
                            style: const TextStyle(
                              color: KairoTheme.textSecondary,
                              fontSize: 10,
                              fontWeight: FontWeight.w800,
                              fontFamily: 'monospace',
                            ),
                          ),
                        ],
                      ),
                    );
                  }),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildMerchantsAndChannelsCard() {
    return KairoCard(
      padding: const EdgeInsets.all(KairoTheme.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            "TOP PAYEES (${windowMonths}M WINDOW)",
            style: const TextStyle(
              color: KairoTheme.textMuted,
              fontSize: 9,
              fontWeight: FontWeight.w800,
              fontFamily: 'monospace',
              letterSpacing: 0.9,
            ),
          ),
          const SizedBox(height: KairoTheme.sm),
          ...snapshot.topMerchants.take(5).map((m) {
            final prefix = m.emoji.isNotEmpty ? "${m.emoji} " : "";
            return Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      "$prefix${m.merchant}",
                      style: const TextStyle(
                        color: KairoTheme.textPrimary,
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  Text(
                    "${m.txnCount}x • ${m.sharePercent.toStringAsFixed(0)}%",
                    style: const TextStyle(
                      color: KairoTheme.textMuted,
                      fontSize: 9,
                      fontFamily: 'monospace',
                    ),
                  ),
                  const SizedBox(width: 10),
                  Text(
                    currencyFormat.format(m.totalSpend),
                    style: const TextStyle(
                      color: KairoTheme.warning,
                      fontSize: 11,
                      fontWeight: FontWeight.w900,
                      fontFamily: 'monospace',
                    ),
                  ),
                ],
              ),
            );
          }),
          if (snapshot.channelBreakdown.isNotEmpty) ...[
            const KairoDivider(verticalMargin: KairoTheme.sm),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: snapshot.channelBreakdown.map((ch) {
                return Container(
                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                  decoration: BoxDecoration(
                    color: KairoTheme.surfaceElevated,
                    borderRadius: BorderRadius.circular(4),
                    border: Border.all(color: KairoTheme.border),
                  ),
                  child: Text(
                    "${ch.channel}: ${ch.sharePercent.toStringAsFixed(0)}%",
                    style: const TextStyle(
                      color: KairoTheme.textSecondary,
                      fontSize: 8,
                      fontWeight: FontWeight.w700,
                      fontFamily: 'monospace',
                    ),
                  ),
                );
              }).toList(),
            ),
          ],
        ],
      ),
    );
  }
}

class _CashFlowBarPainter extends CustomPainter {
  final List<MonthlyTrendPoint> points;
  final DateTime anchorMonth;
  final double averageBurn;

  const _CashFlowBarPainter({
    required this.points,
    required this.anchorMonth,
    required this.averageBurn,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (points.isEmpty) return;

    double maxVal = averageBurn;
    for (final p in points) {
      if (p.inflow > maxVal) maxVal = p.inflow;
      if (p.outflow > maxVal) maxVal = p.outflow;
      if (p.invested > maxVal) maxVal = p.invested;
    }
    if (maxVal <= 0) maxVal = 1.0;

    final gridPaint = Paint()
      ..color = KairoTheme.border
      ..strokeWidth = 1;

    // 3 subtle horizontal gridlines
    for (int i = 1; i <= 3; i++) {
      final y = size.height * (1 - i / 3);
      canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
    }

    // Average burn dashed line
    if (averageBurn > 0) {
      final avgY = size.height * (1 - (averageBurn / maxVal).clamp(0.0, 1.0));
      final avgPaint = Paint()
        ..color = KairoTheme.recommended.withValues(alpha: 0.6)
        ..strokeWidth = 1.2;
      double x = 0;
      while (x < size.width) {
        canvas.drawLine(Offset(x, avgY), Offset(math.min(x + 4, size.width), avgY), avgPaint);
        x += 8;
      }
    }

    final slotWidth = size.width / points.length;
    final barWidth = math.max(4.0, math.min(11.0, slotWidth * 0.28));

    final inPaint = Paint()..color = KairoTheme.success;
    final outPaint = Paint()..color = KairoTheme.warning;
    final invPaint = Paint()..color = KairoTheme.observed;
    final selectedBg = Paint()..color = KairoTheme.surfaceElevated;

    for (int i = 0; i < points.length; i++) {
      final p = points[i];
      final slotLeft = i * slotWidth;
      final centerX = slotLeft + slotWidth / 2;

      final isSelected = p.month.year == anchorMonth.year && p.month.month == anchorMonth.month;
      if (isSelected) {
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(slotLeft + 2, 0, slotWidth - 4, size.height),
            const Radius.circular(4),
          ),
          selectedBg,
        );
      }

      if (p.inflow > 0) {
        final h = math.max(2.0, (p.inflow / maxVal).clamp(0.0, 1.0) * (size.height - 6));
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(centerX - barWidth - 1.5, size.height - h, barWidth, h),
            const Radius.circular(2),
          ),
          inPaint,
        );
      }

      if (p.outflow > 0) {
        final h = math.max(2.0, (p.outflow / maxVal).clamp(0.0, 1.0) * (size.height - 6));
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(centerX + 1.5, size.height - h, barWidth, h),
            const Radius.circular(2),
          ),
          outPaint,
        );
      }

      if (p.invested > 0) {
        final y = size.height - math.max(3.0, (p.invested / maxVal).clamp(0.0, 1.0) * (size.height - 6));
        canvas.drawCircle(Offset(centerX, y), 3.0, invPaint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _CashFlowBarPainter oldDelegate) {
    return oldDelegate.points != points ||
        oldDelegate.anchorMonth != anchorMonth ||
        oldDelegate.averageBurn != averageBurn;
  }
}

class _DailySpendPainter extends CustomPainter {
  final List<DailySpendPoint> series;

  const _DailySpendPainter({required this.series});

  @override
  void paint(Canvas canvas, Size size) {
    if (series.isEmpty) return;

    double maxDaily = 0.0;
    double maxCum = 0.0;
    for (final p in series) {
      if (p.amount > maxDaily) maxDaily = p.amount;
      if (p.cumulativeAmount > maxCum) maxCum = p.cumulativeAmount;
    }

    final basePaint = Paint()
      ..color = KairoTheme.border
      ..strokeWidth = 1;
    canvas.drawLine(Offset(0, size.height - 1), Offset(size.width, size.height - 1), basePaint);

    if (maxDaily <= 0 && maxCum <= 0) return;

    final colWidth = size.width / series.length;
    final barPaint = Paint()..color = KairoTheme.warning.withValues(alpha: 0.72);
    final linePaint = Paint()
      ..color = KairoTheme.recommended
      ..strokeWidth = 1.8
      ..style = PaintingStyle.stroke;

    final cumPath = Path();
    for (int i = 0; i < series.length; i++) {
      final pt = series[i];
      final xCenter = (i + 0.5) * colWidth;

      if (pt.amount > 0 && maxDaily > 0) {
        final barH = math.max(2.0, (pt.amount / maxDaily) * (size.height * 0.85));
        final w = math.max(2.0, colWidth * 0.58);
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(xCenter - w / 2, size.height - barH, w, barH),
            const Radius.circular(1.5),
          ),
          barPaint,
        );
      }

      if (maxCum > 0) {
        final cumY = size.height - 2 - (pt.cumulativeAmount / maxCum) * (size.height - 8);
        if (i == 0) {
          cumPath.moveTo(xCenter, cumY);
        } else {
          cumPath.lineTo(xCenter, cumY);
        }
      }
    }

    if (maxCum > 0) {
      canvas.drawPath(cumPath, linePaint);
    }
  }

  @override
  bool shouldRepaint(covariant _DailySpendPainter oldDelegate) {
    return oldDelegate.series != series;
  }
}

class _CategoryDonutPainter extends CustomPainter {
  final List<CategoryShare> slices;
  final List<Color> palette;

  const _CategoryDonutPainter({
    required this.slices,
    required this.palette,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final total = slices.fold<double>(0.0, (s, c) => s + c.amount);
    final center = Offset(size.width / 2, size.height / 2);
    final radius = math.min(size.width, size.height) / 2 - 6;
    final stroke = 13.0;

    if (total <= 0) {
      final emptyPaint = Paint()
        ..color = KairoTheme.border
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke;
      canvas.drawCircle(center, radius, emptyPaint);
      return;
    }

    double startAngle = -math.pi / 2;
    for (int i = 0; i < slices.length; i++) {
      final sweep = (slices[i].amount / total) * (math.pi * 2);
      final paint = Paint()
        ..color = palette[i % palette.length]
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..strokeCap = StrokeCap.butt;
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius),
        startAngle,
        math.max(0.04, sweep - 0.03),
        false,
        paint,
      );
      startAngle += sweep;
    }
  }

  @override
  bool shouldRepaint(covariant _CategoryDonutPainter oldDelegate) {
    return oldDelegate.slices != slices;
  }
}
