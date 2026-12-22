import 'dart:collection';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import '../../../core/utils/map_read.dart';
import '../../khata_reorder/data/party_entry.dart';
import '../../khata_reorder/data/party_profile.dart';
import '../../khata_reorder/data/reorder_item.dart';
import '../../stock/data/godown_store.dart';
import '../../stock/data/material_category.dart';
import '../../stock/data/material_item.dart';
import '../../stock/data/size_variant.dart';
import '../../stock/data/stock_movement.dart';
import '../../stock/data/storage_bin.dart';
import '../../stock/data/storage_rack.dart';

/// Exception thrown when an offline QR snapshot exceeds variant or byte capacity limits.
class QrCapacityExceededException implements Exception {
  final String message;
  final int variantCount;
  final int maxVariants;
  final int encodedBytes;
  final int maxQrBytes;

  /// Creates a [QrCapacityExceededException] describing the exceeded capacity threshold.
  const QrCapacityExceededException(
    this.message, {
    this.variantCount = 0,
    this.maxVariants = StoreSyncCodec.defaultMaxVariants,
    this.encodedBytes = 0,
    this.maxQrBytes = StoreSyncCodec.defaultMaxQrBytes,
  });

  @override
  String toString() => 'QrCapacityExceededException: $message';
}

/// Connection details encoded inside a live LAN sync QR code (`so-sync://...`).
class StoreLiveSyncEndpoint {
  final List<String> hosts;
  final int port;
  final String token;
  final String storeId;
  final String storeName;

  /// Creates an immutable [StoreLiveSyncEndpoint] payload.
  const StoreLiveSyncEndpoint({
    required this.hosts,
    required this.port,
    required this.token,
    required this.storeId,
    this.storeName = '',
  });

  /// Serializes this endpoint to a JSON-compatible map.
  Map<String, dynamic> toMap() => <String, dynamic>{
    'hosts': hosts,
    'port': port,
    'token': token,
    'storeId': storeId,
    'storeName': storeName,
  };

  /// Reconstructs a [StoreLiveSyncEndpoint] if required connection fields are valid.
  static StoreLiveSyncEndpoint? tryFromMap(Map<dynamic, dynamic> map) {
    final hosts = MapRead.strList(
      map,
      'hosts',
    ).map((h) => h.trim()).where((h) => h.isNotEmpty).toList(growable: false);
    final port = MapRead.integer(map, 'port');
    final token = MapRead.str(map, 'token').trim();
    final storeId = MapRead.str(map, 'storeId').trim();
    final storeName = MapRead.str(map, 'storeName');
    if (hosts.isEmpty ||
        port <= 0 ||
        port > 65535 ||
        token.isEmpty ||
        storeId.isEmpty) {
      return null;
    }
    return StoreLiveSyncEndpoint(
      hosts: List<String>.unmodifiable(hosts),
      port: port,
      token: token,
      storeId: storeId,
      storeName: storeName,
    );
  }
}

/// Self-contained per-store sync snapshot exchanged over QR or LAN HTTP.
class StoreSyncBundle {
  final int schemaVersion;
  final int exportedAtMs;
  final GodownStore store;
  final List<StorageRack> racks;
  final List<StorageBin> bins;
  final List<MaterialCategory> categories;
  final List<MaterialItem> items;
  final List<SizeVariant> variants;
  final List<StockMovement> movements;
  final List<PartyProfile> parties;
  final List<PartyEntry> partyEntries;
  final List<ReorderItem> reorderItems;
  final List<String> deletedCategoryIds;

  /// Creates an immutable [StoreSyncBundle] for a single [GodownStore].
  const StoreSyncBundle({
    this.schemaVersion = 1,
    this.exportedAtMs = 0,
    required this.store,
    this.racks = const <StorageRack>[],
    this.bins = const <StorageBin>[],
    this.categories = const <MaterialCategory>[],
    this.items = const <MaterialItem>[],
    this.variants = const <SizeVariant>[],
    this.movements = const <StockMovement>[],
    this.parties = const <PartyProfile>[],
    this.partyEntries = const <PartyEntry>[],
    this.reorderItems = const <ReorderItem>[],
    this.deletedCategoryIds = const <String>[],
  });

