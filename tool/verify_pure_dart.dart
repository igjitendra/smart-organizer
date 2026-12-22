import '../lib/core/calc/party_khata_calculator.dart';
import '../lib/core/calc/stock_calculator.dart';
import '../lib/core/utils/date_utils.dart';
import '../lib/core/utils/formatters.dart';
import '../lib/features/khata_reorder/data/party_entry.dart';
import '../lib/features/khata_reorder/data/party_profile.dart';
import '../lib/features/khata_reorder/data/reorder_item.dart';
import '../lib/features/stock/data/godown_store.dart';
import '../lib/features/stock/data/material_category.dart';
import '../lib/features/stock/data/material_item.dart';
import '../lib/features/stock/data/size_variant.dart';
import '../lib/features/stock/data/stock_movement.dart';
import '../lib/features/stock/data/stock_unit.dart';
import '../lib/features/stock/data/storage_bin.dart';
import '../lib/features/stock/data/storage_rack.dart';

void _expectEqual(Object? actual, Object? expected, String label) {
  if (actual != expected) {
    throw AssertionError('$label: expected <$expected>, got <$actual>');
  }
}

void _expectTrue(bool condition, String label) {
  if (!condition) {
    throw AssertionError('$label: expected true, got false');
  }
}

void _expectThrowsValidation(void Function() fn, String label) {
  var threw = false;
  try {
    fn();
  } on MovementValidationException {
    threw = true;
  }
  if (!threw) {
    throw AssertionError('$label: expected MovementValidationException');
  }
}

