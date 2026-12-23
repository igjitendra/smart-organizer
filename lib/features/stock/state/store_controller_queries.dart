part of 'store_controller.dart';

/// Read, lookup, search, and aggregation queries for [StoreController].
extension StoreControllerQueries on StoreController {
  /// Returns the [GodownStore] matching [storeId], or `null` if missing.
  GodownStore? storeById(String storeId) =>
      StoreController._findById(_stores, storeId, (s) => s.storeId);

  /// Returns the [StorageRack] matching [rackId], or `null` cleanly if missing.
  StorageRack? rackById(String rackId) =>
      StoreController._findById(_racks, rackId, (r) => r.rackId);

  /// Returns the [StorageBin] matching [binId], or `null` cleanly if missing.
  StorageBin? binById(String binId) =>
      StoreController._findById(_bins, binId, (b) => b.binId);

  /// Returns the [MaterialCategory] matching [categoryId], or `null` if missing.
  MaterialCategory? categoryById(String categoryId) =>
      StoreController._findById(_categories, categoryId, (c) => c.categoryId);

  /// Returns the [MaterialItem] matching [itemId], or `null` if missing.
  MaterialItem? itemById(String itemId) =>
      StoreController._findById(_items, itemId, (i) => i.itemId);

  /// Returns the [SizeVariant] matching [variantId], or `null` if missing.
  SizeVariant? variantById(String variantId) =>
      StoreController._findById(_variants, variantId, (v) => v.variantId);

  /// Returns all racks belonging to [storeId], sorted by `sortOrder` then name.
  List<StorageRack> racksForStore(String storeId) {
    final list = _racks.where((r) => r.storeId == storeId).toList()
      ..sort(_compareRacks);
    return List<StorageRack>.unmodifiable(list);
  }

  /// Returns all bins belonging to [storeId], sorted by `binCode` then `shelfLabel`.
  List<StorageBin> binsForStore(String storeId) {
    final list = _bins.where((b) => b.storeId == storeId).toList()
      ..sort(_compareBins);
    return List<StorageBin>.unmodifiable(list);
  }

  /// Returns all bins inside [rackId], sorted by `binCode` then `shelfLabel`.
  List<StorageBin> binsForRack(String rackId) {
    final list = _bins.where((b) => b.rackId == rackId).toList()
      ..sort(_compareBins);
    return List<StorageBin>.unmodifiable(list);
  }

  /// Returns all [MaterialItem]s in [activeStoreId] (or across all non-archived stores for `'__ALL__'`).
  List<MaterialItem> itemsForScope(String activeStoreId) {
    final list =
        _items.where((item) => _inScope(item.storeId, activeStoreId)).toList()
          ..sort(
            (a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()),
          );
    return List<MaterialItem>.unmodifiable(list);
  }

  /// Returns all [StorageRack]s in [activeStoreId] (or across all non-archived stores for `'__ALL__'`).
  List<StorageRack> racksForScope(String activeStoreId) {
    final list =
        _racks.where((rack) => _inScope(rack.storeId, activeStoreId)).toList()
          ..sort(_compareRacks);
    return List<StorageRack>.unmodifiable(list);
  }

  /// Returns all [StorageBin]s in [activeStoreId] (or across all non-archived stores for `'__ALL__'`).
  List<StorageBin> binsForScope(String activeStoreId) {
    final list =
        _bins.where((bin) => _inScope(bin.storeId, activeStoreId)).toList()
          ..sort(_compareBins);
    return List<StorageBin>.unmodifiable(list);
  }

  /// Returns all [SizeVariant]s in [activeStoreId] (or across all non-archived stores for `'__ALL__'`).
  List<SizeVariant> variantsForScope(String activeStoreId) {
    final list =
        _variants.where((v) => _inScope(v.storeId, activeStoreId)).toList()
          ..sort(
            (a, b) => a.label.toLowerCase().compareTo(b.label.toLowerCase()),
          );
    return List<SizeVariant>.unmodifiable(list);
  }

