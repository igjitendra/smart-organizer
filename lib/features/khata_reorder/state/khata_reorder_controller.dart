import 'package:flutter/foundation.dart';
import 'package:smart_organizer/core/calc/party_khata_calculator.dart';
import 'package:smart_organizer/core/database/local_store.dart';
import 'package:smart_organizer/core/utils/date_utils.dart';
import 'package:smart_organizer/features/khata_reorder/data/party_entry.dart';
import 'package:smart_organizer/features/khata_reorder/data/party_profile.dart';
import 'package:smart_organizer/features/khata_reorder/data/reorder_item.dart';
import 'package:smart_organizer/features/stock/data/material_item.dart';
import 'package:smart_organizer/features/stock/data/size_variant.dart';
import 'package:smart_organizer/features/stock/data/stock_movement.dart';
import 'package:uuid/uuid.dart';

/// State controller managing Party/Worker Khata ledgers and Reorder Checklist items.
class KhataReorderController extends ChangeNotifier {
  static const String _allLocationsId = '__ALL__';
  static const Uuid _uuid = Uuid();

  final List<PartyProfile> _parties = <PartyProfile>[];
  final List<PartyEntry> _entries = <PartyEntry>[];
  final List<ReorderItem> _reorderItems = <ReorderItem>[];
  VoidCallback? _onStoreTombstoneUpdated;

  /// Unmodifiable list of all loaded [PartyProfile] records.
  List<PartyProfile> get allParties =>
      List<PartyProfile>.unmodifiable(_parties);

  /// Unmodifiable list of all loaded [PartyEntry] records.
  List<PartyEntry> get allPartyEntries =>
      List<PartyEntry>.unmodifiable(_entries);

  /// Unmodifiable list of all loaded [ReorderItem] records.
  List<ReorderItem> get allReorderItems =>
      List<ReorderItem>.unmodifiable(_reorderItems);

  /// Registers a listener notified when Khata/Reorder deletions add tombstones to a [GodownStore].
  void setTombstoneObserver(VoidCallback? observer) {
    _onStoreTombstoneUpdated = observer;
  }

  /// Loads all parties, entries, and reorder checklist records from [LocalStore].
  void load() {
    _parties
      ..clear()
      ..addAll(LocalStore.readParties());
    _entries
      ..clear()
      ..addAll(LocalStore.readPartyEntries());
    _reorderItems
      ..clear()
      ..addAll(LocalStore.readReorderItems());
    notifyListeners();
  }

  /// Returns parties for [storeId] (or across all stores when `storeId == '__ALL__'`).
  List<PartyProfile> partiesForStore(String storeId, {PartyRole? role}) {
    final isAll = _isAllScope(storeId);
    final filtered =
        _parties
            .where((party) {
              if (!isAll && party.storeId != storeId) return false;
              if (role != null && party.role != role) return false;
              return true;
            })
            .toList(growable: false)
          ..sort(
            (a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()),
          );
    return List<PartyProfile>.unmodifiable(filtered);
  }

  /// Finds a [PartyProfile] by [partyId], returning `null` if missing.
  PartyProfile? partyById(String partyId) {
    for (final party in _parties) {
      if (party.partyId == partyId) return party;
    }
    return null;
  }

  /// Returns all ledger entries belonging to [partyId], newest first.
  List<PartyEntry> entriesForParty(String partyId) {
    final filtered =
        _entries.where((e) => e.partyId == partyId).toList(growable: false)
          ..sort(_compareEntriesDesc);
    return List<PartyEntry>.unmodifiable(filtered);
  }

  /// Returns all party ledger entries belonging to [storeId] (or all stores when `'__ALL__'`).
  List<PartyEntry> entriesForStore(String storeId) {
    final isAll = _isAllScope(storeId);
    final filtered =
        _entries
            .where((e) => isAll || e.storeId == storeId)
            .toList(growable: false)
          ..sort(_compareEntriesDesc);
    return List<PartyEntry>.unmodifiable(filtered);
  }

