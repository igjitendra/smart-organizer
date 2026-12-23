import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:smart_organizer/features/khata_reorder/data/party_entry.dart';
import 'package:smart_organizer/features/khata_reorder/data/party_profile.dart';
import 'package:smart_organizer/features/khata_reorder/data/reorder_item.dart';
import 'package:smart_organizer/features/locations_sync/sync/store_lan_sync_service.dart';
import 'package:smart_organizer/features/locations_sync/sync/store_sync_codec.dart';
import 'package:smart_organizer/features/stock/data/godown_store.dart';
import 'package:smart_organizer/features/stock/data/material_category.dart';
import 'package:smart_organizer/features/stock/data/material_item.dart';
import 'package:smart_organizer/features/stock/data/size_variant.dart';
import 'package:smart_organizer/features/stock/data/stock_movement.dart';
import 'package:smart_organizer/features/stock/data/stock_unit.dart';
import 'package:smart_organizer/features/stock/data/storage_bin.dart';
import 'package:smart_organizer/features/stock/data/storage_rack.dart';

void main() {
  test('Initial peer variant import does not double-count opening movements and strips missing remote photos', () {
    const emptyLocal = StoreSyncBundle(
      store: GodownStore(storeId: 's1', name: 'Main', code: 'M'),
    );
    const incoming = StoreSyncBundle(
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

    final res = StoreSyncCodec.mergeBundles(
      local: emptyLocal,
      incoming: incoming,
      localFileExists: (path) => path == '/local/bin.jpg',
    );
    expect(res.merged.variants.single.quantity, 40);
    expect(res.merged.items.single.photoPaths, isEmpty);
    expect(res.merged.racks.single.photoPaths, isEmpty);
    expect(res.merged.bins.single.photoPaths, <String>['/local/bin.jpg']);
    expect(res.strippedRemotePhotos, 3);
    expect(res.addedItems, 1);
    expect(res.addedMovements, 1);
    expect(res.merged.categories.single.categoryId, 'custom-1');

    // Re-importing the exact same bundle is idempotent and does not double-count.
    final resRepeat = StoreSyncCodec.mergeBundles(
      local: res.merged,
      incoming: incoming,
      localFileExists: (path) => path == '/local/bin.jpg',
    );
    expect(resRepeat.merged.variants.single.quantity, 40);
    expect(resRepeat.addedItems, 0);
    expect(resRepeat.addedMovements, 0);
  });

  test('Concurrent Adjustment vs peer OUT movements reconcile cleanly in both directions and clamp >= 0', () {
    const local = StoreSyncBundle(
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
    const incoming = StoreSyncBundle(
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

    final resForward = StoreSyncCodec.mergeBundles(
      local: local,
      incoming: incoming,
      localFileExists: (_) => true,
    );
    expect(resForward.merged.variants.single.quantity, 0);
    expect(resForward.clampedConflictCount, 1);

    final resReverse = StoreSyncCodec.mergeBundles(
      local: incoming,
      incoming: local,
      localFileExists: (_) => true,
    );
    expect(resReverse.merged.variants.single.quantity, 0);
    expect(resReverse.clampedConflictCount, 1);
  });

  test('3-peer stock reconciliation converges to 5.0 after clamped Adjustment + OUT conflict', () {
    const peerA = StoreSyncBundle(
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
    expect(abClamped.merged.variants.single.quantity, 0);
    expect(abClamped.clampedConflictCount, 1);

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
    expect(abThenC.merged.variants.single.quantity, 5);
    expect(cThenAb.merged.variants.single.quantity, 5);
    expect(abThenC.clampedConflictCount, 1);
    expect(cThenAb.clampedConflictCount, 1);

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
    expect(acThenB.merged.variants.single.quantity, 5);
    expect(bThenAc.merged.variants.single.quantity, 5);
  });

  test(
    'Tombstones, cascade deletions, and commutative LWW merge work cleanly',
    () {
      const bundleA = StoreSyncBundle(
        store: GodownStore(
          storeId: 's1',
          name: 'Main',
          code: 'M',
          deletedItemIds: <String>['i-del'],
          deletedPartyIds: <String>['p-del'],
          updatedAtMs: 1000,
        ),
        categories: <MaterialCategory>[
          MaterialCategory(
            categoryId: 'cat-del',
            nameEn: 'Temp',
            updatedAtMs: 1000,
          ),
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
            name: 'Name A',
            categoryId: 'cat-keep',
            updatedAtMs: 1500,
          ),
        ],
        parties: <PartyProfile>[
          PartyProfile(
            partyId: 'p-keep',
            storeId: 's1',
            name: 'Ramesh',
            updatedAtMs: 1000,
          ),
        ],
        partyEntries: <PartyEntry>[
          PartyEntry(
            entryId: 'pe-1',
            storeId: 's1',
            partyId: 'p-keep',
            entryType: PartyEntryType.cashPaid,
            amount: 200,
            dateKey: '2026-12-22',
          ),
        ],
        reorderItems: <ReorderItem>[
          ReorderItem(
            reorderId: 'ro-1',
            storeId: 's1',
            itemId: 'i-keep',
            title: 'Buy Pipe',
            updatedAtMs: 1000,
          ),
        ],
      );

      const bundleB = StoreSyncBundle(
        store: GodownStore(
          storeId: 's1',
          name: 'Main Godown',
          code: 'MAIN',
          updatedAtMs: 2000,
        ),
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
            name: 'Deleted Item',
            categoryId: 'pipes',
            updatedAtMs: 9999,
          ),
          MaterialItem(
            itemId: 'i-keep',
            storeId: 's1',
            name: 'Name B',
            categoryId: 'cat-keep',
            updatedAtMs: 1500,
          ),
        ],
        variants: <SizeVariant>[
          SizeVariant(
            variantId: 'v-del',
            itemId: 'i-del',
            storeId: 's1',
            label: '1"',
            quantity: 5,
            updatedAtMs: 9999,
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
        parties: <PartyProfile>[
          PartyProfile(
            partyId: 'p-del',
            storeId: 's1',
            name: 'Removed Worker',
            updatedAtMs: 5000,
          ),
        ],
        partyEntries: <PartyEntry>[
          PartyEntry(
            entryId: 'pe-del',
            storeId: 's1',
            partyId: 'p-del',
            entryType: PartyEntryType.cashPaid,
            amount: 100,
            dateKey: '2026-12-22',
          ),
        ],
        reorderItems: <ReorderItem>[
          ReorderItem(
            reorderId: 'ro-del',
            storeId: 's1',
            itemId: 'i-del',
            title: 'Should Be Suppressed',
            updatedAtMs: 5000,
          ),
        ],
      );

      final ab = StoreSyncCodec.mergeBundles(
        local: bundleA,
        incoming: bundleB,
        localFileExists: (_) => true,
      );
      final ba = StoreSyncCodec.mergeBundles(
        local: bundleB,
        incoming: bundleA,
        localFileExists: (_) => true,
      );

      expect(ab.merged.store.name, 'Main Godown');
      expect(ab.merged.categories.single.nameEn, 'New Cat');
      expect(ab.merged.deletedCategoryIds, <String>['cat-del']);
      expect(ab.merged.items.map((e) => e.itemId), <String>['i-keep']);
      expect(ab.merged.variants, isEmpty);
      expect(ab.merged.movements, isEmpty);
      expect(ab.merged.parties.map((e) => e.partyId), <String>['p-keep']);
      expect(ab.merged.partyEntries.map((e) => e.entryId), <String>['pe-1']);
      expect(ab.merged.reorderItems.map((e) => e.reorderId), <String>['ro-1']);

      // Tie-breaker on equal updatedAtMs is commutative across merge order.
      expect(ab.merged.items.single.name, ba.merged.items.single.name);
    },
  );

  test(
    'Deleting a MaterialItem does NOT erase PartyEntry Khata ledger history',
    () {
      const local = StoreSyncBundle(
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
      const incoming = StoreSyncBundle(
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

      final forward = StoreSyncCodec.mergeBundles(
        local: local,
        incoming: incoming,
        localFileExists: (_) => true,
      );
      final reverse = StoreSyncCodec.mergeBundles(
        local: incoming,
        incoming: local,
        localFileExists: (_) => true,
      );

      expect(forward.merged.items, isEmpty);
      expect(forward.merged.variants, isEmpty);
      expect(forward.merged.movements, isEmpty);
      expect(
        forward.merged.partyEntries.map((e) => e.entryId).toList(),
        <String>['pe-item-history'],
      );
      expect(
        reverse.merged.partyEntries.map((e) => e.entryId).toList(),
        <String>['pe-item-history'],
      );
    },
  );

  test('Snapshot QR and Live Sync QR roundtrip and QrCapacityExceededException guards oversized bundles', () {
    const small = StoreSyncBundle(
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

    final snapQr = StoreSyncCodec.encodeSnapshotQr(small);
    expect(snapQr.startsWith('so-snap://'), isTrue);
    final decodedSnap = StoreSyncCodec.decodeSnapshotQr(snapQr);
    expect(decodedSnap, isNotNull);
    expect(decodedSnap!.store.storeId, 's1');
    expect(decodedSnap.variants.single.quantity, 25);
    expect(decodedSnap.movements.single.movementId, 'm1');
    expect(StoreSyncCodec.decodeSnapshotQr('invalid'), isNull);

    const endpoint = StoreLiveSyncEndpoint(
      hosts: <String>['192.168.43.1', '192.168.1.5'],
      port: 45123,
      token: 'secret-token-xyz',
      storeId: 's1',
      storeName: 'Main',
    );
    final liveQr = StoreSyncCodec.encodeLiveSyncQr(endpoint);
    expect(liveQr.startsWith('so-sync://'), isTrue);
    final decodedLive = StoreSyncCodec.decodeLiveSyncQr(liveQr);
    expect(decodedLive, isNotNull);
    expect(decodedLive!.hosts, <String>['192.168.43.1', '192.168.1.5']);
    expect(decodedLive.port, 45123);
    expect(decodedLive.token, 'secret-token-xyz');
    expect(decodedLive.storeId, 's1');
    expect(StoreSyncCodec.decodeLiveSyncQr('so-sync://corrupt'), isNull);

    final manyVariants = List<SizeVariant>.generate(
      125,
      (i) => SizeVariant(
        variantId: 'v$i',
        itemId: 'i1',
        storeId: 's1',
        binId: '',
        label: 'S$i',
        quantity: 1,
        unit: StockUnit.pcs,
      ),
    );
    final tooManyVariants = StoreSyncBundle(
      store: const GodownStore(storeId: 's1', name: 'Main', code: 'M'),
      variants: manyVariants,
    );
    expect(
      () => StoreSyncCodec.encodeSnapshotQr(tooManyVariants),
      throwsA(isA<QrCapacityExceededException>()),
    );

    // Byte threshold guard rejects oversized payloads instead of truncating movements.
    final manyMovements = List<StockMovement>.generate(
      120,
      (i) => StockMovement(
        movementId: 'mv-$i-unique-payload-$i-${i * 97}',
        storeId: 's1',
        itemId: 'i1',
        variantId: 'v1',
        type: MovementType.inPurchase,
        quantity: i + 1,
        signedDelta: i + 1,
        note: 'Unique invoice note batch-$i-${i * 7919}',
        dateKey: '2026-12-22',
        createdAtMs: 1000 + i,
      ),
    );
    final oversizedBytes = StoreSyncBundle(
      store: const GodownStore(storeId: 's1', name: 'Main', code: 'M'),
      movements: manyMovements,
    );
    expect(
      () => StoreSyncCodec.encodeSnapshotQr(oversizedBytes),
      throwsA(isA<QrCapacityExceededException>()),
    );
  });

  test('StoreLanSyncServer and StoreLanSyncClient enforce bearer token and exchange merged bundles over loopback', () async {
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
      token: 'test-token-123',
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

      await expectLater(
        () => StoreLanSyncClient.syncWithHost(
          host: '127.0.0.1',
          port: server.port,
          token: 'wrong-token',
          localBundle: peerBundle,
        ),
        throwsA(
          isA<StoreLanSyncException>().having(
            (e) => e.statusCode,
            'statusCode',
            401,
          ),
        ),
      );

      await expectLater(
        () => StoreLanSyncClient.syncWithHost(
          host: '127.0.0.1',
          port: server.port,
          token: server.token,
          localBundle: const StoreSyncBundle(
            store: GodownStore(
              storeId: 'other-store',
              name: 'Other',
              code: 'O',
            ),
          ),
        ),
        throwsA(
          isA<StoreLanSyncException>().having(
            (e) => e.statusCode,
            'statusCode',
            409,
          ),
        ),
      );

      final remoteMerged = await StoreLanSyncClient.syncWithEndpoint(
        endpoint: server.endpoint,
        localBundle: peerBundle,
        compressRequest: true,
      );

      expect(remoteMerged.items.length, 2);
      expect(hostBundle.items.length, 2);
      expect(server.recentLogs.any((entry) => !entry.isError), isTrue);
      expect(
        StoreSyncCodec.decodeLiveSyncQr(server.qrPayload)?.token,
        server.token,
      );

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
        await expectLater(
          () => StoreLanSyncClient.syncWithHost(
            host: '127.0.0.2',
            port: server.port,
            token: server.token,
            localBundle: peerBundle,
          ),
          throwsA(
            isA<StoreLanSyncException>().having(
              (e) => e.statusCode,
              'statusCode',
              isNull,
            ),
          ),
        );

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
        expect(fallbackMerged.items.length, 2);
      } finally {
        for (final socket in acceptedSockets) {
          socket.destroy();
        }
        await badHostServer.close();
      }
    } finally {
      await server.stop();
    }
  });

  test('Bounded gzip guards reject oversized snapshot QRs and LAN request bodies', () async {
    final oversizedSnapshotBytes = gzip.encode(utf8.encode(' ' * (300 * 1024)));
    final oversizedQr =
        'so-snap://${base64Url.encode(oversizedSnapshotBytes).replaceAll('=', '')}';
    expect(StoreSyncCodec.decodeSnapshotQr(oversizedQr), isNull);

    const hostBundle = StoreSyncBundle(
      store: GodownStore(storeId: 's1', name: 'Main', code: 'M'),
    );
    final server = await StoreLanSyncServer.start(
      storeId: 's1',
      storeName: 'Main',
      onExchange: (_) async => hostBundle,
    );
    final client = HttpClient();
    try {
      final oversizedLanBody = gzip.encode(
        utf8.encode(' ' * (33 * 1024 * 1024)),
      );
      final req = await client.post('127.0.0.1', server.port, '/sync');
      req.headers.set(HttpHeaders.contentEncodingHeader, 'gzip');
      req.headers.contentType = ContentType.json;
      req.headers.set(
        HttpHeaders.authorizationHeader,
        'Bearer ${server.token}',
      );
      req.headers.set('x-sync-token', server.token);
      req.add(oversizedLanBody);
      final resp = await req.close();
      await resp.drain<void>();
      expect(resp.statusCode, HttpStatus.badRequest);
    } finally {
      client.close(force: true);
      await server.stop();
    }
  });
}
