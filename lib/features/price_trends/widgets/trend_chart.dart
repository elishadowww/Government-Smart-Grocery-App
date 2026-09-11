import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/app_colors.dart';
import '../../../core/localization/app_strings.dart';

class TrendChart extends ConsumerWidget {
  final List<Map<String, dynamic>> records;

  /// Chronological order to plot points in — earliest-to-latest when true,
  /// latest-to-earliest when false. Lets the trend detail screen's
  /// ascending/descending toggle control which end of the date range the
  /// chart is anchored to.
  final bool ascending;

  const TrendChart({super.key, required this.records, this.ascending = true});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final validRecords = records
        .where((r) => ((r['price'] as num?) ?? 0) > 0)
        .toList();

    // Group by date so a date with many branch entries doesn't crowd out
    // other dates or eat the whole sample window — each date becomes one
    // point (averaged across whatever branches reported that day), and we
    // keep the individual branch records so a tap can show which store(s)
    // made up that point.
    final Map<String, List<Map<String, dynamic>>> recordsByDate = {};
    for (final r in validRecords) {
      final dateKey = r['date'].toString().split(' ').first;
      recordsByDate.putIfAbsent(dateKey, () => []).add(r);
    }

    final sortedDatesAsc = recordsByDate.keys.toList()..sort();
    final windowDatesAsc = sortedDatesAsc.length > 7
        ? sortedDatesAsc.sublist(sortedDatesAsc.length - 7)
        : sortedDatesAsc;
    final displayDates = ascending
        ? windowDatesAsc
        : windowDatesAsc.reversed.toList();

    final List<double> prices = [];
    final List<String> dateLabels = [];
    final List<List<Map<String, dynamic>>> pointDetails = [];

    for (final d in displayDates) {
      final entries = recordsByDate[d]!;
      final avg =
          entries
              .map((e) => (e['price'] as num).toDouble())
              .reduce((a, b) => a + b) /
          entries.length;
      prices.add(avg);
      final date = DateTime.tryParse(d);
      dateLabels.add(date == null ? '' : '${date.day}/${date.month}');
      pointDetails.add(entries);
    }

