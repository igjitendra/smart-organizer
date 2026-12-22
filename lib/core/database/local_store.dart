import 'package:flutter/foundation.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';
import 'package:smart_organizer/core/utils/map_read.dart';
import 'package:smart_organizer/features/khata_reorder/data/party_entry.dart';
import 'package:smart_organizer/features/khata_reorder/data/party_profile.dart';
import 'package:smart_organizer/features/khata_reorder/data/reorder_item.dart';
import 'package:smart_organizer/features/stock/data/godown_store.dart';
import 'package:smart_organizer/features/stock/data/material_category.dart';
import 'package:smart_organizer/features/stock/data/material_item.dart';
import 'package:smart_organizer/features/stock/data/size_variant.dart';
import 'package:smart_organizer/features/stock/data/stock_movement.dart';
import 'package:smart_organizer/features/stock/data/storage_bin.dart';
import 'package:smart_organizer/features/stock/data/storage_rack.dart';

/// Defensive Hive persistence layer managing all 11 Smart Organizer boxes.
abstract final class LocalStore {
  static const String settingsBoxName = 'settingsBox';
  static const String storesBoxName = 'storesBox';
  static const String racksBoxName = 'racksBox';
  static const String binsBoxName = 'binsBox';
  static const String categoriesBoxName = 'categoriesBox';
  static const String itemsBoxName = 'itemsBox';
  static const String variantsBoxName = 'variantsBox';
  static const String movementsBoxName = 'movementsBox';
  static const String partiesBoxName = 'partiesBox';
  static const String partyEntriesBoxName = 'partyEntriesBox';
  static const String reorderBoxName = 'reorderBox';

  /// Ordered list of all 11 Hive box names backed by [LocalStore].
  static const List<String> allBoxNames = <String>[
    settingsBoxName,
    storesBoxName,
    racksBoxName,
    binsBoxName,
    categoriesBoxName,
    itemsBoxName,
    variantsBoxName,
    movementsBoxName,
    partiesBoxName,
    partyEntriesBoxName,
    reorderBoxName,
  ];

  static Box<dynamic> get settingsBox => _box(settingsBoxName);
  static Box<dynamic> get storesBox => _box(storesBoxName);
  static Box<dynamic> get racksBox => _box(racksBoxName);
  static Box<dynamic> get binsBox => _box(binsBoxName);
  static Box<dynamic> get categoriesBox => _box(categoriesBoxName);
  static Box<dynamic> get itemsBox => _box(itemsBoxName);
  static Box<dynamic> get variantsBox => _box(variantsBoxName);
  static Box<dynamic> get movementsBox => _box(movementsBoxName);
  static Box<dynamic> get partiesBox => _box(partiesBoxName);
  static Box<dynamic> get partyEntriesBox => _box(partyEntriesBoxName);
  static Box<dynamic> get reorderBox => _box(reorderBoxName);

  /// Initializes Hive (in-memory for widget tests when [memoryOnly] is true,
  /// using [testDir] in IO unit tests, or `initFlutter` in production),
  /// opens all 11 boxes, and seeds built-in categories when empty.
  static Future<void> init({String? testDir, bool memoryOnly = false}) async {
    if (!memoryOnly) {
      if (testDir != null) {
        Hive.init(testDir);
      } else {
        await Hive.initFlutter('smart_organizer');
      }
    }

    for (final boxName in allBoxNames) {
      if (!Hive.isBoxOpen(boxName)) {
        await Hive.openBox<dynamic>(
          boxName,
          bytes: memoryOnly ? Uint8List(0) : null,
        );
      }
    }

    await _seedDefaultCategoriesIfEmpty();
  }

  static Future<void> _seedDefaultCategoriesIfEmpty() async {
    final box = categoriesBox;
    if (readCategories().isNotEmpty) return;

    final deletedSet = readDeletedCategoryIds().toSet();
    final presetsToInsert = <String, Map<String, dynamic>>{};
    for (final preset in MaterialCategory.builtInPresets()) {
      if (deletedSet.contains(preset.categoryId)) continue;
      presetsToInsert[preset.categoryId] = preset.toMap();
    }
    if (presetsToInsert.isNotEmpty) {
      await box.putAll(presetsToInsert);
    }
  }

  /// Reads all valid settings entries from [settingsBox].
  static Map<String, dynamic> readSettingsMap() {
    final box = settingsBox;
    final result = <String, dynamic>{};
    for (final key in box.keys) {
      if (key == null) continue;
      result[key.toString()] = box.get(key);
    }
    return result;
  }

  /// Reads a single setting value by [key] from [settingsBox].
  static dynamic readSetting(String key) => settingsBox.get(key);

  /// Persists a single setting [key] -> [value] into [settingsBox].
  static Future<void> writeSetting(String key, dynamic value) async {
    await settingsBox.put(key, value);
  }

  /// Persists multiple setting entries into [settingsBox].
  static Future<void> writeSettingsMap(Map<String, dynamic> values) async {
    if (values.isEmpty) return;
    await settingsBox.putAll(values);
  }