  /// Computes unreturned material quantities and unified net rupee balance for [partyId].
  PartyBalanceSummary summaryForParty(String partyId) {
    final party = partyById(partyId);
    if (party == null) {
      return PartyBalanceSummary(
        party: PartyProfile(partyId: partyId, storeId: '', name: ''),
        netRupees: 0.0,
        unreturnedMaterials: const <PartyMaterialBalance>[],
        totalIssuedCount: 0,
        totalReturnedCount: 0,
      );
    }
    return PartyKhataCalculator.summarizeParty(party: party, entries: _entries);
  }

  /// Returns reorder items for [storeId] (or across all stores when `'__ALL__'`).
  List<ReorderItem> reorderItemsForStore(String storeId, {bool? isDone}) {
    final isAll = _isAllScope(storeId);
    final filtered =
        _reorderItems
            .where((item) {
              if (!isAll && item.storeId != storeId) return false;
              if (isDone != null && item.isDone != isDone) return false;
              return true;
            })
            .toList(growable: false)
          ..sort((a, b) {
            if (a.isDone != b.isDone) {
              return a.isDone ? 1 : -1;
            }
            final byTime = b.createdAtMs.compareTo(a.createdAtMs);
            return byTime != 0 ? byTime : a.reorderId.compareTo(b.reorderId);
          });
    return List<ReorderItem>.unmodifiable(filtered);
  }

  /// Finds a [ReorderItem] by [reorderId], returning `null` if missing.
  ReorderItem? reorderItemById(String reorderId) {
    for (final item in _reorderItems) {
      if (item.reorderId == reorderId) return item;
    }
    return null;
  }

  /// Creates or updates a [PartyProfile] and persists it in [LocalStore].
  Future<PartyProfile> saveParty({
    String? partyId,
    required String storeId,
    required String name,
    String phone = '',
    PartyRole role = PartyRole.worker,
    String siteOrDept = '',
    String note = '',
  }) async {
    final cleanName = name.trim();
    if (cleanName.isEmpty) {
      throw ArgumentError('Party name cannot be empty.');
    }

    final nowMs = DateTime.now().millisecondsSinceEpoch;
    final existing = partyId == null ? null : partyById(partyId);
    final party = PartyProfile(
      partyId: existing?.partyId ?? partyId ?? _uuid.v4(),
      storeId: storeId.trim(),
      name: cleanName,
      phone: phone.trim(),
      role: role,
      siteOrDept: siteOrDept.trim(),
      note: note.trim(),
      createdAtMs: existing?.createdAtMs ?? nowMs,
      updatedAtMs: nowMs,
    );

    await LocalStore.writeParty(party);
    _upsertParty(party);
    notifyListeners();
    return party;
  }

  /// Deletes [partyId] and its ledger entries, appending sync tombstones to its [GodownStore].
  Future<void> deleteParty(String partyId) async {
    final existing = partyById(partyId);
    if (existing == null) return;

    final removedEntryIds = <String>[];
    for (final entry in _entries) {
      if (entry.partyId == partyId) {
        removedEntryIds.add(entry.entryId);
      }
    }

    await LocalStore.deleteParty(partyId);
    for (final entryId in removedEntryIds) {
      await LocalStore.deletePartyEntry(entryId);
    }

    _parties.removeWhere((p) => p.partyId == partyId);
    _entries.removeWhere((e) => e.partyId == partyId);

    await _appendStoreTombstones(
      storeId: existing.storeId,
      partyIds: <String>[partyId],
      partyEntryIds: removedEntryIds,
    );
    notifyListeners();
  }

