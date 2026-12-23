import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:smart_organizer/core/calc/stock_calculator.dart';
import 'package:smart_organizer/core/calc/stock_fit_calculator.dart';
import 'package:smart_organizer/core/database/local_store.dart';
import 'package:smart_organizer/core/utils/date_utils.dart';
import 'package:smart_organizer/core/utils/formatters.dart';
import 'package:smart_organizer/features/khata_reorder/data/party_entry.dart';
import 'package:smart_organizer/features/khata_reorder/data/party_profile.dart';
import 'package:smart_organizer/features/khata_reorder/data/reorder_item.dart';
import 'package:smart_organizer/features/khata_reorder/state/khata_reorder_controller.dart';
import 'package:smart_organizer/features/locations_sync/sync/store_sync_codec.dart';
import 'package:smart_organizer/features/reports_settings/state/settings_controller.dart';
import 'package:smart_organizer/features/stock/data/godown_store.dart';
import 'package:smart_organizer/features/stock/data/material_category.dart';
import 'package:smart_organizer/features/stock/data/material_item.dart';
import 'package:smart_organizer/features/stock/data/size_variant.dart';
import 'package:smart_organizer/features/stock/data/stock_movement.dart';
import 'package:smart_organizer/features/stock/data/stock_unit.dart';
import 'package:smart_organizer/features/stock/data/storage_bin.dart';
import 'package:smart_organizer/features/stock/data/storage_rack.dart';
import 'package:uuid/uuid.dart';

/// Exception thrown when attempting to delete a non-empty [StorageBin] without relocating variants.
class BinNotEmptyException implements Exception {
  final String binId;
  final int variantCount;
  final String message;

  /// Creates a [BinNotEmptyException] for [binId] containing [variantCount] variants.
  BinNotEmptyException(this.binId, this.variantCount, [String? message])
    : message =
          message ??
          'Bin $binId still contains $variantCount variant(s). Choose a destination bin or Unassigned.';

  @override
  String toString() => 'BinNotEmptyException: $message';
}

/// Exception thrown when attempting to delete a [StorageRack] that still contains bins.
class RackNotEmptyException implements Exception {
  final String rackId;
  final int binCount;
  final String message;

  /// Creates a [RackNotEmptyException] for [rackId] containing [binCount] bins.
  RackNotEmptyException(this.rackId, this.binCount, [String? message])
    : message =
          message ??
          'Rack $rackId still contains $binCount bin(s). Delete or move bins first.';

  @override
  String toString() => 'RackNotEmptyException: $message';
}

/// Draft payload for batch-creating multiple [GodownStore]s during onboarding or setup.
class StoreDraft {
  final String name;
  final String code;
  final String addressNote;

  /// Creates a [StoreDraft] specification for a new storage location.
  const StoreDraft({required this.name, this.code = '', this.addressNote = ''});
}

/// Return value from creating a [MaterialItem] paired with its opening [SizeVariant].
class SavedItemWithVariant {
  final MaterialItem item;
  final SizeVariant variant;
  final StockMovement? openingMovement;

  /// Creates a [SavedItemWithVariant] result.
  const SavedItemWithVariant({
    required this.item,
    required this.variant,
    this.openingMovement,
  });
}

/// Draft payload for capturing a leftover offcut (`Bacha Tukda`) during Stock OUT.
class OffcutDraft {
  final String destinationBinId;
  final String destinationStoreId;
  final double? length;
  final double? width;
  final double? thickness;
  final DimensionUnit dimensionUnit;
  final double quantity;
  final StockUnit unit;
  final String customUnitLabel;
  final String label;
  final String note;
  final List<String> photoPaths;

  /// Creates an immutable [OffcutDraft] specification.
  const OffcutDraft({
    required this.destinationBinId,
    this.destinationStoreId = '',
    this.length,
    this.width,
    this.thickness,
    required this.dimensionUnit,
    this.quantity = 1.0,
    this.unit = StockUnit.pcs,
    this.customUnitLabel = '',
    this.label = '',
    this.note = '',
    this.photoPaths = const <String>[],
  });
}

/// Command object describing a stock movement operation passed to [StoreController.recordMovement].
class MovementInput {
  final String storeId;
  final String itemId;
  final String variantId;
  final MovementType type;
  final double quantity;
  final double? adjustmentTargetQty;
  final String? targetStoreId;
  final String? targetBinId;
  final PartyProfile? party;
  final double ratePerUnit;
  final String referenceNo;
  final String note;
  final List<String> photoPaths;
  final DateTime? timestamp;
  final OffcutDraft? leftoverOffcut;

  /// Creates an immutable [MovementInput] request.
  const MovementInput({
    required this.storeId,
    required this.itemId,
    required this.variantId,
    required this.type,
    this.quantity = 0.0,
    this.adjustmentTargetQty,
    this.targetStoreId,
    this.targetBinId,
    this.party,
    this.ratePerUnit = 0.0,
    this.referenceNo = '',
    this.note = '',
    this.photoPaths = const <String>[],
    this.timestamp,
    this.leftoverOffcut,
  });
}

/// Core state controller for stores, racks, bins, categories, items, variants, movements, and sync.
class StoreController extends ChangeNotifier {
  /// Sentinel scope ID representing all active (non-archived) locations.
  static const String allLocationsId = SettingsController.allLocationsId;
  static const Uuid _uuid = Uuid();

