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

  print('ALL PURE DART CHECKS PASSED (Task 1 + Task 2)');
}