  /// Returns a copy of this bundle with the given fields replaced.
  StoreSyncBundle copyWith({
    int? schemaVersion,
    int? exportedAtMs,
    GodownStore? store,
    List<StorageRack>? racks,
    List<StorageBin>? bins,
    List<MaterialCategory>? categories,
    List<MaterialItem>? items,
    List<SizeVariant>? variants,
    List<StockMovement>? movements,
    List<PartyProfile>? parties,
    List<PartyEntry>? partyEntries,
    List<ReorderItem>? reorderItems,
    List<String>? deletedCategoryIds,
  }) {
    return StoreSyncBundle(
      schemaVersion: schemaVersion ?? this.schemaVersion,
      exportedAtMs: exportedAtMs ?? this.exportedAtMs,
      store: store ?? this.store,
      racks: racks ?? this.racks,
      bins: bins ?? this.bins,
      categories: categories ?? this.categories,
      items: items ?? this.items,
      variants: variants ?? this.variants,
      movements: movements ?? this.movements,
      parties: parties ?? this.parties,
      partyEntries: partyEntries ?? this.partyEntries,
      reorderItems: reorderItems ?? this.reorderItems,
      deletedCategoryIds: deletedCategoryIds ?? this.deletedCategoryIds,
    );
  }

  /// Serializes this bundle into a JSON-compatible map.
  Map<String, dynamic> toMap() => <String, dynamic>{
    'schemaVersion': schemaVersion,
    'exportedAtMs': exportedAtMs,
    'store': store.toMap(),
    'racks': racks.map((e) => e.toMap()).toList(growable: false),
    'bins': bins.map((e) => e.toMap()).toList(growable: false),
    'categories': categories.map((e) => e.toMap()).toList(growable: false),
    'items': items.map((e) => e.toMap()).toList(growable: false),
    'variants': variants.map((e) => e.toMap()).toList(growable: false),
    'movements': movements.map((e) => e.toMap()).toList(growable: false),
    'parties': parties.map((e) => e.toMap()).toList(growable: false),
    'partyEntries': partyEntries.map((e) => e.toMap()).toList(growable: false),
    'reorderItems': reorderItems.map((e) => e.toMap()).toList(growable: false),
    'deletedCategoryIds': deletedCategoryIds,
  };

  /// Reconstructs a [StoreSyncBundle] defensively from a decoded JSON/Hive map.
  static StoreSyncBundle fromMap(Map<dynamic, dynamic> map) {
    final rawStore = map['store'];
    final store = rawStore is Map
        ? GodownStore.fromMap(rawStore)
        : const GodownStore(storeId: '', name: '');

    return StoreSyncBundle(
      schemaVersion: MapRead.integer(map, 'schemaVersion', 1),
      exportedAtMs: MapRead.integer(map, 'exportedAtMs'),
      store: store,
      racks: _readTypedList(map['racks'], StorageRack.fromMap),
      bins: _readTypedList(map['bins'], StorageBin.fromMap),
      categories: _readTypedList(map['categories'], MaterialCategory.fromMap),
      items: _readTypedList(map['items'], MaterialItem.fromMap),
      variants: _readTypedList(map['variants'], SizeVariant.fromMap),
      movements: _readTypedList(map['movements'], StockMovement.fromMap),
      parties: _readTypedList(map['parties'], PartyProfile.fromMap),
      partyEntries: _readTypedList(map['partyEntries'], PartyEntry.fromMap),
      reorderItems: _readTypedList(map['reorderItems'], ReorderItem.fromMap),
      deletedCategoryIds: MapRead.strList(map, 'deletedCategoryIds'),
    );
  }

  static List<T> _readTypedList<T>(
    Object? raw,
    T Function(Map<dynamic, dynamic>) fromMap,
  ) {
    if (raw is! Iterable) return List<T>.unmodifiable(<T>[]);
    final items = <T>[];
    for (final entry in raw) {
      if (entry is Map) {
        items.add(fromMap(entry));
      }
    }
    return List<T>.unmodifiable(items);
  }
}

/// Outcome of merging an incoming [StoreSyncBundle] into local store state.
class StoreMergeResult {
  final StoreSyncBundle merged;
  final int addedItems;
  final int addedMovements;
  final int clampedConflictCount;
  final int strippedRemotePhotos;

  /// Creates a [StoreMergeResult] with merged state and diagnostic counters.
  const StoreMergeResult({
    required this.merged,
    required this.addedItems,
    required this.addedMovements,
    required this.clampedConflictCount,
    required this.strippedRemotePhotos,
  });
}

