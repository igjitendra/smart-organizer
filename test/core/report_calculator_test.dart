import 'package:flutter_test/flutter_test.dart';
import 'package:smart_organizer/core/calc/report_calculator.dart';
import 'package:smart_organizer/features/stock/data/size_variant.dart';
import 'package:smart_organizer/features/stock/data/stock_movement.dart';
import 'package:smart_organizer/features/stock/data/stock_unit.dart';

void main() {
  test(
    'ReportCalculator filters date windows and aggregates IN/OUT totals',
    () {
      final anchor = DateTime(2026, 12, 23, 14, 0);
      final moves = <StockMovement>[
        const StockMovement(
          movementId: 'm-today',
          storeId: 's1',
          itemId: 'i1',
          variantId: 'v1',
          type: MovementType.inPurchase,
          quantity: 10,
          signedDelta: 10,
          totalAmount: 1000,
          dateKey: '2026-12-23',
        ),
        const StockMovement(
          movementId: 'm-5d',
          storeId: 's1',
          itemId: 'i1',
          variantId: 'v1',
          type: MovementType.outIssue,
          quantity: 4,
          signedDelta: -4,
          totalAmount: 400,
          dateKey: '2026-12-18',
        ),
        const StockMovement(
          movementId: 'm-20d',
          storeId: 's1',
          itemId: 'i1',
          variantId: 'v1',
          type: MovementType.adjustment,
          quantity: 3,
          signedDelta: -2,
          totalAmount: 0,
          dateKey: '2026-12-03',
        ),
        const StockMovement(
          movementId: 'm-old',
          storeId: 's1',
          itemId: 'i1',
          variantId: 'v1',
          type: MovementType.opening,
          quantity: 5,
          signedDelta: 5,
          totalAmount: 500,
          dateKey: '2026-11-10',
        ),
      ];

      final today = ReportCalculator.filterMovementsByDate(
        moves,
        ReportDateRange.today,
        now: anchor,
      );
      expect(today.map((m) => m.movementId).toList(), <String>['m-today']);

      final week7 = ReportCalculator.filterMovementsByDate(
        moves,
        ReportDateRange.week7,
        now: anchor,
      );
      expect(week7.map((m) => m.movementId).toList(), <String>[
        'm-today',
        'm-5d',
      ]);

      final days30 = ReportCalculator.filterMovementsByDate(
        moves,
        ReportDateRange.days30,
        now: anchor,
      );
      expect(days30.map((m) => m.movementId).toList(), <String>[
        'm-today',
        'm-5d',
        'm-20d',
      ]);

      final summary30 = ReportCalculator.summarizeMovements(days30);
      expect(summary30.entryCount, 3);
      expect(summary30.totalInQty, 10);
      expect(summary30.totalOutQty, 6); // 4 OUT + 2 negative adjustment
      expect(summary30.totalMovementAmount, 1400);
    },
  );

  test('ReportCalculator prioritizes offcuts and severity-orders alerts', () {
    const raw = SizeVariant(
      variantId: 'v-raw',
      itemId: 'i1',
      storeId: 's1',
      label: 'Full',
      quantity: 5,
      unit: StockUnit.sheet,
      minStockAlert: 10,
      stage: MaterialStage.fullRaw,
    );
    const offcut = SizeVariant(
      variantId: 'v-off',
      itemId: 'i1',
      storeId: 's1',
      label: 'Offcut 120x80',
      quantity: 2,
      unit: StockUnit.pcs,
      stage: MaterialStage.offcut,
    );
    const emptyOffcut = SizeVariant(
      variantId: 'v-off-0',
      itemId: 'i1',
      storeId: 's1',
      label: 'Empty Offcut',
      quantity: 0,
      unit: StockUnit.pcs,
      stage: MaterialStage.offcut,
    );
    const inProc = SizeVariant(
      variantId: 'v-proc',
      itemId: 'i1',
      storeId: 's1',
      label: 'Grinding Piece',
      quantity: 1,
      unit: StockUnit.pcs,
      stage: MaterialStage.inProcess,
    );

    final activeOffcuts = ReportCalculator.filterOffcutVariants(<SizeVariant>[
      raw,
      inProc,
      emptyOffcut,
      offcut,
    ]);
    expect(activeOffcuts.map((v) => v.variantId).toList(), <String>[
      'v-off',
      'v-proc',
    ]);

    final allOffcuts = ReportCalculator.filterOffcutVariants(<SizeVariant>[
      raw,
      inProc,
      emptyOffcut,
      offcut,
    ], includeEmpty: true);
    expect(allOffcuts.map((v) => v.variantId).toList(), <String>[
      'v-off',
      'v-proc',
      'v-off-0',
    ]);

    final alerts = ReportCalculator.filterAlerts(<SizeVariant>[
      raw,
      emptyOffcut,
      offcut,
    ]);
    expect(alerts.map((v) => v.variantId).toList(), <String>[
      'v-off-0',
      'v-raw',
    ]);
  });
}