  /// Records a cash paid or cash received Khata entry without changing stock balances.
  Future<PartyEntry> addCashEntry({
    required String storeId,
    required String partyId,
    required PartyEntryType entryType,
    required double amount,
    String note = '',
    DateTime? at,
  }) async {
    if (entryType != PartyEntryType.cashPaid &&
        entryType != PartyEntryType.cashReceived) {
      throw ArgumentError(
        'Cash entry requires cashPaid or cashReceived entryType.',
      );
    }
    if (!amount.isFinite || amount <= 0) {
      throw ArgumentError('Cash amount must be greater than zero.');
    }
    if (partyById(partyId) == null) {
      throw ArgumentError('Party not found: $partyId');
    }

    final dt = at ?? DateTime.now();
    final nowMs = dt.millisecondsSinceEpoch;
    final entry = PartyEntry(
      entryId: _uuid.v4(),
      storeId: storeId.trim(),
      partyId: partyId,
      entryType: entryType,
      amount: amount,
      dateKey: AppDateUtils.dayKey(dt),
      note: note.trim(),
      createdAtMs: nowMs,
      updatedAtMs: nowMs,
    );

    await LocalStore.writePartyEntry(entry);
    _entries.add(entry);
    notifyListeners();
    return entry;
  }

  /// Ingests a [StockMovement] linked to a [PartyProfile] and persists the resulting [PartyEntry].
  Future<PartyEntry?> ingestLinkedMovement(
    StockMovement movement,
    MaterialItem item,
    SizeVariant variant, {
    PartyEntry? linkedEntry,
  }) async {
    final partyId = movement.partyId;
    if (partyId == null || partyId.trim().isEmpty) return null;

    for (final existing in _entries) {
      if (existing.movementId == movement.movementId) {
        return existing;
      }
    }

    final PartyEntry? resolvedEntry;
    if (linkedEntry != null) {
      resolvedEntry = linkedEntry;
    } else {
      final PartyEntryType? entryType = switch (movement.type) {
        MovementType.outIssue => PartyEntryType.materialIssued,
        MovementType.returnIn => PartyEntryType.materialReturned,
        MovementType.inPurchase => PartyEntryType.purchaseIn,
        _ => null,
      };
      if (entryType == null) return null;

      resolvedEntry = PartyEntry(
        entryId: _uuid.v4(),
        storeId: movement.storeId,
        partyId: partyId,
        movementId: movement.movementId,
        itemId: item.itemId,
        variantId: variant.variantId,
        entryType: entryType,
        itemSummary: item.name,
        sizeLabelSnapshot: variant.label,
        quantity: movement.quantity,
        unit: variant.unitDisplayLabel,
        amount: movement.totalAmount,
        dateKey: movement.dateKey,
        note: movement.note,
        createdAtMs: movement.createdAtMs,
        updatedAtMs: movement.updatedAtMs,
      );
    }

    await LocalStore.writePartyEntry(resolvedEntry);
    _entries.add(resolvedEntry);
    notifyListeners();
    return resolvedEntry;
  }

  /// Creates or updates a [ReorderItem] in [LocalStore].
  Future<ReorderItem> saveReorderItem({
    String? reorderId,
    required String storeId,
    String? itemId,
    String? variantId,
    required String title,
    String sizeLabel = '',
    double neededQty = 1.0,
    String unit = 'pcs',
    double estimatedCost = 0.0,
    String preferredSupplier = '',
    bool isAutoLowStock = false,
    bool isDone = false,
  }) async {
    final cleanTitle = title.trim();
    if (cleanTitle.isEmpty) {
      throw ArgumentError('Reorder title cannot be empty.');
    }
    if (!neededQty.isFinite || neededQty < 0) {
      throw ArgumentError('Needed quantity cannot be negative.');
    }
    if (!estimatedCost.isFinite || estimatedCost < 0) {
      throw ArgumentError('Estimated cost cannot be negative.');
    }

    final nowMs = DateTime.now().millisecondsSinceEpoch;
    final existing = reorderId == null ? null : reorderItemById(reorderId);
    final reorderItem = ReorderItem(
      reorderId: existing?.reorderId ?? reorderId ?? _uuid.v4(),
      storeId: storeId.trim(),
      itemId: itemId,
      variantId: variantId,
      title: cleanTitle,
      sizeLabel: sizeLabel.trim(),
      neededQty: neededQty,
      unit: unit.trim().isEmpty ? 'pcs' : unit.trim(),
      estimatedCost: estimatedCost,
      preferredSupplier: preferredSupplier.trim(),
      isAutoLowStock: isAutoLowStock,
      isDone: isDone,
      createdAtMs: existing?.createdAtMs ?? nowMs,
      updatedAtMs: nowMs,
    );

    await LocalStore.writeReorderItem(reorderItem);
    _upsertReorderItem(reorderItem);
    notifyListeners();
    return reorderItem;
  }

