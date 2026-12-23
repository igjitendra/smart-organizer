import '../../features/stock/data/size_variant.dart';
import '../../features/stock/data/stock_movement.dart';
import '../utils/date_utils.dart';

/// Quick date-window presets for stock movement analytics and Challan PDF exports.
enum ReportDateRange { today, week7, days30, allTime }

/// Aggregated IN/OUT quantity, entry count, and monetary summary over a period.
class ReportPeriodSummary {
  const ReportPeriodSummary({
    required this.totalInQty,
    required this.totalOutQty,
    required this.entryCount,
    required this.totalMovementAmount,
  });

  final double totalInQty;
  final double totalOutQty;
  final int entryCount;
  final double totalMovementAmount;
}

/// Pure-Dart aggregator for Reports tab filters, KPI summaries, offcuts, and low-stock alerts.
abstract final class ReportCalculator {
  /// Filters [movements] to the inclusive calendar window described by [range].
  static List<StockMovement> filterMovementsByDate(
    List<StockMovement> movements,
    ReportDateRange range, {
    DateTime? now,
  }) {
    if (range == ReportDateRange.allTime) {
      return List<StockMovement>.unmodifiable(movements);
    }

    final anchor = AppDateUtils.dateOnly(now ?? DateTime.now());
    final maxAgeDays = switch (range) {
      ReportDateRange.today => 0,
      ReportDateRange.week7 => 6,
      ReportDateRange.days30 => 29,
      ReportDateRange.allTime => 0,
    };

    final filtered = movements
        .where((mv) {
          final parsed = AppDateUtils.tryParseDayKey(mv.dateKey);
          final dt =
              parsed ??
              (mv.createdAtMs > 0
                  ? AppDateUtils.dateOnly(
                      DateTime.fromMillisecondsSinceEpoch(mv.createdAtMs),
                    )
                  : null);
          if (dt == null) return false;
          final ageDays = anchor.difference(dt).inDays;
          return ageDays >= 0 && ageDays <= maxAgeDays;
        })
        .toList(growable: false);

    return List<StockMovement>.unmodifiable(filtered);
  }

  /// Summarizes total IN/OUT quantities, entry count, and transaction amount across [movements].
  static ReportPeriodSummary summarizeMovements(List<StockMovement> movements) {
    var totalIn = 0.0;
    var totalOut = 0.0;
    var totalAmount = 0.0;

    for (final mv in movements) {
      switch (mv.type) {
        case MovementType.opening:
        case MovementType.inPurchase:
        case MovementType.returnIn:
        case MovementType.transferIn:
          totalIn += mv.quantity;
        case MovementType.outIssue:
        case MovementType.transferOut:
          totalOut += mv.quantity;
        case MovementType.adjustment:
          if (mv.signedDelta >= 0) {
            totalIn += mv.signedDelta;
          } else {
            totalOut += mv.signedDelta.abs();
          }
      }
      totalAmount += mv.totalAmount;
    }

    return ReportPeriodSummary(
      totalInQty: totalIn,
      totalOutQty: totalOut,
      entryCount: movements.length,
      totalMovementAmount: totalAmount,
    );
  }

  /// Returns workshop cut/remnant variants (`offcut` or optionally `inProcess`),
  /// placing in-stock pieces before consumed (`isOutOfStock`) entries.
  static List<SizeVariant> filterOffcutVariants(
    List<SizeVariant> variants, {
    bool includeEmpty = false,
    bool includeInProcess = true,
  }) {
    final matching =
        variants
            .where((v) {
              final stageOk =
                  v.stage == MaterialStage.offcut ||
                  (includeInProcess && v.stage == MaterialStage.inProcess);
              if (!stageOk) return false;
              if (!includeEmpty && v.isOutOfStock) return false;
              return true;
            })
            .toList(growable: false)
          ..sort((a, b) {
            if (a.isOutOfStock != b.isOutOfStock) {
              return a.isOutOfStock ? 1 : -1;
            }
            if (a.stage != b.stage) {
              return a.stage == MaterialStage.offcut ? -1 : 1;
            }
            final byQty = b.quantity.compareTo(a.quantity);
            return byQty != 0
                ? byQty
                : a.label.toLowerCase().compareTo(b.label.toLowerCase());
          });

    return List<SizeVariant>.unmodifiable(matching);
  }

  /// Returns out-of-stock and low-stock alert variants ordered by severity (0 qty first).
  static List<SizeVariant> filterAlerts(List<SizeVariant> variants) {
    final alerts =
        variants
            .where((v) => v.isOutOfStock || v.isLowStock)
            .toList(growable: false)
          ..sort((a, b) {
            if (a.isOutOfStock != b.isOutOfStock) {
              return a.isOutOfStock ? -1 : 1;
            }
            final byQty = a.quantity.compareTo(b.quantity);
            return byQty != 0
                ? byQty
                : a.label.toLowerCase().compareTo(b.label.toLowerCase());
          });
    return List<SizeVariant>.unmodifiable(alerts);
  }
}
