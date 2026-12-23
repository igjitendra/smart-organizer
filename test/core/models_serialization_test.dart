import 'package:flutter_test/flutter_test.dart';
import 'package:smart_organizer/features/khata_reorder/data/party_entry.dart';
import 'package:smart_organizer/features/khata_reorder/data/party_profile.dart';
import 'package:smart_organizer/features/khata_reorder/data/reorder_item.dart';
import 'package:smart_organizer/features/stock/data/godown_store.dart';
import 'package:smart_organizer/features/stock/data/material_category.dart';
import 'package:smart_organizer/features/stock/data/material_item.dart';
import 'package:smart_organizer/features/stock/data/size_variant.dart';
import 'package:smart_organizer/features/stock/data/stock_movement.dart';
import 'package:smart_organizer/features/stock/data/stock_unit.dart';
import 'package:smart_organizer/features/stock/data/storage_bin.dart';
import 'package:smart_organizer/features/stock/data/storage_rack.dart';

void main() {
  test('All domain models roundtrip cleanly via toMap and fromMap', () {
    const store = GodownStore(
      storeId: 'st-1',
      name: 'Main Godown',
      code: 'MAIN',
      addressNote: 'Plot 14, Industrial Area',
      createdAtMs: 1000,
      updatedAtMs: 2000,
      deletedRackIds: ['r-old'],
      deletedBinIds: ['b-old'],
      deletedItemIds: ['i-old'],
      deletedVariantIds: ['v-old'],
      deletedPartyIds: ['p-old'],
      deletedPartyEntryIds: ['pe-old'],
      deletedReorderIds: ['ro-old'],
    );
    final store2 = GodownStore.fromMap(store.toMap());
    expect(store2.deletedRackIds, ['r-old']);
    expect(store2.deletedBinIds, ['b-old']);
    expect(store2.deletedItemIds, ['i-old']);
    expect(store2.deletedVariantIds, ['v-old']);
    expect(store2.deletedPartyIds, ['p-old']);
    expect(store2.deletedPartyEntryIds, ['pe-old']);
    expect(store2.deletedReorderIds, ['ro-old']);

    const bin = StorageBin(
      binId: 'b-1',
      storeId: 'st-1',
      rackId: 'r-1',
      shelfLabel: 'Shelf 2',
      binCode: 'RA-S2-B1',
    );
    expect(bin.qrPayload, 'so://bin/st-1/b-1');
    expect(StorageBin.tryParseBinQr(bin.qrPayload), (
      storeId: 'st-1',
      binId: 'b-1',
    ));
    expect(StorageBin.tryParseBinQr('invalid'), isNull);
    expect(StorageBin.tryParseBinQr('so://bin/st-1/'), isNull);
    expect(StorageBin.tryParseBinQr('so://bin/st-1/b-1/extra'), isNull);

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
    expect(v2.isLowStock, isTrue);
    expect(v2.isOutOfStock, isFalse);
    expect(v2.specSignature, variant.specSignature);
    expect(v2.formattedDimensions, 'Dia 0.50 x 20 ft');
    expect(
      const SizeVariant(
        variantId: 'v-nodim',
        itemId: 'i-1',
        storeId: 'st-1',
        binId: '',
        label: 'Std',
        quantity: 1,
        unit: StockUnit.pcs,
      ).formattedDimensions,
      '',
    );

    final variantSameSpec = variant.copyWith(
      variantId: 'v-2',
      binId: 'b-2',
      label: '  1/2 INCH   X 20 FT ',
      length: 20.0,
    );
    expect(variantSameSpec.specSignature, variant.specSignature);
    expect(variant.copyWith(quantity: 0).isOutOfStock, isTrue);
    expect(variant.copyWith(minStockAlert: 0, quantity: 0).isLowStock, isFalse);

    final offcutVariant = variant.copyWith(
      variantId: 'v-off-1',
      stage: MaterialStage.offcut,
      drawingRef: 'JT-2026-208',
      sourceVariantId: 'v-parent',
    );
    final offcutRoundtrip = SizeVariant.fromMap(offcutVariant.toMap());
    expect(offcutRoundtrip.stage, MaterialStage.offcut);
    expect(offcutRoundtrip.drawingRef, 'JT-2026-208');
    expect(offcutRoundtrip.sourceVariantId, 'v-parent');
    expect(offcutRoundtrip.specSignature, isNot(variant.specSignature));
    expect(offcutRoundtrip.specSignature, endsWith('|offcut'));
    expect(
      variant.copyWith(stage: MaterialStage.fullRaw).specSignature,
      variant.specSignature,
    );

    expect(StockUnit.pcs.displayLabel(''), 'pcs');
    expect(StockUnit.custom.displayLabel('bag'), 'bag');
    expect(StockUnit.custom.displayLabel('  '), 'unit');

    final presets = MaterialCategory.builtInPresets();
    expect(presets.length, 9);
    expect(
      presets.every(
        (c) => c.isBuiltIn && c.nameEn.isNotEmpty && c.nameHi.isNotEmpty,
      ),
      isTrue,
    );
    expect(
      MaterialCategory.fromMap(presets.first.toMap()).categoryId,
      presets.first.categoryId,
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
    expect(StockMovement.fromMap(mv.toMap()).toStoreId, 'st-2');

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
    expect(PartyEntry.fromMap(entry.toMap()).quantity, 5);
    expect(
      PartyProfile.fromMap(
        const PartyProfile(
          partyId: 'p-1',
          storeId: 'st-1',
          name: 'Ramesh',
          role: PartyRole.worker,
        ).toMap(),
      ).role,
      PartyRole.worker,
    );
    expect(
      ReorderItem.fromMap(
        const ReorderItem(
          reorderId: 'ro-1',
          storeId: 'st-1',
          title: 'GI Pipe',
        ).toMap(),
      ).reorderId,
      'ro-1',
    );
    expect(
      StorageRack.fromMap(
        const StorageRack(
          rackId: 'r-1',
          storeId: 'st-1',
          name: 'Rack A',
          code: 'RA',
        ).toMap(),
      ).code,
      'RA',
    );
    expect(
      MaterialItem.fromMap(
        const MaterialItem(
          itemId: 'i-1',
          storeId: 'st-1',
          name: 'GI Pipe',
          categoryId: 'pipes',
        ).toMap(),
      ).name,
      'GI Pipe',
    );
  });

  test(
    'fromMap handles corrupt or missing fields defensively without throwing',
    () {
      final v = SizeVariant.fromMap({
        'quantity': 'bad',
        'unit': 'unknown_unit',
        'dimensionUnit': 'invalid_dim',
        'stage': 'invalid_stage',
        'length': 'not-a-number',
        'photoPaths': 'not-a-list',
      });
      expect(v.quantity, 0.0);
      expect(v.unit, StockUnit.pcs);
      expect(v.stage, MaterialStage.fullRaw);
      expect(v.drawingRef, '');
      expect(v.sourceVariantId, '');
      expect(v.length, isNull);
      expect(v.photoPaths, isEmpty);

      final store = GodownStore.fromMap({
        'isArchived': 'bad',
        'createdAtMs': 'nope',
        'deletedBinIds': 123,
      });
      expect(store.isArchived, isFalse);
      expect(store.createdAtMs, 0);
      expect(store.deletedBinIds, isEmpty);

      final mv = StockMovement.fromMap({
        'type': 'nonexistent',
        'quantity': double.nan,
        'toStoreId': '',
      });
      expect(mv.type, MovementType.adjustment);
      expect(mv.quantity, 0.0);
      expect(mv.toStoreId, isNull);

      final party = PartyProfile.fromMap({'role': 999});
      expect(party.role, PartyRole.worker);

      final entry = PartyEntry.fromMap({'entryType': null, 'amount': 'xyz'});
      expect(entry.entryType, PartyEntryType.materialIssued);
      expect(entry.amount, 0.0);

      final reorder = ReorderItem.fromMap({'neededQty': 'bad', 'isDone': 1});
      expect(reorder.neededQty, 0.0);
      expect(reorder.isDone, isTrue);
    },
  );
}