  /// Returns all [SizeVariant]s belonging to [itemId].
  List<SizeVariant> variantsForItem(String itemId) {
    final list = _variants.where((v) => v.itemId == itemId).toList()
      ..sort((a, b) {
        final byLabel = a.label.toLowerCase().compareTo(b.label.toLowerCase());
        return byLabel != 0 ? byLabel : a.binId.compareTo(b.binId);
      });
    return List<SizeVariant>.unmodifiable(list);
  }

  /// Returns all [SizeVariant]s placed inside [binId] (or Unassigned when `binId == ''`).
  List<SizeVariant> variantsInBin(String binId, {String? storeId}) {
    final list =
        _variants.where((v) {
          if (v.binId != binId) return false;
          if (storeId != null && v.storeId != storeId) return false;
          return true;
        }).toList()..sort(
          (a, b) => a.label.toLowerCase().compareTo(b.label.toLowerCase()),
        );
    return List<SizeVariant>.unmodifiable(list);
  }

  /// Returns all [StockMovement]s in [activeStoreId], newest first.
  List<StockMovement> movementsForScope(String activeStoreId) {
    final list =
        _movements.where((m) => _inScope(m.storeId, activeStoreId)).toList()
          ..sort(_compareMovementsDesc);
    return List<StockMovement>.unmodifiable(list);
  }

  /// Returns all [StockMovement]s for [itemId], newest first.
  List<StockMovement> movementsForItem(String itemId) {
    final list = _movements.where((m) => m.itemId == itemId).toList()
      ..sort(_compareMovementsDesc);
    return List<StockMovement>.unmodifiable(list);
  }

  /// Returns all [StockMovement]s for [variantId], newest first.
  List<StockMovement> movementsForVariant(String variantId) {
    final list = _movements.where((m) => m.variantId == variantId).toList()
      ..sort(_compareMovementsDesc);
    return List<StockMovement>.unmodifiable(list);
  }

  /// Returns all low-stock [SizeVariant]s (`minStockAlert > 0 && quantity <= minStockAlert`) in [activeStoreId].
  List<SizeVariant> lowStockVariantsForScope(String activeStoreId) {
    final list =
        _variants
            .where((v) => _inScope(v.storeId, activeStoreId) && v.isLowStock)
            .toList()
          ..sort((a, b) => a.quantity.compareTo(b.quantity));
    return List<SizeVariant>.unmodifiable(list);
  }

  /// Computes total quantity across all [SizeVariant]s of [itemId].
  double totalQuantityForItem(String itemId) {
    var total = 0.0;
    for (final variant in _variants) {
      if (variant.itemId == itemId) {
        total += variant.quantity;
      }
    }
    return total;
  }

  /// Computes total valuation (`quantity * unitRate`) across [activeStoreId].
  double totalValuationForScope(String activeStoreId) {
    var total = 0.0;
    for (final variant in _variants) {
      if (_inScope(variant.storeId, activeStoreId)) {
        total += variant.quantity * variant.unitRate;
      }
    }
    return total;
  }

  /// Searches [itemsForScope] matching normalized tokens across item, variant, drawing, and rack/bin fields.
  List<MaterialItem> searchItems({
    required String activeStoreId,
    required String query,
  }) {
    final scoped = itemsForScope(activeStoreId);
    if (query.trim().isEmpty) return scoped;

    final matching = <MaterialItem>[];
    for (final item in scoped) {
      final hasVariants = _variants.any((v) => v.itemId == item.itemId);
      if (!hasVariants) {
        if (StockFitCalculator.matchesSearchQuery(query: query, item: item)) {
          matching.add(item);
        }
        continue;
      }
      if (_matchesChildVariantOrLocation(item, query)) {
        matching.add(item);
      }
    }
    return List<MaterialItem>.unmodifiable(matching);
  }