    if (prices.length < 2) {
      return SizedBox(
        height: 180,
        child: Center(
          child: Text(
            ref.tr('not_enough_price_data_for_trend'),
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 13, color: Color(0xFF888888)),
          ),
        ),
      );
    }

    final double minP = prices.reduce(min);
    final double maxP = prices.reduce(max);

    final double minY = (minP - 1).floorToDouble().clamp(0, double.infinity);
    final double maxY = (maxP + 1).ceilToDouble();
    final double midY = (minY + maxY) / 2;

    return SizedBox(
      height: 180,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Y-Axis Labels
          Padding(
            padding: const EdgeInsets.only(bottom: 24.0),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  'RM${maxY.toInt()}',
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF555555),
                  ),
                ),
                Text(
                  'RM${midY.toInt()}',
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF555555),
                  ),
                ),
                Text(
                  'RM${minY.toInt()}',
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF555555),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          // Line Chart Canvas
          Expanded(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final chartSize = Size(
                  constraints.maxWidth,
                  constraints.maxHeight,
                );
                return GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTapUp: (details) {
                    final stepX = prices.length > 1
                        ? chartSize.width / (prices.length - 1)
                        : chartSize.width;
                    final index = (details.localPosition.dx / stepX)
                        .round()
                        .clamp(0, prices.length - 1);
                    _showPointDetail(
                      context,
                      ref,
                      displayDates[index],
                      pointDetails[index],
                    );
                  },
                  child: CustomPaint(
                    size: chartSize,
                    painter: _ChartPainter(
                      prices: prices,
                      minY: minY,
                      maxY: maxY,
                      monthLabels: dateLabels,
                      primaryGreen: AppColors.primary,
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  void _showPointDetail(
    BuildContext context,
    WidgetRef ref,
    String isoDate,
    List<Map<String, dynamic>> entries,
  ) {
    final date = DateTime.tryParse(isoDate);
    final formattedDate = date == null
        ? isoDate
        : '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}';

    final sortedEntries = List<Map<String, dynamic>>.from(entries)
      ..sort((a, b) => (a['price'] as num).compareTo(b['price'] as num));

    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (sheetContext) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(
                      Icons.calendar_today_outlined,
                      size: 16,
                      color: AppColors.primary,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      formattedDate,
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 15,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                for (final entry in sortedEntries) ...[
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.storefront_outlined,
                          size: 16,
                          color: Colors.grey,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            entry['store_name']?.toString() ??
                                entry['name']?.toString() ??
                                ref.tr('supermarket'),
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                        Text(
                          'RM${(entry['price'] as num).toStringAsFixed(2)}',
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 13,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }
}

class _ChartPainter extends CustomPainter {
  final List<double> prices;
  final double minY;
  final double maxY;
  final List<String> monthLabels;
  final Color primaryGreen;

  _ChartPainter({
    required this.prices,
    required this.minY,
    required this.maxY,
    required this.monthLabels,
    required this.primaryGreen,
  });

  @override
  void paint(Canvas canvas, Size size) {
    const double bottomPadding = 24.0;
    final double chartHeight = size.height - bottomPadding;
    final double chartWidth = size.width;

    final axisPaint = Paint()
      ..color = const Color(0xFFE0E0E0)
      ..strokeWidth = 1.2
      ..style = PaintingStyle.stroke;

    final gridPaint = Paint()
      ..color = const Color(0xFFE8E8E8)
      ..strokeWidth = 1.0
      ..style = PaintingStyle.stroke;

    final linePaint = Paint()
      ..color = primaryGreen
      ..strokeWidth = 2.0
      ..style = PaintingStyle.stroke;

    final dotPaint = Paint()
      ..color = primaryGreen
      ..style = PaintingStyle.fill;

    // 1. Draw Axis Box Line (L-Shape)
    canvas.drawLine(const Offset(0, 0), Offset(0, chartHeight), axisPaint);
    canvas.drawLine(
      Offset(0, chartHeight),
      Offset(chartWidth, chartHeight),
      axisPaint,
    );

    // 2. Draw Dashed Grid Lines (Top, Middle, Bottom)
    final yPositions = [0.0, chartHeight / 2, chartHeight];
    for (final y in yPositions) {
      _drawDashedLine(canvas, Offset(0, y), Offset(chartWidth, y), gridPaint);
    }

    // 3. Calculate Point Coordinates
    final range = (maxY - minY) == 0 ? 1.0 : (maxY - minY);
    final stepX = chartWidth / (prices.length - 1);
    final List<Offset> points = [];

    for (int i = 0; i < prices.length; i++) {
      final x = i * stepX;
      final normalizedY = (prices[i] - minY) / range;
      final y = chartHeight - (normalizedY * chartHeight);
      points.add(Offset(x, y));
    }

    // 4. Draw Straight Graph Line
    final path = Path();
    if (points.isNotEmpty) {
      path.moveTo(points[0].dx, points[0].dy);
      for (int i = 1; i < points.length; i++) {
        path.lineTo(points[i].dx, points[i].dy);
      }
      canvas.drawPath(path, linePaint);
    }

    // 5. Draw Dots & X-Axis Labels
    const textStyle = TextStyle(
      fontSize: 11,
      fontWeight: FontWeight.w600,
      color: Color(0xFF333333),
    );

    for (int i = 0; i < points.length; i++) {
      canvas.drawCircle(points[i], 3.5, dotPaint);

      if (i < monthLabels.length) {
        final textSpan = TextSpan(text: monthLabels[i], style: textStyle);
        final textPainter = TextPainter(
          text: textSpan,
          textDirection: TextDirection.ltr,
        )..layout();

        textPainter.paint(
          canvas,
          Offset(points[i].dx - (textPainter.width / 2), chartHeight + 6),
        );
      }
    }
  }

  void _drawDashedLine(Canvas canvas, Offset start, Offset end, Paint paint) {
    const double dashWidth = 4.0;
    const double dashSpace = 4.0;
    double currentX = start.dx;

    while (currentX < end.dx) {
      canvas.drawLine(
        Offset(currentX, start.dy),
        Offset(min(currentX + dashWidth, end.dx), start.dy),
        paint,
      );
      currentX += dashWidth + dashSpace;
    }
  }

  @override
  bool shouldRepaint(covariant _ChartPainter oldDelegate) => true;
}
