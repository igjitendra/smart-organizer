part of 'store_controller.dart';

/// Store, rack, bin, and category CRUD mutations for [StoreController].
extension StoreControllerLocations on StoreController {
  /// Creates and persists a new [GodownStore].
  Future<GodownStore> createStore({
    required String name,
    String code = '',
    String addressNote = '',
  }) async {
    final cleanName = name.trim();
    if (cleanName.isEmpty) {
      throw ArgumentError('Store name cannot be empty.');
    }
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    final store = GodownStore(
      storeId: StoreController._uuid.v4(),
      name: cleanName,
      code: StoreController._resolveStoreCode(cleanName, code),
      addressNote: addressNote.trim(),
      createdAtMs: nowMs,
      updatedAtMs: nowMs,
    );

    await LocalStore.writeStore(store);
    _stores.add(store);
    _notify();
    return store;
  }

  /// Batch-creates multiple [GodownStore] locations (e.g. during Company/Shop onboarding).
  Future<List<GodownStore>> createMultipleStores(
    List<StoreDraft> drafts,
  ) async {
    final validDrafts = drafts
        .where((d) => d.name.trim().isNotEmpty)
        .toList(growable: false);
    if (validDrafts.isEmpty) {
      throw ArgumentError('At least one valid store name is required.');
    }

    final created = <GodownStore>[];
    var nowMs = DateTime.now().millisecondsSinceEpoch;
    for (final draft in validDrafts) {
      final cleanName = draft.name.trim();
      final store = GodownStore(
        storeId: StoreController._uuid.v4(),
        name: cleanName,
        code: StoreController._resolveStoreCode(cleanName, draft.code),
        addressNote: draft.addressNote.trim(),
        createdAtMs: nowMs,
        updatedAtMs: nowMs,
      );
      await LocalStore.writeStore(store);
      _stores.add(store);
      created.add(store);
      nowMs++;
    }
    _notify();
    return List<GodownStore>.unmodifiable(created);
  }

  /// Updates an existing [GodownStore]'s metadata and persists it.
  Future<GodownStore> saveStore(GodownStore store) async {
    final cleanName = store.name.trim();
    if (cleanName.isEmpty) {
      throw ArgumentError('Store name cannot be empty.');
    }
    final updated = store.copyWith(
      name: cleanName,
      code: StoreController._resolveStoreCode(cleanName, store.code),
      addressNote: store.addressNote.trim(),
      updatedAtMs: DateTime.now().millisecondsSinceEpoch,
    );
    await LocalStore.writeStore(updated);
    StoreController._upsertById(_stores, updated, (s) => s.storeId);
    _notify();
    return updated;
  }

  /// Archives or unarchives [storeId].
  Future<void> setStoreArchived(String storeId, bool isArchived) async {
    final existing = storeById(storeId);
    if (existing == null) return;
    final updated = existing.copyWith(
      isArchived: isArchived,
      updatedAtMs: DateTime.now().millisecondsSinceEpoch,
    );
    await LocalStore.writeStore(updated);
    StoreController._upsertById(_stores, updated, (s) => s.storeId);
    _notify();
  }

  /// Creates or updates a [StorageRack] inside [storeId].
  Future<StorageRack> saveRack({
    String? rackId,
    required String storeId,
    required String name,
    String code = '',
    String zoneLabel = '',
    int sortOrder = 0,
    List<String> photoPaths = const <String>[],
  }) async {
    final cleanName = name.trim();
    if (cleanName.isEmpty) {
      throw ArgumentError('Rack name cannot be empty.');
    }
    if (storeById(storeId) == null) {
      throw ArgumentError('Store not found: $storeId');
    }

    final nowMs = DateTime.now().millisecondsSinceEpoch;
    final existing = rackId == null ? null : rackById(rackId);
    final rack = StorageRack(
      rackId: existing?.rackId ?? rackId ?? StoreController._uuid.v4(),
      storeId: storeId,
      name: cleanName,
      code: code.trim(),
      zoneLabel: zoneLabel.trim(),
      sortOrder: sortOrder,
      photoPaths: List<String>.unmodifiable(
        photoPaths.where((p) => p.trim().isNotEmpty),
      ),
      createdAtMs: existing?.createdAtMs ?? nowMs,
      updatedAtMs: nowMs,
    );

    await LocalStore.writeRack(rack);
    StoreController._upsertById(_racks, rack, (r) => r.rackId);
    _notify();
    return rack;
  }