  final KhataReorderController? _khataController;
  SettingsController? _settingsController;
  Future<void> Function(Set<String> activePaths)? _onCleanupPhotos;
  String _fallbackActiveStoreId = allLocationsId;

  final List<GodownStore> _stores = <GodownStore>[];
  final List<StorageRack> _racks = <StorageRack>[];
  final List<StorageBin> _bins = <StorageBin>[];
  final List<MaterialCategory> _categories = <MaterialCategory>[];
  final List<MaterialItem> _items = <MaterialItem>[];
  final List<SizeVariant> _variants = <SizeVariant>[];
  final List<StockMovement> _movements = <StockMovement>[];

  /// Creates a [StoreController] optionally wired to [khataController] and [settingsController].
  StoreController({
    KhataReorderController? khataController,
    SettingsController? settingsController,
    Future<void> Function(Set<String> activePaths)? onCleanupPhotos,
  }) : _khataController = khataController,
       _settingsController = settingsController,
       _onCleanupPhotos = onCleanupPhotos {
    _khataController?.setTombstoneObserver(_reloadStoresOnly);
  }

  /// Binds or updates the [SettingsController] reference used for active store resolution.
  void bindSettings(SettingsController? settingsController) {
    _settingsController = settingsController;
  }

  /// Registers an optional orphan-photo cleanup hook called after deletions.
  void bindPhotoCleanup(
    Future<void> Function(Set<String> activePaths)? onCleanupPhotos,
  ) {
    _onCleanupPhotos = onCleanupPhotos;
  }

  /// Active (non-archived) stores ordered by creation time.
  List<GodownStore> get stores {
    final active = _stores.where((s) => !s.isArchived).toList(growable: false)
      ..sort(_compareStores);
    return List<GodownStore>.unmodifiable(active);
  }

  /// Alias for [stores] matching UI callers.
  List<GodownStore> get activeStores => stores;

  /// Archived stores ordered by creation time.
  List<GodownStore> get archivedStores {
    final archived = _stores.where((s) => s.isArchived).toList(growable: false)
      ..sort(_compareStores);
    return List<GodownStore>.unmodifiable(archived);
  }

  /// Resolves [rawStoreId] safely to `allLocationsId` if the referenced store is missing or archived.
  String resolveActiveScopeId(String rawStoreId) {
    final trimmed = rawStoreId.trim();
    if (trimmed.isEmpty || trimmed == allLocationsId) {
      return allLocationsId;
    }
    final store = storeById(trimmed);
    if (store == null || store.isArchived) {
      return allLocationsId;
    }
    return store.storeId;
  }

  /// All stores including archived ones.
  List<GodownStore> get allStores {
    final copy = List<GodownStore>.of(_stores)..sort(_compareStores);
    return List<GodownStore>.unmodifiable(copy);
  }

  /// Current active scope ID (`allLocationsId` or a specific `storeId`).
  String get activeStoreId =>
      _settingsController?.activeStoreId ?? _fallbackActiveStoreId;

  /// Whether the unified `"All Locations"` scope is currently selected.
  bool get isAllLocationsSelected =>
      activeStoreId.isEmpty || activeStoreId == allLocationsId;

  /// Currently selected [GodownStore], or `null` when `"All Locations"` is selected or missing.
  GodownStore? get activeStore =>
      isAllLocationsSelected ? null : storeById(activeStoreId);

  /// Updates the fallback active store ID when [SettingsController] is not bound.
  void setFallbackActiveStoreId(String storeId) {
    final trimmed = storeId.trim();
    _fallbackActiveStoreId = trimmed.isEmpty ? allLocationsId : trimmed;
    notifyListeners();
  }

  /// Ordered list of all material categories.
  List<MaterialCategory> get categories {
    final sorted = List<MaterialCategory>.of(_categories)
      ..sort((a, b) {
        final byOrder = a.sortOrder.compareTo(b.sortOrder);
        return byOrder != 0 ? byOrder : a.nameEn.compareTo(b.nameEn);
      });
    return List<MaterialCategory>.unmodifiable(sorted);
  }

  /// Loads all stock entities defensively from [LocalStore].
  void load() {
    _stores
      ..clear()
      ..addAll(LocalStore.readStores());
    _racks
      ..clear()
      ..addAll(LocalStore.readRacks());
    _bins
      ..clear()
      ..addAll(LocalStore.readBins());
    _categories
      ..clear()
      ..addAll(LocalStore.readCategories());
    _items
      ..clear()
      ..addAll(LocalStore.readItems());
    _variants
      ..clear()
      ..addAll(LocalStore.readVariants());
    _movements
      ..clear()
      ..addAll(LocalStore.readMovements());
    notifyListeners();
  }

  /// Returns the [GodownStore] matching [storeId], or `null` if missing.
  GodownStore? storeById(String storeId) =>
      _findById(_stores, storeId, (s) => s.storeId);

  /// Returns the [StorageRack] matching [rackId], or `null` cleanly if missing.
  StorageRack? rackById(String rackId) =>
      _findById(_racks, rackId, (r) => r.rackId);

  /// Returns the [StorageBin] matching [binId], or `null` cleanly if missing.
  StorageBin? binById(String binId) => _findById(_bins, binId, (b) => b.binId);