/// Pure-Dart QR snapshot codec and deterministic multi-device merge engine.
abstract final class StoreSyncCodec {
  static const String snapshotPrefix = 'so-snap://';
  static const String liveSyncPrefix = 'so-sync://';
  static const int defaultMaxQrBytes = 2500;
  static const int defaultMaxVariants = 120;
  static const int maxSnapshotDecompressedBytes = 256 * 1024;
  static const double _qtyEpsilon = 1e-9;

  /// Encodes [bundle] into a `so-snap://` gzip + base64url QR string.
  ///
  /// Throws [QrCapacityExceededException] if `bundle.variants.length > maxVariants`
  /// or if the encoded payload length exceeds `maxQrBytes`, never truncating movements.
  static String encodeSnapshotQr(
    StoreSyncBundle bundle, {
    int maxQrBytes = defaultMaxQrBytes,
    int maxVariants = defaultMaxVariants,
  }) {
    if (bundle.variants.length > maxVariants) {
      throw QrCapacityExceededException(
        'Store has ${bundle.variants.length} variants, exceeding offline QR limit of $maxVariants. Use Live LAN Sync instead.',
        variantCount: bundle.variants.length,
        maxVariants: maxVariants,
        maxQrBytes: maxQrBytes,
      );
    }

    final payload = '$snapshotPrefix${_encodeGzipBase64Url(bundle.toMap())}';
    if (payload.length > maxQrBytes) {
      throw QrCapacityExceededException(
        'Snapshot QR payload (${payload.length} bytes) exceeds $maxQrBytes byte limit. Use Live LAN Sync instead.',
        variantCount: bundle.variants.length,
        maxVariants: maxVariants,
        encodedBytes: payload.length,
        maxQrBytes: maxQrBytes,
      );
    }
    return payload;
  }

  /// Decodes a `so-snap://` QR string into a [StoreSyncBundle], or `null` if invalid.
  static StoreSyncBundle? decodeSnapshotQr(String raw) {
    final map = _decodePrefixedPayload(raw, snapshotPrefix);
    if (map == null) return null;
    if (map['store'] is! Map) return null;
    final bundle = StoreSyncBundle.fromMap(map);
    if (bundle.store.storeId.trim().isEmpty) return null;
    return bundle;
  }

  /// Encodes a [StoreLiveSyncEndpoint] into a `so-sync://` QR string.
  static String encodeLiveSyncQr(StoreLiveSyncEndpoint endpoint) {
    return '$liveSyncPrefix${_encodeGzipBase64Url(endpoint.toMap())}';
  }

  /// Decodes a `so-sync://` QR string into a [StoreLiveSyncEndpoint], or `null` if invalid.
  static StoreLiveSyncEndpoint? decodeLiveSyncQr(String raw) {
    final map = _decodePrefixedPayload(raw, liveSyncPrefix);
    if (map == null) return null;
    return StoreLiveSyncEndpoint.tryFromMap(map);
  }

