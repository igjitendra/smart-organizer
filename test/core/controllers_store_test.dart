import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';
import 'package:smart_organizer/app/theme/app_palette.dart';
import 'package:smart_organizer/core/calc/stock_calculator.dart';
import 'package:smart_organizer/core/database/local_store.dart';
import 'package:smart_organizer/features/khata_reorder/data/party_entry.dart';
import 'package:smart_organizer/features/khata_reorder/data/party_profile.dart';
import 'package:smart_organizer/features/khata_reorder/state/khata_reorder_controller.dart';
import 'package:smart_organizer/features/locations_sync/sync/store_sync_codec.dart';
import 'package:smart_organizer/features/reports_settings/state/settings_controller.dart';
import 'package:smart_organizer/features/stock/data/godown_store.dart';
import 'package:smart_organizer/features/stock/data/material_category.dart';
import 'package:smart_organizer/features/stock/data/material_item.dart';
import 'package:smart_organizer/features/stock/data/size_variant.dart';
import 'package:smart_organizer/features/stock/data/stock_movement.dart';
import 'package:smart_organizer/features/stock/data/stock_unit.dart';
import 'package:smart_organizer/features/stock/state/store_controller.dart';

void main() {
  late Directory tempDir;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('so_ctrl_test_');
    await LocalStore.init(testDir: tempDir.path);
  });

  tearDown(() async {
    await Hive.close();
    if (tempDir.existsSync()) {
      await tempDir.delete(recursive: true);
    }
  });

  test('LocalStore skips corrupt map rows, deleteBin requires relocation, and Party return updates stock', () async {
    // Inject corrupt row directly into itemsBox
    await Hive.box<dynamic>(LocalStore.itemsBoxName)
        .put('bad-row', 'not-a-map');
    await Hive.box<dynamic>(LocalStore.itemsBoxName)
        .put('empty-id-row', <String, dynamic>{'name': 'Broken'});

    final settings = SettingsController()..load();
    final khata = KhataReorderController()..load();
    final store = StoreController(
      khataController: khata,
      settingsController: settings,
    )..load();

    expect(store.categories.length, MaterialCategory.builtInPresets().length);
    expect(store.itemsForScope(SettingsController.allLocationsId), isEmpty);

    final st = await store.createStore(name: 'Main Godown', code: 'MAIN');
    await settings.setActiveStoreId(st.storeId);
    final rack = await store.saveRack(
      storeId: st.storeId,
      name: 'Rack A',
      code: 'RA',
    );
    final bin1 = await store.saveBin(
      storeId: st.storeId,
      rackId: rack.rackId,
      shelfLabel: 'S1',
      binCode: 'RA-S1',
    );
    final bin2 = await store.saveBin(
      storeId: st.storeId,
      rackId: rack.rackId,
      shelfLabel: 'S2',
      binCode: 'RA-S2',
    );

    final itemRes = await store.saveNewItemWithVariant(
      storeId: st.storeId,
      name: 'GI Pipe',
      categoryId: 'pipes',
      binId: bin1.binId,
      variantLabel: '1/2"',
      initialQty: 20,
      unit: StockUnit.pcs,
      minStockAlert: 5,
    );
    expect(store.variantsInBin(bin1.binId).single.quantity, 20);
    expect(
      store.movementsForScope(st.storeId).single.type,
      MovementType.opening,
    );

    // Deleting non-empty bin without relocation target throws
    expect(
      () => store.deleteBin(bin1.binId),
      throwsA(isA<BinNotEmptyException>()),
    );

    final worker = await khata.saveParty(
      storeId: st.storeId,
      name: 'Ramesh',
      role: PartyRole.worker,
    );
    await store.recordMovement(
      MovementInput(
        storeId: st.storeId,
        itemId: itemRes.item.itemId,
        variantId: itemRes.variant.variantId,
        type: MovementType.outIssue,
        quantity: 6,
        party: worker,
        ratePerUnit: 0,
      ),
    );
    expect(store.variantsInBin(bin1.binId).single.quantity, 14);
    expect(
      khata
          .summaryForParty(worker.partyId)
          .unreturnedMaterials
          .single
          .pendingQty,
      6,
    );

    await store.recordMovement(
      MovementInput(
        storeId: st.storeId,
        itemId: itemRes.item.itemId,
        variantId: itemRes.variant.variantId,
        type: MovementType.returnIn,
        quantity: 2,
        targetBinId: bin2.binId,
        party: worker,
      ),
    );
    expect(store.variantsInBin(bin1.binId).single.quantity, 14);
    expect(store.variantsInBin(bin2.binId).single.quantity, 2);
    expect(
      khata
          .summaryForParty(worker.partyId)
          .unreturnedMaterials
          .single
          .pendingQty,
      4,
    );

    // Relocate bin1 remaining variant to bin2 and delete bin1
    await store.deleteBin(bin1.binId, moveVariantsToBinId: bin2.binId);
    expect(
      store.binsForStore(st.storeId).any((b) => b.binId == bin1.binId),
      isFalse,
    );
    expect(store.variantsInBin(bin2.binId).single.quantity, 16);
    expect(store.binById(bin1.binId), isNull);
    expect(store.rackById('missing-rack'), isNull);
  });

  test('SettingsController supports Company vs Shop profile and multi-location allLocationsId scope queries', () async {
    final settings = SettingsController()..load();
    final khata = KhataReorderController()..load();
    final store = StoreController(
      khataController: khata,
      settingsController: settings,
    )..load();

    await settings.setLanguage('hi');
    await settings.setThemeMode(ThemeMode.dark);
    await settings.setAccentColor(AppPalette.blue);
    await settings.setBusinessProfile(
      businessType: BusinessType.company,
      businessName: 'Bharat Steel Works',
      userName: 'Vikram',
    );
    await settings.completeOnboarding(
      activeStoreId: SettingsController.allLocationsId,
      defaultUnit: StockUnit.kg,
    );

    expect(settings.isHindi, isTrue);
    expect(settings.themeMode, ThemeMode.dark);
    expect(settings.accentColorValue, AppPalette.blue.toARGB32());
    expect(settings.businessType, BusinessType.company);
    expect(settings.companyName, 'Bharat Steel Works');
    expect(settings.userName, 'Vikram');
    expect(settings.onboardingDone, isTrue);
    expect(settings.defaultUnit, StockUnit.kg);
    expect(settings.isAllLocationsSelected, isTrue);

    final createdStores = await store.createMultipleStores(const <StoreDraft>[
      StoreDraft(name: 'Raw Material Store', code: 'RMS'),
      StoreDraft(name: 'Production Floor', code: 'PROD'),
      StoreDraft(name: 'Old Yard', code: 'OLD'),
    ]);
    final s1 = createdStores[0];
    final s2 = createdStores[1];
    final archivedStore = createdStores[2];
    await store.setStoreArchived(archivedStore.storeId, true);

    final r1 = await store.saveRack(
      storeId: s1.storeId,
      name: 'Rack 1',
      code: 'R1',
    );
    final b1 = await store.saveBin(
      storeId: s1.storeId,
      rackId: r1.rackId,
      shelfLabel: 'Shelf A',
      binCode: 'R1-A',
    );
    final r2 = await store.saveRack(
      storeId: s2.storeId,
      name: 'Bay 1',
      code: 'B1',
    );
    final b2 = await store.saveBin(
      storeId: s2.storeId,
      rackId: r2.rackId,
      shelfLabel: 'Bay Slot',
      binCode: 'B1-S1',
    );

    final item1 = await store.saveNewItemWithVariant(
      storeId: s1.storeId,
      name: 'MS Angle',
      categoryId: 'steel_metal',
      binId: b1.binId,
      variantLabel: '50x50mm',
      initialQty: 4,
      unit: StockUnit.kg,
      minStockAlert: 10,
    );
    await store.saveNewItemWithVariant(
      storeId: s2.storeId,
      name: 'Welding Wire',
      categoryId: 'hardware',
      binId: b2.binId,
      variantLabel: '1.2mm',
      initialQty: 30,
      unit: StockUnit.kg,
      minStockAlert: 5,
    );
    await store.saveNewItemWithVariant(
      storeId: archivedStore.storeId,
      name: 'Archived Scrap',
      categoryId: 'general',
      variantLabel: 'Scrap',
      initialQty: 2,
      unit: StockUnit.kg,
      minStockAlert: 5,
    );

    // All Locations aggregates non-archived stores only
    expect(store.stores.length, 2);
    expect(store.allStores.length, 3);
    expect(store.itemsForScope(StoreController.allLocationsId).length, 2);
    expect(store.racksForScope(StoreController.allLocationsId).length, 2);
    expect(store.binsForScope(StoreController.allLocationsId).length, 2);
    expect(store.variantsForScope(StoreController.allLocationsId).length, 2);
    expect(store.movementsForScope(StoreController.allLocationsId).length, 2);
    expect(
      store
          .lowStockVariantsForScope(StoreController.allLocationsId)
          .single
          .variantId,
      item1.variant.variantId,
    );

    // Specific store scope isolates cleanly
    expect(store.itemsForScope(s1.storeId).single.name, 'MS Angle');
    expect(store.itemsForScope(s2.storeId).single.name, 'Welding Wire');
    expect(store.lowStockVariantsForScope(s2.storeId), isEmpty);

    // Add second variant to existing item and relocate bin1 to Unassigned ('')
    final addedVar = await store.addVariantToItem(
      itemId: item1.item.itemId,
      binId: b1.binId,
      label: '75x75mm',
      initialQty: 12,
      unit: StockUnit.kg,
    );
    expect(addedVar.openingMovement?.type, MovementType.opening);
    await store.deleteBin(b1.binId, moveVariantsToBinId: '');
    expect(store.variantsInBin('', storeId: s1.storeId).length, 2);

    // Reload settings from Hive to verify persistence
    final reloadedSettings = SettingsController()..load();
    expect(reloadedSettings.businessType, BusinessType.company);
    expect(reloadedSettings.companyName, 'Bharat Steel Works');
    expect(reloadedSettings.isHindi, isTrue);
    expect(reloadedSettings.defaultUnit, StockUnit.kg);
  });

  test('deleteItem records tombstones and removes linked reorder items while preserving PartyEntry history', () async {
    final khata = KhataReorderController()..load();
    final store = StoreController(khataController: khata)..load();

    final st = await store.createStore(name: 'Shop Counter', code: 'SHOP');
    final worker = await khata.saveParty(
      storeId: st.storeId,
      name: 'Suresh',
      role: PartyRole.worker,
    );
    final saved = await store.saveNewItemWithVariant(
      storeId: st.storeId,
      name: 'Brass Valve',
      categoryId: 'pipes',
      variantLabel: '1 inch',
      initialQty: 15,
      unit: StockUnit.pcs,
      minStockAlert: 10,
    );

    await store.recordMovement(
      MovementInput(
        storeId: st.storeId,
        itemId: saved.item.itemId,
        variantId: saved.variant.variantId,
        type: MovementType.outIssue,
        quantity: 6,
        party: worker,
        ratePerUnit: 120,
      ),
    );
    await khata.addCashEntry(
      storeId: st.storeId,
      partyId: worker.partyId,
      entryType: PartyEntryType.cashReceived,
      amount: 200,
    );

    final linkedReorder = await khata.saveReorderItem(
      storeId: st.storeId,
      itemId: saved.item.itemId,
      variantId: saved.variant.variantId,
      title: 'Brass Valve 1"',
      neededQty: 10,
    );
    final unrelatedReorder = await khata.saveReorderItem(
      storeId: st.storeId,
      title: 'Teflon Tape',
      neededQty: 20,
    );

    await store.deleteItem(saved.item.itemId);

    expect(store.itemById(saved.item.itemId), isNull);
    expect(store.variantsForItem(saved.item.itemId), isEmpty);
    expect(store.movementsForItem(saved.item.itemId), isEmpty);
    expect(
      khata.reorderItemsForStore(st.storeId).single.reorderId,
      unrelatedReorder.reorderId,
    );

    final updatedStore = store.storeById(st.storeId)!;
    expect(updatedStore.deletedItemIds, contains(saved.item.itemId));
    expect(updatedStore.deletedVariantIds, contains(saved.variant.variantId));
    expect(updatedStore.deletedReorderIds, contains(linkedReorder.reorderId));

    // PartyEntry ledger must NEVER be deleted when an item is deleted
    final summary = khata.summaryForParty(worker.partyId);
    expect(summary.unreturnedMaterials.single.pendingQty, 6);
    expect(summary.netRupees, 520);
    expect(khata.entriesForParty(worker.partyId).length, 2);
  });

  test('exportStoreBundle and applySyncBundle reconcile concurrent movements, strip missing remote photos, and reload Khata', () async {
    final settings = SettingsController()..load();
    final khata = KhataReorderController()..load();
    final store = StoreController(
      khataController: khata,
      settingsController: settings,
    )..load();

    final st = await store.createStore(name: 'Branch A', code: 'BRA');
    final existingPhoto = File('${tempDir.path}/local_proof.jpg')
      ..writeAsBytesSync(<int>[1, 2, 3]);
    final saved = await store.saveNewItemWithVariant(
      storeId: st.storeId,
      name: 'Copper Coil',
      categoryId: 'electrical',
      variantLabel: '2.5 sqmm',
      initialQty: 10,
      unit: StockUnit.roll,
      itemPhotoPaths: <String>[existingPhoto.path],
    );

    final localBundle = store.exportStoreBundle(st.storeId);
    expect(localBundle.items.single.itemId, saved.item.itemId);

    // Remote peer brings a new party, a linked outIssue movement, a new item with missing remote photo,
    // and a new custom category.
    final nowMs = DateTime.now().millisecondsSinceEpoch + 5000;
    final incoming = StoreSyncBundle(
      exportedAtMs: nowMs,
      store: GodownStore(
        storeId: st.storeId,
        name: 'Branch A',
        code: 'BRA',
        updatedAtMs: nowMs,
      ),
      categories: const <MaterialCategory>[
        MaterialCategory(
          categoryId: 'custom-solar',
          nameEn: 'Solar Parts',
          nameHi: 'सोलर पार्ट्स',
          isBuiltIn: false,
          updatedAtMs: 5000,
        ),
      ],
      items: <MaterialItem>[
        saved.item.copyWith(
          photoPaths: <String>[
            existingPhoto.path,
            '${tempDir.path}/remote_missing.jpg',
          ],
          updatedAtMs: nowMs,
        ),
        MaterialItem(
          itemId: 'remote-item-1',
          storeId: st.storeId,
          name: 'MC4 Connector',
          categoryId: 'custom-solar',
          photoPaths: const <String>['/nonexistent/peer/photo.jpg'],
          createdAtMs: nowMs,
          updatedAtMs: nowMs,
        ),
      ],
      variants: <SizeVariant>[
        saved.variant.copyWith(quantity: 7, updatedAtMs: nowMs),
        SizeVariant(
          variantId: 'remote-var-1',
          itemId: 'remote-item-1',
          storeId: st.storeId,
          label: 'Pair',
          quantity: 25,
          unit: StockUnit.pcs,
          createdAtMs: nowMs,
          updatedAtMs: nowMs,
        ),
      ],
      movements: <StockMovement>[
        StockMovement(
          movementId: 'peer-mv-out-1',
          storeId: st.storeId,
          itemId: saved.item.itemId,
          variantId: saved.variant.variantId,
          type: MovementType.outIssue,
          quantity: 3,
          signedDelta: -3,
          balanceBefore: 10,
          balanceAfter: 7,
          partyId: 'peer-party-1',
          partyNameSnapshot: 'Peer Contractor',
          dateKey: '2026-12-22',
          createdAtMs: nowMs,
          updatedAtMs: nowMs,
        ),
      ],
      parties: <PartyProfile>[
        PartyProfile(
          partyId: 'peer-party-1',
          storeId: st.storeId,
          name: 'Peer Contractor',
          role: PartyRole.contractor,
          createdAtMs: nowMs,
          updatedAtMs: nowMs,
        ),
      ],
      partyEntries: <PartyEntry>[
        PartyEntry(
          entryId: 'peer-pe-1',
          storeId: st.storeId,
          partyId: 'peer-party-1',
          movementId: 'peer-mv-out-1',
          itemId: saved.item.itemId,
          variantId: saved.variant.variantId,
          entryType: PartyEntryType.materialIssued,
          itemSummary: 'Copper Coil',
          sizeLabelSnapshot: '2.5 sqmm',
          quantity: 3,
          unit: 'roll',
          dateKey: '2026-12-22',
          createdAtMs: nowMs,
          updatedAtMs: nowMs,
        ),
      ],
    );

    final mergeResult = await store.applySyncBundle(incoming);
    expect(mergeResult.addedItems, 1);
    expect(mergeResult.addedMovements, 1);
    expect(mergeResult.strippedRemotePhotos, 2);

    // Variant quantity reconciled from 10 - 3 = 7
    expect(store.variantById(saved.variant.variantId)?.quantity, 7);
    // Local photo preserved, missing remote photos stripped
    expect(store.itemById(saved.item.itemId)?.photoPaths, <String>[
      existingPhoto.path,
    ]);
    expect(store.itemById('remote-item-1')?.photoPaths, isEmpty);
    expect(store.categoryById('custom-solar')?.nameEn, 'Solar Parts');
    // KhataController reloaded cleanly with peer party and entry
    expect(
      khata
          .summaryForParty('peer-party-1')
          .unreturnedMaterials
          .single
          .pendingQty,
      3,
    );

    // LocalStore export/import roundtrip & corrupt import protection
    final snapshot = LocalStore.exportAllBoxesMap();
    expect(
      () => LocalStore.importAllBoxesMap(<String, dynamic>{
        LocalStore.storesBoxName: 'not-a-map',
      }),
      throwsA(isA<FormatException>()),
    );
    // Existing live store intact after failed import
    expect(LocalStore.readStores().single.name, 'Branch A');

    await LocalStore.clearAllForTest();
    expect(LocalStore.readStores(), isEmpty);

    await LocalStore.importAllBoxesMap(snapshot);
    expect(LocalStore.readStores().single.name, 'Branch A');
  });

  test('Cross-godown transfer, rack safety, and deletedCategoryIds seeding exclusion work cleanly', () async {
    final settings = SettingsController()..load();
    final khata = KhataReorderController()..load();
    final store = StoreController(
      khataController: khata,
      settingsController: settings,
    )..load();

    final s1 = await store.createStore(name: 'Store One', code: 'ST1');
    final s2 = await store.createStore(name: 'Store Two', code: 'ST2');
    final r1 = await store.saveRack(
      storeId: s1.storeId,
      name: 'Rack 1',
      code: 'R1',
    );
    final b1 = await store.saveBin(
      storeId: s1.storeId,
      rackId: r1.rackId,
      shelfLabel: 'S1',
      binCode: 'R1-S1',
    );
    final r2 = await store.saveRack(
      storeId: s2.storeId,
      name: 'Rack 2',
      code: 'R2',
    );
    final b2 = await store.saveBin(
      storeId: s2.storeId,
      rackId: r2.rackId,
      shelfLabel: 'S1',
      binCode: 'R2-S1',
    );

    final saved = await store.saveNewItemWithVariant(
      storeId: s1.storeId,
      name: 'MS Rod',
      skuOrCode: 'ROD-10',
      categoryId: 'steel_metal',
      binId: b1.binId,
      variantLabel: '10mm',
      initialQty: 30,
      unit: StockUnit.pcs,
    );

    final transferOutcome = await store.recordMovement(
      MovementInput(
        storeId: s1.storeId,
        itemId: saved.item.itemId,
        variantId: saved.variant.variantId,
        type: MovementType.transferOut,
        quantity: 12,
        targetStoreId: s2.storeId,
        targetBinId: b2.binId,
      ),
    );
    expect(transferOutcome.movements.length, 2);
    expect(store.variantsInBin(b1.binId).single.quantity, 18);
    expect(store.variantsInBin(b2.binId).single.quantity, 12);

    // Rack cannot be deleted while bins exist
    expect(
      () => store.deleteRack(r1.rackId),
      throwsA(isA<RackNotEmptyException>()),
    );

    // Delete category and verify re-init excludes deleted preset when box empty
    await store.deleteCategory('pipes');
    expect(settings.deletedCategoryIds, contains('pipes'));
    await LocalStore.categoriesBox.clear();
    await Hive.close();
    await LocalStore.init(testDir: tempDir.path);
    expect(
      LocalStore.readCategories().any((c) => c.categoryId == 'pipes'),
      isFalse,
    );

    // Re-saving category clears deletion tombstone
    final restoredSettings = SettingsController()..load();
    final restoredStore = StoreController(settingsController: restoredSettings)
      ..load();
    await restoredStore.saveCategory(
      categoryId: 'pipes',
      nameEn: 'Pipes & Plumbing',
    );
    expect(restoredSettings.deletedCategoryIds, isNot(contains('pipes')));
  });

  test('deleteBin merge relinks open PartyEntry returns, updates ReorderItem.variantId, and merges barcode/photos', () async {
    final settings = SettingsController()..load();
    final khata = KhataReorderController()..load();
    final store = StoreController(
      khataController: khata,
      settingsController: settings,
    )..load();

    final st = await store.createStore(name: 'Merge Godown', code: 'MRG');
    final rack = await store.saveRack(
      storeId: st.storeId,
      name: 'Rack M',
      code: 'RM',
    );
    final bin1 = await store.saveBin(
      storeId: st.storeId,
      rackId: rack.rackId,
      shelfLabel: 'S1',
      binCode: 'RM-S1',
    );
    final bin2 = await store.saveBin(
      storeId: st.storeId,
      rackId: rack.rackId,
      shelfLabel: 'S2',
      binCode: 'RM-S2',
    );

    final itemRes = await store.saveNewItemWithVariant(
      storeId: st.storeId,
      name: 'PVC Elbow',
      categoryId: 'pipes',
      binId: bin1.binId,
      variantLabel: '1/2"',
      initialQty: 20,
      unit: StockUnit.pcs,
      barcodeOrQr: 'QR-ELBOW-1',
      variantPhotoPaths: <String>['/tmp/shared.jpg', '/tmp/bin1_only.jpg'],
    );
    final destRes = await store.addVariantToItem(
      itemId: itemRes.item.itemId,
      binId: bin2.binId,
      label: '1/2"',
      initialQty: 5,
      unit: StockUnit.pcs,
      barcodeOrQr: '',
      photoPaths: <String>['/tmp/bin2_only.jpg', '/tmp/shared.jpg'],
    );

    // Second variant pair where destination already owns a non-empty barcode
    final secondSrc = await store.addVariantToItem(
      itemId: itemRes.item.itemId,
      binId: bin1.binId,
      label: '3/4"',
      initialQty: 10,
      unit: StockUnit.pcs,
      barcodeOrQr: 'QR-SRC-34',
    );
    final secondDest = await store.addVariantToItem(
      itemId: itemRes.item.itemId,
      binId: bin2.binId,
      label: '3/4"',
      initialQty: 3,
      unit: StockUnit.pcs,
      barcodeOrQr: 'QR-DEST-KEEP',
    );

    final worker = await khata.saveParty(
      storeId: st.storeId,
      name: 'Mahesh',
      role: PartyRole.worker,
    );
    final reorder = await khata.saveReorderItem(
      storeId: st.storeId,
      itemId: itemRes.item.itemId,
      variantId: itemRes.variant.variantId,
      title: 'PVC Elbow 1/2"',
      neededQty: 12,
    );

    await store.recordMovement(
      MovementInput(
        storeId: st.storeId,
        itemId: itemRes.item.itemId,
        variantId: itemRes.variant.variantId,
        type: MovementType.outIssue,
        quantity: 6,
        party: worker,
        ratePerUnit: 0,
      ),
    );
    final issuedEntry = khata.entriesForParty(worker.partyId).single;
    expect(issuedEntry.variantId, itemRes.variant.variantId);
    expect(
      khata
          .summaryForParty(worker.partyId)
          .unreturnedMaterials
          .single
          .pendingQty,
      6,
    );

    // Delete bin1 merging variants into bin2 (existingDest)
    await store.deleteBin(bin1.binId, moveVariantsToBinId: bin2.binId);

    final mergedDest = store.variantById(destRes.variant.variantId)!;
    expect(mergedDest.quantity, 19);
    expect(mergedDest.barcodeOrQr, 'QR-ELBOW-1');
    expect(mergedDest.photoPaths, <String>[
      '/tmp/bin2_only.jpg',
      '/tmp/shared.jpg',
      '/tmp/bin1_only.jpg',
    ]);
    expect(
      store.variantById(secondDest.variant.variantId)?.barcodeOrQr,
      'QR-DEST-KEEP',
    );
    expect(store.variantById(itemRes.variant.variantId), isNull);
    expect(store.variantById(secondSrc.variant.variantId), isNull);

    final updatedReorder = khata.reorderItemById(reorder.reorderId)!;
    expect(updatedReorder.variantId, destRes.variant.variantId);
    expect(
      updatedReorder.updatedAtMs,
      greaterThanOrEqualTo(reorder.updatedAtMs),
    );

    final relinkedEntry = khata.entriesForParty(worker.partyId).single;
    expect(relinkedEntry.variantId, destRes.variant.variantId);
    expect(
      relinkedEntry.updatedAtMs,
      greaterThanOrEqualTo(issuedEntry.updatedAtMs),
    );

    // Returning against existingDest decrements pending balance cleanly
    await store.recordMovement(
      MovementInput(
        storeId: st.storeId,
        itemId: itemRes.item.itemId,
        variantId: destRes.variant.variantId,
        type: MovementType.returnIn,
        quantity: 4,
        targetBinId: bin2.binId,
        party: worker,
      ),
    );
    expect(store.variantById(destRes.variant.variantId)?.quantity, 23);
    final pendingRow = khata
        .summaryForParty(worker.partyId)
        .unreturnedMaterials
        .single;
    expect(pendingRow.variantId, destRes.variant.variantId);
    expect(pendingRow.pendingQty, 2);

    // Confirm Hive persistence of relinked PartyEntry and ReorderItem
    final reloadedKhata = KhataReorderController()..load();
    expect(
      reloadedKhata.reorderItemById(reorder.reorderId)?.variantId,
      destRes.variant.variantId,
    );
    expect(
      reloadedKhata
          .summaryForParty(worker.partyId)
          .unreturnedMaterials
          .single
          .pendingQty,
      2,
    );
  });

  test('recordMovement rejects itemId/variantId mismatch, trims transfer IDs, and syncs category tombstones consistently', () async {
    final settings = SettingsController()..load();
    final khata = KhataReorderController()..load();
    final store = StoreController(
      khataController: khata,
      settingsController: settings,
    )..load();

    final s1 = await store.createStore(name: 'Godown One', code: 'G1');
    final s2 = await store.createStore(name: 'Godown Two', code: 'G2');
    final r1 = await store.saveRack(
      storeId: s1.storeId,
      name: 'Rack 1',
      code: 'R1',
    );
    final b1 = await store.saveBin(
      storeId: s1.storeId,
      rackId: r1.rackId,
      shelfLabel: 'S1',
      binCode: 'G1-R1-S1',
    );
    final r2 = await store.saveRack(
      storeId: s2.storeId,
      name: 'Rack 2',
      code: 'R2',
    );
    final b2 = await store.saveBin(
      storeId: s2.storeId,
      rackId: r2.rackId,
      shelfLabel: 'S1',
      binCode: 'G2-R2-S1',
    );

    final itemA = await store.saveNewItemWithVariant(
      storeId: s1.storeId,
      name: 'Bolt M10',
      skuOrCode: 'BOLT-M10',
      categoryId: 'fasteners',
      binId: b1.binId,
      variantLabel: '50mm',
      initialQty: 25,
      unit: StockUnit.pcs,
    );
    final itemB = await store.saveNewItemWithVariant(
      storeId: s1.storeId,
      name: 'Nut M10',
      skuOrCode: 'NUT-M10',
      categoryId: 'fasteners',
      binId: b1.binId,
      variantLabel: 'Standard',
      initialQty: 10,
      unit: StockUnit.pcs,
    );

    // Mismatched itemId and variantId must throw MovementValidationException
    await expectLater(
      () => store.recordMovement(
        MovementInput(
          storeId: s1.storeId,
          itemId: itemA.item.itemId,
          variantId: itemB.variant.variantId,
          type: MovementType.outIssue,
          quantity: 2,
        ),
      ),
      throwsA(isA<MovementValidationException>()),
    );
    expect(store.variantById(itemA.variant.variantId)?.quantity, 25);
    expect(store.variantById(itemB.variant.variantId)?.quantity, 10);

    // Whitespace-padded transfer targetStoreId and targetBinId work cleanly
    final transferOutcome = await store.recordMovement(
      MovementInput(
        storeId: s1.storeId,
        itemId: itemA.item.itemId,
        variantId: itemA.variant.variantId,
        type: MovementType.transferOut,
        quantity: 7,
        targetStoreId: '  ${s2.storeId}  ',
        targetBinId: '  ${b2.binId}  ',
      ),
    );
    expect(transferOutcome.movements.length, 2);
    expect(transferOutcome.movements.first.toStoreId, s2.storeId);
    expect(transferOutcome.movements.first.toBinId, b2.binId);
    expect(store.variantById(itemA.variant.variantId)?.quantity, 18);
    expect(store.variantsInBin(b2.binId).single.quantity, 7);

    // Whitespace-padded returnIn targetBinId works; whitespace-only is still rejected
    final worker = await khata.saveParty(
      storeId: s1.storeId,
      name: 'Karan',
      role: PartyRole.worker,
    );
    await store.recordMovement(
      MovementInput(
        storeId: s1.storeId,
        itemId: itemA.item.itemId,
        variantId: itemA.variant.variantId,
        type: MovementType.outIssue,
        quantity: 3,
        party: worker,
      ),
    );
    await expectLater(
      () => store.recordMovement(
        MovementInput(
          storeId: s1.storeId,
          itemId: itemA.item.itemId,
          variantId: itemA.variant.variantId,
          type: MovementType.returnIn,
          quantity: 1,
          targetBinId: '   ',
          party: worker,
        ),
      ),
      throwsA(isA<MovementValidationException>()),
    );
    await store.recordMovement(
      MovementInput(
        storeId: s1.storeId,
        itemId: itemA.item.itemId,
        variantId: itemA.variant.variantId,
        type: MovementType.returnIn,
        quantity: 2,
        targetBinId: '  ${b1.binId}  ',
        party: worker,
      ),
    );
    expect(store.variantById(itemA.variant.variantId)?.quantity, 17);
    expect(
      khata
          .summaryForParty(worker.partyId)
          .unreturnedMaterials
          .single
          .pendingQty,
      1,
    );

    // setDeletedCategoryIds replaces prior tombstones and stays aligned across sync
    await settings.setDeletedCategoryIds(const <String>['old-cat']);
    expect(settings.deletedCategoryIds, const <String>['old-cat']);
    await settings.setDeletedCategoryIds(const <String>['replaced-cat']);
    expect(settings.deletedCategoryIds, const <String>['replaced-cat']);
    expect(LocalStore.readDeletedCategoryIds(), const <String>['replaced-cat']);
    final incoming = StoreSyncBundle(
      store: s1.copyWith(
        updatedAtMs: DateTime.now().millisecondsSinceEpoch + 1000,
      ),
      deletedCategoryIds: const <String>['remote-del-cat'],
    );
    await store.applySyncBundle(incoming);
    expect(settings.deletedCategoryIds, const <String>[
      'remote-del-cat',
      'replaced-cat',
    ]);
    expect(LocalStore.readDeletedCategoryIds(), const <String>[
      'remote-del-cat',
      'replaced-cat',
    ]);

    final archived = await store.createStore(name: 'Old Depot', code: 'OLD');
    await store.setStoreArchived(archived.storeId, true);

    expect(store.activeStores.length, 2);
    expect(store.archivedStores.length, 1);
    expect(store.resolveActiveScopeId(s1.storeId), s1.storeId);
    expect(
      store.resolveActiveScopeId('missing-store'),
      StoreController.allLocationsId,
    );
    expect(
      store.resolveActiveScopeId(store.archivedStores.single.storeId),
      StoreController.allLocationsId,
    );
    final bootstrap = store.exportOrBootstrapBundle(
      'remote-peer-1',
      storeName: 'Remote Branch',
    );
    expect(bootstrap.store.storeId, 'remote-peer-1');
    expect(bootstrap.store.name, 'Remote Branch');
    expect(bootstrap.items, isEmpty);
  });

  test('recordMovement saves leftover offcut, tracks queuedAutoReorder, upgrades searchItems, and SettingsController workshop presets persist', () async {
    final settings = SettingsController()..load();
    final khata = KhataReorderController()..load();
    final store = StoreController(
      khataController: khata,
      settingsController: settings,
    )..load();

    // Workshop preset defaults & toggle persistence
    await settings.applyShopPreset(workshopMode: true);
    expect(settings.defaultDimensionUnit, DimensionUnit.mm);
    expect(settings.enableOffcutTracking, isTrue);
    expect(settings.enableDimensionFitSearch, isTrue);
    expect(settings.enableDrawingRefField, isTrue);
    expect(settings.enableLocationsHierarchy, isTrue);
    expect(settings.enableSizeVariants, isTrue);
    expect(settings.enablePhotoProofs, isTrue);

    await settings.applyShopPreset(workshopMode: false);
    expect(settings.enableOffcutTracking, isFalse);
    expect(settings.enableDimensionFitSearch, isFalse);
    expect(settings.enableDrawingRefField, isFalse);
    expect(settings.enableLocationsHierarchy, isTrue);
    expect(settings.enableQrScanner, isTrue);
    expect(settings.enablePartyKhata, isTrue);
    expect(settings.enableReorderChecklist, isTrue);

    final reloadedSettings = SettingsController()..load();
    expect(reloadedSettings.enableOffcutTracking, isFalse);
    expect(reloadedSettings.enableDimensionFitSearch, isFalse);
    expect(reloadedSettings.enableDrawingRefField, isFalse);

    await settings.resetFeatureDefaults();
    expect(settings.enableOffcutTracking, isTrue);
    expect(settings.enableDimensionFitSearch, isTrue);
    expect(settings.enableDrawingRefField, isTrue);
    await settings.setFeatureFlag('autoAddLowStockReorder', true);

    final st = await store.createStore(name: 'Workshop', code: 'WS');
    final rack = await store.saveRack(
      storeId: st.storeId,
      name: 'Plate Rack',
      code: 'PR',
    );
    final binRaw = await store.saveBin(
      storeId: st.storeId,
      rackId: rack.rackId,
      shelfLabel: 'Raw Slot',
      binCode: 'PR-RAW',
    );
    final binOffcut = await store.saveBin(
      storeId: st.storeId,
      rackId: rack.rackId,
      shelfLabel: 'Offcut Slot',
      binCode: 'PR-OFF',
    );

    final parent = await store.saveNewItemWithVariant(
      storeId: st.storeId,
      name: 'EN-31 Block',
      brandOrGrade: 'EN-31',
      categoryId: 'steel_metal',
      binId: binRaw.binId,
      variantLabel: '1000x500x20 mm',
      length: 1000,
      width: 500,
      thickness: 20,
      dimensionUnit: DimensionUnit.mm,
      initialQty: 2,
      unit: StockUnit.pcs,
      minStockAlert: 1,
    );

    // Invalid offcut bin must fail atomically without decrementing parent stock
    await expectLater(
      () => store.recordMovement(
        MovementInput(
          storeId: st.storeId,
          itemId: parent.item.itemId,
          variantId: parent.variant.variantId,
          type: MovementType.outIssue,
          quantity: 1,
          leftoverOffcut: const OffcutDraft(
            destinationBinId: 'missing-bin',
            length: 450,
            width: 200,
            thickness: 20,
            dimensionUnit: DimensionUnit.mm,
          ),
        ),
      ),
      throwsA(isA<MovementValidationException>()),
    );
    expect(store.variantById(parent.variant.variantId)?.quantity, 2);

    // Stock OUT with valid leftover offcut persists child offcut & triggers auto-reorder
    final outcome = await store.recordMovement(
      MovementInput(
        storeId: st.storeId,
        itemId: parent.item.itemId,
        variantId: parent.variant.variantId,
        type: MovementType.outIssue,
        quantity: 1,
        referenceNo: 'JT-2026-208',
        leftoverOffcut: OffcutDraft(
          destinationBinId: binOffcut.binId,
          length: 450,
          width: 200,
          thickness: 20,
          dimensionUnit: DimensionUnit.mm,
        ),
      ),
    );

    expect(store.variantById(parent.variant.variantId)?.quantity, 1);
    expect(outcome.queuedAutoReorder, isTrue);
    expect(khata.reorderItemsForStore(st.storeId, isDone: false).length, 1);

    final offcut = outcome.createdOffcutVariant;
    expect(offcut, isNotNull);
    expect(offcut!.stage, MaterialStage.offcut);
    expect(offcut.sourceVariantId, parent.variant.variantId);
    expect(offcut.binId, binOffcut.binId);
    expect(offcut.drawingRef, 'JT-2026-208');
    expect(offcut.length, 450);
    expect(offcut.width, 200);
    expect(offcut.thickness, 20);
    expect(store.variantById(offcut.variantId)?.stage, MaterialStage.offcut);

    // Multi-token normalized search finds offcut item by dims, normalized grade, and drawing ref
    expect(
      store
          .searchItems(activeStoreId: st.storeId, query: '450 200 en31')
          .single
          .itemId,
      parent.item.itemId,
    );
    expect(
      store
          .searchItems(activeStoreId: st.storeId, query: 'JT-2026-208')
          .single
          .itemId,
      parent.item.itemId,
    );
    expect(
      store
          .searchItems(activeStoreId: st.storeId, query: 'PR-OFF')
          .single
          .itemId,
      parent.item.itemId,
    );
  });

  test('saveNewItemWithVariant and addVariantToItem persist stage and drawingRef atomically', () async {
    final settings = SettingsController()..load();
    final khata = KhataReorderController()..load();
    final store = StoreController(
      khataController: khata,
      settingsController: settings,
    )..load();

    final st = await store.createStore(name: 'Fab Shop', code: 'FAB');
    final saved = await store.saveNewItemWithVariant(
      storeId: st.storeId,
      name: 'SS Sheet',
      variantLabel: '400x200x3 mm',
      initialQty: 3,
      unit: StockUnit.pcs,
      stage: MaterialStage.offcut,
      drawingRef: '  DRG-404  ',
    );
    expect(saved.variant.stage, MaterialStage.offcut);
    expect(saved.variant.drawingRef, 'DRG-404');
    expect(saved.openingMovement, isNotNull);

    final added = await store.addVariantToItem(
      itemId: saved.item.itemId,
      label: 'Cut 150x100',
      initialQty: 2,
      unit: StockUnit.pcs,
      stage: MaterialStage.inProcess,
      drawingRef: 'JOB-99',
    );
    expect(added.variant.stage, MaterialStage.inProcess);
    expect(added.variant.drawingRef, 'JOB-99');
    expect(added.openingMovement, isNotNull);

    final reloaded = StoreController(
      khataController: khata,
      settingsController: settings,
    )..load();
    final reloadedFirst = reloaded.variantById(saved.variant.variantId);
    final reloadedSecond = reloaded.variantById(added.variant.variantId);
    expect(reloadedFirst?.stage, MaterialStage.offcut);
    expect(reloadedFirst?.drawingRef, 'DRG-404');
    expect(reloadedSecond?.stage, MaterialStage.inProcess);
    expect(reloadedSecond?.drawingRef, 'JOB-99');
  });
}