  /// Deletes an empty [StorageRack] and adds its ID to `GodownStore.deletedRackIds`.
  Future<void> deleteRack(String rackId) async {
    final existing = rackById(rackId);
    if (existing == null) return;

    final childBins = binsForRack(rackId);
    if (childBins.isNotEmpty) {
      throw RackNotEmptyException(rackId, childBins.length);
    }

    await LocalStore.deleteRack(rackId);
    _racks.removeWhere((r) => r.rackId == rackId);

    final store = storeById(existing.storeId);
    if (store != null) {
      final updatedStore = store.copyWith(
        updatedAtMs: DateTime.now().millisecondsSinceEpoch,
        deletedRackIds: StoreController._mergeUnique(store.deletedRackIds, [
          rackId,
        ]),
      );
      await LocalStore.writeStore(updatedStore);
      StoreController._upsertById(_stores, updatedStore, (s) => s.storeId);
    }
    if (existing.photoPaths.isNotEmpty) {
      _schedulePhotoCleanup();
    }
    _notify();
  }

  /// Creates or updates a [StorageBin] inside [rackId] and [storeId].
  Future<StorageBin> saveBin({
    String? binId,
    required String storeId,
    required String rackId,
    required String shelfLabel,
    String binCode = '',
    String capacityNote = '',
    List<String> photoPaths = const <String>[],
  }) async {
    final cleanShelf = shelfLabel.trim();
    if (cleanShelf.isEmpty) {
      throw ArgumentError('Shelf label cannot be empty.');
    }
    final rack = rackById(rackId);
    if (rack == null || rack.storeId != storeId) {
      throw ArgumentError('Rack $rackId not found in store $storeId.');
    }

    final nowMs = DateTime.now().millisecondsSinceEpoch;
    final existing = binId == null ? null : binById(binId);
    final bin = StorageBin(
      binId: existing?.binId ?? binId ?? StoreController._uuid.v4(),
      storeId: storeId,
      rackId: rackId,
      shelfLabel: cleanShelf,
      binCode: binCode.trim(),
      capacityNote: capacityNote.trim(),
      photoPaths: List<String>.unmodifiable(
        photoPaths.where((p) => p.trim().isNotEmpty),
      ),
      createdAtMs: existing?.createdAtMs ?? nowMs,
      updatedAtMs: nowMs,
    );

    await LocalStore.writeBin(bin);
    StoreController._upsertById(_bins, bin, (b) => b.binId);
    _notify();
    return bin;
  }

  /// Safely deletes [binId], requiring [moveVariantsToBinId] (`''` allowed for Unassigned) when variants exist.
  Future<void> deleteBin(String binId, {String? moveVariantsToBinId}) async {
    final bin = binById(binId);
    if (bin == null) return;

    final variants = variantsInBin(binId, storeId: bin.storeId);
    if (variants.isNotEmpty && moveVariantsToBinId == null) {
      throw BinNotEmptyException(binId, variants.length);
    }

    final nowMs = DateTime.now().millisecondsSinceEpoch;
    final deletedVarIds = <String>[];

    if (variants.isNotEmpty && moveVariantsToBinId != null) {
      final destBinId = moveVariantsToBinId.trim();
      if (destBinId == binId) {
        throw ArgumentError(
          'Destination bin cannot be the same bin being deleted.',
        );
      }
      if (destBinId.isNotEmpty) {
        final destBin = binById(destBinId);
        if (destBin == null || destBin.storeId != bin.storeId) {
          throw ArgumentError(
            'Destination bin $destBinId not found in store ${bin.storeId}.',
          );
        }
      }

      for (final variant in variants) {
        final existingDest = _findMatchingVariant(
          storeId: bin.storeId,
          itemId: variant.itemId,
          binId: destBinId,
          specSignature: variant.specSignature,
          excludeVariantId: variant.variantId,
        );
        if (existingDest != null) {
          final mergedBarcode = existingDest.barcodeOrQr.trim().isNotEmpty
              ? existingDest.barcodeOrQr
              : variant.barcodeOrQr.trim();
          final mergedPhotos = _mergeOrderedUniquePaths(
            existingDest.photoPaths,
            variant.photoPaths,
          );
          final merged = existingDest.copyWith(
            quantity: existingDest.quantity + variant.quantity,
            minStockAlert: existingDest.minStockAlert > 0
                ? existingDest.minStockAlert
                : variant.minStockAlert,
            unitRate: existingDest.unitRate > 0
                ? existingDest.unitRate
                : variant.unitRate,
            barcodeOrQr: mergedBarcode,
            photoPaths: mergedPhotos,
            updatedAtMs: nowMs,
          );
          await LocalStore.writeVariant(merged);
          StoreController._upsertById(_variants, merged, (v) => v.variantId);
          await _relinkVariantReferences(
            storeId: bin.storeId,
            fromVariantId: variant.variantId,
            toVariantId: existingDest.variantId,
          );
          await LocalStore.deleteVariant(variant.variantId);
          _variants.removeWhere((v) => v.variantId == variant.variantId);
          deletedVarIds.add(variant.variantId);
        } else {
          final relocated = variant.copyWith(
            binId: destBinId,
            updatedAtMs: nowMs,
          );
          await LocalStore.writeVariant(relocated);
          StoreController._upsertById(_variants, relocated, (v) => v.variantId);
        }
      }
    }

    await LocalStore.deleteBin(binId);
    _bins.removeWhere((b) => b.binId == binId);

    final store = storeById(bin.storeId);
    if (store != null) {
      final updatedStore = store.copyWith(
        updatedAtMs: nowMs,
        deletedBinIds: StoreController._mergeUnique(store.deletedBinIds, [
          binId,
        ]),
        deletedVariantIds: StoreController._mergeUnique(
          store.deletedVariantIds,
          deletedVarIds,
        ),
      );
      await LocalStore.writeStore(updatedStore);
      StoreController._upsertById(_stores, updatedStore, (s) => s.storeId);
    }
    if (bin.photoPaths.isNotEmpty) {
      _schedulePhotoCleanup();
    }
    _notify();
  }