  /// Toggles or sets completion state on a [ReorderItem].
  Future<ReorderItem?> toggleReorderDone(
    String reorderId, {
    bool? isDone,
  }) async {
    final existing = reorderItemById(reorderId);
    if (existing == null) return null;

    final updated = existing.copyWith(
      isDone: isDone ?? !existing.isDone,
      updatedAtMs: DateTime.now().millisecondsSinceEpoch,
    );
    await LocalStore.writeReorderItem(updated);
    _upsertReorderItem(updated);
    notifyListeners();
    return updated;
  }

  /// Deletes a [ReorderItem] and records its tombstone on its [GodownStore].
  Future<void> deleteReorderItem(String reorderId) async {
    final existing = reorderItemById(reorderId);
    if (existing == null) return;

    await LocalStore.deleteReorderItem(reorderId);
    _reorderItems.removeWhere((item) => item.reorderId == reorderId);

    await _appendStoreTombstones(
      storeId: existing.storeId,
      reorderIds: <String>[reorderId],
    );
    notifyListeners();
  }

  /// Removes all [ReorderItem]s linked to [itemId] or [variantIds] (used on item deletion).
  Future<List<String>> deleteReorderItemsForItem({
    required String itemId,
    Iterable<String> variantIds = const <String>[],
  }) async {
    final variantSet = variantIds.toSet();
    final removedIds = <String>[];
    for (final reorder in _reorderItems) {
      final matchesItem = reorder.itemId == itemId;
      final matchesVariant =
          reorder.variantId != null && variantSet.contains(reorder.variantId);
      if (matchesItem || matchesVariant) {
        removedIds.add(reorder.reorderId);
      }
    }
    if (removedIds.isEmpty) return const <String>[];

    for (final reorderId in removedIds) {
      await LocalStore.deleteReorderItem(reorderId);
    }
    final removedSet = removedIds.toSet();
    _reorderItems.removeWhere((item) => removedSet.contains(item.reorderId));
    notifyListeners();
    return List<String>.unmodifiable(removedIds);
  }

  /// Re-links [PartyEntry] and [ReorderItem] references from [fromVariantId] to [toVariantId]
  /// with refreshed `updatedAtMs`, persisting all updates to [LocalStore].
  Future<void> relinkVariantReferences({
    required String fromVariantId,
    required String toVariantId,
    String? storeId,
  }) async {
    final cleanFrom = fromVariantId.trim();
    final cleanTo = toVariantId.trim();
    if (cleanFrom.isEmpty || cleanTo.isEmpty || cleanFrom == cleanTo) {
      return;
    }

    final cleanStoreId = storeId?.trim();
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    final entriesChanged = await _relinkVariantInList<PartyEntry>(
      records: _entries,
      fromVariantId: cleanFrom,
      storeId: cleanStoreId,
      variantIdOf: (e) => e.variantId,
      storeIdOf: (e) => e.storeId,
      relink: (e) => e.copyWith(variantId: cleanTo, updatedAtMs: nowMs),
      writeFn: LocalStore.writePartyEntry,
    );
    final reordersChanged = await _relinkVariantInList<ReorderItem>(
      records: _reorderItems,
      fromVariantId: cleanFrom,
      storeId: cleanStoreId,
      variantIdOf: (r) => r.variantId,
      storeIdOf: (r) => r.storeId,
      relink: (r) => r.copyWith(variantId: cleanTo, updatedAtMs: nowMs),
      writeFn: LocalStore.writeReorderItem,
    );

    if (entriesChanged || reordersChanged) {
      notifyListeners();
    }
  }