  /// Deterministically merges [incoming] into [local] using tombstones, LWW metadata,
  /// local photo filtering, and physical-adjustment stock reconciliation.
  static StoreMergeResult mergeBundles({
    required StoreSyncBundle local,
    required StoreSyncBundle incoming,
    required bool Function(String path) localFileExists,
  }) {
    if (local.store.storeId.trim().isEmpty ||
        incoming.store.storeId.trim().isEmpty) {
      throw ArgumentError('Both local and incoming bundles must have storeId.');
    }
    if (local.store.storeId != incoming.store.storeId) {
      throw ArgumentError(
        'Cannot merge mismatched stores: ${local.store.storeId} vs ${incoming.store.storeId}.',
      );
    }

    final deletedRackIds = _unionIds(
      local.store.deletedRackIds,
      incoming.store.deletedRackIds,
    );
    final deletedBinIds = _unionIds(
      local.store.deletedBinIds,
      incoming.store.deletedBinIds,
    );
    final deletedItemIds = _unionIds(
      local.store.deletedItemIds,
      incoming.store.deletedItemIds,
    );
    final deletedVariantIds = _unionIds(
      local.store.deletedVariantIds,
      incoming.store.deletedVariantIds,
    );
    final deletedPartyIds = _unionIds(
      local.store.deletedPartyIds,
      incoming.store.deletedPartyIds,
    );
    final deletedPartyEntryIds = _unionIds(
      local.store.deletedPartyEntryIds,
      incoming.store.deletedPartyEntryIds,
    );
    final deletedReorderIds = _unionIds(
      local.store.deletedReorderIds,
      incoming.store.deletedReorderIds,
    );
    final deletedCategoryIds = _unionIds(
      local.deletedCategoryIds,
      incoming.deletedCategoryIds,
    );

    final deletedRackSet = deletedRackIds.toSet();
    final deletedBinSet = deletedBinIds.toSet();
    final deletedItemSet = deletedItemIds.toSet();
    final deletedVariantSet = deletedVariantIds.toSet();
    final deletedPartySet = deletedPartyIds.toSet();
    final deletedPartyEntrySet = deletedPartyEntryIds.toSet();
    final deletedReorderSet = deletedReorderIds.toSet();
    final deletedCategorySet = deletedCategoryIds.toSet();

    final mergedStoreMeta = _pickWinner<GodownStore>(
      local: local.store,
      incoming: incoming.store,
      updatedAtOf: (s) => s.updatedAtMs,
      toMapOf: _storeMetadataMap,
    ).value;
    final mergedStore = mergedStoreMeta.copyWith(
      deletedRackIds: deletedRackIds,
      deletedBinIds: deletedBinIds,
      deletedItemIds: deletedItemIds,
      deletedVariantIds: deletedVariantIds,
      deletedPartyIds: deletedPartyIds,
      deletedPartyEntryIds: deletedPartyEntryIds,
      deletedReorderIds: deletedReorderIds,
    );

    var strippedRemotePhotos = 0;

    final rackWinners = _mergeMutableEntities<StorageRack>(
      localList: local.racks,
      incomingList: incoming.racks,
      idOf: (r) => r.rackId,
      isTombstoned: (r) => deletedRackSet.contains(r.rackId),
      updatedAtOf: (r) => r.updatedAtMs,
      toMapOf: (r) => r.toMap(),
    );
    final mergedRacks =
        rackWinners
            .map((entry) {
              final filtered = _filterPhotoPaths(
                paths: entry.value.photoPaths,
                countStrippedAsRemote: entry.fromIncoming,
                localFileExists: localFileExists,
              );
              strippedRemotePhotos += filtered.strippedCount;
              return entry.value.copyWith(photoPaths: filtered.paths);
            })
            .toList(growable: false)
          ..sort((a, b) {
            final byOrder = a.sortOrder.compareTo(b.sortOrder);
            return byOrder != 0 ? byOrder : a.rackId.compareTo(b.rackId);
          });

    final binWinners = _mergeMutableEntities<StorageBin>(
      localList: local.bins,
      incomingList: incoming.bins,
      idOf: (b) => b.binId,
      isTombstoned: (b) => deletedBinSet.contains(b.binId),
      updatedAtOf: (b) => b.updatedAtMs,
      toMapOf: (b) => b.toMap(),
    );
    final mergedBins =
        binWinners
            .map((entry) {
              final filtered = _filterPhotoPaths(
                paths: entry.value.photoPaths,
                countStrippedAsRemote: entry.fromIncoming,
                localFileExists: localFileExists,
              );
              strippedRemotePhotos += filtered.strippedCount;
              return entry.value.copyWith(photoPaths: filtered.paths);
            })
            .toList(growable: false)
          ..sort((a, b) => a.binId.compareTo(b.binId));

    final categoryWinners = _mergeMutableEntities<MaterialCategory>(
      localList: local.categories,
      incomingList: incoming.categories,
      idOf: (c) => c.categoryId,
      isTombstoned: (c) => deletedCategorySet.contains(c.categoryId),
      updatedAtOf: (c) => c.updatedAtMs,
      toMapOf: (c) => c.toMap(),
    );
    final mergedCategories =
        categoryWinners.map((entry) => entry.value).toList(growable: false)
          ..sort((a, b) {
            final byOrder = a.sortOrder.compareTo(b.sortOrder);
            return byOrder != 0
                ? byOrder
                : a.categoryId.compareTo(b.categoryId);
          });

    final localItemIds = local.items
        .map((e) => e.itemId)
        .where((id) => id.isNotEmpty && !deletedItemSet.contains(id))
        .toSet();
    final itemWinners = _mergeMutableEntities<MaterialItem>(
      localList: local.items,
      incomingList: incoming.items,
      idOf: (i) => i.itemId,
      isTombstoned: (i) => deletedItemSet.contains(i.itemId),
      updatedAtOf: (i) => i.updatedAtMs,
      toMapOf: (i) => i.toMap(),
    );
    var addedItems = 0;
    final mergedItems =
        itemWinners
            .map((entry) {
              if (!localItemIds.contains(entry.value.itemId)) {
                addedItems++;
              }
              final filtered = _filterPhotoPaths(
                paths: entry.value.photoPaths,
                countStrippedAsRemote: entry.fromIncoming,
                localFileExists: localFileExists,
              );
              strippedRemotePhotos += filtered.strippedCount;
              return entry.value.copyWith(photoPaths: filtered.paths);
            })
            .toList(growable: false)
          ..sort((a, b) => a.itemId.compareTo(b.itemId));

    // Append-only StockMovements: union by movementId excluding item-cascade tombstones.
    final localMovementMap = <String, StockMovement>{};
    for (final mv in local.movements) {
      if (mv.movementId.isEmpty || deletedItemSet.contains(mv.itemId)) continue;
      localMovementMap.putIfAbsent(mv.movementId, () => mv);
    }
    final unseenPeerMovements = <StockMovement>[];
    final seenIncomingMovements = <String>{};
    for (final mv in incoming.movements) {
      if (mv.movementId.isEmpty || deletedItemSet.contains(mv.itemId)) continue;
      if (localMovementMap.containsKey(mv.movementId)) continue;
      if (seenIncomingMovements.add(mv.movementId)) {
        unseenPeerMovements.add(mv);
      }
    }

    final mergedMovements = <StockMovement>[];
    for (final mv in localMovementMap.values) {
      final filtered = _filterPhotoPaths(
        paths: mv.photoPaths,
        countStrippedAsRemote: false,
        localFileExists: localFileExists,
      );
      mergedMovements.add(mv.copyWith(photoPaths: filtered.paths));
    }
    for (final mv in unseenPeerMovements) {
      final filtered = _filterPhotoPaths(
        paths: mv.photoPaths,
        countStrippedAsRemote: true,
        localFileExists: localFileExists,
      );
      strippedRemotePhotos += filtered.strippedCount;
      mergedMovements.add(mv.copyWith(photoPaths: filtered.paths));
    }
    mergedMovements.sort(_compareMovements);

    // Group non-tombstoned movements by variantId for quantity reconciliation.
    final localMvsByVariant = <String, List<StockMovement>>{};
    for (final mv in localMovementMap.values) {
      localMvsByVariant
          .putIfAbsent(mv.variantId, () => <StockMovement>[])
          .add(mv);
    }
    final unseenMvsByVariant = <String, List<StockMovement>>{};
    for (final mv in unseenPeerMovements) {
      unseenMvsByVariant
          .putIfAbsent(mv.variantId, () => <StockMovement>[])
          .add(mv);
    }

    final localVariantMap = _indexLatest(
      items: local.variants,
      idOf: (v) => v.variantId,
      isTombstoned: (v) =>
          deletedVariantSet.contains(v.variantId) ||
          deletedItemSet.contains(v.itemId),
      updatedAtOf: (v) => v.updatedAtMs,
      toMapOf: (v) => v.toMap(),
    );
    final variantWinners = _mergeMutableEntities<SizeVariant>(
      localList: local.variants,
      incomingList: incoming.variants,
      idOf: (v) => v.variantId,
      isTombstoned: (v) =>
          deletedVariantSet.contains(v.variantId) ||
          deletedItemSet.contains(v.itemId),
      updatedAtOf: (v) => v.updatedAtMs,
      toMapOf: (v) => v.toMap(),
    );

    var clampedConflictCount = 0;
    final mergedVariants =
        variantWinners
            .map((entry) {
              final winner = entry.value;
              final filtered = _filterPhotoPaths(
                paths: winner.photoPaths,
                countStrippedAsRemote: entry.fromIncoming,
                localFileExists: localFileExists,
              );
              strippedRemotePhotos += filtered.strippedCount;

              final localVar = localVariantMap[winner.variantId];
              if (localVar == null) {
                // Brand-new peer variant: import directly without re-applying movement deltas.
                return winner.copyWith(photoPaths: filtered.paths);
              }

              final reconciled = _reconcileVariantQuantity(
                localVariant: localVar,
                localMovements:
                    localMvsByVariant[winner.variantId] ??
                    const <StockMovement>[],
                unseenPeerMovements:
                    unseenMvsByVariant[winner.variantId] ??
                    const <StockMovement>[],
              );
              if (reconciled.clamped) {
                clampedConflictCount++;
              }
              return winner.copyWith(
                quantity: reconciled.quantity,
                photoPaths: filtered.paths,
              );
            })
            .toList(growable: false)
          ..sort((a, b) => a.variantId.compareTo(b.variantId));

    final partyWinners = _mergeMutableEntities<PartyProfile>(
      localList: local.parties,
      incomingList: incoming.parties,
      idOf: (p) => p.partyId,
      isTombstoned: (p) => deletedPartySet.contains(p.partyId),
      updatedAtOf: (p) => p.updatedAtMs,
      toMapOf: (p) => p.toMap(),
    );
    final mergedParties =
        partyWinners.map((e) => e.value).toList(growable: false)
          ..sort((a, b) => a.partyId.compareTo(b.partyId));

    // Append-only PartyEntries: union by entryId excluding party/entry tombstones.
    final mergedEntryMap = <String, PartyEntry>{};
    for (final entry in <PartyEntry>[
      ...local.partyEntries,
      ...incoming.partyEntries,
    ]) {
      if (entry.entryId.isEmpty ||
          deletedPartyEntrySet.contains(entry.entryId) ||
          deletedPartySet.contains(entry.partyId)) {
        continue;
      }
      mergedEntryMap.putIfAbsent(entry.entryId, () => entry);
    }
    final mergedPartyEntries = mergedEntryMap.values.toList(growable: false)
      ..sort((a, b) {
        final byTime = a.createdAtMs.compareTo(b.createdAtMs);
        return byTime != 0 ? byTime : a.entryId.compareTo(b.entryId);
      });

    final reorderWinners = _mergeMutableEntities<ReorderItem>(
      localList: local.reorderItems,
      incomingList: incoming.reorderItems,
      idOf: (r) => r.reorderId,
      isTombstoned: (r) =>
          deletedReorderSet.contains(r.reorderId) ||
          (r.itemId != null && deletedItemSet.contains(r.itemId)) ||
          (r.variantId != null && deletedVariantSet.contains(r.variantId)),
      updatedAtOf: (r) => r.updatedAtMs,
      toMapOf: (r) => r.toMap(),
    );
    final mergedReorderItems =
        reorderWinners.map((e) => e.value).toList(growable: false)
          ..sort((a, b) => a.reorderId.compareTo(b.reorderId));

    final maxExportedAt = local.exportedAtMs >= incoming.exportedAtMs
        ? local.exportedAtMs
        : incoming.exportedAtMs;

    final mergedBundle = StoreSyncBundle(
      schemaVersion: local.schemaVersion >= incoming.schemaVersion
          ? local.schemaVersion
          : incoming.schemaVersion,
      exportedAtMs: maxExportedAt,
      store: mergedStore,
      racks: List<StorageRack>.unmodifiable(mergedRacks),
      bins: List<StorageBin>.unmodifiable(mergedBins),
      categories: List<MaterialCategory>.unmodifiable(mergedCategories),
      items: List<MaterialItem>.unmodifiable(mergedItems),
      variants: List<SizeVariant>.unmodifiable(mergedVariants),
      movements: List<StockMovement>.unmodifiable(mergedMovements),
      parties: List<PartyProfile>.unmodifiable(mergedParties),
      partyEntries: List<PartyEntry>.unmodifiable(mergedPartyEntries),
      reorderItems: List<ReorderItem>.unmodifiable(mergedReorderItems),
      deletedCategoryIds: deletedCategoryIds,
    );

    return StoreMergeResult(
      merged: mergedBundle,
      addedItems: addedItems,
      addedMovements: unseenPeerMovements.length,
      clampedConflictCount: clampedConflictCount,
      strippedRemotePhotos: strippedRemotePhotos,
    );
  }