  /// Deletes a single setting [key] from [settingsBox].
  static Future<void> deleteSetting(String key) async {
    await settingsBox.delete(key);
  }

  /// Reads globally tombstoned category IDs from [settingsBox].
  static List<String> readDeletedCategoryIds() {
    return MapRead.strList(readSettingsMap(), 'deletedCategoryIds');
  }

  /// Persists globally tombstoned category IDs into [settingsBox].
  static Future<void> writeDeletedCategoryIds(List<String> ids) async {
    final unique =
        ids.map((id) => id.trim()).where((id) => id.isNotEmpty).toSet().toList()
          ..sort();
    await settingsBox.put('deletedCategoryIds', unique);
  }

  /// Reads all non-corrupt [GodownStore] entries from [storesBox].
  static List<GodownStore> readStores() => _readBoxRecords<GodownStore>(
    boxName: storesBoxName,
    fromMap: GodownStore.fromMap,
    idOf: (e) => e.storeId,
  );

  /// Writes or updates [store] in [storesBox].
  static Future<void> writeStore(GodownStore store) async {
    await storesBox.put(store.storeId, store.toMap());
  }

  /// Deletes a store by [storeId] from [storesBox].
  static Future<void> deleteStore(String storeId) async {
    await storesBox.delete(storeId);
  }

  /// Reads all non-corrupt [StorageRack] entries from [racksBox].
  static List<StorageRack> readRacks() => _readBoxRecords<StorageRack>(
    boxName: racksBoxName,
    fromMap: StorageRack.fromMap,
    idOf: (e) => e.rackId,
  );

  /// Writes or updates [rack] in [racksBox].
  static Future<void> writeRack(StorageRack rack) async {
    await racksBox.put(rack.rackId, rack.toMap());
  }

  /// Deletes a rack by [rackId] from [racksBox].
  static Future<void> deleteRack(String rackId) async {
    await racksBox.delete(rackId);
  }

  /// Reads all non-corrupt [StorageBin] entries from [binsBox].
  static List<StorageBin> readBins() => _readBoxRecords<StorageBin>(
    boxName: binsBoxName,
    fromMap: StorageBin.fromMap,
    idOf: (e) => e.binId,
  );

  /// Writes or updates [bin] in [binsBox].
  static Future<void> writeBin(StorageBin bin) async {
    await binsBox.put(bin.binId, bin.toMap());
  }

  /// Deletes a bin by [binId] from [binsBox].
  static Future<void> deleteBin(String binId) async {
    await binsBox.delete(binId);
  }

  /// Reads all non-corrupt [MaterialCategory] entries from [categoriesBox].
  static List<MaterialCategory> readCategories() =>
      _readBoxRecords<MaterialCategory>(
        boxName: categoriesBoxName,
        fromMap: MaterialCategory.fromMap,
        idOf: (e) => e.categoryId,
      );

  /// Writes or updates [category] in [categoriesBox].
  static Future<void> writeCategory(MaterialCategory category) async {
    await categoriesBox.put(category.categoryId, category.toMap());
  }

  /// Deletes a category by [categoryId] from [categoriesBox].
  static Future<void> deleteCategory(String categoryId) async {
    await categoriesBox.delete(categoryId);
  }

  /// Reads all non-corrupt [MaterialItem] entries from [itemsBox].
  static List<MaterialItem> readItems() => _readBoxRecords<MaterialItem>(
    boxName: itemsBoxName,
    fromMap: MaterialItem.fromMap,
    idOf: (e) => e.itemId,
  );

  /// Writes or updates [item] in [itemsBox].
  static Future<void> writeItem(MaterialItem item) async {
    await itemsBox.put(item.itemId, item.toMap());
  }

  /// Deletes an item by [itemId] from [itemsBox].
  static Future<void> deleteItem(String itemId) async {
    await itemsBox.delete(itemId);
  }

  /// Reads all non-corrupt [SizeVariant] entries from [variantsBox].
  static List<SizeVariant> readVariants() => _readBoxRecords<SizeVariant>(
    boxName: variantsBoxName,
    fromMap: SizeVariant.fromMap,
    idOf: (e) => e.variantId,
  );

  /// Writes or updates [variant] in [variantsBox].
  static Future<void> writeVariant(SizeVariant variant) async {
    await variantsBox.put(variant.variantId, variant.toMap());
  }

  /// Deletes a variant by [variantId] from [variantsBox].
  static Future<void> deleteVariant(String variantId) async {
    await variantsBox.delete(variantId);
  }

  /// Reads all non-corrupt [StockMovement] entries from [movementsBox].
  static List<StockMovement> readMovements() => _readBoxRecords<StockMovement>(
    boxName: movementsBoxName,
    fromMap: StockMovement.fromMap,
    idOf: (e) => e.movementId,
  );

  /// Writes [movement] into [movementsBox].
  static Future<void> writeMovement(StockMovement movement) async {
    await movementsBox.put(movement.movementId, movement.toMap());
  }

  /// Deletes a movement by [movementId] from [movementsBox] (used for item-cascade cleanup).
  static Future<void> deleteMovement(String movementId) async {
    await movementsBox.delete(movementId);
  }