  /// Re-links [PartyEntry] and [ReorderItem] references directly in [LocalStore]
  /// when no [KhataReorderController] instance is attached.
  static Future<void> relinkVariantReferencesInLocalStore({
    required String fromVariantId,
    required String toVariantId,
    String? storeId,
  }) async {
    final cleanFrom = fromVariantId.trim();
    final cleanTo = toVariantId.trim();
    if (cleanFrom.isEmpty || cleanTo.isEmpty || cleanFrom == cleanTo) {
      return;
    }

    final cleanStoreId = storeId?.trim();
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    await _relinkVariantInList<PartyEntry>(
      records: LocalStore.readPartyEntries(),
      fromVariantId: cleanFrom,
      storeId: cleanStoreId,
      variantIdOf: (e) => e.variantId,
      storeIdOf: (e) => e.storeId,
      relink: (e) => e.copyWith(variantId: cleanTo, updatedAtMs: nowMs),
      writeFn: LocalStore.writePartyEntry,
    );
    await _relinkVariantInList<ReorderItem>(
      records: LocalStore.readReorderItems(),
      fromVariantId: cleanFrom,
      storeId: cleanStoreId,
      variantIdOf: (r) => r.variantId,
      storeIdOf: (r) => r.storeId,
      relink: (r) => r.copyWith(variantId: cleanTo, updatedAtMs: nowMs),
      writeFn: LocalStore.writeReorderItem,
    );
  }

  static Future<bool> _relinkVariantInList<T>({
    required List<T> records,
    required String fromVariantId,
    required String? storeId,
    required String? Function(T) variantIdOf,
    required String Function(T) storeIdOf,
    required T Function(T) relink,
    required Future<void> Function(T) writeFn,
  }) async {
    var changed = false;
    for (var i = 0; i < records.length; i++) {
      final record = records[i];
      if (variantIdOf(record) != fromVariantId) continue;
      if (storeId != null &&
          storeId.isNotEmpty &&
          storeIdOf(record) != storeId) {
        continue;
      }
      final updated = relink(record);
      await writeFn(updated);
      records[i] = updated;
      changed = true;
    }
    return changed;
  }

  Future<void> _appendStoreTombstones({
    required String storeId,
    List<String> partyIds = const <String>[],
    List<String> partyEntryIds = const <String>[],
    List<String> reorderIds = const <String>[],
  }) async {
    final stores = LocalStore.readStores();
    for (final store in stores) {
      if (store.storeId != storeId) continue;
      final updated = store.copyWith(
        updatedAtMs: DateTime.now().millisecondsSinceEpoch,
        deletedPartyIds: _mergeUnique(store.deletedPartyIds, partyIds),
        deletedPartyEntryIds: _mergeUnique(
          store.deletedPartyEntryIds,
          partyEntryIds,
        ),
        deletedReorderIds: _mergeUnique(store.deletedReorderIds, reorderIds),
      );
      await LocalStore.writeStore(updated);
      _onStoreTombstoneUpdated?.call();
      break;
    }
  }

  void _upsertParty(PartyProfile party) {
    final index = _parties.indexWhere((p) => p.partyId == party.partyId);
    if (index >= 0) {
      _parties[index] = party;
    } else {
      _parties.add(party);
    }
  }

  void _upsertReorderItem(ReorderItem item) {
    final index = _reorderItems.indexWhere(
      (r) => r.reorderId == item.reorderId,
    );
    if (index >= 0) {
      _reorderItems[index] = item;
    } else {
      _reorderItems.add(item);
    }
  }

  static bool _isAllScope(String storeId) {
    final trimmed = storeId.trim();
    return trimmed.isEmpty || trimmed == _allLocationsId;
  }

  static int _compareEntriesDesc(PartyEntry a, PartyEntry b) {
    final byTime = b.createdAtMs.compareTo(a.createdAtMs);
    return byTime != 0 ? byTime : b.entryId.compareTo(a.entryId);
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
