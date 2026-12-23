import 'package:flutter_test/flutter_test.dart';
import 'package:smart_organizer/core/calc/party_khata_calculator.dart';
import 'package:smart_organizer/core/calc/stock_calculator.dart';
import 'package:smart_organizer/features/khata_reorder/data/party_entry.dart';
import 'package:smart_organizer/features/khata_reorder/data/party_profile.dart';
import 'package:smart_organizer/features/stock/data/material_item.dart';
import 'package:smart_organizer/features/stock/data/size_variant.dart';
import 'package:smart_organizer/features/stock/data/stock_movement.dart';
import 'package:smart_organizer/features/stock/data/stock_unit.dart';

void main() {
  var seq = 0;
  String nextId() => 'id-${++seq}';

  test('Opening stock emits opening movement; OUT rejects negative balance and <= 0 qty', () {
    final created = StockCalculator.createOpeningVariant(
      variant: const SizeVariant(
        variantId: 'v1',
        itemId: 'i1',
        storeId: 's1',
        binId: 'b1',
        label: '1/2"',
        quantity: 50,
        unit: StockUnit.pcs,
      ),
      dateKey: '2026-12-22',
      nowMs: 1000,
      idGen: nextId,
    );
    expect(created.openingMovement?.type, MovementType.opening);
    expect(created.openingMovement?.signedDelta, 50);

    final zeroOpening = StockCalculator.createOpeningVariant(
      variant: const SizeVariant(
        variantId: 'v0',
        itemId: 'i1',
        storeId: 's1',
        binId: 'b1',
        label: '3/4"',
        quantity: 0,
        unit: StockUnit.pcs,
      ),
      dateKey: '2026-12-22',
      nowMs: 1000,
      idGen: nextId,
    );
    expect(zeroOpening.openingMovement, isNull);

    expect(
      () => StockCalculator.createOpeningVariant(
        variant: const SizeVariant(
          variantId: 'vneg',
          itemId: 'i1',
          storeId: 's1',
          binId: 'b1',
          label: '3/4"',
          quantity: -1,
          unit: StockUnit.pcs,
        ),
        dateKey: '2026-12-22',
        nowMs: 1000,
        idGen: nextId,
      ),
      throwsA(isA<MovementValidationException>()),
    );

    const item = MaterialItem(
      itemId: 'i1',
      storeId: 's1',
      name: 'Pipe',
      categoryId: 'pipes',
    );
    expect(
      () => StockCalculator.applyMovement(
        sourceItem: item,
        sourceVariant: created.variant,
        type: MovementType.outIssue,
        quantity: 0,
        dateKey: '2026-12-22',
        nowMs: 1100,
        idGen: nextId,
      ),
      throwsA(isA<MovementValidationException>()),
    );
    expect(
      () => StockCalculator.applyMovement(
        sourceItem: item,
        sourceVariant: created.variant,
        type: MovementType.outIssue,
        quantity: -5,
        dateKey: '2026-12-22',
        nowMs: 1100,
        idGen: nextId,
      ),
      throwsA(isA<MovementValidationException>()),
    );
    expect(
      () => StockCalculator.applyMovement(
        sourceItem: item,
        sourceVariant: created.variant,
        type: MovementType.outIssue,
        quantity: 51,
        dateKey: '2026-12-22',
        nowMs: 1100,
        idGen: nextId,
      ),
      throwsA(isA<MovementValidationException>()),
    );
  });

  test('Same-store whole move vs partial split, and cross-godown match with and without SKU', () {
    const srcItem = MaterialItem(
      itemId: 'i1',
      storeId: 's1',
      name: 'GI Pipe',
      brandOrGrade: 'Tata',
      categoryId: 'pipes',
    );
    const srcVar = SizeVariant(
      variantId: 'v1',
      itemId: 'i1',
      storeId: 's1',
      binId: 'b1',
      label: '1/2"',
      quantity: 100,
      unit: StockUnit.pcs,
    );

    // Whole move in-place to empty bin b3
    final wholeMove = StockCalculator.applyMovement(
      sourceItem: srcItem,
      sourceVariant: srcVar,
      type: MovementType.transferOut,
      quantity: 100,
      targetStoreId: 's1',
      targetBinId: 'b3',
      targetStoreItems: const <MaterialItem>[srcItem],
      targetStoreVariants: const <SizeVariant>[srcVar],
      dateKey: '2026-12-22',
      nowMs: 1500,
      idGen: nextId,
    );
    expect(wholeMove.updatedSourceVariant.variantId, 'v1');
    expect(wholeMove.updatedSourceVariant.binId, 'b3');
    expect(wholeMove.updatedSourceVariant.quantity, 100);
    expect(wholeMove.movements.length, 2);
    expect(wholeMove.movements[0].type, MovementType.transferOut);
    expect(wholeMove.movements[1].type, MovementType.transferIn);
    expect(
      wholeMove.movements[0].transferGroupId,
      wholeMove.movements[1].transferGroupId,
    );

    // Partial transfer splits into new bin variant
    final partial = StockCalculator.applyMovement(
      sourceItem: srcItem,
      sourceVariant: srcVar,
      type: MovementType.transferOut,
      quantity: 20,
      targetStoreId: 's1',
      targetBinId: 'b2',
      targetStoreItems: const <MaterialItem>[srcItem],
      targetStoreVariants: const <SizeVariant>[srcVar],
      dateKey: '2026-12-22',
      nowMs: 2000,
      idGen: nextId,
    );
    expect(partial.updatedSourceVariant.quantity, 80);
    expect(partial.destinationVariant?.binId, 'b2');
    expect(partial.destinationVariant?.quantity, 20);
    expect(partial.movements.length, 2);

    // Cross-godown transfer matching without SKU
    const destExistingItem = MaterialItem(
      itemId: 'i2',
      storeId: 's2',
      name: 'gi pipe',
      brandOrGrade: 'tata',
      categoryId: 'pipes',
    );
    const destExistingVar = SizeVariant(
      variantId: 'v2',
      itemId: 'i2',
      storeId: 's2',
      binId: 'b9',
      label: '1/2"',
      quantity: 5,
      unit: StockUnit.pcs,
    );

    final cross = StockCalculator.applyMovement(
      sourceItem: srcItem,
      sourceVariant: partial.updatedSourceVariant,
      type: MovementType.transferOut,
      quantity: 15,
      targetStoreId: 's2',
      targetBinId: 'b9',
      targetStoreItems: const <MaterialItem>[destExistingItem],
      targetStoreVariants: const <SizeVariant>[destExistingVar],
      dateKey: '2026-12-22',
      nowMs: 3000,
      idGen: nextId,
    );
    expect(cross.updatedSourceVariant.quantity, 65);
    expect(cross.createdDestinationItem, isNull);
    expect(cross.destinationVariant?.variantId, 'v2');
    expect(cross.destinationVariant?.quantity, 20);
    expect(cross.movements.first.toStoreId, 's2');
    expect(cross.movements.first.toVariantId, 'v2');

    // Cross-godown transfer with SKU matching & cloning when absent
    const skuSrcItem = MaterialItem(
      itemId: 'i-sku',
      storeId: 's1',
      name: 'Copper Rod',
      skuOrCode: 'CU-12',
      brandOrGrade: 'Finolex',
      categoryId: 'metal',
    );
    const skuSrcVar = SizeVariant(
      variantId: 'v-sku',
      itemId: 'i-sku',
      storeId: 's1',
      binId: 'b1',
      label: '12 mm',
      quantity: 40,
      unit: StockUnit.kg,
    );
    const skuDestItem = MaterialItem(
      itemId: 'i-sku-s2',
      storeId: 's2',
      name: 'Rod Copper',
      skuOrCode: ' cu-12 ',
      categoryId: 'metal',
    );
    final crossSkuMatch = StockCalculator.applyMovement(
      sourceItem: skuSrcItem,
      sourceVariant: skuSrcVar,
      type: MovementType.transferOut,
      quantity: 10,
      targetStoreId: 's2',
      targetBinId: 'b4',
      targetStoreItems: const <MaterialItem>[skuDestItem],
      targetStoreVariants: const <SizeVariant>[],
      dateKey: '2026-12-22',
      nowMs: 3500,
      idGen: nextId,
    );
    expect(crossSkuMatch.createdDestinationItem, isNull);
    expect(crossSkuMatch.destinationVariant?.itemId, 'i-sku-s2');
    expect(crossSkuMatch.destinationVariant?.quantity, 10);

    final crossClone = StockCalculator.applyMovement(
      sourceItem: skuSrcItem,
      sourceVariant: crossSkuMatch.updatedSourceVariant,
      type: MovementType.transferOut,
      quantity: 5,
      targetStoreId: 's3',
      targetBinId: 'b7',
      targetStoreItems: const <MaterialItem>[],
      targetStoreVariants: const <SizeVariant>[],
      dateKey: '2026-12-22',
      nowMs: 3600,
      idGen: nextId,
    );
    expect(crossClone.createdDestinationItem, isNotNull);
    expect(crossClone.createdDestinationItem?.storeId, 's3');
    expect(crossClone.createdDestinationItem?.skuOrCode, 'CU-12');
    expect(
      crossClone.destinationVariant?.itemId,
      crossClone.createdDestinationItem?.itemId,
    );
    expect(crossClone.destinationVariant?.quantity, 5);
  });

  test(
    'Adjustment computes signedDelta and rejects null or negative target',
    () {
      const item = MaterialItem(
        itemId: 'i1',
        storeId: 's1',
        name: 'Pipe',
        categoryId: 'pipes',
      );
      const variant = SizeVariant(
        variantId: 'v1',
        itemId: 'i1',
        storeId: 's1',
        binId: 'b1',
        label: '1/2"',
        quantity: 30,
        unit: StockUnit.pcs,
      );

      expect(
        () => StockCalculator.applyMovement(
          sourceItem: item,
          sourceVariant: variant,
          type: MovementType.adjustment,
          quantity: 0,
          dateKey: '2026-12-22',
          nowMs: 4000,
          idGen: nextId,
        ),
        throwsA(isA<MovementValidationException>()),
      );
      expect(
        () => StockCalculator.applyMovement(
          sourceItem: item,
          sourceVariant: variant,
          type: MovementType.adjustment,
          quantity: 0,
          adjustmentTargetQty: -2,
          dateKey: '2026-12-22',
          nowMs: 4000,
          idGen: nextId,
        ),
        throwsA(isA<MovementValidationException>()),
      );

      final adjDown = StockCalculator.applyMovement(
        sourceItem: item,
        sourceVariant: variant,
        type: MovementType.adjustment,
        quantity: 0,
        adjustmentTargetQty: 22,
        dateKey: '2026-12-22',
        nowMs: 4100,
        idGen: nextId,
      );
      expect(adjDown.updatedSourceVariant.quantity, 22);
      expect(adjDown.movements.single.signedDelta, -8);
      expect(adjDown.movements.single.quantity, 8);
      expect(adjDown.movements.single.balanceBefore, 30);
      expect(adjDown.movements.single.balanceAfter, 22);
    },
  );

  test('PartyKhataCalculator tracks zero-rate worker material balances and unified rupee balance', () {
    const worker = PartyProfile(
      partyId: 'p1',
      storeId: 's1',
      name: 'Ramesh',
      role: PartyRole.worker,
    );
    const item = MaterialItem(
      itemId: 'i1',
      storeId: 's1',
      name: 'GI Pipe',
      categoryId: 'pipes',
    );
    const variant = SizeVariant(
      variantId: 'v1',
      itemId: 'i1',
      storeId: 's1',
      binId: 'b1',
      label: '1/2"',
      quantity: 10,
      unit: StockUnit.pcs,
      unitRate: 250,
    );

    final issueOutcome = StockCalculator.applyMovement(
      sourceItem: item,
      sourceVariant: variant,
      type: MovementType.outIssue,
      quantity: 4,
      party: worker,
      ratePerUnit: 0,
      dateKey: '2026-12-22',
      nowMs: 5000,
      idGen: nextId,
    );
    expect(issueOutcome.linkedPartyEntry, isNotNull);
    expect(
      issueOutcome.linkedPartyEntry?.entryType,
      PartyEntryType.materialIssued,
    );
    expect(issueOutcome.linkedPartyEntry?.amount, 0);
    expect(issueOutcome.linkedPartyEntry?.quantity, 4);

    final summary = PartyKhataCalculator.summarizeParty(
      party: worker,
      entries: const <PartyEntry>[
        PartyEntry(
          entryId: 'e1',
          storeId: 's1',
          partyId: 'p1',
          itemId: 'i1',
          variantId: 'v1',
          entryType: PartyEntryType.materialIssued,
          itemSummary: 'GI Pipe',
          sizeLabelSnapshot: '1/2"',
          quantity: 5,
          unit: 'pcs',
          amount: 0,
          dateKey: '2026-12-22',
        ),
        PartyEntry(
          entryId: 'e2',
          storeId: 's1',
          partyId: 'p1',
          itemId: 'i1',
          variantId: 'v1',
          entryType: PartyEntryType.materialReturned,
          itemSummary: 'GI Pipe',
          sizeLabelSnapshot: '1/2"',
          quantity: 2,
          unit: 'pcs',
          amount: 0,
          dateKey: '2026-12-22',
        ),
        PartyEntry(
          entryId: 'e3',
          storeId: 's1',
          partyId: 'p1',
          entryType: PartyEntryType.cashPaid,
          amount: 500,
          dateKey: '2026-12-22',
        ),
        PartyEntry(
          entryId: 'e4',
          storeId: 's1',
          partyId: 'p1',
          entryType: PartyEntryType.cashReceived,
          amount: 200,
          dateKey: '2026-12-22',
        ),
        PartyEntry(
          entryId: 'e5',
          storeId: 's1',
          partyId: 'p1',
          entryType: PartyEntryType.purchaseIn,
          itemSummary: 'Valve',
          quantity: 1,
          unit: 'pcs',
          amount: 100,
          dateKey: '2026-12-22',
        ),
      ],
    );
    expect(summary.unreturnedMaterials.single.pendingQty, 3);
    expect(summary.totalIssuedCount, 1);
    expect(summary.totalReturnedCount, 1);
    expect(summary.netRupees, 200);
  });

  test('inPurchase and returnIn update quantity, emit linkedPartyEntry, and reject <= 0 qty', () {
    const item = MaterialItem(
      itemId: 'i1',
      storeId: 's1',
      name: 'GI Pipe',
      categoryId: 'pipes',
    );
    const variant = SizeVariant(
      variantId: 'v1',
      itemId: 'i1',
      storeId: 's1',
      binId: 'b1',
      label: '1/2"',
      quantity: 20,
      unit: StockUnit.pcs,
    );
    const supplier = PartyProfile(
      partyId: 'sup-1',
      storeId: 's1',
      name: 'Shree Traders',
      role: PartyRole.supplier,
    );
    const worker = PartyProfile(
      partyId: 'w-1',
      storeId: 's1',
      name: 'Ramesh',
      role: PartyRole.worker,
    );

    final purchaseOutcome = StockCalculator.applyMovement(
      sourceItem: item,
      sourceVariant: variant,
      type: MovementType.inPurchase,
      quantity: 15,
      party: supplier,
      ratePerUnit: 100,
      referenceNo: 'INV-101',
      dateKey: '2026-12-22',
      nowMs: 6000,
      idGen: nextId,
    );
    expect(purchaseOutcome.updatedSourceVariant.quantity, 35);
    expect(purchaseOutcome.movements.single.signedDelta, 15);
    expect(purchaseOutcome.movements.single.toBinId, 'b1');
    expect(
      purchaseOutcome.linkedPartyEntry?.entryType,
      PartyEntryType.purchaseIn,
    );
    expect(purchaseOutcome.linkedPartyEntry?.amount, 1500);
    expect(purchaseOutcome.linkedPartyEntry?.quantity, 15);

    expect(
      () => StockCalculator.applyMovement(
        sourceItem: item,
        sourceVariant: variant,
        type: MovementType.inPurchase,
        quantity: 0,
        dateKey: '2026-12-22',
        nowMs: 6000,
        idGen: nextId,
      ),
      throwsA(isA<MovementValidationException>()),
    );

    final returnOutcome = StockCalculator.applyMovement(
      sourceItem: item,
      sourceVariant: purchaseOutcome.updatedSourceVariant,
      type: MovementType.returnIn,
      quantity: 4,
      party: worker,
      ratePerUnit: 0,
      dateKey: '2026-12-22',
      nowMs: 6100,
      idGen: nextId,
    );
    expect(returnOutcome.updatedSourceVariant.quantity, 39);
    expect(returnOutcome.movements.single.signedDelta, 4);
    expect(
      returnOutcome.linkedPartyEntry?.entryType,
      PartyEntryType.materialReturned,
    );
    expect(returnOutcome.linkedPartyEntry?.quantity, 4);
    expect(returnOutcome.linkedPartyEntry?.amount, 0);

    expect(
      () => StockCalculator.applyMovement(
        sourceItem: item,
        sourceVariant: variant,
        type: MovementType.returnIn,
        quantity: -2,
        dateKey: '2026-12-22',
        nowMs: 6100,
        idGen: nextId,
      ),
      throwsA(isA<MovementValidationException>()),
    );
  });

  test('Same-store merge, Unassigned cross-godown transfer, and transfer/movement rejections', () {
    const srcItem = MaterialItem(
      itemId: 'i1',
      storeId: 's1',
      name: 'GI Pipe',
      categoryId: 'pipes',
    );
    const srcVar = SizeVariant(
      variantId: 'v1',
      itemId: 'i1',
      storeId: 's1',
      binId: 'b1',
      label: '1/2"',
      quantity: 50,
      unit: StockUnit.pcs,
    );
    const existingTargetVar = SizeVariant(
      variantId: 'v2',
      itemId: 'i1',
      storeId: 's1',
      binId: 'b2',
      label: ' 1/2" ',
      quantity: 10,
      unit: StockUnit.pcs,
    );

    // Same-store transfer merges into existing matching SizeVariant in targetBinId
    final merged = StockCalculator.applyMovement(
      sourceItem: srcItem,
      sourceVariant: srcVar,
      type: MovementType.transferOut,
      quantity: 20,
      targetStoreId: 's1',
      targetBinId: ' b2 ',
      targetStoreItems: const <MaterialItem>[srcItem],
      targetStoreVariants: const <SizeVariant>[srcVar, existingTargetVar],
      dateKey: '2026-12-22',
      nowMs: 7000,
      idGen: nextId,
    );
    expect(merged.updatedSourceVariant.quantity, 30);
    expect(merged.destinationVariant?.variantId, 'v2');
    expect(merged.destinationVariant?.binId, 'b2');
    expect(merged.destinationVariant?.quantity, 30);

    // Same-store, same-bin self-transfer rejections (regular & Unassigned '')
    expect(
      () => StockCalculator.applyMovement(
        sourceItem: srcItem,
        sourceVariant: srcVar,
        type: MovementType.transferOut,
        quantity: 5,
        targetStoreId: 's1',
        targetBinId: 'b1',
        dateKey: '2026-12-22',
        nowMs: 7100,
        idGen: nextId,
      ),
      throwsA(isA<MovementValidationException>()),
    );
    expect(
      () => StockCalculator.applyMovement(
        sourceItem: srcItem,
        sourceVariant: srcVar.copyWith(binId: ''),
        type: MovementType.transferOut,
        quantity: 5,
        targetStoreId: 's1',
        targetBinId: '',
        dateKey: '2026-12-22',
        nowMs: 7100,
        idGen: nextId,
      ),
      throwsA(isA<MovementValidationException>()),
    );

    // Whitespace targetBinId rejection
    expect(
      () => StockCalculator.applyMovement(
        sourceItem: srcItem,
        sourceVariant: srcVar,
        type: MovementType.transferOut,
        quantity: 5,
        targetStoreId: 's2',
        targetBinId: '   ',
        dateKey: '2026-12-22',
        nowMs: 7100,
        idGen: nextId,
      ),
      throwsA(isA<MovementValidationException>()),
    );

    // Cross-godown transfer into targetBinId: '' (Unassigned)
    final crossUnassigned = StockCalculator.applyMovement(
      sourceItem: srcItem,
      sourceVariant: srcVar,
      type: MovementType.transferOut,
      quantity: 12,
      targetStoreId: 's2',
      targetBinId: '',
      targetStoreItems: const <MaterialItem>[],
      targetStoreVariants: const <SizeVariant>[],
      dateKey: '2026-12-22',
      nowMs: 7200,
      idGen: nextId,
    );
    expect(crossUnassigned.destinationVariant?.storeId, 's2');
    expect(crossUnassigned.destinationVariant?.binId, '');
    expect(crossUnassigned.destinationVariant?.quantity, 12);

    // Direct opening / transferIn / negative ratePerUnit rejections
    expect(
      () => StockCalculator.applyMovement(
        sourceItem: srcItem,
        sourceVariant: srcVar,
        type: MovementType.opening,
        quantity: 5,
        dateKey: '2026-12-22',
        nowMs: 7300,
        idGen: nextId,
      ),
      throwsA(isA<MovementValidationException>()),
    );
    expect(
      () => StockCalculator.applyMovement(
        sourceItem: srcItem,
        sourceVariant: srcVar,
        type: MovementType.transferIn,
        quantity: 5,
        dateKey: '2026-12-22',
        nowMs: 7300,
        idGen: nextId,
      ),
      throwsA(isA<MovementValidationException>()),
    );
    expect(
      () => StockCalculator.applyMovement(
        sourceItem: srcItem,
        sourceVariant: srcVar,
        type: MovementType.inPurchase,
        quantity: 5,
        ratePerUnit: -1,
        dateKey: '2026-12-22',
        nowMs: 7300,
        idGen: nextId,
      ),
      throwsA(isA<MovementValidationException>()),
    );
  });
}
