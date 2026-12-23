import 'dart:convert';
import 'dart:io';

import '../lib/core/calc/party_khata_calculator.dart';
import '../lib/core/calc/report_calculator.dart';
import '../lib/core/calc/stock_calculator.dart';
import '../lib/core/calc/stock_fit_calculator.dart';
import '../lib/core/utils/date_utils.dart';
import '../lib/core/utils/formatters.dart';
import '../lib/features/khata_reorder/data/party_entry.dart';
import '../lib/features/khata_reorder/data/party_profile.dart';
import '../lib/features/khata_reorder/data/reorder_item.dart';
import '../lib/features/locations_sync/sync/store_lan_sync_service.dart';
import '../lib/features/locations_sync/sync/store_sync_codec.dart';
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

Future<void> main() async {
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
  const dimVariant = SizeVariant(
    variantId: 'v1',
    itemId: 'i1',
    storeId: 'st-1',
    binId: 'b-1',
    label: '1/2"',
    diameter: 0.5,
    length: 20,
    dimensionUnit: DimensionUnit.ft,
    quantity: 5,
    unit: StockUnit.pcs,
    minStockAlert: 5,
    unitRate: 320,
  );
  _expectEqual(
    dimVariant.formattedDimensions,
    'Dia 0.50 x 20 ft',
    'SizeVariant.formattedDimensions',
  );
  _expectEqual(
    const SizeVariant(
      variantId: 'v-nodim',
      itemId: 'i1',
      storeId: 'st-1',
      binId: '',
      label: 'Std',
      quantity: 1,
      unit: StockUnit.pcs,
    ).formattedDimensions,
    '',
    'SizeVariant.formattedDimensions.empty',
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
  _expectEqual(
    purchaseIn.updatedSourceVariant.quantity,
    125.0,
    'inPurchase.qty',
  );
  _expectEqual(
    purchaseIn.movements.single.signedDelta,
    25.0,
    'inPurchase.delta',
  );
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

  // Task 4: StoreSyncCodec, mergeBundles reconciliation, QR limits, and LAN sync
  await _verifyTask4Sync();

  print('ALL PURE DART CHECKS PASSED (Task 1 + Task 2 + Task 3 + Task 4)');
}

Future<void> _verifyTask4Sync() async {
  // 1. Initial peer variant import (no double-counting + photo stripping)
  const emptyLocal = StoreSyncBundle(
    store: GodownStore(storeId: 's1', name: 'Main', code: 'M'),
  );
  const incomingInitial = StoreSyncBundle(
    store: GodownStore(storeId: 's1', name: 'Main', code: 'M'),
    racks: <StorageRack>[
      StorageRack(
        rackId: 'r1',
        storeId: 's1',
        name: 'Rack A',
        code: 'RA',
        photoPaths: <String>['/remote/rack.jpg'],
        updatedAtMs: 500,
      ),
    ],
    bins: <StorageBin>[
      StorageBin(
        binId: 'b1',
        storeId: 's1',
        rackId: 'r1',
        shelfLabel: 'S1',
        binCode: 'RA-S1',
        photoPaths: <String>['/local/bin.jpg', '/remote/bin.jpg'],
        updatedAtMs: 500,
      ),
    ],
    categories: <MaterialCategory>[
      MaterialCategory(
        categoryId: 'custom-1',
        nameEn: 'Welding',
        nameHi: 'वेल्डिंग',
        isBuiltIn: false,
        updatedAtMs: 500,
      ),
    ],
    items: <MaterialItem>[
      MaterialItem(
        itemId: 'i1',
        storeId: 's1',
        name: 'Rod',
        categoryId: 'custom-1',
        photoPaths: <String>['/remote/only.jpg'],
        updatedAtMs: 500,
      ),
    ],
    variants: <SizeVariant>[
      SizeVariant(
        variantId: 'v1',
        itemId: 'i1',
        storeId: 's1',
        binId: 'b1',
        label: '10mm',
        quantity: 40,
        unit: StockUnit.pcs,
        updatedAtMs: 500,
      ),
    ],
    movements: <StockMovement>[
      StockMovement(
        movementId: 'm1',
        storeId: 's1',
        itemId: 'i1',
        variantId: 'v1',
        type: MovementType.opening,
        quantity: 40,
        signedDelta: 40,
        balanceBefore: 0,
        balanceAfter: 40,
        toBinId: 'b1',
        dateKey: '2026-12-22',
        createdAtMs: 500,
        updatedAtMs: 500,
      ),
    ],
  );
  final initialMerge = StoreSyncCodec.mergeBundles(
    local: emptyLocal,
    incoming: incomingInitial,
    localFileExists: (path) => path == '/local/bin.jpg',
  );
  _expectEqual(
    initialMerge.merged.variants.single.quantity,
    40.0,
    'initialMerge.qty',
  );
  _expectEqual(
    initialMerge.merged.items.single.photoPaths.length,
    0,
    'initialMerge.itemPhotos',
  );
  _expectEqual(
    initialMerge.merged.racks.single.photoPaths.length,
    0,
    'initialMerge.rackPhotos',
  );
  _expectEqual(
    initialMerge.merged.bins.single.photoPaths.length,
    1,
    'initialMerge.binPhotos',
  );
  _expectEqual(
    initialMerge.strippedRemotePhotos,
    3,
    'initialMerge.strippedRemotePhotos',
  );
  _expectEqual(initialMerge.addedItems, 1, 'initialMerge.addedItems');
  _expectEqual(initialMerge.addedMovements, 1, 'initialMerge.addedMovements');
  _expectEqual(
    initialMerge.merged.categories.single.categoryId,
    'custom-1',
    'initialMerge.categoryId',
  );

  final repeatMerge = StoreSyncCodec.mergeBundles(
    local: initialMerge.merged,
    incoming: incomingInitial,
    localFileExists: (path) => path == '/local/bin.jpg',
  );
  _expectEqual(
    repeatMerge.merged.variants.single.quantity,
    40.0,
    'repeatMerge.qty',
  );
  _expectEqual(repeatMerge.addedItems, 0, 'repeatMerge.addedItems');
  _expectEqual(repeatMerge.addedMovements, 0, 'repeatMerge.addedMovements');

  // 2. Concurrent Adjustment vs peer OUT reconciliation & bidirectional convergence
  const adjLocal = StoreSyncBundle(
    store: GodownStore(storeId: 's1', name: 'Main', code: 'M'),
    items: <MaterialItem>[
      MaterialItem(
        itemId: 'i1',
        storeId: 's1',
        name: 'Pipe',
        categoryId: 'pipes',
      ),
    ],
    variants: <SizeVariant>[
      SizeVariant(
        variantId: 'v1',
        itemId: 'i1',
        storeId: 's1',
        binId: '',
        label: '1"',
        quantity: 10,
        unit: StockUnit.pcs,
        updatedAtMs: 2000,
      ),
    ],
    movements: <StockMovement>[
      StockMovement(
        movementId: 'm-adj',
        storeId: 's1',
        itemId: 'i1',
        variantId: 'v1',
        type: MovementType.adjustment,
        quantity: 5,
        signedDelta: -5,
        balanceBefore: 15,
        balanceAfter: 10,
        dateKey: '2026-12-22',
        createdAtMs: 2000,
        updatedAtMs: 2000,
      ),
    ],
  );
  const adjPeer = StoreSyncBundle(
    store: GodownStore(storeId: 's1', name: 'Main', code: 'M'),
    items: <MaterialItem>[
      MaterialItem(
        itemId: 'i1',
        storeId: 's1',
        name: 'Pipe',
        categoryId: 'pipes',
      ),
    ],
    variants: <SizeVariant>[
      SizeVariant(
        variantId: 'v1',
        itemId: 'i1',
        storeId: 's1',
        binId: '',
        label: '1"',
        quantity: 3,
        unit: StockUnit.pcs,
        updatedAtMs: 3000,
      ),
    ],
    movements: <StockMovement>[
      StockMovement(
        movementId: 'm-old-out',
        storeId: 's1',
        itemId: 'i1',
        variantId: 'v1',
        type: MovementType.outIssue,
        quantity: 4,
        signedDelta: -4,
        balanceBefore: 15,
        balanceAfter: 11,
        dateKey: '2026-12-22',
        createdAtMs: 1500,
        updatedAtMs: 1500,
      ),
      StockMovement(
        movementId: 'm-new-out',
        storeId: 's1',
        itemId: 'i1',
        variantId: 'v1',
        type: MovementType.outIssue,
        quantity: 12,
        signedDelta: -12,
        balanceBefore: 15,
        balanceAfter: 3,
        dateKey: '2026-12-22',
        createdAtMs: 3000,
        updatedAtMs: 3000,
      ),
    ],
  );

  final adjFwd = StoreSyncCodec.mergeBundles(
    local: adjLocal,
    incoming: adjPeer,
    localFileExists: (_) => true,
  );
  _expectEqual(adjFwd.merged.variants.single.quantity, 0.0, 'adjFwd.qty');
  _expectEqual(adjFwd.clampedConflictCount, 1, 'adjFwd.clamped');

  final adjRev = StoreSyncCodec.mergeBundles(
    local: adjPeer,
    incoming: adjLocal,
    localFileExists: (_) => true,
  );
  _expectEqual(adjRev.merged.variants.single.quantity, 0.0, 'adjRev.qty');
  _expectEqual(adjRev.clampedConflictCount, 1, 'adjRev.clamped');

  // Non-clamping convergence + same-timestamp deterministic movementId tie-break
  const nonClampA = StoreSyncBundle(
    store: GodownStore(storeId: 's1', name: 'Main', code: 'M'),
    variants: <SizeVariant>[
      SizeVariant(
        variantId: 'v1',
        itemId: 'i1',
        storeId: 's1',
        label: '1"',
        quantity: 10,
        updatedAtMs: 2000,
      ),
    ],
    movements: <StockMovement>[
      StockMovement(
        movementId: 'm-b-adj',
        storeId: 's1',
        itemId: 'i1',
        variantId: 'v1',
        type: MovementType.adjustment,
        quantity: 5,
        signedDelta: -5,
        balanceBefore: 15,
        balanceAfter: 10,
        dateKey: '2026-12-22',
        createdAtMs: 2000,
        updatedAtMs: 2000,
      ),
    ],
  );
  const nonClampB = StoreSyncBundle(
    store: GodownStore(storeId: 's1', name: 'Main', code: 'M'),
    variants: <SizeVariant>[
      SizeVariant(
        variantId: 'v1',
        itemId: 'i1',
        storeId: 's1',
        label: '1"',
        quantity: 14,
        updatedAtMs: 2500,
      ),
    ],
    movements: <StockMovement>[
      StockMovement(
        movementId: 'm-a-tie',
        storeId: 's1',
        itemId: 'i1',
        variantId: 'v1',
        type: MovementType.inPurchase,
        quantity: 2,
        signedDelta: 2,
        dateKey: '2026-12-22',
        createdAtMs: 2000,
        updatedAtMs: 2000,
      ),
      StockMovement(
        movementId: 'm-c-tie',
        storeId: 's1',
        itemId: 'i1',
        variantId: 'v1',
        type: MovementType.inPurchase,
        quantity: 4,
        signedDelta: 4,
        dateKey: '2026-12-22',
        createdAtMs: 2000,
        updatedAtMs: 2000,
      ),
      StockMovement(
        movementId: 'm-d-later',
        storeId: 's1',
        itemId: 'i1',
        variantId: 'v1',
        type: MovementType.outIssue,
        quantity: 3,
        signedDelta: -3,
        dateKey: '2026-12-22',
        createdAtMs: 2500,
        updatedAtMs: 2500,
      ),
    ],
  );
  final ncAB = StoreSyncCodec.mergeBundles(
    local: nonClampA,
    incoming: nonClampB,
    localFileExists: (_) => true,
  );
  final ncBA = StoreSyncCodec.mergeBundles(
    local: nonClampB,
    incoming: nonClampA,
    localFileExists: (_) => true,
  );
  // m-a-tie < m-b-adj (ignored), m-c-tie > m-b-adj (+4), m-d-later (-3) => 10 + 4 - 3 = 11
  _expectEqual(ncAB.merged.variants.single.quantity, 11.0, 'ncAB.qty');
  _expectEqual(ncBA.merged.variants.single.quantity, 11.0, 'ncBA.qty');
  _expectEqual(ncAB.clampedConflictCount, 0, 'ncAB.clamped');

  // 2b. 3-peer convergence after clamped Adjustment + OUT conflict
  const peerA = adjLocal;
  const peerB = StoreSyncBundle(
    store: GodownStore(storeId: 's1', name: 'Main', code: 'M'),
    items: <MaterialItem>[
      MaterialItem(
        itemId: 'i1',
        storeId: 's1',
        name: 'Pipe',
        categoryId: 'pipes',
      ),
    ],
    variants: <SizeVariant>[
      SizeVariant(
        variantId: 'v1',
        itemId: 'i1',
        storeId: 's1',
        binId: '',
        label: '1"',
        quantity: 3,
        unit: StockUnit.pcs,
        updatedAtMs: 3000,
      ),
    ],
    movements: <StockMovement>[
      StockMovement(
        movementId: 'm-new-out',
        storeId: 's1',
        itemId: 'i1',
        variantId: 'v1',
        type: MovementType.outIssue,
        quantity: 12,
        signedDelta: -12,
        balanceBefore: 15,
        balanceAfter: 3,
        dateKey: '2026-12-22',
        createdAtMs: 3000,
        updatedAtMs: 3000,
      ),
    ],
  );
  const peerC = StoreSyncBundle(
    store: GodownStore(storeId: 's1', name: 'Main', code: 'M'),
    items: <MaterialItem>[
      MaterialItem(
        itemId: 'i1',
        storeId: 's1',
        name: 'Pipe',
        categoryId: 'pipes',
      ),
    ],
    variants: <SizeVariant>[
      SizeVariant(
        variantId: 'v1',
        itemId: 'i1',
        storeId: 's1',
        binId: '',
        label: '1"',
        quantity: 20,
        unit: StockUnit.pcs,
        updatedAtMs: 4000,
      ),
    ],
    movements: <StockMovement>[
      StockMovement(
        movementId: 'm-later-in',
        storeId: 's1',
        itemId: 'i1',
        variantId: 'v1',
        type: MovementType.inPurchase,
        quantity: 5,
        signedDelta: 5,
        balanceBefore: 15,
        balanceAfter: 20,
        dateKey: '2026-12-22',
        createdAtMs: 4000,
        updatedAtMs: 4000,
      ),
    ],
  );
  final abClamped = StoreSyncCodec.mergeBundles(
    local: peerA,
    incoming: peerB,
    localFileExists: (_) => true,
  );
  _expectEqual(
    abClamped.merged.variants.single.quantity,
    0.0,
    '3peer.abClamped.qty',
  );
  _expectEqual(abClamped.clampedConflictCount, 1, '3peer.abClamped.count');

  final abThenC = StoreSyncCodec.mergeBundles(
    local: abClamped.merged,
    incoming: peerC,
    localFileExists: (_) => true,
  );
  final cThenAb = StoreSyncCodec.mergeBundles(
    local: peerC,
    incoming: abClamped.merged,
    localFileExists: (_) => true,
  );
  _expectEqual(abThenC.merged.variants.single.quantity, 5.0, '3peer.abThenC');
  _expectEqual(cThenAb.merged.variants.single.quantity, 5.0, '3peer.cThenAb');
  _expectEqual(abThenC.clampedConflictCount, 1, '3peer.abThenC.clamped');
  _expectEqual(cThenAb.clampedConflictCount, 1, '3peer.cThenAb.clamped');

  final acMerged = StoreSyncCodec.mergeBundles(
    local: peerA,
    incoming: peerC,
    localFileExists: (_) => true,
  );
  final acThenB = StoreSyncCodec.mergeBundles(
    local: acMerged.merged,
    incoming: peerB,
    localFileExists: (_) => true,
  );
  final bThenAc = StoreSyncCodec.mergeBundles(
    local: peerB,
    incoming: acMerged.merged,
    localFileExists: (_) => true,
  );
  _expectEqual(acThenB.merged.variants.single.quantity, 5.0, '3peer.acThenB');
  _expectEqual(bThenAc.merged.variants.single.quantity, 5.0, '3peer.bThenAc');

  // Peer C2 already knows m-adj locally before merging A+B
  final c2SyncedAdj = StoreSyncCodec.mergeBundles(
    local: peerA,
    incoming: peerC,
    localFileExists: (_) => true,
  );
  final c2ThenAb = StoreSyncCodec.mergeBundles(
    local: c2SyncedAdj.merged,
    incoming: abClamped.merged,
    localFileExists: (_) => true,
  );
  final abThenC2 = StoreSyncCodec.mergeBundles(
    local: abClamped.merged,
    incoming: c2SyncedAdj.merged,
    localFileExists: (_) => true,
  );
  _expectEqual(c2ThenAb.merged.variants.single.quantity, 5.0, '3peer.c2ThenAb');
  _expectEqual(abThenC2.merged.variants.single.quantity, 5.0, '3peer.abThenC2');

  // 3. Tombstones, cascade deletions & commutative LWW
  const tombA = StoreSyncBundle(
    store: GodownStore(
      storeId: 's1',
      name: 'Main',
      code: 'M',
      deletedItemIds: <String>['i-del'],
      deletedPartyIds: <String>['p-del'],
      deletedRackIds: <String>['r-del'],
      deletedBinIds: <String>['b-del'],
      deletedVariantIds: <String>['v-del-only'],
      deletedPartyEntryIds: <String>['pe-del-only'],
      deletedReorderIds: <String>['ro-del-only'],
      updatedAtMs: 1000,
    ),
    categories: <MaterialCategory>[
      MaterialCategory(categoryId: 'cat-del', nameEn: 'Old', updatedAtMs: 1000),
      MaterialCategory(
        categoryId: 'cat-keep',
        nameEn: 'Old Cat',
        updatedAtMs: 1000,
      ),
    ],
    items: <MaterialItem>[
      MaterialItem(
        itemId: 'i-keep',
        storeId: 's1',
        name: 'Alpha',
        updatedAtMs: 1500,
      ),
    ],
  );
  const tombB = StoreSyncBundle(
    store: GodownStore(
      storeId: 's1',
      name: 'Updated Main',
      code: 'MAIN',
      updatedAtMs: 2000,
    ),
    racks: <StorageRack>[
      StorageRack(
        rackId: 'r-del',
        storeId: 's1',
        name: 'Del Rack',
        updatedAtMs: 9000,
      ),
    ],
    bins: <StorageBin>[
      StorageBin(
        binId: 'b-del',
        storeId: 's1',
        rackId: 'r1',
        shelfLabel: 'Del Bin',
        updatedAtMs: 9000,
      ),
    ],
    categories: <MaterialCategory>[
      MaterialCategory(
        categoryId: 'cat-keep',
        nameEn: 'New Cat',
        updatedAtMs: 2000,
      ),
    ],
    deletedCategoryIds: <String>['cat-del'],
    items: <MaterialItem>[
      MaterialItem(
        itemId: 'i-del',
        storeId: 's1',
        name: 'Ghost',
        updatedAtMs: 9000,
      ),
      MaterialItem(
        itemId: 'i-keep',
        storeId: 's1',
        name: 'Beta',
        updatedAtMs: 1500,
      ),
    ],
    variants: <SizeVariant>[
      SizeVariant(
        variantId: 'v-cascade',
        itemId: 'i-del',
        storeId: 's1',
        label: 'X',
        quantity: 9,
        updatedAtMs: 9000,
      ),
      SizeVariant(
        variantId: 'v-del-only',
        itemId: 'i-keep',
        storeId: 's1',
        label: 'Y',
        quantity: 5,
        updatedAtMs: 9000,
      ),
    ],
    movements: <StockMovement>[
      StockMovement(
        movementId: 'm-cascade',
        storeId: 's1',
        itemId: 'i-del',
        variantId: 'v-cascade',
        type: MovementType.opening,
        quantity: 9,
        signedDelta: 9,
        dateKey: '2026-12-22',
      ),
    ],
    parties: <PartyProfile>[
      PartyProfile(
        partyId: 'p-del',
        storeId: 's1',
        name: 'Del Party',
        updatedAtMs: 9000,
      ),
    ],
    partyEntries: <PartyEntry>[
      PartyEntry(
        entryId: 'pe-cascade',
        storeId: 's1',
        partyId: 'p-del',
        entryType: PartyEntryType.cashPaid,
        amount: 50,
        dateKey: '2026-12-22',
      ),
      PartyEntry(
        entryId: 'pe-del-only',
        storeId: 's1',
        partyId: 'p-keep',
        entryType: PartyEntryType.cashPaid,
        amount: 10,
        dateKey: '2026-12-22',
      ),
    ],
    reorderItems: <ReorderItem>[
      ReorderItem(
        reorderId: 'ro-cascade',
        storeId: 's1',
        itemId: 'i-del',
        title: 'Cascade',
      ),
      ReorderItem(
        reorderId: 'ro-del-only',
        storeId: 's1',
        title: 'Del Reorder',
      ),
    ],
  );
  final tombAB = StoreSyncCodec.mergeBundles(
    local: tombA,
    incoming: tombB,
    localFileExists: (_) => true,
  );
  final tombBA = StoreSyncCodec.mergeBundles(
    local: tombB,
    incoming: tombA,
    localFileExists: (_) => true,
  );
  _expectEqual(tombAB.merged.store.name, 'Updated Main', 'tomb.store.name');
  _expectEqual(tombAB.merged.racks.length, 0, 'tomb.racks');
  _expectEqual(tombAB.merged.bins.length, 0, 'tomb.bins');
  _expectEqual(
    tombAB.merged.categories.single.nameEn,
    'New Cat',
    'tomb.category',
  );
  _expectEqual(tombAB.merged.items.length, 1, 'tomb.items');
  _expectEqual(tombAB.merged.variants.length, 0, 'tomb.variants');
  _expectEqual(tombAB.merged.movements.length, 0, 'tomb.movements');
  _expectEqual(tombAB.merged.parties.length, 0, 'tomb.parties');
  _expectEqual(tombAB.merged.partyEntries.length, 0, 'tomb.partyEntries');
  _expectEqual(tombAB.merged.reorderItems.length, 0, 'tomb.reorderItems');
  _expectEqual(
    tombAB.merged.items.single.name,
    tombBA.merged.items.single.name,
    'tomb.tieCommutative',
  );

  // 3b. Deleting a MaterialItem must NOT delete PartyEntry Khata ledger records
  const itemDeleteKeepKhataA = StoreSyncBundle(
    store: GodownStore(
      storeId: 's1',
      name: 'Main',
      code: 'M',
      deletedItemIds: <String>['i-del'],
      updatedAtMs: 2000,
    ),
    parties: <PartyProfile>[
      PartyProfile(
        partyId: 'p-keep',
        storeId: 's1',
        name: 'Ramesh',
        updatedAtMs: 1000,
      ),
    ],
  );
  const itemDeleteKeepKhataB = StoreSyncBundle(
    store: GodownStore(storeId: 's1', name: 'Main', code: 'M'),
    items: <MaterialItem>[
      MaterialItem(
        itemId: 'i-del',
        storeId: 's1',
        name: 'Deleted Pipe',
        updatedAtMs: 1000,
      ),
    ],
    variants: <SizeVariant>[
      SizeVariant(
        variantId: 'v-del',
        itemId: 'i-del',
        storeId: 's1',
        label: '1"',
        quantity: 5,
      ),
    ],
    movements: <StockMovement>[
      StockMovement(
        movementId: 'm-del',
        storeId: 's1',
        itemId: 'i-del',
        variantId: 'v-del',
        type: MovementType.opening,
        quantity: 5,
        signedDelta: 5,
        dateKey: '2026-12-22',
      ),
    ],
    partyEntries: <PartyEntry>[
      PartyEntry(
        entryId: 'pe-item-history',
        storeId: 's1',
        partyId: 'p-keep',
        itemId: 'i-del',
        variantId: 'v-del',
        entryType: PartyEntryType.materialIssued,
        itemSummary: 'Deleted Pipe',
        sizeLabelSnapshot: '1"',
        quantity: 5,
        unit: 'pcs',
        amount: 500,
        dateKey: '2026-12-22',
        createdAtMs: 1000,
        updatedAtMs: 1000,
      ),
    ],
  );
  final keepKhataAB = StoreSyncCodec.mergeBundles(
    local: itemDeleteKeepKhataA,
    incoming: itemDeleteKeepKhataB,
    localFileExists: (_) => true,
  );
  final keepKhataBA = StoreSyncCodec.mergeBundles(
    local: itemDeleteKeepKhataB,
    incoming: itemDeleteKeepKhataA,
    localFileExists: (_) => true,
  );
  _expectEqual(keepKhataAB.merged.items.length, 0, 'keepKhataAB.items');
  _expectEqual(keepKhataAB.merged.variants.length, 0, 'keepKhataAB.variants');
  _expectEqual(keepKhataAB.merged.movements.length, 0, 'keepKhataAB.movements');
  _expectEqual(
    keepKhataAB.merged.partyEntries.length,
    1,
    'keepKhataAB.partyEntries.length',
  );
  _expectEqual(
    keepKhataAB.merged.partyEntries.single.entryId,
    'pe-item-history',
    'keepKhataAB.partyEntries.entryId',
  );
  _expectEqual(
    keepKhataBA.merged.partyEntries.length,
    1,
    'keepKhataBA.partyEntries.length',
  );
  _expectEqual(
    keepKhataBA.merged.partyEntries.single.entryId,
    'pe-item-history',
    'keepKhataBA.partyEntries.entryId',
  );

  // 4. Snapshot QR & Live Sync QR + capacity guards
  const qrBundle = StoreSyncBundle(
    store: GodownStore(storeId: 's1', name: 'Main', code: 'M'),
    items: <MaterialItem>[
      MaterialItem(itemId: 'i1', storeId: 's1', name: 'Bolt'),
    ],
    variants: <SizeVariant>[
      SizeVariant(
        variantId: 'v1',
        itemId: 'i1',
        storeId: 's1',
        label: 'M8',
        quantity: 25,
      ),
    ],
    movements: <StockMovement>[
      StockMovement(
        movementId: 'm1',
        storeId: 's1',
        itemId: 'i1',
        variantId: 'v1',
        type: MovementType.opening,
        quantity: 25,
        signedDelta: 25,
        dateKey: '2026-12-22',
      ),
    ],
  );
  final snap = StoreSyncCodec.encodeSnapshotQr(qrBundle);
  _expectTrue(snap.startsWith('so-snap://'), 'snap.prefix');
  final decodedSnap = StoreSyncCodec.decodeSnapshotQr(snap);
  _expectTrue(decodedSnap != null, 'snap.decoded');
  _expectEqual(decodedSnap?.variants.single.quantity, 25.0, 'snap.qty');
  _expectEqual(decodedSnap?.movements.single.movementId, 'm1', 'snap.mv');
  _expectEqual(StoreSyncCodec.decodeSnapshotQr('bad'), null, 'snap.bad');

  const endpoint = StoreLiveSyncEndpoint(
    hosts: <String>['192.168.43.1', '10.0.0.2'],
    port: 45123,
    token: 'tok-xyz',
    storeId: 's1',
    storeName: 'Main',
  );
  final liveQr = StoreSyncCodec.encodeLiveSyncQr(endpoint);
  _expectTrue(liveQr.startsWith('so-sync://'), 'live.prefix');
  final decodedLive = StoreSyncCodec.decodeLiveSyncQr(liveQr);
  _expectEqual(decodedLive?.port, 45123, 'live.port');
  _expectEqual(decodedLive?.token, 'tok-xyz', 'live.token');
  _expectEqual(decodedLive?.hosts.length, 2, 'live.hosts');
  _expectEqual(
    StoreSyncCodec.decodeLiveSyncQr('so-sync://bad'),
    null,
    'live.bad',
  );

  var threwVariantLimit = false;
  try {
    StoreSyncCodec.encodeSnapshotQr(
      StoreSyncBundle(
        store: const GodownStore(storeId: 's1', name: 'Main', code: 'M'),
        variants: List<SizeVariant>.generate(
          125,
          (i) => SizeVariant(
            variantId: 'v$i',
            itemId: 'i1',
            storeId: 's1',
            label: 'S$i',
          ),
        ),
      ),
    );
  } on QrCapacityExceededException {
    threwVariantLimit = true;
  }
  _expectTrue(threwVariantLimit, 'qr.maxVariants');

  var threwByteLimit = false;
  try {
    StoreSyncCodec.encodeSnapshotQr(
      StoreSyncBundle(
        store: const GodownStore(storeId: 's1', name: 'Main', code: 'M'),
        movements: List<StockMovement>.generate(
          120,
          (i) => StockMovement(
            movementId: 'mv-$i-unique-$i-${i * 97}',
            storeId: 's1',
            itemId: 'i1',
            variantId: 'v1',
            type: MovementType.inPurchase,
            quantity: i + 1,
            signedDelta: i + 1,
            note: 'Unique invoice batch-$i-${i * 7919}',
            dateKey: '2026-12-22',
            createdAtMs: 1000 + i,
          ),
        ),
      ),
    );
  } on QrCapacityExceededException {
    threwByteLimit = true;
  }
  _expectTrue(threwByteLimit, 'qr.maxQrBytes');

  // 5. Loopback LAN Sync Server & Client
  var hostBundle = const StoreSyncBundle(
    store: GodownStore(storeId: 's1', name: 'Main', code: 'M'),
    items: <MaterialItem>[
      MaterialItem(
        itemId: 'i-host',
        storeId: 's1',
        name: 'Host Item',
        updatedAtMs: 100,
      ),
    ],
  );
  final server = await StoreLanSyncServer.start(
    storeId: 's1',
    storeName: 'Main',
    bindAddress: InternetAddress.loopbackIPv4,
    advertisedHosts: const <String>['127.0.0.1'],
    token: 'loopback-token-99',
    onExchange: (incoming) {
      final merged = StoreSyncCodec.mergeBundles(
        local: hostBundle,
        incoming: incoming,
        localFileExists: (_) => true,
      );
      hostBundle = merged.merged;
      return hostBundle;
    },
  );
  try {
    const peerBundle = StoreSyncBundle(
      store: GodownStore(storeId: 's1', name: 'Main', code: 'M'),
      items: <MaterialItem>[
        MaterialItem(
          itemId: 'i-peer',
          storeId: 's1',
          name: 'Peer Item',
          updatedAtMs: 200,
        ),
      ],
    );

    var threw401 = false;
    try {
      await StoreLanSyncClient.syncWithHost(
        host: '127.0.0.1',
        port: server.port,
        token: 'wrong-token',
        localBundle: peerBundle,
      );
    } on StoreLanSyncException catch (e) {
      threw401 = e.statusCode == 401;
    }
    _expectTrue(threw401, 'lanSync.rejectsBadToken');

    var threwMismatch = false;
    try {
      await StoreLanSyncClient.syncWithHost(
        host: '127.0.0.1',
        port: server.port,
        token: server.token,
        localBundle: const StoreSyncBundle(
          store: GodownStore(storeId: 'other-store', name: 'Other', code: 'O'),
        ),
      );
    } on StoreLanSyncException catch (e) {
      threwMismatch = e.statusCode == 409;
    }
    _expectTrue(threwMismatch, 'lanSync.rejectsStoreMismatch');

    final responseBundle = await StoreLanSyncClient.syncWithEndpoint(
      endpoint: server.endpoint,
      localBundle: peerBundle,
      compressRequest: true,
    );
    _expectEqual(responseBundle.items.length, 2, 'lanSync.peerItems');
    _expectEqual(hostBundle.items.length, 2, 'lanSync.hostItems');
    _expectTrue(
      server.recentLogs.any((e) => !e.isError),
      'lanSync.serverLogged',
    );
    _expectEqual(
      StoreSyncCodec.decodeLiveSyncQr(server.qrPayload)?.token,
      server.token,
      'lanSync.qrPayload',
    );

    // 5b. HttpException on invalid peer bytes wraps into StoreLanSyncException and falls back across hosts
    final acceptedSockets = <Socket>[];
    final badHostServer = await ServerSocket.bind(
      InternetAddress('127.0.0.2'),
      server.port,
    );
    badHostServer.listen((socket) {
      acceptedSockets.add(socket);
      var sent = false;
      socket.listen(
        (_) async {
          if (sent) return;
          sent = true;
          socket.add(utf8.encode('NOT_HTTP_RESPONSE\r\n\r\n'));
          await socket.flush();
          await socket.close();
        },
        onError: (_) {},
        cancelOnError: true,
      );
    });
    try {
      var wrappedHttpErr = false;
      try {
        await StoreLanSyncClient.syncWithHost(
          host: '127.0.0.2',
          port: server.port,
          token: server.token,
          localBundle: peerBundle,
        );
      } on StoreLanSyncException catch (e) {
        wrappedHttpErr = e.statusCode == null;
      }
      _expectTrue(wrappedHttpErr, 'lanSync.wrapsHttpException');

      final fallbackMerged = await StoreLanSyncClient.syncWithEndpoint(
        endpoint: StoreLiveSyncEndpoint(
          hosts: <String>['127.0.0.2', '127.0.0.1'],
          port: server.port,
          token: server.token,
          storeId: 's1',
          storeName: 'Main',
        ),
        localBundle: peerBundle,
      );
      _expectEqual(
        fallbackMerged.items.length,
        2,
        'lanSync.httpExceptionFallback',
      );
    } finally {
      for (final socket in acceptedSockets) {
        socket.destroy();
      }
      await badHostServer.close();
    }
  } finally {
    await server.stop();
  }

  // 5c. Bounded gzip guards reject oversized snapshot QRs and LAN request bodies
  final oversizedSnapBytes = gzip.encode(utf8.encode(' ' * (300 * 1024)));
  final oversizedSnapQr =
      'so-snap://${base64Url.encode(oversizedSnapBytes).replaceAll('=', '')}';
  _expectEqual(
    StoreSyncCodec.decodeSnapshotQr(oversizedSnapQr),
    null,
    'snapshotQr.rejectsOversizedGzip',
  );

  final guardServer = await StoreLanSyncServer.start(
    storeId: 's1',
    storeName: 'Main',
    onExchange: (_) async => hostBundle,
  );
  final client = HttpClient();
  try {
    final oversizedLanBody = gzip.encode(utf8.encode(' ' * (33 * 1024 * 1024)));
    final req = await client.post('127.0.0.1', guardServer.port, '/sync');
    req.headers.set(HttpHeaders.contentEncodingHeader, 'gzip');
    req.headers.contentType = ContentType.json;
    req.headers.set(
      HttpHeaders.authorizationHeader,
      'Bearer ${guardServer.token}',
    );
    req.headers.set('x-sync-token', guardServer.token);
    req.add(oversizedLanBody);
    final resp = await req.close();
    await resp.drain<void>();
    _expectEqual(
      resp.statusCode,
      HttpStatus.badRequest,
      'lanSync.rejectsOversizedGzip',
    );
  } finally {
    client.close(force: true);
    await guardServer.stop();
  }

  // Task 1B: MaterialStage serialization, specSignature compatibility, and StockFitCalculator checks
  const baseVariant = SizeVariant(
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
  final baseSig = baseVariant.specSignature;
  final fullRawExplicit = baseVariant.copyWith(stage: MaterialStage.fullRaw);
  _expectEqual(
    fullRawExplicit.specSignature,
    baseSig,
    'MaterialStage.fullRaw.specSignatureUnchanged',
  );
  final offcutRoundtrip = SizeVariant.fromMap(
    baseVariant
        .copyWith(
          variantId: 'v-off-1',
          stage: MaterialStage.offcut,
          drawingRef: 'JT-2026-208',
          sourceVariantId: 'v-parent',
        )
        .toMap(),
  );
  _expectEqual(
    offcutRoundtrip.stage,
    MaterialStage.offcut,
    'SizeVariant.offcut.stage',
  );
  _expectEqual(
    offcutRoundtrip.drawingRef,
    'JT-2026-208',
    'SizeVariant.offcut.drawingRef',
  );
  _expectEqual(
    offcutRoundtrip.sourceVariantId,
    'v-parent',
    'SizeVariant.offcut.sourceVariantId',
  );
  _expectTrue(
    offcutRoundtrip.specSignature != baseSig &&
        offcutRoundtrip.specSignature.endsWith('|offcut'),
    'SizeVariant.offcut.specSignatureDistinct',
  );
  _expectEqual(
    SizeVariant.fromMap(const <String, dynamic>{'stage': 'bad_stage'}).stage,
    MaterialStage.fullRaw,
    'MaterialStage.corruptFallback',
  );

  // StockFitCalculator unit conversion & cut-fit ranking
  _expectEqual(
    StockFitCalculator.toMillimeters(1, DimensionUnit.inch),
    25.4,
    'StockFitCalculator.toMillimeters(1 inch)',
  );
  _expectEqual(
    StockFitCalculator.toMillimeters(null, DimensionUnit.mm),
    null,
    'StockFitCalculator.toMillimeters(null)',
  );
  const fitSmallOffcut = SizeVariant(
    variantId: 'fit-small',
    itemId: 'i-en31',
    storeId: 's-1',
    binId: 'b-off',
    label: '120x80x20 mm',
    length: 120,
    width: 80,
    thickness: 20,
    dimensionUnit: DimensionUnit.mm,
    quantity: 1,
    stage: MaterialStage.offcut,
    drawingRef: 'JT-2026-208-04-1001',
  );
  const fitInchOffcut = SizeVariant(
    variantId: 'fit-inch',
    itemId: 'i-en31',
    storeId: 's-1',
    label: '1x4x8 inch',
    length: 1,
    width: 4,
    thickness: 8,
    dimensionUnit: DimensionUnit.inch,
    quantity: 1,
    stage: MaterialStage.offcut,
  );
  const fitLargeOffcut = SizeVariant(
    variantId: 'fit-large',
    itemId: 'i-en31',
    storeId: 's-1',
    label: '300x200x20 mm',
    length: 300,
    width: 200,
    thickness: 20,
    dimensionUnit: DimensionUnit.mm,
    quantity: 1,
    stage: MaterialStage.offcut,
  );
  const fitFullRaw = SizeVariant(
    variantId: 'fit-raw',
    itemId: 'i-en31',
    storeId: 's-1',
    label: '1000x500x20 mm',
    length: 1000,
    width: 500,
    thickness: 20,
    dimensionUnit: DimensionUnit.mm,
    quantity: 2,
    stage: MaterialStage.fullRaw,
  );
  const fitZeroQty = SizeVariant(
    variantId: 'fit-zero',
    itemId: 'i-en31',
    storeId: 's-1',
    label: '100x50x20 mm',
    length: 100,
    width: 50,
    thickness: 20,
    dimensionUnit: DimensionUnit.mm,
    quantity: 0,
    stage: MaterialStage.offcut,
  );
  const fitTooSmall = SizeVariant(
    variantId: 'fit-no',
    itemId: 'i-en31',
    storeId: 's-1',
    label: '50x60x20 mm',
    length: 50,
    width: 60,
    thickness: 20,
    dimensionUnit: DimensionUnit.mm,
    quantity: 1,
    stage: MaterialStage.offcut,
  );

  _expectTrue(
    StockFitCalculator.fitsRequiredCut(
      variant: fitSmallOffcut,
      reqLength: 64,
      reqWidth: 20,
      reqThickness: 15,
    ),
    'StockFitCalculator.fitsRequiredCut(120x80x20)',
  );
  _expectTrue(
    !StockFitCalculator.fitsRequiredCut(
      variant: fitTooSmall,
      reqLength: 64,
      reqWidth: 20,
      reqThickness: 15,
    ),
    'StockFitCalculator.fitsRequiredCut(50x60x20 rejects)',
  );
  _expectTrue(
    StockFitCalculator.fitsRequiredCut(
      variant: fitInchOffcut,
      reqLength: 64,
      reqWidth: 20,
      reqThickness: 15,
    ),
    'StockFitCalculator.fitsRequiredCut(1x4x8 inch)',
  );
  final rankedFit = StockFitCalculator.findFittingVariants(
    variants: const <SizeVariant>[
      fitFullRaw,
      fitLargeOffcut,
      fitZeroQty,
      fitSmallOffcut,
      fitTooSmall,
    ],
    reqLength: 64,
    reqWidth: 20,
    reqThickness: 15,
  );
  _expectEqual(
    rankedFit.map((v) => v.variantId).join(','),
    'fit-small,fit-large,fit-raw',
    'StockFitCalculator.findFittingVariants.ranking',
  );

  const searchItem = MaterialItem(
    itemId: 'i-en31',
    storeId: 's-1',
    name: 'EN-31 Block',
    brandOrGrade: 'EN-31',
    skuOrCode: 'BLK-031',
  );
  const searchRack = StorageRack(
    rackId: 'r-off',
    storeId: 's-1',
    name: 'Offcut Rack',
    code: 'OFF',
  );
  const searchBin = StorageBin(
    binId: 'b-off',
    storeId: 's-1',
    rackId: 'r-off',
    shelfLabel: 'Shelf 2',
    binCode: 'OFF-S2-B1',
  );
  _expectTrue(
    StockFitCalculator.matchesSearchQuery(
      query: '120 80 en31',
      item: searchItem,
      variant: fitSmallOffcut,
      bin: searchBin,
      rack: searchRack,
    ),
    'StockFitCalculator.matchesSearchQuery(multiToken)',
  );
  _expectTrue(
    StockFitCalculator.matchesSearchQuery(
      query: '120×80x20',
      item: searchItem,
      variant: fitSmallOffcut,
      bin: searchBin,
      rack: searchRack,
    ),
    'StockFitCalculator.matchesSearchQuery(dimSeparators)',
  );
  _expectTrue(
    StockFitCalculator.matchesSearchQuery(
      query: 'JT-2026-208',
      item: searchItem,
      variant: fitSmallOffcut,
      bin: searchBin,
      rack: searchRack,
    ),
    'StockFitCalculator.matchesSearchQuery(drawingRef)',
  );
  _expectTrue(
    !StockFitCalculator.matchesSearchQuery(
      query: '999 en31',
      item: searchItem,
      variant: fitSmallOffcut,
      bin: searchBin,
      rack: searchRack,
    ),
    'StockFitCalculator.matchesSearchQuery(negative)',
  );

  // Fix Round 1 regressions:
  // 1) Transitive comparator across mixed 1D/2D/3D/dimensionless variants when no dims requested
  const mix1dLarge = SizeVariant(
    variantId: 'mix-1d-large',
    itemId: 'i-en31',
    storeId: 's-1',
    label: 'Alpha 1D',
    length: 500,
    dimensionUnit: DimensionUnit.mm,
    quantity: 1,
    stage: MaterialStage.offcut,
  );
  const mix1dSmall = SizeVariant(
    variantId: 'mix-1d-small',
    itemId: 'i-en31',
    storeId: 's-1',
    label: 'Charlie 1D',
    length: 100,
    dimensionUnit: DimensionUnit.mm,
    quantity: 1,
    stage: MaterialStage.offcut,
  );
  const mix2d = SizeVariant(
    variantId: 'mix-2d',
    itemId: 'i-en31',
    storeId: 's-1',
    label: 'Bravo 2D',
    length: 200,
    width: 150,
    dimensionUnit: DimensionUnit.mm,
    quantity: 1,
    stage: MaterialStage.offcut,
  );
  const mix3d = SizeVariant(
    variantId: 'mix-3d',
    itemId: 'i-en31',
    storeId: 's-1',
    label: 'Delta 3D',
    length: 120,
    width: 80,
    thickness: 20,
    dimensionUnit: DimensionUnit.mm,
    quantity: 1,
    stage: MaterialStage.offcut,
  );
  const mixNoDim = SizeVariant(
    variantId: 'mix-nodim',
    itemId: 'i-en31',
    storeId: 's-1',
    label: 'Aaron NoDim',
    quantity: 1,
    stage: MaterialStage.offcut,
  );
  const expectedMixOrder = 'mix-1d-small,mix-1d-large,mix-2d,mix-3d,mix-nodim';
  for (final perm in <List<SizeVariant>>[
    const <SizeVariant>[mix1dLarge, mix2d, mix1dSmall, mix3d, mixNoDim],
    const <SizeVariant>[mixNoDim, mix3d, mix1dSmall, mix2d, mix1dLarge],
    const <SizeVariant>[mix2d, mix1dLarge, mix3d, mixNoDim, mix1dSmall],
  ]) {
    _expectEqual(
      StockFitCalculator.findFittingVariants(variants: perm)
          .map((v) => v.variantId)
          .join(','),
      expectedMixOrder,
      'StockFitCalculator.findFittingVariants.mixedDimsTransitive',
    );
  }

  // 2) Comma-grouped dimensions >= 1,000 match ungrouped and grouped queries
  const plateItem = MaterialItem(
    itemId: 'i-ms',
    storeId: 's-1',
    name: 'MS Plate',
  );
  const fullPlateVariant = SizeVariant(
    variantId: 'v-1000',
    itemId: 'i-ms',
    storeId: 's-1',
    label: 'Full Plate',
    length: 1000,
    width: 500,
    thickness: 20,
    dimensionUnit: DimensionUnit.mm,
    quantity: 2,
    stage: MaterialStage.fullRaw,
  );
  _expectEqual(
    fullPlateVariant.formattedDimensions,
    '1,000 x 500 x 20 mm',
    'fullPlateVariant.formattedDimensions',
  );
  _expectTrue(
    StockFitCalculator.matchesSearchQuery(
      query: '1000 500',
      item: plateItem,
      variant: fullPlateVariant,
    ),
    'StockFitCalculator.matchesSearchQuery(1000 500)',
  );
  _expectTrue(
    StockFitCalculator.matchesSearchQuery(
      query: '1000x500',
      item: plateItem,
      variant: fullPlateVariant,
    ),
    'StockFitCalculator.matchesSearchQuery(1000x500)',
  );
  _expectTrue(
    StockFitCalculator.matchesSearchQuery(
      query: '1,000 500',
      item: plateItem,
      variant: fullPlateVariant,
    ),
    'StockFitCalculator.matchesSearchQuery(1,000 500)',
  );

  // ReportCalculator pure-Dart checks
  final reportAnchor = DateTime(2026, 12, 23, 12, 0);
  final reportMoves = <StockMovement>[
    const StockMovement(
      movementId: 'rm-1',
      storeId: 's1',
      itemId: 'i1',
      variantId: 'v1',
      type: MovementType.inPurchase,
      quantity: 12,
      signedDelta: 12,
      totalAmount: 1200,
      dateKey: '2026-12-23',
    ),
    const StockMovement(
      movementId: 'rm-2',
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
      movementId: 'rm-3',
      storeId: 's1',
      itemId: 'i1',
      variantId: 'v1',
      type: MovementType.opening,
      quantity: 5,
      signedDelta: 5,
      totalAmount: 500,
      dateKey: '2026-11-01',
    ),
  ];
  _expectEqual(
    ReportCalculator.filterMovementsByDate(
      reportMoves,
      ReportDateRange.today,
      now: reportAnchor,
    ).length,
    1,
    'ReportCalculator.today',
  );
  final r7 = ReportCalculator.filterMovementsByDate(
    reportMoves,
    ReportDateRange.week7,
    now: reportAnchor,
  );
  _expectEqual(r7.length, 2, 'ReportCalculator.week7');
  final rSum = ReportCalculator.summarizeMovements(r7);
  _expectEqual(rSum.totalInQty, 12.0, 'ReportCalculator.summary.in');
  _expectEqual(rSum.totalOutQty, 4.0, 'ReportCalculator.summary.out');
  _expectEqual(
    rSum.totalMovementAmount,
    1600.0,
    'ReportCalculator.summary.amt',
  );
  _expectEqual(
    ReportCalculator.filterOffcutVariants(<SizeVariant>[
      fitFullRaw,
      fitZeroQty,
      fitSmallOffcut,
    ]).map((v) => v.variantId).toList().join(','),
    'fit-small',
    'ReportCalculator.filterOffcutVariants',
  );
}
