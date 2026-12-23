import 'package:flutter_test/flutter_test.dart';
import 'package:smart_organizer/core/calc/stock_fit_calculator.dart';
import 'package:smart_organizer/features/stock/data/material_item.dart';
import 'package:smart_organizer/features/stock/data/size_variant.dart';
import 'package:smart_organizer/features/stock/data/stock_unit.dart';
import 'package:smart_organizer/features/stock/data/storage_bin.dart';
import 'package:smart_organizer/features/stock/data/storage_rack.dart';

void main() {
  group('StockFitCalculator.toMillimeters', () {
    test('converts mm, cm, m, inch, and ft accurately', () {
      expect(StockFitCalculator.toMillimeters(20, DimensionUnit.mm), 20.0);
      expect(StockFitCalculator.toMillimeters(2.5, DimensionUnit.cm), 25.0);
      expect(StockFitCalculator.toMillimeters(1.2, DimensionUnit.m), 1200.0);
      expect(
        StockFitCalculator.toMillimeters(1, DimensionUnit.inch),
        closeTo(25.4, 1e-6),
      );
      expect(
        StockFitCalculator.toMillimeters(4, DimensionUnit.inch),
        closeTo(101.6, 1e-6),
      );
      expect(
        StockFitCalculator.toMillimeters(8, DimensionUnit.inch),
        closeTo(203.2, 1e-6),
      );
      expect(
        StockFitCalculator.toMillimeters(1, DimensionUnit.ft),
        closeTo(304.8, 1e-6),
      );
    });

    test('returns null for null, zero, negative, or non-finite values', () {
      expect(StockFitCalculator.toMillimeters(null, DimensionUnit.mm), isNull);
      expect(StockFitCalculator.toMillimeters(0, DimensionUnit.mm), isNull);
      expect(StockFitCalculator.toMillimeters(-5, DimensionUnit.inch), isNull);
      expect(
        StockFitCalculator.toMillimeters(double.nan, DimensionUnit.mm),
        isNull,
      );
      expect(
        StockFitCalculator.toMillimeters(double.infinity, DimensionUnit.mm),
        isNull,
      );
    });
  });

  group('StockFitCalculator.fitsRequiredCut', () {
    test('matches rotated 3D plates and rejects undersized plates', () {
      const offcut120 = SizeVariant(
        variantId: 'v-120',
        itemId: 'i-1',
        storeId: 's-1',
        label: '120x80x20 mm',
        length: 120,
        width: 80,
        thickness: 20,
        dimensionUnit: DimensionUnit.mm,
        quantity: 1,
        stage: MaterialStage.offcut,
      );
      const rotated80 = SizeVariant(
        variantId: 'v-rot',
        itemId: 'i-1',
        storeId: 's-1',
        label: '20x80x64 mm',
        length: 20,
        width: 80,
        thickness: 64,
        dimensionUnit: DimensionUnit.mm,
        quantity: 1,
        stage: MaterialStage.offcut,
      );
      const tooShort = SizeVariant(
        variantId: 'v-short',
        itemId: 'i-1',
        storeId: 's-1',
        label: '50x60x20 mm',
        length: 50,
        width: 60,
        thickness: 20,
        dimensionUnit: DimensionUnit.mm,
        quantity: 1,
        stage: MaterialStage.offcut,
      );
      const tooThin = SizeVariant(
        variantId: 'v-thin',
        itemId: 'i-1',
        storeId: 's-1',
        label: '50x80x10 mm',
        length: 50,
        width: 80,
        thickness: 10,
        dimensionUnit: DimensionUnit.mm,
        quantity: 1,
        stage: MaterialStage.offcut,
      );
      const missingThickness = SizeVariant(
        variantId: 'v-2d',
        itemId: 'i-1',
        storeId: 's-1',
        label: '120x80 mm',
        length: 120,
        width: 80,
        dimensionUnit: DimensionUnit.mm,
        quantity: 1,
        stage: MaterialStage.offcut,
      );

      expect(
        StockFitCalculator.fitsRequiredCut(
          variant: offcut120,
          reqLength: 64,
          reqWidth: 20,
          reqThickness: 15,
        ),
        isTrue,
      );
      expect(
        StockFitCalculator.fitsRequiredCut(
          variant: rotated80,
          reqLength: 64,
          reqWidth: 20,
          reqThickness: 15,
        ),
        isTrue,
      );
      expect(
        StockFitCalculator.fitsRequiredCut(
          variant: tooShort,
          reqLength: 64,
          reqWidth: 20,
          reqThickness: 15,
        ),
        isFalse,
      );
      expect(
        StockFitCalculator.fitsRequiredCut(
          variant: tooThin,
          reqLength: 64,
          reqWidth: 20,
          reqThickness: 15,
        ),
        isFalse,
      );
      expect(
        StockFitCalculator.fitsRequiredCut(
          variant: missingThickness,
          reqLength: 64,
          reqWidth: 20,
          reqThickness: 15,
        ),
        isFalse,
      );
      expect(
        StockFitCalculator.fitsRequiredCut(
          variant: missingThickness,
          reqLength: 64,
          reqWidth: 20,
        ),
        isTrue,
      );
    });

    test('supports cross-unit inch to mm fitting', () {
      const inchBlock = SizeVariant(
        variantId: 'v-inch',
        itemId: 'i-1',
        storeId: 's-1',
        label: '1x4x8 inch',
        length: 1,
        width: 4,
        thickness: 8,
        dimensionUnit: DimensionUnit.inch,
        quantity: 1,
        stage: MaterialStage.offcut,
      );
      expect(
        StockFitCalculator.fitsRequiredCut(
          variant: inchBlock,
          reqLength: 64,
          reqWidth: 20,
          reqThickness: 15,
          reqDimUnit: DimensionUnit.mm,
        ),
        isTrue,
      );
      expect(
        StockFitCalculator.fitsRequiredCut(
          variant: inchBlock,
          reqLength: 203.2,
          reqWidth: 101.6,
          reqThickness: 25.4,
          reqDimUnit: DimensionUnit.mm,
        ),
        isTrue,
      );
    });
  });

  group('StockFitCalculator.findFittingVariants', () {
    test('ranks smallest offcut first, then larger offcut, then fullRaw, and excludes qty 0', () {
      const zeroQtyOffcut = SizeVariant(
        variantId: 'v-zero',
        itemId: 'i-1',
        storeId: 's-1',
        label: '100x50x20 mm',
        length: 100,
        width: 50,
        thickness: 20,
        dimensionUnit: DimensionUnit.mm,
        quantity: 0,
        stage: MaterialStage.offcut,
      );
      const smallOffcut = SizeVariant(
        variantId: 'v-small',
        itemId: 'i-1',
        storeId: 's-1',
        label: '120x80x20 mm',
        length: 120,
        width: 80,
        thickness: 20,
        dimensionUnit: DimensionUnit.mm,
        quantity: 1,
        stage: MaterialStage.offcut,
      );
      const largeOffcut = SizeVariant(
        variantId: 'v-large',
        itemId: 'i-1',
        storeId: 's-1',
        label: '300x200x20 mm',
        length: 300,
        width: 200,
        thickness: 20,
        dimensionUnit: DimensionUnit.mm,
        quantity: 1,
        stage: MaterialStage.offcut,
      );
      const fullPlate = SizeVariant(
        variantId: 'v-full',
        itemId: 'i-1',
        storeId: 's-1',
        label: '1000x500x20 mm',
        length: 1000,
        width: 500,
        thickness: 20,
        dimensionUnit: DimensionUnit.mm,
        quantity: 2,
        stage: MaterialStage.fullRaw,
      );

      final ranked = StockFitCalculator.findFittingVariants(
        variants: const <SizeVariant>[
          fullPlate,
          largeOffcut,
          zeroQtyOffcut,
          smallOffcut,
        ],
        reqLength: 64,
        reqWidth: 20,
        reqThickness: 15,
        reqDimUnit: DimensionUnit.mm,
      );
      expect(ranked.map((v) => v.variantId).toList(), <String>[
        'v-small',
        'v-large',
        'v-full',
      ]);

      final offcutsOnly = StockFitCalculator.findFittingVariants(
        variants: const <SizeVariant>[fullPlate, largeOffcut, smallOffcut],
        reqLength: 64,
        reqWidth: 20,
        reqThickness: 15,
        stageFilter: MaterialStage.offcut,
      );
      expect(offcutsOnly.map((v) => v.variantId).toList(), <String>[
        'v-small',
        'v-large',
      ]);
    });
  });

  group('StockFitCalculator.matchesSearchQuery', () {
    test(
      'normalizes hyphens, x/× tokens, drawing refs, and rack/bin codes',
      () {
        const item = MaterialItem(
          itemId: 'i-en31',
          storeId: 's-1',
          name: 'EN-31 Block',
          brandOrGrade: 'EN-31',
          skuOrCode: 'BLK-031',
          description: 'Hardened tool steel block',
        );
        const variant = SizeVariant(
          variantId: 'v-en31',
          itemId: 'i-en31',
          storeId: 's-1',
          binId: 'b-off',
          label: 'Die Insert',
          length: 64,
          width: 20,
          thickness: 15,
          dimensionUnit: DimensionUnit.mm,
          quantity: 2,
          stage: MaterialStage.offcut,
          drawingRef: 'JT-2026-208-04-1001',
        );
        const rack = StorageRack(
          rackId: 'r-1',
          storeId: 's-1',
          name: 'Offcut Rack',
          code: 'OFF',
        );
        const bin = StorageBin(
          binId: 'b-off',
          storeId: 's-1',
          rackId: 'r-1',
          shelfLabel: 'Shelf 2',
          binCode: 'OFF-S2-B1',
        );

        expect(
          StockFitCalculator.matchesSearchQuery(
            query: '64 20 en31',
            item: item,
            variant: variant,
            bin: bin,
            rack: rack,
          ),
          isTrue,
        );
        expect(
          StockFitCalculator.matchesSearchQuery(
            query: '64×20x15',
            item: item,
            variant: variant,
            bin: bin,
            rack: rack,
          ),
          isTrue,
        );
        expect(
          StockFitCalculator.matchesSearchQuery(
            query: 'JT-2026-208',
            item: item,
            variant: variant,
            bin: bin,
            rack: rack,
          ),
          isTrue,
        );
        expect(
          StockFitCalculator.matchesSearchQuery(
            query: 'jt2026208 off',
            item: item,
            variant: variant,
            bin: bin,
            rack: rack,
          ),
          isTrue,
        );
        expect(
          StockFitCalculator.matchesSearchQuery(
            query: '999 en31',
            item: item,
            variant: variant,
            bin: bin,
            rack: rack,
          ),
          isFalse,
        );
      },
    );
  });
}
