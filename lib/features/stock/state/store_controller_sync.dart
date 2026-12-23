part of 'store_controller.dart';

/// Store sync bundle export and deterministic merge persistence for [StoreController].
extension StoreControllerSync on StoreController {
  /// Exports an existing store bundle or creates an empty bootstrap bundle for initial peer LAN sync.
  StoreSyncBundle exportOrBootstrapBundle(
    String storeId, {
    String storeName = '',
  }) {
    if (storeById(storeId) != null) {
      return exportStoreBundle(storeId);
    }
    final cleanName = storeName.trim().isEmpty
        ? 'Synced Store'
        : storeName.trim();
    return StoreSyncBundle(
      exportedAtMs: DateTime.now().millisecondsSinceEpoch,
      store: GodownStore(
        storeId: storeId,
        name: cleanName,
        code: StoreController._resolveStoreCode(cleanName, ''),
      ),
      categories: List<MaterialCategory>.unmodifiable(_categories),
      deletedCategoryIds: List<String>.unmodifiable(
        _settingsController?.deletedCategoryIds ??
            LocalStore.readDeletedCategoryIds(),
      ),
    );
  }

  /// Exports a self-contained [StoreSyncBundle] for [storeId] ready for QR or LAN sync.
  StoreSyncBundle exportStoreBundle(String storeId) {
    final store = storeById(storeId);
    if (store == null) {
      throw ArgumentError('Store not found: $storeId');
    }

    final storeItems = _items
        .where((i) => i.storeId == storeId)
        .toList(growable: false);
    final referencedCatIds = storeItems.map((i) => i.categoryId).toSet();
    final exportedCategories = _categories
        .where(
          (c) =>
              !c.isBuiltIn ||
              c.updatedAtMs > 0 ||
              referencedCatIds.contains(c.categoryId),
        )
        .toList(growable: false);

    final parties = _khataController != null
        ? _khataController.partiesForStore(storeId)
        : LocalStore.readParties()
              .where((p) => p.storeId == storeId)
              .toList(growable: false);
    final partyEntries = _khataController != null
        ? _khataController.entriesForStore(storeId)
        : LocalStore.readPartyEntries()
              .where((e) => e.storeId == storeId)
              .toList(growable: false);
    final reorderItems = _khataController != null
        ? _khataController.reorderItemsForStore(storeId)
        : LocalStore.readReorderItems()
              .where((r) => r.storeId == storeId)
              .toList(growable: false);
    final deletedCategories =
        _settingsController?.deletedCategoryIds ??
        LocalStore.readDeletedCategoryIds();

    return StoreSyncBundle(
      exportedAtMs: DateTime.now().millisecondsSinceEpoch,
      store: store,
      racks: racksForStore(storeId),
      bins: binsForStore(storeId),
      categories: List<MaterialCategory>.unmodifiable(exportedCategories),
      items: List<MaterialItem>.unmodifiable(storeItems),
      variants: List<SizeVariant>.unmodifiable(
        _variants.where((v) => v.storeId == storeId),
      ),
      movements: List<StockMovement>.unmodifiable(
        _movements.where((m) => m.storeId == storeId),
      ),
      parties: List<PartyProfile>.unmodifiable(parties),
      partyEntries: List<PartyEntry>.unmodifiable(partyEntries),
      reorderItems: List<ReorderItem>.unmodifiable(reorderItems),
      deletedCategoryIds: List<String>.unmodifiable(deletedCategories),
    );
  }

