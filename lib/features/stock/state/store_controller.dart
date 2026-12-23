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

part 'store_controller_items.dart';
part 'store_controller_locations.dart';
part 'store_controller_movements.dart';
part 'store_controller_queries.dart';
part 'store_controller_sync.dart';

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

  void _notify() => notifyListeners();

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