  static ({double quantity, bool clamped}) _reconcileVariantQuantity({
    required SizeVariant localVariant,
    required List<StockMovement> localMovements,
    required List<StockMovement> unseenPeerMovements,
  }) {
    final localMovementIds = localMovements.map((m) => m.movementId).toSet();
    final allMovements = <StockMovement>[
      ...localMovements,
      ...unseenPeerMovements,
    ];

    StockMovement? latestAdj;
    for (final mv in allMovements) {
      if (mv.type != MovementType.adjustment) continue;
      if (latestAdj == null || _compareMovements(mv, latestAdj) > 0) {
        latestAdj = mv;
      }
    }

    final latestAdjIsUnseenPeer =
        latestAdj != null && !localMovementIds.contains(latestAdj.movementId);

    if (!latestAdjIsUnseenPeer && unseenPeerMovements.isEmpty) {
      return (quantity: localVariant.quantity, clamped: false);
    }

    double runningQty;
    List<StockMovement> deltaMovements;
    if (latestAdj != null) {
      // Replay deterministically from the latest adjustment across all strictly
      // newer movements whenever an adjustment is unseen or peer movements arrive,
      // ensuring 3-peer convergence even after an earlier clamped merge.
      runningQty = latestAdj.balanceAfter;
      deltaMovements = allMovements
          .where((m) => _isAfterAdjustment(m, latestAdj))
          .toList(growable: false);
    } else {
      runningQty = localVariant.quantity;
      deltaMovements = List<StockMovement>.of(unseenPeerMovements);
    }

    deltaMovements.sort(_compareMovements);
    var clamped = false;
    for (final mv in deltaMovements) {
      runningQty += mv.signedDelta;
      if (runningQty < -_qtyEpsilon) {
        runningQty = 0.0;
        clamped = true;
      } else if (runningQty < _qtyEpsilon) {
        runningQty = 0.0;
      }
    }

    if (runningQty < _qtyEpsilon) {
      runningQty = 0.0;
    }
    return (quantity: runningQty, clamped: clamped);
  }