void main() {
  // AppFormatters checks
  _expectEqual(
    AppFormatters.formatNumber(125000),
    '1,25,000',
    'formatNumber(125000)',
  );
  _expectEqual(AppFormatters.formatNumber(12.5), '12.50', 'formatNumber(12.5)');
  _expectEqual(
    AppFormatters.formatNumber(-125000),
    '-1,25,000',
    'formatNumber(-125000)',
  );
  _expectEqual(
    AppFormatters.formatQty(24.0, 'pcs'),
    '24 pcs',
    'formatQty(24.0, pcs)',
  );
  _expectEqual(
    AppFormatters.formatQty(12.5, 'ft'),
    '12.50 ft',
    'formatQty(12.5, ft)',
  );
  _expectEqual(AppFormatters.formatInr(1500), '\u20B91,500', 'formatInr(1500)');
  _expectEqual(
    AppFormatters.formatInr(1500, showPlus: true),
    '+\u20B91,500',
    'formatInr(1500, showPlus: true)',
  );
  _expectEqual(
    AppFormatters.formatInr(-1500),
    '-\u20B91,500',
    'formatInr(-1500)',
  );
  _expectEqual(
    AppFormatters.formatAsciiInr(1500),
    'Rs. 1,500',
    'formatAsciiInr(1500)',
  );
  _expectEqual(
    AppFormatters.formatAsciiInr(-1500),
    '-Rs. 1,500',
    'formatAsciiInr(-1500)',
  );
  _expectEqual(
    AppFormatters.formatDimensions(
      length: 20,
      width: 0.5,
      thickness: 2,
      dimUnit: 'inch',
    ),
    '20 x 0.50 x 2 inch',
    'formatDimensions(L/W/T)',
  );
  _expectEqual(
    AppFormatters.formatDimensions(diameter: 1.5, length: 10, dimUnit: 'ft'),
    'Dia 1.50 x 10 ft',
    'formatDimensions(Dia/L)',
  );
  _expectEqual(
    AppFormatters.formatDimensions(length: 0, width: null, dimUnit: 'mm'),
    '',
    'formatDimensions(empty)',
  );

  // AppDateUtils checks
  final dt = DateTime(2026, 12, 22, 14, 5);
  _expectEqual(AppDateUtils.dayKey(dt), '2026-12-22', 'dayKey');
  _expectEqual(AppDateUtils.monthKey(dt), '2026-12', 'monthKey');
  _expectEqual(
    AppDateUtils.tryParseDayKey('2026-12-22'),
    DateTime(2026, 12, 22),
    'tryParseDayKey(valid)',
  );
  _expectEqual(AppDateUtils.tryParseDayKey('bad'), null, 'tryParseDayKey(bad)');
  _expectEqual(AppDateUtils.dateOnly(dt), DateTime(2026, 12, 22), 'dateOnly');
  _expectEqual(
    AppDateUtils.formatMonthYear(2026, 12, hindi: false),
    'December 2026',
    'formatMonthYear(en)',
  );
  _expectEqual(
    AppDateUtils.formatMonthYear(2026, 12, hindi: true),
    'दिसंबर 2026',
    'formatMonthYear(hi)',
  );
  _expectEqual(
    AppDateUtils.formatShortDate('2026-12-22', hindi: false),
    '22 Dec 2026',
    'formatShortDate(en)',
  );
  _expectEqual(
    AppDateUtils.formatShortDate('2026-12-22', hindi: true),
    '22 दिस 2026',
    'formatShortDate(hi)',
  );
  _expectEqual(
    AppDateUtils.formatTimestampBanner(dt),
    '22 Dec 2026 • 02:05 PM',
    'formatTimestampBanner',
  );

  // Domain models serialization & helper checks
  const store = GodownStore(
    storeId: 'st-1',
    name: 'Main Godown',
    code: 'MAIN',
    addressNote: 'Plot 14',
    createdAtMs: 1000,
    updatedAtMs: 2000,
    deletedRackIds: <String>['r-old'],
    deletedBinIds: <String>['b-old'],
    deletedItemIds: <String>['i-old'],
    deletedVariantIds: <String>['v-old'],
    deletedPartyIds: <String>['p-old'],
    deletedPartyEntryIds: <String>['pe-old'],
    deletedReorderIds: <String>['ro-old'],
  );
  final store2 = GodownStore.fromMap(store.toMap());
  _expectEqual(store2.deletedBinIds.length, 1, 'GodownStore.deletedBinIds.len');
  _expectEqual(
    store2.deletedBinIds.first,
    'b-old',
    'GodownStore.deletedBinIds[0]',
  );
  _expectEqual(
    store2.deletedReorderIds.first,
    'ro-old',
    'GodownStore.deletedReorderIds[0]',
  );

  const bin = StorageBin(
    binId: 'b-1',
    storeId: 'st-1',
    rackId: 'r-1',
    shelfLabel: 'Shelf 2',
    binCode: 'RA-S2-B1',
  );
  _expectEqual(bin.qrPayload, 'so://bin/st-1/b-1', 'StorageBin.qrPayload');
  _expectEqual(StorageBin.tryParseBinQr(bin.qrPayload), (
    storeId: 'st-1',
    binId: 'b-1',
  ), 'StorageBin.tryParseBinQr(valid)');
  _expectEqual(
    StorageBin.tryParseBinQr('invalid'),
    null,
    'StorageBin.tryParseBinQr(invalid)',
  );
  _expectEqual(
    StorageBin.tryParseBinQr('so://bin/st-1/'),
    null,
    'StorageBin.tryParseBinQr(emptyBin)',
  );
  _expectEqual(
    StorageBin.tryParseBinQr('so://bin/st-1/b-1/extra'),
    null,
    'StorageBin.tryParseBinQr(extraSegment)',
  );

  const variant = SizeVariant(
    variantId: 'v-1',
    itemId: 'i-1',
    storeId: 'st-1',
    binId: 'b-1',
    label: '1/2 inch x 20 ft',
    diameter: 0.5,
    length: 20,
    dimensionUnit: DimensionUnit.ft,
    quantity: 5,
    unit: StockUnit.pcs,
    minStockAlert: 5,
    unitRate: 320,
  );
  final v2 = SizeVariant.fromMap(variant.toMap());
  _expectTrue(v2.isLowStock, 'SizeVariant.isLowStock');
  _expectTrue(!v2.isOutOfStock, 'SizeVariant.isOutOfStock(false)');
  _expectEqual(
    v2.specSignature,
    variant.specSignature,
    'SizeVariant.specSignature(roundtrip)',
  );
  _expectEqual(
    variant
        .copyWith(
          variantId: 'v-2',
          binId: 'b-2',
          label: '  1/2 INCH   X 20 FT ',
          length: 20.0,
        )
        .specSignature,
    variant.specSignature,
    'SizeVariant.specSignature(normalized)',
  );
  _expectTrue(
    variant.copyWith(quantity: 0).isOutOfStock,
    'SizeVariant.isOutOfStock(true)',
  );
  _expectTrue(
    !variant.copyWith(minStockAlert: 0, quantity: 0).isLowStock,
    'SizeVariant.minAlert0',
  );

  _expectEqual(StockUnit.pcs.displayLabel(''), 'pcs', 'StockUnit.pcs');
  _expectEqual(
    StockUnit.custom.displayLabel('bag'),
    'bag',
    'StockUnit.custom(bag)',
  );
  _expectEqual(
    StockUnit.custom.displayLabel('  '),
    'unit',
    'StockUnit.custom(empty)',
  );

  final presets = MaterialCategory.builtInPresets();
  _expectEqual(presets.length, 9, 'MaterialCategory.builtInPresets.length');
  _expectTrue(
    presets.every(
      (c) => c.isBuiltIn && c.nameEn.isNotEmpty && c.nameHi.isNotEmpty,
    ),
    'MaterialCategory.builtInPresets.valid',
  );
  _expectEqual(
    MaterialCategory.fromMap(presets.first.toMap()).categoryId,
    presets.first.categoryId,
    'MaterialCategory.roundtrip',
  );

  const mv = StockMovement(
    movementId: 'm-1',
    storeId: 'st-1',
    itemId: 'i-1',
    variantId: 'v-1',
    type: MovementType.transferOut,
    quantity: 10,
    signedDelta: -10,
    balanceBefore: 50,
    balanceAfter: 40,
    fromBinId: 'b-1',
    toBinId: 'b-2',
    toStoreId: 'st-2',
    toVariantId: 'v-2',
    transferGroupId: 'tg-1',
    dateKey: '2026-12-22',
    createdAtMs: 5000,
  );
  _expectEqual(
    StockMovement.fromMap(mv.toMap()).toStoreId,
    'st-2',
    'StockMovement.toStoreId',
  );

  const entry = PartyEntry(
    entryId: 'pe-1',
    storeId: 'st-1',
    partyId: 'p-1',
    entryType: PartyEntryType.materialIssued,
    itemSummary: 'GI Pipe',
    quantity: 5,
    unit: 'pcs',
    amount: 0,
    dateKey: '2026-12-22',
  );
  _expectEqual(
    PartyEntry.fromMap(entry.toMap()).quantity,
    5.0,
    'PartyEntry.quantity',
  );
  _expectEqual(
    PartyProfile.fromMap(
      const PartyProfile(
        partyId: 'p-1',
        storeId: 'st-1',
        name: 'Ramesh',
        role: PartyRole.worker,
      ).toMap(),
    ).role,
    PartyRole.worker,
    'PartyProfile.role',
  );
  _expectEqual(
    ReorderItem.fromMap(
      const ReorderItem(
        reorderId: 'ro-1',
        storeId: 'st-1',
        title: 'GI Pipe',
      ).toMap(),
    ).reorderId,
    'ro-1',
    'ReorderItem.reorderId',
  );
  _expectEqual(
    StorageRack.fromMap(
      const StorageRack(
        rackId: 'r-1',
        storeId: 'st-1',
        name: 'Rack A',
        code: 'RA',
      ).toMap(),
    ).code,
    'RA',
    'StorageRack.code',
  );
  _expectEqual(
    MaterialItem.fromMap(
      const MaterialItem(
        itemId: 'i-1',
        storeId: 'st-1',
        name: 'GI Pipe',
        categoryId: 'pipes',
      ).toMap(),
    ).name,
    'GI Pipe',
    'MaterialItem.name',
  );

  // Defensive corrupt/missing map checks
  final badVariant = SizeVariant.fromMap(<String, dynamic>{
    'quantity': 'bad',
    'unit': 'unknown_unit',
    'dimensionUnit': 'invalid_dim',
    'length': 'not-a-number',
    'photoPaths': 'not-a-list',
  });
  _expectEqual(badVariant.quantity, 0.0, 'badVariant.quantity');
  _expectEqual(badVariant.unit, StockUnit.pcs, 'badVariant.unit');
  _expectEqual(badVariant.length, null, 'badVariant.length');
  _expectEqual(badVariant.photoPaths.length, 0, 'badVariant.photoPaths');

  final badStore = GodownStore.fromMap(<String, dynamic>{
    'isArchived': 'bad',
    'createdAtMs': 'nope',
    'deletedBinIds': 123,
  });
  _expectEqual(badStore.isArchived, false, 'badStore.isArchived');
  _expectEqual(badStore.createdAtMs, 0, 'badStore.createdAtMs');
  _expectEqual(badStore.deletedBinIds.length, 0, 'badStore.deletedBinIds');

  final badMv = StockMovement.fromMap(<String, dynamic>{
    'type': 'nonexistent',
    'quantity': double.nan,
    'toStoreId': '',
  });
  _expectEqual(badMv.type, MovementType.adjustment, 'badMv.type');
  _expectEqual(badMv.quantity, 0.0, 'badMv.quantity');
  _expectEqual(badMv.toStoreId, null, 'badMv.toStoreId');

  // Task 3: StockCalculator & PartyKhataCalculator checks
  var seq = 0;
  String nextId() => 'calc-${++seq}';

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
  _expectEqual(
    created.openingMovement?.type,
    MovementType.opening,
    'createOpeningVariant.type',
  );
  _expectEqual(
    created.openingMovement?.signedDelta,
    50.0,
    'createOpeningVariant.signedDelta',
  );

  final zeroOpen = StockCalculator.createOpeningVariant(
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
  _expectEqual(
    zeroOpen.openingMovement,
    null,
    'createOpeningVariant(qty=0).openingMovement',
  );

  _expectThrowsValidation(
    () => StockCalculator.createOpeningVariant(
      variant: const SizeVariant(
        variantId: 'vneg',
        itemId: 'i1',
        storeId: 's1',
        binId: 'b1',
        label: '3/4"',
        quantity: -2,
        unit: StockUnit.pcs,
      ),
      dateKey: '2026-12-22',
      nowMs: 1000,
      idGen: nextId,
    ),
    'createOpeningVariant(negative)',
  );

  const srcItem = MaterialItem(
    itemId: 'i1',
    storeId: 's1',
    name: 'GI Pipe',
    brandOrGrade: 'Tata',
    categoryId: 'pipes',
  );
  _expectThrowsValidation(
    () => StockCalculator.applyMovement(
      sourceItem: srcItem,
      sourceVariant: created.variant,
      type: MovementType.outIssue,
      quantity: 0,
      dateKey: '2026-12-22',
      nowMs: 1100,
      idGen: nextId,
    ),
    'outIssue(qty=0)',
  );
  _expectThrowsValidation(
    () => StockCalculator.applyMovement(
      sourceItem: srcItem,
      sourceVariant: created.variant,
      type: MovementType.outIssue,
      quantity: -5,
      dateKey: '2026-12-22',
      nowMs: 1100,
      idGen: nextId,
    ),
    'outIssue(qty=-5)',
  );
  _expectThrowsValidation(
    () => StockCalculator.applyMovement(
      sourceItem: srcItem,
      sourceVariant: created.variant,
      type: MovementType.outIssue,
      quantity: 51,
      dateKey: '2026-12-22',
      nowMs: 1100,
      idGen: nextId,
    ),
    'outIssue(exceeds stock)',
  );

  // Same-store whole move vs partial split
  const srcVar = SizeVariant(
    variantId: 'v1',
    itemId: 'i1',
    storeId: 's1',
    binId: 'b1',
    label: '1/2"',
    quantity: 100,
    unit: StockUnit.pcs,
  );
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
  _expectEqual(wholeMove.updatedSourceVariant.binId, 'b3', 'wholeMove.binId');
  _expectEqual(wholeMove.updatedSourceVariant.quantity, 100.0, 'wholeMove.qty');
  _expectEqual(wholeMove.movements.length, 2, 'wholeMove.movements.length');
  _expectEqual(
    wholeMove.movements[0].transferGroupId,
    wholeMove.movements[1].transferGroupId,
    'wholeMove.transferGroupId',
  );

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
  _expectEqual(partial.updatedSourceVariant.quantity, 80.0, 'partial.srcQty');
  _expectEqual(partial.destinationVariant?.binId, 'b2', 'partial.destBin');
  _expectEqual(partial.destinationVariant?.quantity, 20.0, 'partial.destQty');

  // Cross-godown without SKU
  const destNoSkuItem = MaterialItem(
    itemId: 'i2',
    storeId: 's2',
    name: 'gi pipe',
    brandOrGrade: 'tata',
    categoryId: 'pipes',
  );
  const destNoSkuVar = SizeVariant(
    variantId: 'v2',
    itemId: 'i2',
    storeId: 's2',
    binId: 'b9',
    label: '1/2"',
    quantity: 5,
    unit: StockUnit.pcs,
  );
  final crossNoSku = StockCalculator.applyMovement(
    sourceItem: srcItem,
    sourceVariant: partial.updatedSourceVariant,
    type: MovementType.transferOut,
    quantity: 15,
    targetStoreId: 's2',
    targetBinId: 'b9',
    targetStoreItems: const <MaterialItem>[destNoSkuItem],
    targetStoreVariants: const <SizeVariant>[destNoSkuVar],
    dateKey: '2026-12-22',
    nowMs: 3000,
    idGen: nextId,
  );
  _expectEqual(
    crossNoSku.createdDestinationItem,
    null,
    'crossNoSku.createdDestinationItem',
  );
  _expectEqual(
    crossNoSku.destinationVariant?.variantId,
    'v2',
    'crossNoSku.destVariantId',
  );
  _expectEqual(
    crossNoSku.destinationVariant?.quantity,
    20.0,
    'crossNoSku.destQty',
  );

  // Cross-godown with SKU and clone when absent
  const skuItem = MaterialItem(
    itemId: 'i-sku',
    storeId: 's1',
    name: 'Copper Rod',
    skuOrCode: 'CU-12',
    categoryId: 'metal',
  );
  const skuVar = SizeVariant(
    variantId: 'v-sku',
    itemId: 'i-sku',
    storeId: 's1',
    binId: 'b1',
    label: '12 mm',
    quantity: 40,
    unit: StockUnit.kg,
  );
  const skuDestItem = MaterialItem(
    itemId: 'i-sku-2',
    storeId: 's2',
    name: 'Other Name',
    skuOrCode: ' cu-12 ',
    categoryId: 'metal',
  );
  final crossSku = StockCalculator.applyMovement(
    sourceItem: skuItem,
    sourceVariant: skuVar,
    type: MovementType.transferOut,
    quantity: 10,
    targetStoreId: 's2',
    targetBinId: 'b4',
    targetStoreItems: const <MaterialItem>[skuDestItem],
    targetStoreVariants: const <SizeVariant>[],
    dateKey: '2026-12-22',
    nowMs: 3100,
    idGen: nextId,
  );
  _expectEqual(
    crossSku.createdDestinationItem,
    null,
    'crossSku.createdDestinationItem',
  );
  _expectEqual(
    crossSku.destinationVariant?.itemId,
    'i-sku-2',
    'crossSku.destItemId',
  );

  final crossClone = StockCalculator.applyMovement(
    sourceItem: skuItem,
    sourceVariant: crossSku.updatedSourceVariant,
    type: MovementType.transferOut,
    quantity: 5,
    targetStoreId: 's3',
    targetBinId: 'b7',
    targetStoreItems: const <MaterialItem>[],
    targetStoreVariants: const <SizeVariant>[],
    dateKey: '2026-12-22',
    nowMs: 3200,
    idGen: nextId,
  );
  _expectTrue(
    crossClone.createdDestinationItem != null,
    'crossClone.createdDestinationItem',
  );
  _expectEqual(
    crossClone.createdDestinationItem?.storeId,
    's3',
    'crossClone.storeId',
  );

  // Adjustment validation and signedDelta
  _expectThrowsValidation(
    () => StockCalculator.applyMovement(
      sourceItem: srcItem,
      sourceVariant: srcVar,
      type: MovementType.adjustment,
      quantity: 0,
      dateKey: '2026-12-22',
      nowMs: 4000,
      idGen: nextId,
    ),
    'adjustment(null target)',
  );
  _expectThrowsValidation(
    () => StockCalculator.applyMovement(
      sourceItem: srcItem,
      sourceVariant: srcVar,
      type: MovementType.adjustment,
      quantity: 0,
      adjustmentTargetQty: -1,
      dateKey: '2026-12-22',
      nowMs: 4000,
      idGen: nextId,
    ),
    'adjustment(negative target)',
  );
  final adj = StockCalculator.applyMovement(
    sourceItem: srcItem,
    sourceVariant: srcVar,
    type: MovementType.adjustment,
    quantity: 0,
    adjustmentTargetQty: 75,
    dateKey: '2026-12-22',
    nowMs: 4100,
    idGen: nextId,
  );
  _expectEqual(adj.updatedSourceVariant.quantity, 75.0, 'adj.qty');
  _expectEqual(adj.movements.single.signedDelta, -25.0, 'adj.signedDelta');
  _expectEqual(adj.movements.single.quantity, 25.0, 'adj.absQty');

  // PartyKhataCalculator & zero-rate linkedPartyEntry
  const worker = PartyProfile(
    partyId: 'p1',
    storeId: 's1',
    name: 'Ramesh',
    role: PartyRole.worker,
  );
  final zeroRateIssue = StockCalculator.applyMovement(
    sourceItem: srcItem,
    sourceVariant: srcVar,
    type: MovementType.outIssue,
    quantity: 4,
    party: worker,
    ratePerUnit: 0,
    dateKey: '2026-12-22',
    nowMs: 5000,
    idGen: nextId,
  );
  _expectTrue(
    zeroRateIssue.linkedPartyEntry != null,
    'zeroRateIssue.linkedPartyEntry',
  );
  _expectEqual(
    zeroRateIssue.linkedPartyEntry?.entryType,
    PartyEntryType.materialIssued,
    'zeroRateIssue.entryType',
  );
  _expectEqual(
    zeroRateIssue.linkedPartyEntry?.amount,
    0.0,
    'zeroRateIssue.amt',
  );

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
  _expectEqual(
    summary.unreturnedMaterials.single.pendingQty,
    3.0,
    'summary.pendingQty',
  );
  _expectEqual(summary.netRupees, 200.0, 'summary.netRupees');

  // Fix Round 1: inPurchase & returnIn (qty update, linkedPartyEntry, <= 0 rejection)
  const supplier = PartyProfile(
    partyId: 'sup-1',
    storeId: 's1',
    name: 'Shree Traders',
    role: PartyRole.supplier,
  );
  final purchaseIn = StockCalculator.applyMovement(
    sourceItem: srcItem,
    sourceVariant: srcVar,
    type: MovementType.inPurchase,
    quantity: 25,
    party: supplier,
    ratePerUnit: 120,
    referenceNo: 'INV-42',
    dateKey: '2026-12-22',
    nowMs: 5100,
    idGen: nextId,
  );
  _expectEqual(purchaseIn.updatedSourceVariant.quantity, 125.0, 'inPurchase.qty');
  _expectEqual(purchaseIn.movements.single.signedDelta, 25.0, 'inPurchase.delta');
  _expectEqual(purchaseIn.movements.single.toBinId, 'b1', 'inPurchase.toBinId');
  _expectEqual(
    purchaseIn.linkedPartyEntry?.entryType,
    PartyEntryType.purchaseIn,
    'inPurchase.linkedPartyEntry.entryType',
  );
  _expectEqual(
    purchaseIn.linkedPartyEntry?.amount,
    3000.0,
    'inPurchase.linkedPartyEntry.amount',
  );
  _expectThrowsValidation(
    () => StockCalculator.applyMovement(
      sourceItem: srcItem,
      sourceVariant: srcVar,
      type: MovementType.inPurchase,
      quantity: 0,
      dateKey: '2026-12-22',
      nowMs: 5100,
      idGen: nextId,
    ),
    'inPurchase(qty=0)',
  );

  final returnIn = StockCalculator.applyMovement(
    sourceItem: srcItem,
    sourceVariant: purchaseIn.updatedSourceVariant,
    type: MovementType.returnIn,
    quantity: 3,
    party: worker,
    ratePerUnit: 0,
    dateKey: '2026-12-22',
    nowMs: 5200,
    idGen: nextId,
  );
  _expectEqual(returnIn.updatedSourceVariant.quantity, 128.0, 'returnIn.qty');
  _expectEqual(returnIn.movements.single.signedDelta, 3.0, 'returnIn.delta');
  _expectEqual(
    returnIn.linkedPartyEntry?.entryType,
    PartyEntryType.materialReturned,
    'returnIn.linkedPartyEntry.entryType',
  );
  _expectEqual(
    returnIn.linkedPartyEntry?.quantity,
    3.0,
    'returnIn.linkedPartyEntry.qty',
  );
  _expectThrowsValidation(
    () => StockCalculator.applyMovement(
      sourceItem: srcItem,
      sourceVariant: srcVar,
      type: MovementType.returnIn,
      quantity: -1,
      dateKey: '2026-12-22',
      nowMs: 5200,
      idGen: nextId,
    ),
    'returnIn(qty=-1)',
  );

  // Same-store transfer merging into existing matching SizeVariant in targetBinId
  const existingTargetVar = SizeVariant(
    variantId: 'v-b2',
    itemId: 'i1',
    storeId: 's1',
    binId: 'b2',
    label: ' 1/2" ',
    quantity: 12,
    unit: StockUnit.pcs,
  );
  final sameStoreMerge = StockCalculator.applyMovement(
    sourceItem: srcItem,
    sourceVariant: srcVar,
    type: MovementType.transferOut,
    quantity: 30,
    targetStoreId: 's1',
    targetBinId: ' b2 ',
    targetStoreItems: const <MaterialItem>[srcItem],
    targetStoreVariants: const <SizeVariant>[srcVar, existingTargetVar],
    dateKey: '2026-12-22',
    nowMs: 5300,
    idGen: nextId,
  );
  _expectEqual(
    sameStoreMerge.updatedSourceVariant.quantity,
    70.0,
    'sameStoreMerge.srcQty',
  );
  _expectEqual(
    sameStoreMerge.destinationVariant?.variantId,
    'v-b2',
    'sameStoreMerge.destVariantId',
  );
  _expectEqual(
    sameStoreMerge.destinationVariant?.quantity,
    42.0,
    'sameStoreMerge.destQty',
  );
  _expectEqual(
    sameStoreMerge.destinationVariant?.binId,
    'b2',
    'sameStoreMerge.destBinId',
  );

  // Same-store, same-bin self-transfer rejection & whitespace targetBinId rejection
  _expectThrowsValidation(
    () => StockCalculator.applyMovement(
      sourceItem: srcItem,
      sourceVariant: srcVar,
      type: MovementType.transferOut,
      quantity: 10,
      targetStoreId: 's1',
      targetBinId: 'b1',
      dateKey: '2026-12-22',
      nowMs: 5400,
      idGen: nextId,
    ),
    'sameStoreSelfTransfer',
  );
  _expectThrowsValidation(
    () => StockCalculator.applyMovement(
      sourceItem: srcItem,
      sourceVariant: srcVar.copyWith(binId: ''),
      type: MovementType.transferOut,
      quantity: 10,
      targetStoreId: 's1',
      targetBinId: '',
      dateKey: '2026-12-22',
      nowMs: 5400,
      idGen: nextId,
    ),
    'sameStoreUnassignedSelfTransfer',
  );
  _expectThrowsValidation(
    () => StockCalculator.applyMovement(
      sourceItem: srcItem,
      sourceVariant: srcVar,
      type: MovementType.transferOut,
      quantity: 10,
      targetStoreId: 's2',
      targetBinId: '   ',
      dateKey: '2026-12-22',
      nowMs: 5400,
      idGen: nextId,
    ),
    'whitespaceTargetBinId',
  );

  // Cross-godown transfer into targetBinId: '' (Unassigned)
  final crossUnassigned = StockCalculator.applyMovement(
    sourceItem: srcItem,
    sourceVariant: srcVar,
    type: MovementType.transferOut,
    quantity: 15,
    targetStoreId: 's4',
    targetBinId: '',
    targetStoreItems: const <MaterialItem>[],
    targetStoreVariants: const <SizeVariant>[],
    dateKey: '2026-12-22',
    nowMs: 5500,
    idGen: nextId,
  );
  _expectEqual(
    crossUnassigned.destinationVariant?.storeId,
    's4',
    'crossUnassigned.destStoreId',
  );
  _expectEqual(
    crossUnassigned.destinationVariant?.binId,
    '',
    'crossUnassigned.destBinId',
  );
  _expectEqual(
    crossUnassigned.destinationVariant?.quantity,
    15.0,
    'crossUnassigned.destQty',
  );

  // Direct opening / transferIn / negative ratePerUnit rejections
  _expectThrowsValidation(
    () => StockCalculator.applyMovement(
      sourceItem: srcItem,
      sourceVariant: srcVar,
      type: MovementType.opening,
      quantity: 10,
      dateKey: '2026-12-22',
      nowMs: 5600,
      idGen: nextId,
    ),
    'directOpeningRejected',
  );
  _expectThrowsValidation(
    () => StockCalculator.applyMovement(
      sourceItem: srcItem,
      sourceVariant: srcVar,
      type: MovementType.transferIn,
      quantity: 10,
      dateKey: '2026-12-22',
      nowMs: 5600,
      idGen: nextId,
    ),
    'directTransferInRejected',
  );
  _expectThrowsValidation(
    () => StockCalculator.applyMovement(
      sourceItem: srcItem,
      sourceVariant: srcVar,
      type: MovementType.inPurchase,
      quantity: 10,
      ratePerUnit: -1,
      dateKey: '2026-12-22',
      nowMs: 5600,
      idGen: nextId,
    ),
    'negativeRatePerUnitRejected',
  );

  print('ALL PURE DART CHECKS PASSED (Task 1 + Task 2 + Task 3)');
}