  /// Creates or updates a [MaterialCategory] and clears any prior deletion tombstone.
  Future<MaterialCategory> saveCategory({
    String? categoryId,
    required String nameEn,
    String nameHi = '',
    String iconKey = 'boxes',
    String colorHex = '#16A34A',
    bool isBuiltIn = false,
    int sortOrder = 0,
  }) async {
    final cleanName = nameEn.trim();
    if (cleanName.isEmpty) {
      throw ArgumentError('Category name cannot be empty.');
    }

    final existing = categoryId == null ? null : categoryById(categoryId);
    final category = MaterialCategory(
      categoryId:
          existing?.categoryId ?? categoryId ?? StoreController._uuid.v4(),
      nameEn: cleanName,
      nameHi: nameHi.trim(),
      iconKey: iconKey.trim().isEmpty ? 'boxes' : iconKey.trim(),
      colorHex: colorHex.trim().isEmpty ? '#16A34A' : colorHex.trim(),
      isBuiltIn: existing?.isBuiltIn ?? isBuiltIn,
      sortOrder: sortOrder,
      updatedAtMs: DateTime.now().millisecondsSinceEpoch,
    );

    await LocalStore.writeCategory(category);
    if (_settingsController != null) {
      await _settingsController!.removeDeletedCategoryId(category.categoryId);
    } else {
      final remaining = LocalStore.readDeletedCategoryIds()
          .where((id) => id != category.categoryId)
          .toList(growable: false);
      await LocalStore.writeDeletedCategoryIds(remaining);
    }
    StoreController._upsertById(_categories, category, (c) => c.categoryId);
    _notify();
    return category;
  }

  /// Deletes [categoryId] and records its ID in global `deletedCategoryIds`.
  Future<void> deleteCategory(String categoryId) async {
    await LocalStore.deleteCategory(categoryId);
    _categories.removeWhere((c) => c.categoryId == categoryId);

    if (_settingsController != null) {
      await _settingsController!.addDeletedCategoryId(categoryId);
    } else {
      final updatedDeleted = <String>{
        ...LocalStore.readDeletedCategoryIds(),
        categoryId,
      }.toList()..sort();
      await LocalStore.writeDeletedCategoryIds(updatedDeleted);
    }
    _notify();
  }

  Future<void> _relinkVariantReferences({
    required String storeId,
    required String fromVariantId,
    required String toVariantId,
  }) async {
    if (_khataController != null) {
      await _khataController.relinkVariantReferences(
        fromVariantId: fromVariantId,
        toVariantId: toVariantId,
        storeId: storeId,
      );
      return;
    }
    await KhataReorderController.relinkVariantReferencesInLocalStore(
      fromVariantId: fromVariantId,
      toVariantId: toVariantId,
      storeId: storeId,
    );
  }

  static List<String> _mergeOrderedUniquePaths(
    List<String> existing,
    List<String> additions,
  ) {
    final seen = <String>{};
    for (final raw in existing) {
      final trimmed = raw.trim();
      if (trimmed.isNotEmpty) seen.add(trimmed);
    }
    for (final raw in additions) {
      final trimmed = raw.trim();
      if (trimmed.isNotEmpty) seen.add(trimmed);
    }
    return List<String>.unmodifiable(seen);
  }
}