  /// Deterministically merges an incoming [StoreSyncBundle] into local persistence and reloads controllers.
  Future<StoreMergeResult> applySyncBundle(StoreSyncBundle incoming) async {
    final storeId = incoming.store.storeId.trim();
    if (storeId.isEmpty) {
      throw ArgumentError('Incoming sync bundle is missing storeId.');
    }

    final existingStore = storeById(storeId);
    final localBundle = existingStore != null
        ? exportStoreBundle(storeId)
        : StoreSyncBundle(
            store: GodownStore(
              storeId: storeId,
              name: incoming.store.name,
              code: incoming.store.code,
              addressNote: incoming.store.addressNote,
              isArchived: incoming.store.isArchived,
              createdAtMs: incoming.store.createdAtMs,
            ),
            categories: List<MaterialCategory>.unmodifiable(_categories),
            deletedCategoryIds: List<String>.unmodifiable(
              _settingsController?.deletedCategoryIds ??
                  LocalStore.readDeletedCategoryIds(),
            ),
          );

    final mergeResult = StoreSyncCodec.mergeBundles(
      local: localBundle,
      incoming: incoming,
      localFileExists: (path) => File(path).existsSync(),
    );

    final merged = mergeResult.merged;
    await LocalStore.writeStore(merged.store);

    await _replaceStoreEntities<StorageRack>(
      storeId: storeId,
      existing: _racks,
      merged: merged.racks,
      idOf: (r) => r.rackId,
      storeIdOf: (r) => r.storeId,
      writeFn: LocalStore.writeRack,
      deleteFn: LocalStore.deleteRack,
    );
    await _replaceStoreEntities<StorageBin>(
      storeId: storeId,
      existing: _bins,
      merged: merged.bins,
      idOf: (b) => b.binId,
      storeIdOf: (b) => b.storeId,
      writeFn: LocalStore.writeBin,
      deleteFn: LocalStore.deleteBin,
    );
    await _replaceStoreEntities<MaterialItem>(
      storeId: storeId,
      existing: _items,
      merged: merged.items,
      idOf: (i) => i.itemId,
      storeIdOf: (i) => i.storeId,
      writeFn: LocalStore.writeItem,
      deleteFn: LocalStore.deleteItem,
    );
    await _replaceStoreEntities<SizeVariant>(
      storeId: storeId,
      existing: _variants,
      merged: merged.variants,
      idOf: (v) => v.variantId,
      storeIdOf: (v) => v.storeId,
      writeFn: LocalStore.writeVariant,
      deleteFn: LocalStore.deleteVariant,
    );
    await _replaceStoreEntities<StockMovement>(
      storeId: storeId,
      existing: _movements,
      merged: merged.movements,
      idOf: (m) => m.movementId,
      storeIdOf: (m) => m.storeId,
      writeFn: LocalStore.writeMovement,
      deleteFn: LocalStore.deleteMovement,
    );

    await _replaceStoreEntities<PartyProfile>(
      storeId: storeId,
      existing: LocalStore.readParties(),
      merged: merged.parties,
      idOf: (p) => p.partyId,
      storeIdOf: (p) => p.storeId,
      writeFn: LocalStore.writeParty,
      deleteFn: LocalStore.deleteParty,
    );
    await _replaceStoreEntities<PartyEntry>(
      storeId: storeId,
      existing: LocalStore.readPartyEntries(),
      merged: merged.partyEntries,
      idOf: (e) => e.entryId,
      storeIdOf: (e) => e.storeId,
      writeFn: LocalStore.writePartyEntry,
      deleteFn: LocalStore.deletePartyEntry,
    );
    await _replaceStoreEntities<ReorderItem>(
      storeId: storeId,
      existing: LocalStore.readReorderItems(),
      merged: merged.reorderItems,
      idOf: (r) => r.reorderId,
      storeIdOf: (r) => r.storeId,
      writeFn: LocalStore.writeReorderItem,
      deleteFn: LocalStore.deleteReorderItem,
    );

    for (final cat in merged.categories) {
      await LocalStore.writeCategory(cat);
    }
    for (final deletedCatId in merged.deletedCategoryIds) {
      await LocalStore.deleteCategory(deletedCatId);
    }
    if (_settingsController != null) {
      await _settingsController!.setDeletedCategoryIds(
        merged.deletedCategoryIds,
      );
    } else {
      await LocalStore.writeDeletedCategoryIds(merged.deletedCategoryIds);
    }

    _khataController?.load();
    load();
    return mergeResult;
  }

  Future<void> _replaceStoreEntities<T>({
    required String storeId,
    required List<T> existing,
    required List<T> merged,
    required String Function(T) idOf,
    required String Function(T) storeIdOf,
    required Future<void> Function(T) writeFn,
    required Future<void> Function(String) deleteFn,
  }) async {
    final mergedIds = merged.map(idOf).toSet();
    for (final item in existing) {
      if (storeIdOf(item) == storeId && !mergedIds.contains(idOf(item))) {
        await deleteFn(idOf(item));
      }
    }
    for (final item in merged) {
      await writeFn(item);
    }
  }
}
