import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:smart_organizer/app/theme/app_tokens.dart';
import 'package:smart_organizer/core/i18n/app_strings.dart';
import 'package:smart_organizer/core/motion/express_motion.dart';
import 'package:smart_organizer/core/utils/date_utils.dart';
import 'package:smart_organizer/core/utils/formatters.dart';
import 'package:smart_organizer/core/widgets/express_card.dart';
import 'package:smart_organizer/features/stock/data/stock_movement.dart';

class _MonthActivityPoint {
  final String monthKey;
  final String label;
  double inQty = 0;
  double outQty = 0;

  _MonthActivityPoint({required this.monthKey, required this.label});
}

/// 6-month Stock IN vs OUT bar chart rendered with `fl_chart`.
class StockActivityChart extends StatelessWidget {
  const StockActivityChart({
    super.key,
    required this.movements,
    required this.strings,
  });

  final List<StockMovement> movements;
  final AppStrings strings;

  List<_MonthActivityPoint> _buildPoints() {
    final now = DateTime.now();
    final points = <_MonthActivityPoint>[];
    final byKey = <String, _MonthActivityPoint>{};

    for (var offset = 5; offset >= 0; offset--) {
      final d = DateTime(now.year, now.month - offset, 1);
      final key = AppDateUtils.monthKey(d);
      final label = AppDateUtils.formatMonthYear(
        d.year,
        d.month,
        hindi: strings.hindi,
      ).split(' ').first;
      final pt = _MonthActivityPoint(monthKey: key, label: label);
      points.add(pt);
      byKey[key] = pt;
    }

    for (final mv in movements) {
      if (mv.dateKey.length < 7) continue;
      final mKey = mv.dateKey.substring(0, 7);
      final pt = byKey[mKey];
      if (pt == null) continue;
      switch (mv.type) {
        case MovementType.opening:
        case MovementType.inPurchase:
        case MovementType.returnIn:
        case MovementType.transferIn:
          pt.inQty += mv.quantity;
        case MovementType.outIssue:
        case MovementType.transferOut:
          pt.outQty += mv.quantity;
        case MovementType.adjustment:
          if (mv.signedDelta >= 0) {
            pt.inQty += mv.signedDelta;
          } else {
            pt.outQty += mv.signedDelta.abs();
          }
      }
    }
    return points;
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final scheme = context.colors;
    final points = _buildPoints();

    var maxVal = 10.0;
    var sumIn = 0.0;
    var sumOut = 0.0;
    for (final p in points) {
      sumIn += p.inQty;
      sumOut += p.outQty;
      maxVal = math.max(maxVal, math.max(p.inQty, p.outQty));
    }
    final topY = (maxVal * 1.2).ceilToDouble();

    return ExpressCard(
      padding: const EdgeInsets.fromLTRB(16, 15, 16, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Icon(LucideIcons.chartColumn, size: 16, color: scheme.primary),
              const SizedBox(width: 7),
              Expanded(
                child: Text(
                  strings.stockChartTitle,
                  style: const TextStyle(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 14,
            runSpacing: 6,
            children: <Widget>[
              _LegendDot(
                color: tokens.inStock,
                label: 'IN: ${AppFormatters.formatNumber(sumIn)}',
              ),
              _LegendDot(
                color: tokens.lowStock,
                label: 'OUT: ${AppFormatters.formatNumber(sumOut)}',
              ),
            ],
          ),
          const SizedBox(height: 14),
          SizedBox(
            height: 175,
            child: BarChart(
              duration: Express.normal,
              curve: Express.settle,
              BarChartData(
                maxY: topY,
                alignment: BarChartAlignment.spaceAround,
                gridData: FlGridData(
                  show: true,
                  drawVerticalLine: false,
                  horizontalInterval: topY / 3,
                  getDrawingHorizontalLine: (_) =>
                      FlLine(color: tokens.cardBorder, strokeWidth: 1),
                ),
                borderData: FlBorderData(show: false),
                barTouchData: BarTouchData(
                  enabled: true,
                  touchTooltipData: BarTouchTooltipData(
                    getTooltipItem: (group, groupIndex, rod, rodIndex) {
                      final label = rodIndex == 0 ? 'IN' : 'OUT';
                      return BarTooltipItem(
                        '$label\n${AppFormatters.formatNumber(rod.toY)}',
                        const TextStyle(
                          color: Colors.white,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                        ),
                      );
                    },
                  ),
                ),
                titlesData: FlTitlesData(
                  topTitles: const AxisTitles(
                    sideTitles: SideTitles(showTitles: false),
                  ),
                  rightTitles: const AxisTitles(
                    sideTitles: SideTitles(showTitles: false),
                  ),
                  leftTitles: const AxisTitles(
                    sideTitles: SideTitles(showTitles: false),
                  ),
                  bottomTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      getTitlesWidget: (value, meta) {
                        final idx = value.toInt();
                        if (idx < 0 || idx >= points.length) {
                          return const SizedBox.shrink();
                        }
                        return Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: Text(
                            points[idx].label,
                            style: TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                              color: tokens.muted,
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ),
                barGroups: <BarChartGroupData>[
                  for (var i = 0; i < points.length; i++)
                    BarChartGroupData(
                      x: i,
                      barsSpace: 4,
                      barRods: <BarChartRodData>[
                        BarChartRodData(
                          toY: points[i].inQty,
                          width: 9,
                          color: tokens.inStock,
                          borderRadius: const BorderRadius.vertical(
                            top: Radius.circular(4),
                          ),
                        ),
                        BarChartRodData(
                          toY: points[i].outQty,
                          width: 9,
                          color: tokens.lowStock,
                          borderRadius: const BorderRadius.vertical(
                            top: Radius.circular(4),
                          ),
                        ),
                      ],
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _LegendDot extends StatelessWidget {
  const _LegendDot({required this.color, required this.label});

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Container(
          width: 9,
          height: 9,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 6),
        Text(
          label,
          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
        ),
      ],
    );
  }
}