  static bool _isAfterAdjustment(
    StockMovement movement,
    StockMovement? latestAdj,
  ) {
    if (latestAdj == null) return true;
    return _compareMovements(movement, latestAdj) > 0;
  }

  static int _compareMovements(StockMovement a, StockMovement b) {
    final byTime = a.createdAtMs.compareTo(b.createdAtMs);
    return byTime != 0 ? byTime : a.movementId.compareTo(b.movementId);
  }

  static Map<String, T> _indexLatest<T>({
    required List<T> items,
    required String Function(T) idOf,
    required bool Function(T) isTombstoned,
    required int Function(T) updatedAtOf,
    required Map<String, dynamic> Function(T) toMapOf,
  }) {
    final result = <String, T>{};
    for (final item in items) {
      final id = idOf(item);
      if (id.isEmpty || isTombstoned(item)) continue;
      final existing = result[id];
      result[id] = _pickWinner(
        local: existing,
        incoming: item,
        updatedAtOf: updatedAtOf,
        toMapOf: toMapOf,
      ).value;
    }
    return result;
  }

  static List<({T value, bool fromIncoming})> _mergeMutableEntities<T>({
    required List<T> localList,
    required List<T> incomingList,
    required String Function(T) idOf,
    required bool Function(T) isTombstoned,
    required int Function(T) updatedAtOf,
    required Map<String, dynamic> Function(T) toMapOf,
  }) {
    final localMap = _indexLatest(
      items: localList,
      idOf: idOf,
      isTombstoned: isTombstoned,
      updatedAtOf: updatedAtOf,
      toMapOf: toMapOf,
    );
    final incomingMap = _indexLatest(
      items: incomingList,
      idOf: idOf,
      isTombstoned: isTombstoned,
      updatedAtOf: updatedAtOf,
      toMapOf: toMapOf,
    );

    final allIds = LinkedHashSet<String>.from(localMap.keys)
      ..addAll(incomingMap.keys);
    return allIds
        .map(
          (id) => _pickWinner(
            local: localMap[id],
            incoming: incomingMap[id],
            updatedAtOf: updatedAtOf,
            toMapOf: toMapOf,
          ),
        )
        .toList(growable: false);
  }