  /// Finds the first [SizeVariant] matching [barcodeOrQr], optionally filtered by [storeId].
  SizeVariant? findVariantByBarcode(String barcodeOrQr, {String? storeId}) {
    final q = barcodeOrQr.trim().toLowerCase();
    if (q.isEmpty) return null;
    for (final v in _variants) {
      if (storeId != null && v.storeId != storeId) continue;
      if (v.barcodeOrQr.trim().toLowerCase() == q) return v;
    }
    return null;
  }

  /// Finds the first [MaterialItem] matching [skuOrCode], optionally filtered by [storeId].
  MaterialItem? findItemBySku(String skuOrCode, {String? storeId}) {
    final q = skuOrCode.trim().toLowerCase();
    if (q.isEmpty) return null;
    for (final item in _items) {
      if (storeId != null && item.storeId != storeId) continue;
      if (item.skuOrCode.trim().toLowerCase() == q) return item;
    }
    return null;
  }

  /// Finds the first [StorageBin] matching [binCode], optionally filtered by [storeId].
  StorageBin? findBinByCode(String binCode, {String? storeId}) {
    final q = binCode.trim().toLowerCase();
    if (q.isEmpty) return null;
    for (final bin in _bins) {
      if (storeId != null && bin.storeId != storeId) continue;
      if (bin.binCode.trim().toLowerCase() == q) return bin;
    }
    return null;
  }

  /// Collects all photo file paths referenced across racks, bins, items, variants, and movements.
  Set<String> allReferencedPhotoPaths() {
    final paths = <String>{};
    for (final rack in _racks) {
      paths.addAll(rack.photoPaths);
    }
    for (final bin in _bins) {
      paths.addAll(bin.photoPaths);
    }
    for (final item in _items) {
      paths.addAll(item.photoPaths);
    }
    for (final variant in _variants) {
      paths.addAll(variant.photoPaths);
    }
    for (final mv in _movements) {
      paths.addAll(mv.photoPaths);
    }
    paths.removeWhere((p) => p.trim().isEmpty);
    return paths;
  }

  bool _inScope(String recordStoreId, String activeStoreId) {
    final trimmed = activeStoreId.trim();
    if (trimmed.isEmpty || trimmed == StoreController.allLocationsId) {
      final store = storeById(recordStoreId);
      return store != null && !store.isArchived;
    }
    return recordStoreId == trimmed;
  }

  bool _matchesChildVariantOrLocation(MaterialItem item, String query) {
    for (final variant in _variants) {
      if (variant.itemId != item.itemId) continue;
      final bin = variant.binId.isEmpty ? null : binById(variant.binId);
      final rack = bin == null ? null : rackById(bin.rackId);
      if (StockFitCalculator.matchesSearchQuery(
        query: query,
        item: item,
        variant: variant,
        bin: bin,
        rack: rack,
      )) {
        return true;
      }
    }
    return false;
  }

  SizeVariant? _findMatchingVariant({
    required String storeId,
    required String itemId,
    required String binId,
    required String specSignature,
    String? excludeVariantId,
  }) {
    for (final variant in _variants) {
      if (excludeVariantId != null && variant.variantId == excludeVariantId) {
        continue;
      }
      if (variant.storeId == storeId &&
          variant.itemId == itemId &&
          variant.binId == binId &&
          variant.specSignature == specSignature) {
        return variant;
      }
    }
    return null;
  }

  static int _compareRacks(StorageRack a, StorageRack b) {
    final byOrder = a.sortOrder.compareTo(b.sortOrder);
    return byOrder != 0
        ? byOrder
        : a.name.toLowerCase().compareTo(b.name.toLowerCase());
  }

  static int _compareBins(StorageBin a, StorageBin b) {
    final byCode = a.binCode.toLowerCase().compareTo(b.binCode.toLowerCase());
    return byCode != 0
        ? byCode
        : a.shelfLabel.toLowerCase().compareTo(b.shelfLabel.toLowerCase());
  }

  static int _compareMovementsDesc(StockMovement a, StockMovement b) {
    final byTime = b.createdAtMs.compareTo(a.createdAtMs);
    return byTime != 0 ? byTime : b.movementId.compareTo(a.movementId);
  }
}