  /// Reads all non-corrupt [PartyProfile] entries from [partiesBox].
  static List<PartyProfile> readParties() => _readBoxRecords<PartyProfile>(
    boxName: partiesBoxName,
    fromMap: PartyProfile.fromMap,
    idOf: (e) => e.partyId,
  );

  /// Writes or updates [party] in [partiesBox].
  static Future<void> writeParty(PartyProfile party) async {
    await partiesBox.put(party.partyId, party.toMap());
  }

  /// Deletes a party by [partyId] from [partiesBox].
  static Future<void> deleteParty(String partyId) async {
    await partiesBox.delete(partyId);
  }

  /// Reads all non-corrupt [PartyEntry] entries from [partyEntriesBox].
  static List<PartyEntry> readPartyEntries() => _readBoxRecords<PartyEntry>(
    boxName: partyEntriesBoxName,
    fromMap: PartyEntry.fromMap,
    idOf: (e) => e.entryId,
  );

  /// Writes or updates [entry] in [partyEntriesBox].
  static Future<void> writePartyEntry(PartyEntry entry) async {
    await partyEntriesBox.put(entry.entryId, entry.toMap());
  }

  /// Deletes a party entry by [entryId] from [partyEntriesBox].
  static Future<void> deletePartyEntry(String entryId) async {
    await partyEntriesBox.delete(entryId);
  }

  /// Reads all non-corrupt [ReorderItem] entries from [reorderBox].
  static List<ReorderItem> readReorderItems() => _readBoxRecords<ReorderItem>(
    boxName: reorderBoxName,
    fromMap: ReorderItem.fromMap,
    idOf: (e) => e.reorderId,
  );

  /// Writes or updates [item] in [reorderBox].
  static Future<void> writeReorderItem(ReorderItem item) async {
    await reorderBox.put(item.reorderId, item.toMap());
  }

  /// Deletes a reorder item by [reorderId] from [reorderBox].
  static Future<void> deleteReorderItem(String reorderId) async {
    await reorderBox.delete(reorderId);
  }

  /// Exports all 11 Hive boxes into a JSON-compatible map keyed by box name.
  static Map<String, dynamic> exportAllBoxesMap() {
    final exported = <String, dynamic>{};
    for (final boxName in allBoxNames) {
      final box = _box(boxName);
      final boxMap = <String, dynamic>{};
      for (final key in box.keys) {
        if (key == null) continue;
        boxMap[key.toString()] = _sanitizeForExport(box.get(key));
      }
      exported[boxName] = boxMap;
    }
    return exported;
  }

  /// Validates [data] first and imports all 11 boxes cleanly without leaving partial state on error.
  static Future<void> importAllBoxesMap(Map<String, dynamic> data) async {
    final prepared = <String, Map<String, dynamic>>{};
    for (final boxName in allBoxNames) {
      final rawBox = data[boxName];
      if (rawBox == null) {
        prepared[boxName] = <String, dynamic>{};
        continue;
      }
      if (rawBox is! Map) {
        throw FormatException('Invalid backup data for box $boxName.');
      }
      final entries = <String, dynamic>{};
      for (final entry in rawBox.entries) {
        final key = entry.key.toString();
        if (key.isEmpty) continue;
        entries[key] = _sanitizeForExport(entry.value);
      }
      prepared[boxName] = entries;
    }

    for (final boxName in allBoxNames) {
      final box = _box(boxName);
      await box.clear();
      final entries = prepared[boxName]!;
      if (entries.isNotEmpty) {
        await box.putAll(entries);
      }
    }
  }

  /// Clears all 11 open Hive boxes (for tests and full reset).
  static Future<void> clearAllForTest() async {
    for (final boxName in allBoxNames) {
      if (Hive.isBoxOpen(boxName)) {
        await _box(boxName).clear();
      }
    }
  }

  static Box<dynamic> _box(String name) => Hive.box<dynamic>(name);

  static List<T> _readBoxRecords<T>({
    required String boxName,
    required T Function(Map<dynamic, dynamic>) fromMap,
    required String Function(T) idOf,
  }) {
    final box = _box(boxName);
    final items = <T>[];
    for (final key in box.keys) {
      final raw = box.get(key);
      if (raw is! Map) {
        debugPrint(
          'LocalStore: skipping non-map entry in $boxName (key=$key).',
        );
        continue;
      }
      try {
        final parsed = fromMap(raw);
        if (idOf(parsed).trim().isEmpty) {
          debugPrint(
            'LocalStore: skipping entry with empty ID in $boxName (key=$key).',
          );
          continue;
        }
        items.add(parsed);
      } catch (error) {
        debugPrint(
          'LocalStore: skipping corrupt entry in $boxName (key=$key): $error',
        );
      }
    }
    return items;
  }

  static Object? _sanitizeForExport(Object? value) {
    if (value is Map) {
      final copy = <String, dynamic>{};
      value.forEach((k, v) {
        if (k != null) {
          copy[k.toString()] = _sanitizeForExport(v);
        }
      });
      return copy;
    }
    if (value is List) {
      return value.map(_sanitizeForExport).toList(growable: false);
    }
    return value;
  }
}