  /// Returns the [MaterialCategory] matching [categoryId], or `null` if missing.
  MaterialCategory? categoryById(String categoryId) =>
      _findById(_categories, categoryId, (c) => c.categoryId);

  /// Returns the [MaterialItem] matching [itemId], or `null` if missing.
  MaterialItem? itemById(String itemId) =>
      _findById(_items, itemId, (i) => i.itemId);

  /// Returns the [SizeVariant] matching [variantId], or `null` if missing.
  SizeVariant? variantById(String variantId) =>
      _findById(_variants, variantId, (v) => v.variantId);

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
      storeId: _uuid.v4(),
      name: cleanName,
      code: _resolveStoreCode(cleanName, code),
      addressNote: addressNote.trim(),
      createdAtMs: nowMs,
      updatedAtMs: nowMs,
    );

    await LocalStore.writeStore(store);
    _stores.add(store);
    notifyListeners();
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
        storeId: _uuid.v4(),
        name: cleanName,
        code: _resolveStoreCode(cleanName, draft.code),
        addressNote: draft.addressNote.trim(),
        createdAtMs: nowMs,
        updatedAtMs: nowMs,
      );
      await LocalStore.writeStore(store);
      _stores.add(store);
      created.add(store);
      nowMs++;
    }
    notifyListeners();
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
      code: _resolveStoreCode(cleanName, store.code),
      addressNote: store.addressNote.trim(),
      updatedAtMs: DateTime.now().millisecondsSinceEpoch,
    );
    await LocalStore.writeStore(updated);
    _upsertById(_stores, updated, (s) => s.storeId);
    notifyListeners();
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
    _upsertById(_stores, updated, (s) => s.storeId);
    notifyListeners();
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
      rackId: existing?.rackId ?? rackId ?? _uuid.v4(),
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
    _upsertById(_racks, rack, (r) => r.rackId);
    notifyListeners();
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
        deletedRackIds: _mergeUnique(store.deletedRackIds, <String>[rackId]),
      );
      await LocalStore.writeStore(updatedStore);
      _upsertById(_stores, updatedStore, (s) => s.storeId);
    }
    if (existing.photoPaths.isNotEmpty) {
      _schedulePhotoCleanup();
    }
    notifyListeners();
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
      binId: existing?.binId ?? binId ?? _uuid.v4(),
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
    _upsertById(_bins, bin, (b) => b.binId);
    notifyListeners();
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
          _upsertById(_variants, merged, (v) => v.variantId);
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
          _upsertById(_variants, relocated, (v) => v.variantId);
        }
      }
    }

    await LocalStore.deleteBin(binId);
    _bins.removeWhere((b) => b.binId == binId);

    final store = storeById(bin.storeId);
    if (store != null) {
      final updatedStore = store.copyWith(
        updatedAtMs: nowMs,
        deletedBinIds: _mergeUnique(store.deletedBinIds, <String>[binId]),
        deletedVariantIds: _mergeUnique(store.deletedVariantIds, deletedVarIds),
      );
      await LocalStore.writeStore(updatedStore);
      _upsertById(_stores, updatedStore, (s) => s.storeId);
    }
    if (bin.photoPaths.isNotEmpty) {
      _schedulePhotoCleanup();
    }
    notifyListeners();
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
      categoryId: existing?.categoryId ?? categoryId ?? _uuid.v4(),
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
    _upsertById(_categories, category, (c) => c.categoryId);
    notifyListeners();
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
    notifyListeners();
  }

  /// Creates a new [MaterialItem] paired with its initial [SizeVariant] and opening movement.
  Future<SavedItemWithVariant> saveNewItemWithVariant({
    required String storeId,
    required String name,
    String skuOrCode = '',
    String categoryId = 'general',
    String brandOrGrade = '',
    String description = '',
    List<String> tags = const <String>[],
    List<String> itemPhotoPaths = const <String>[],
    String binId = '',
    required String variantLabel,
    double? length,
    double? width,
    double? thickness,
    double? diameter,
    DimensionUnit dimensionUnit = DimensionUnit.inch,
    double initialQty = 0.0,
    StockUnit unit = StockUnit.pcs,
    String customUnitLabel = '',
    double minStockAlert = 0.0,
    double unitRate = 0.0,
    String barcodeOrQr = '',
    List<String> variantPhotoPaths = const <String>[],
    String referenceNo = '',
    String note = '',
  }) async {
    final cleanName = name.trim();
    final cleanVariantLabel = variantLabel.trim();
    if (cleanName.isEmpty) {
      throw ArgumentError('Item name cannot be empty.');
    }
    if (cleanVariantLabel.isEmpty) {
      throw ArgumentError('Variant label cannot be empty.');
    }
    if (storeById(storeId) == null) {
      throw ArgumentError('Store not found: $storeId');
    }

    final cleanBinId = _validateBinInStore(binId, storeId);
    final now = DateTime.now();
    final nowMs = now.millisecondsSinceEpoch;

    final item = MaterialItem(
      itemId: _uuid.v4(),
      storeId: storeId,
      name: cleanName,
      skuOrCode: skuOrCode.trim(),
      categoryId: categoryId.trim().isEmpty ? 'general' : categoryId.trim(),
      brandOrGrade: brandOrGrade.trim(),
      description: description.trim(),
      tags: List<String>.unmodifiable(
        tags.map((t) => t.trim()).where((t) => t.isNotEmpty),
      ),
      photoPaths: List<String>.unmodifiable(
        itemPhotoPaths.where((p) => p.trim().isNotEmpty),
      ),
      createdAtMs: nowMs,
      updatedAtMs: nowMs,
    );

    final openingResult = _prepareOpeningVariant(
      itemId: item.itemId,
      storeId: storeId,
      binId: cleanBinId,
      label: cleanVariantLabel,
      length: length,
      width: width,
      thickness: thickness,
      diameter: diameter,
      dimensionUnit: dimensionUnit,
      initialQty: initialQty,
      unit: unit,
      customUnitLabel: customUnitLabel,
      minStockAlert: minStockAlert,
      unitRate: unitRate,
      barcodeOrQr: barcodeOrQr,
      photoPaths: variantPhotoPaths,
      referenceNo: referenceNo,
      note: note,
      now: now,
    );

    await LocalStore.writeItem(item);
    await _persistOpeningVariant(openingResult);
    _items.add(item);
    notifyListeners();

    return SavedItemWithVariant(
      item: item,
      variant: openingResult.variant,
      openingMovement: openingResult.openingMovement,
    );
  }

  /// Updates an existing [MaterialItem]'s metadata.
  Future<MaterialItem> saveItem(MaterialItem item) async {
    final cleanName = item.name.trim();
    if (cleanName.isEmpty) {
      throw ArgumentError('Item name cannot be empty.');
    }
    final updated = item.copyWith(
      name: cleanName,
      skuOrCode: item.skuOrCode.trim(),
      brandOrGrade: item.brandOrGrade.trim(),
      description: item.description.trim(),
      updatedAtMs: DateTime.now().millisecondsSinceEpoch,
    );
    await LocalStore.writeItem(updated);
    _upsertById(_items, updated, (i) => i.itemId);
    notifyListeners();
    return updated;
  }

  /// Adds a new [SizeVariant] to an existing [MaterialItem], emitting an `opening` movement if `initialQty > 0`.
  Future<({SizeVariant variant, StockMovement? openingMovement})>
  addVariantToItem({
    required String itemId,
    String binId = '',
    required String label,
    double? length,
    double? width,
    double? thickness,
    double? diameter,
    DimensionUnit dimensionUnit = DimensionUnit.inch,
    double initialQty = 0.0,
    StockUnit unit = StockUnit.pcs,
    String customUnitLabel = '',
    double minStockAlert = 0.0,
    double unitRate = 0.0,
    String barcodeOrQr = '',
    List<String> photoPaths = const <String>[],
    String referenceNo = '',
    String note = '',
  }) async {
    final item = itemById(itemId);
    if (item == null) {
      throw ArgumentError('Item not found: $itemId');
    }
    final cleanLabel = label.trim();
    if (cleanLabel.isEmpty) {
      throw ArgumentError('Variant label cannot be empty.');
    }
    final cleanBinId = _validateBinInStore(binId, item.storeId);

    final result = _prepareOpeningVariant(
      itemId: item.itemId,
      storeId: item.storeId,
      binId: cleanBinId,
      label: cleanLabel,
      length: length,
      width: width,
      thickness: thickness,
      diameter: diameter,
      dimensionUnit: dimensionUnit,
      initialQty: initialQty,
      unit: unit,
      customUnitLabel: customUnitLabel,
      minStockAlert: minStockAlert,
      unitRate: unitRate,
      barcodeOrQr: barcodeOrQr,
      photoPaths: photoPaths,
      referenceNo: referenceNo,
      note: note,
      now: DateTime.now(),
    );

    await _persistOpeningVariant(result);
    notifyListeners();
    return result;
  }

  /// Updates non-quantity metadata of an existing [SizeVariant] without bypassing [StockMovement].
  Future<SizeVariant> updateVariantMetadata(SizeVariant variant) async {
    final existing = variantById(variant.variantId);
    if (existing == null) {
      throw ArgumentError('Variant not found: ${variant.variantId}');
    }
    final cleanLabel = variant.label.trim();
    if (cleanLabel.isEmpty) {
      throw ArgumentError('Variant label cannot be empty.');
    }
    final updated = variant.copyWith(
      label: cleanLabel,
      quantity: existing.quantity,
      updatedAtMs: DateTime.now().millisecondsSinceEpoch,
    );
    await LocalStore.writeVariant(updated);
    _upsertById(_variants, updated, (v) => v.variantId);
    notifyListeners();
    return updated;
  }

  /// Cascade-deletes [itemId], its variants, its movements, and linked reorder items,
  /// appending tombstones to [GodownStore] while strictly preserving all [PartyEntry] history.
  Future<void> deleteItem(String itemId) async {
    final item = itemById(itemId);
    if (item == null) return;

    final variantIds = _variants
        .where((v) => v.itemId == itemId)
        .map((v) => v.variantId)
        .toList(growable: false);
    final movementIds = _movements
        .where((m) => m.itemId == itemId)
        .map((m) => m.movementId)
        .toList(growable: false);

    final List<String> deletedReorderIds;
    if (_khataController != null) {
      deletedReorderIds = await _khataController.deleteReorderItemsForItem(
        itemId: itemId,
        variantIds: variantIds,
      );
    } else {
      final variantSet = variantIds.toSet();
      final matched = LocalStore.readReorderItems()
          .where(
            (r) =>
                r.itemId == itemId ||
                (r.variantId != null && variantSet.contains(r.variantId)),
          )
          .map((r) => r.reorderId)
          .toList(growable: false);
      for (final reorderId in matched) {
        await LocalStore.deleteReorderItem(reorderId);
      }
      deletedReorderIds = matched;
    }

    await LocalStore.deleteItem(itemId);
    for (final vId in variantIds) {
      await LocalStore.deleteVariant(vId);
    }
    for (final mId in movementIds) {
      await LocalStore.deleteMovement(mId);
    }

    _items.removeWhere((i) => i.itemId == itemId);
    _variants.removeWhere((v) => v.itemId == itemId);
    _movements.removeWhere((m) => m.itemId == itemId);

    final store = storeById(item.storeId);
    if (store != null) {
      final updatedStore = store.copyWith(
        updatedAtMs: DateTime.now().millisecondsSinceEpoch,
        deletedItemIds: _mergeUnique(store.deletedItemIds, <String>[itemId]),
        deletedVariantIds: _mergeUnique(store.deletedVariantIds, variantIds),
        deletedReorderIds: _mergeUnique(
          store.deletedReorderIds,
          deletedReorderIds,
        ),
      );
      await LocalStore.writeStore(updatedStore);
      _upsertById(_stores, updatedStore, (s) => s.storeId);
    }

    _schedulePhotoCleanup();
    notifyListeners();
  }

  /// Atomically applies a [MovementInput], updates variant(s)/items/movements/khata, and persists all changes.
  Future<MovementOutcome> recordMovement(MovementInput input) async {
    final sourceItem = itemById(input.itemId);
    final sourceVariant = variantById(input.variantId);
    if (sourceItem == null ||
        sourceVariant == null ||
        sourceItem.storeId != input.storeId ||
        sourceVariant.storeId != input.storeId) {
      throw const MovementValidationException(
        'Item or variant does not exist in the specified store.',
      );
    }
    if (sourceVariant.itemId != sourceItem.itemId) {
      throw const MovementValidationException(
        'Variant does not belong to the selected item.',
      );
    }

    final rawTargetBinId = input.targetBinId;
    if ((input.type == MovementType.returnIn ||
            input.type == MovementType.transferOut) &&
        rawTargetBinId != null &&
        rawTargetBinId.isNotEmpty &&
        rawTargetBinId.trim().isEmpty) {
      throw MovementValidationException(
        input.type == MovementType.returnIn
            ? 'Return destination bin cannot be whitespace.'
            : 'Destination bin is required for transfer.',
      );
    }

    final trimmedTargetStoreId = input.targetStoreId?.trim();
    final trimmedTargetBinId = rawTargetBinId?.trim();
    final offcutDraft = input.type == MovementType.outIssue
        ? input.leftoverOffcut
        : null;
    final offcutTarget = offcutDraft == null
        ? null
        : _validateOffcutDraft(offcutDraft, input.storeId);

    final now = input.timestamp ?? DateTime.now();
    final nowMs = now.millisecondsSinceEpoch;
    final dateKey = AppDateUtils.dayKey(now);

    final MovementOutcome outcome;
    if (input.type == MovementType.returnIn && trimmedTargetBinId != null) {
      outcome = _applyReturnToTargetBin(
        sourceItem: sourceItem,
        sourceVariant: sourceVariant,
        input: input,
        targetBinId: trimmedTargetBinId,
        dateKey: dateKey,
        nowMs: nowMs,
      );
    } else {
      final target = _resolveTransferTarget(
        type: input.type,
        sourceStoreId: input.storeId,
        targetStoreId: trimmedTargetStoreId,
        targetBinId: trimmedTargetBinId,
      );
      outcome = StockCalculator.applyMovement(
        sourceItem: sourceItem,
        sourceVariant: sourceVariant,
        type: input.type,
        quantity: input.quantity,
        adjustmentTargetQty: input.adjustmentTargetQty,
        targetStoreId: trimmedTargetStoreId,
        targetBinId: trimmedTargetBinId,
        targetStoreItems: target.items,
        targetStoreVariants: target.variants,
        party: input.party,
        ratePerUnit: input.ratePerUnit,
        referenceNo: input.referenceNo.trim(),
        note: input.note.trim(),
        photoPaths: input.photoPaths,
        dateKey: dateKey,
        nowMs: nowMs,
        idGen: _uuid.v4,
      );
    }

    if (outcome.createdDestinationItem != null) {
      await LocalStore.writeItem(outcome.createdDestinationItem!);
      _items.add(outcome.createdDestinationItem!);
    }

    await LocalStore.writeVariant(outcome.updatedSourceVariant);
    _upsertById(_variants, outcome.updatedSourceVariant, (v) => v.variantId);

    if (outcome.destinationVariant != null &&
        outcome.destinationVariant!.variantId !=
            outcome.updatedSourceVariant.variantId) {
      await LocalStore.writeVariant(outcome.destinationVariant!);
      _upsertById(_variants, outcome.destinationVariant!, (v) => v.variantId);
    }

    for (final movement in outcome.movements) {
      await LocalStore.writeMovement(movement);
      _movements.add(movement);
    }

    if (input.party != null && outcome.linkedPartyEntry != null) {
      if (_khataController != null) {
        await _khataController.ingestLinkedMovement(
          outcome.movements.first,
          sourceItem,
          sourceVariant,
          linkedEntry: outcome.linkedPartyEntry,
        );
      } else {
        await LocalStore.writePartyEntry(outcome.linkedPartyEntry!);
      }
    }

    SizeVariant? createdOffcutVariant;
    if (offcutDraft != null && offcutTarget != null) {
      final created = await _createAndPersistOffcut(
        sourceItem: sourceItem,
        sourceVariant: sourceVariant,
        offcut: offcutDraft,
        destStoreId: offcutTarget.storeId,
        destBinId: offcutTarget.binId,
        referenceNo: input.referenceNo.trim(),
        now: now,
      );
      createdOffcutVariant = created;
    }

    var queuedAutoReorder = false;
    final settings = _settingsController;
    final khata = _khataController;
    final updatedSource = outcome.updatedSourceVariant;
    if (settings != null &&
        khata != null &&
        settings.enableReorderChecklist &&
        settings.autoAddLowStockReorder &&
        updatedSource.isLowStock) {
      final alreadyQueued = khata
          .reorderItemsForStore(updatedSource.storeId, isDone: false)
          .any((r) => r.variantId == updatedSource.variantId);
      if (!alreadyQueued) {
        final deficit = (updatedSource.minStockAlert - updatedSource.quantity)
            .clamp(1.0, 1000000.0);
        await khata.saveReorderItem(
          storeId: updatedSource.storeId,
          itemId: sourceItem.itemId,
          variantId: updatedSource.variantId,
          title: sourceItem.name,
          sizeLabel: updatedSource.label,
          neededQty: deficit,
          unit: updatedSource.unitDisplayLabel,
          estimatedCost: deficit * updatedSource.unitRate,
          isAutoLowStock: true,
        );
        queuedAutoReorder = true;
      }
    }

    final finalOutcome = outcome.copyWith(
      queuedAutoReorder: queuedAutoReorder,
      createdOffcutVariant: createdOffcutVariant,
    );
    notifyListeners();
    return finalOutcome;
  }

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
        code: _resolveStoreCode(cleanName, ''),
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

  String _validateBinInStore(String rawBinId, String storeId) {
    final cleanBinId = rawBinId.trim();
    if (cleanBinId.isNotEmpty) {
      final bin = binById(cleanBinId);
      if (bin == null || bin.storeId != storeId) {
        throw ArgumentError('Bin $cleanBinId not found in store $storeId.');
      }
    }
    return cleanBinId;
  }

  ({SizeVariant variant, StockMovement? openingMovement})
  _prepareOpeningVariant({
    required String itemId,
    required String storeId,
    required String binId,
    required String label,
    required double? length,
    required double? width,
    required double? thickness,
    required double? diameter,
    required DimensionUnit dimensionUnit,
    required double initialQty,
    required StockUnit unit,
    required String customUnitLabel,
    required double minStockAlert,
    required double unitRate,
    required String barcodeOrQr,
    required List<String> photoPaths,
    required String referenceNo,
    required String note,
    required DateTime now,
  }) {
    final nowMs = now.millisecondsSinceEpoch;
    final draft = SizeVariant(
      variantId: _uuid.v4(),
      itemId: itemId,
      storeId: storeId,
      binId: binId,
      label: label,
      length: length,
      width: width,
      thickness: thickness,
      diameter: diameter,
      dimensionUnit: dimensionUnit,
      quantity: initialQty,
      unit: unit,
      customUnitLabel: customUnitLabel.trim(),
      minStockAlert: minStockAlert,
      unitRate: unitRate,
      barcodeOrQr: barcodeOrQr.trim(),
      photoPaths: List<String>.unmodifiable(
        photoPaths.where((p) => p.trim().isNotEmpty),
      ),
      createdAtMs: nowMs,
      updatedAtMs: nowMs,
    );

    return StockCalculator.createOpeningVariant(
      variant: draft,
      referenceNo: referenceNo.trim(),
      note: note.trim(),
      photoPaths: draft.photoPaths,
      dateKey: AppDateUtils.dayKey(now),
      nowMs: nowMs,
      idGen: _uuid.v4,
    );
  }

  Future<void> _persistOpeningVariant(
    ({SizeVariant variant, StockMovement? openingMovement}) result,
  ) async {
    await LocalStore.writeVariant(result.variant);
    if (result.openingMovement != null) {
      await LocalStore.writeMovement(result.openingMovement!);
    }
    _variants.add(result.variant);
    if (result.openingMovement != null) {
      _movements.add(result.openingMovement!);
    }
  }

  ({List<MaterialItem> items, List<SizeVariant> variants})
  _resolveTransferTarget({
    required MovementType type,
    required String sourceStoreId,
    required String? targetStoreId,
    required String? targetBinId,
  }) {
    if (type != MovementType.transferOut) {
      return const (items: <MaterialItem>[], variants: <SizeVariant>[]);
    }
    final destStoreId = targetStoreId == null || targetStoreId.isEmpty
        ? sourceStoreId
        : targetStoreId;
    if (storeById(destStoreId) == null) {
      throw MovementValidationException(
        'Destination store $destStoreId not found.',
      );
    }
    if (targetBinId != null && targetBinId.isNotEmpty) {
      final destBin = binById(targetBinId);
      if (destBin == null || destBin.storeId != destStoreId) {
        throw MovementValidationException(
          'Destination bin $targetBinId not found in destination store.',
        );
      }
    }
    return (
      items: _items
          .where((i) => i.storeId == destStoreId)
          .toList(growable: false),
      variants: _variants
          .where((v) => v.storeId == destStoreId)
          .toList(growable: false),
    );
  }

  ({String storeId, String binId}) _validateOffcutDraft(
    OffcutDraft offcut,
    String sourceStoreId,
  ) {
    if (!offcut.quantity.isFinite || offcut.quantity <= 0) {
      throw const MovementValidationException(
        'Offcut quantity must be greater than zero.',
      );
    }
    if (offcut.destinationBinId.isNotEmpty &&
        offcut.destinationBinId.trim().isEmpty) {
      throw const MovementValidationException(
        'Offcut destination bin cannot be whitespace.',
      );
    }
    final destStoreId = offcut.destinationStoreId.trim().isEmpty
        ? sourceStoreId
        : offcut.destinationStoreId.trim();
    if (storeById(destStoreId) == null) {
      throw MovementValidationException(
        'Offcut destination store $destStoreId not found.',
      );
    }
    final destBinId = offcut.destinationBinId.trim();
    if (destBinId.isNotEmpty) {
      final bin = binById(destBinId);
      if (bin == null || bin.storeId != destStoreId) {
        throw MovementValidationException(
          'Offcut destination bin $destBinId not found in store $destStoreId.',
        );
      }
    }
    return (storeId: destStoreId, binId: destBinId);
  }

  Future<SizeVariant> _createAndPersistOffcut({
    required MaterialItem sourceItem,
    required SizeVariant sourceVariant,
    required OffcutDraft offcut,
    required String destStoreId,
    required String destBinId,
    required String referenceNo,
    required DateTime now,
  }) async {
    final nowMs = now.millisecondsSinceEpoch;
    final String destItemId;
    if (destStoreId == sourceItem.storeId) {
      destItemId = sourceItem.itemId;
    } else {
      final matched = _findMatchingItemInStore(sourceItem, destStoreId);
      if (matched != null) {
        destItemId = matched.itemId;
      } else {
        final cloned = sourceItem.copyWith(
          itemId: _uuid.v4(),
          storeId: destStoreId,
          createdAtMs: nowMs,
          updatedAtMs: nowMs,
        );
        await LocalStore.writeItem(cloned);
        _items.add(cloned);
        destItemId = cloned.itemId;
      }
    }

    final formattedDims = AppFormatters.formatDimensions(
      length: offcut.length,
      width: offcut.width,
      thickness: offcut.thickness,
      dimUnit: offcut.dimensionUnit.name,
    );
    final rawLabel = offcut.label.trim();
    final offcutLabel = rawLabel.isNotEmpty
        ? rawLabel
        : (formattedDims.isNotEmpty
              ? '$formattedDims Offcut'
              : '${sourceVariant.label} Offcut');
    final drawingRef = referenceNo.isNotEmpty
        ? referenceNo
        : sourceVariant.drawingRef;

    final draft = SizeVariant(
      variantId: _uuid.v4(),
      itemId: destItemId,
      storeId: destStoreId,
      binId: destBinId,
      label: offcutLabel,
      length: offcut.length,
      width: offcut.width,
      thickness: offcut.thickness,
      dimensionUnit: offcut.dimensionUnit,
      quantity: offcut.quantity,
      unit: offcut.unit,
      customUnitLabel: offcut.customUnitLabel.trim(),
      photoPaths: List<String>.unmodifiable(
        offcut.photoPaths.where((p) => p.trim().isNotEmpty),
      ),
      stage: MaterialStage.offcut,
      drawingRef: drawingRef,
      sourceVariantId: sourceVariant.variantId,
      createdAtMs: nowMs,
      updatedAtMs: nowMs,
    );
    final opening = StockCalculator.createOpeningVariant(
      variant: draft,
      referenceNo: referenceNo,
      note: offcut.note.trim(),
      photoPaths: draft.photoPaths,
      dateKey: AppDateUtils.dayKey(now),
      nowMs: nowMs,
      idGen: _uuid.v4,
    );
    await _persistOpeningVariant(opening);
    return opening.variant;
  }

  MaterialItem? _findMatchingItemInStore(
    MaterialItem sourceItem,
    String targetStoreId,
  ) {
    final trimmedSku = sourceItem.skuOrCode.trim().toLowerCase();
    if (trimmedSku.isNotEmpty) {
      for (final candidate in _items) {
        if (candidate.storeId == targetStoreId &&
            candidate.skuOrCode.trim().toLowerCase() == trimmedSku) {
          return candidate;
        }
      }
      return null;
    }
    final normName = sourceItem.name.trim().toLowerCase().replaceAll(
      RegExp(r'\s+'),
      ' ',
    );
    final normBrand = sourceItem.brandOrGrade.trim().toLowerCase().replaceAll(
      RegExp(r'\s+'),
      ' ',
    );
    for (final candidate in _items) {
      if (candidate.storeId == targetStoreId &&
          candidate.name.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ') ==
              normName &&
          candidate.brandOrGrade.trim().toLowerCase().replaceAll(
                RegExp(r'\s+'),
                ' ',
              ) ==
              normBrand) {
        return candidate;
      }
    }
    return null;
  }

  MovementOutcome _applyReturnToTargetBin({
    required MaterialItem sourceItem,
    required SizeVariant sourceVariant,
    required MovementInput input,
    required String targetBinId,
    required String dateKey,
    required int nowMs,
  }) {
    final destBinId = targetBinId;
    if (destBinId.isNotEmpty) {
      final destBin = binById(destBinId);
      if (destBin == null || destBin.storeId != input.storeId) {
        throw MovementValidationException(
          'Return bin $destBinId not found in store ${input.storeId}.',
        );
      }
    }

    if (destBinId == sourceVariant.binId) {
      return StockCalculator.applyMovement(
        sourceItem: sourceItem,
        sourceVariant: sourceVariant,
        type: MovementType.returnIn,
        quantity: input.quantity,
        party: input.party,
        ratePerUnit: input.ratePerUnit,
        referenceNo: input.referenceNo.trim(),
        note: input.note.trim(),
        photoPaths: input.photoPaths,
        dateKey: dateKey,
        nowMs: nowMs,
        idGen: _uuid.v4,
      );
    }

    final existingDest = _findMatchingVariant(
      storeId: input.storeId,
      itemId: sourceItem.itemId,
      binId: destBinId,
      specSignature: sourceVariant.specSignature,
      excludeVariantId: sourceVariant.variantId,
    );
    final destTarget =
        existingDest ??
        SizeVariant(
          variantId: _uuid.v4(),
          itemId: sourceItem.itemId,
          storeId: input.storeId,
          binId: destBinId,
          label: sourceVariant.label,
          length: sourceVariant.length,
          width: sourceVariant.width,
          thickness: sourceVariant.thickness,
          diameter: sourceVariant.diameter,
          dimensionUnit: sourceVariant.dimensionUnit,
          quantity: 0.0,
          unit: sourceVariant.unit,
          customUnitLabel: sourceVariant.customUnitLabel,
          minStockAlert: 0.0,
          unitRate: sourceVariant.unitRate,
          barcodeOrQr: sourceVariant.barcodeOrQr,
          photoPaths: List<String>.unmodifiable(sourceVariant.photoPaths),
          stage: sourceVariant.stage,
          drawingRef: sourceVariant.drawingRef,
          sourceVariantId: sourceVariant.sourceVariantId,
          createdAtMs: nowMs,
          updatedAtMs: nowMs,
        );

    final rawOutcome = StockCalculator.applyMovement(
      sourceItem: sourceItem,
      sourceVariant: destTarget,
      type: MovementType.returnIn,
      quantity: input.quantity,
      party: input.party,
      ratePerUnit: input.ratePerUnit,
      referenceNo: input.referenceNo.trim(),
      note: input.note.trim(),
      photoPaths: input.photoPaths,
      dateKey: dateKey,
      nowMs: nowMs,
      idGen: _uuid.v4,
    );

    // Keep linked PartyEntry anchored to the originally issued sourceVariant.variantId
    // so PartyKhataCalculator reduces the pending quantity on that material row.
    final patchedEntry = rawOutcome.linkedPartyEntry?.copyWith(
      variantId: sourceVariant.variantId,
    );

    return MovementOutcome(
      updatedSourceVariant: rawOutcome.updatedSourceVariant,
      destinationVariant: rawOutcome.destinationVariant,
      createdDestinationItem: rawOutcome.createdDestinationItem,
      movements: rawOutcome.movements,
      linkedPartyEntry: patchedEntry,
    );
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

  void _schedulePhotoCleanup() {
    final cb = _onCleanupPhotos;
    if (cb == null) return;
    unawaited(cb(allReferencedPhotoPaths()));
  }

  void _reloadStoresOnly() {
    _stores
      ..clear()
      ..addAll(LocalStore.readStores());
    notifyListeners();
  }

  bool _inScope(String recordStoreId, String activeStoreId) {
    final trimmed = activeStoreId.trim();
    if (trimmed.isEmpty || trimmed == allLocationsId) {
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

  static T? _findById<T>(List<T> list, String id, String Function(T) idOf) {
    for (final entity in list) {
      if (idOf(entity) == id) return entity;
    }
    return null;
  }

  static void _upsertById<T>(List<T> list, T entity, String Function(T) idOf) {
    final targetId = idOf(entity);
    final index = list.indexWhere((e) => idOf(e) == targetId);
    if (index >= 0) {
      list[index] = entity;
    } else {
      list.add(entity);
    }
  }

  static String _resolveStoreCode(String name, String rawCode) {
    final trimmed = rawCode.trim();
    if (trimmed.isNotEmpty) {
      return trimmed.toUpperCase();
    }
    final alphaNum = name.replaceAll(RegExp(r'[^A-Za-z0-9]'), '').toUpperCase();
    if (alphaNum.isEmpty) return 'STR';
    return alphaNum.length <= 4 ? alphaNum : alphaNum.substring(0, 4);
  }

  static int _compareStores(GodownStore a, GodownStore b) {
    final byTime = a.createdAtMs.compareTo(b.createdAtMs);
    return byTime != 0 ? byTime : a.storeId.compareTo(b.storeId);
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

  static List<String> _mergeUnique(
    List<String> existing,
    List<String> additions,
  ) {
    if (additions.isEmpty) return existing;
    final set = <String>{...existing, ...additions}..remove('');
    final sorted = set.toList()..sort();
    return List<String>.unmodifiable(sorted);
  }
}