  static ({T value, bool fromIncoming}) _pickWinner<T>({
    required T? local,
    required T? incoming,
    required int Function(T) updatedAtOf,
    required Map<String, dynamic> Function(T) toMapOf,
  }) {
    if (local == null) {
      return (value: incoming as T, fromIncoming: true);
    }
    if (incoming == null) {
      return (value: local, fromIncoming: false);
    }
    final localMs = updatedAtOf(local);
    final incomingMs = updatedAtOf(incoming);
    if (incomingMs != localMs) {
      return incomingMs > localMs
          ? (value: incoming, fromIncoming: true)
          : (value: local, fromIncoming: false);
    }
    // Commutative deterministic tie-breaker when timestamps are equal.
    final localJson = jsonEncode(toMapOf(local));
    final incomingJson = jsonEncode(toMapOf(incoming));
    return incomingJson.compareTo(localJson) > 0
        ? (value: incoming, fromIncoming: true)
        : (value: local, fromIncoming: false);
  }

  static Map<String, dynamic> _storeMetadataMap(GodownStore store) =>
      <String, dynamic>{
        'storeId': store.storeId,
        'name': store.name,
        'code': store.code,
        'addressNote': store.addressNote,
        'isArchived': store.isArchived,
        'createdAtMs': store.createdAtMs,
        'updatedAtMs': store.updatedAtMs,
      };

  static List<String> _unionIds(List<String> first, List<String> second) {
    final set = LinkedHashSet<String>();
    for (final id in first) {
      if (id.isNotEmpty) set.add(id);
    }
    for (final id in second) {
      if (id.isNotEmpty) set.add(id);
    }
    final list = set.toList(growable: false)..sort();
    return List<String>.unmodifiable(list);
  }

  static ({List<String> paths, int strippedCount}) _filterPhotoPaths({
    required List<String> paths,
    required bool countStrippedAsRemote,
    required bool Function(String path) localFileExists,
  }) {
    if (paths.isEmpty) {
      return (paths: const <String>[], strippedCount: 0);
    }
    final kept = <String>[];
    var stripped = 0;
    for (final path in paths) {
      if (path.isEmpty) continue;
      if (localFileExists(path)) {
        kept.add(path);
      } else if (countStrippedAsRemote) {
        stripped++;
      }
    }
    return (paths: List<String>.unmodifiable(kept), strippedCount: stripped);
  }

  static String _encodeGzipBase64Url(Map<String, dynamic> map) {
    final stripped = _stripNulls(map);
    final jsonBytes = utf8.encode(jsonEncode(stripped));
    final compressed = GZipCodec(level: ZLibOption.maxLevel).encode(jsonBytes);
    return base64Url.encode(compressed).replaceAll('=', '');
  }

  static Object? _stripNulls(Object? value) {
    if (value is Map) {
      final result = <String, dynamic>{};
      value.forEach((key, val) {
        if (val != null) {
          result[key.toString()] = _stripNulls(val);
        }
      });
      return result;
    }
    if (value is List) {
      return value.map(_stripNulls).toList(growable: false);
    }
    return value;
  }

  static Map<String, dynamic>? _decodePrefixedPayload(
    String raw,
    String prefix,
  ) {
    final trimmed = raw.trim();
    if (!trimmed.startsWith(prefix)) return null;
    final body = trimmed.substring(prefix.length).trim();
    if (body.isEmpty) return null;
    try {
      final rawBytes = base64Url.decode(base64Url.normalize(body));
      final jsonBytes = _decodeGzipBounded(
        rawBytes,
        maxDecompressedBytes: maxSnapshotDecompressedBytes,
      );
      if (jsonBytes == null) return null;
      final decoded = jsonDecode(utf8.decode(jsonBytes));
      if (decoded is Map<String, dynamic>) return decoded;
      if (decoded is Map) {
        return decoded.map((k, v) => MapEntry(k.toString(), v));
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  static List<int>? _decodeGzipBounded(
    List<int> compressed, {
    required int maxDecompressedBytes,
  }) {
    final out = BytesBuilder(copy: false);
    var exceeded = false;
    final sink = ByteConversionSink.withCallback((List<int> chunk) {
      if (exceeded) return;
      if (out.length + chunk.length > maxDecompressedBytes) {
        exceeded = true;
        out.clear();
        return;
      }
      out.add(chunk);
    });
    final decoderSink = gzip.decoder.startChunkedConversion(sink);
    const chunkSize = 4096;
    for (var i = 0; i < compressed.length && !exceeded; i += chunkSize) {
      final end = (i + chunkSize < compressed.length)
          ? i + chunkSize
          : compressed.length;
      decoderSink.add(compressed.sublist(i, end));
    }
    decoderSink.close();
    if (exceeded) return null;
    return out.takeBytes();
  }
}
