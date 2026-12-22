import '../../../core/utils/map_read.dart';

/// Top-level storage location (Godown / Warehouse / Shop Counter) with sync tombstones.
class GodownStore {
  final String storeId;
  final String name;
  final String code;
  final String addressNote;
  final bool isArchived;
  final int createdAtMs;
  final int updatedAtMs;
  final List<String> deletedRackIds;
  final List<String> deletedBinIds;
  final List<String> deletedItemIds;
  final List<String> deletedVariantIds;
  final List<String> deletedPartyIds;
  final List<String> deletedPartyEntryIds;
  final List<String> deletedReorderIds;

  /// Creates an immutable [GodownStore] record.
  const GodownStore({
    required this.storeId,
    required this.name,
    this.code = '',
    this.addressNote = '',
    this.isArchived = false,
    this.createdAtMs = 0,
    this.updatedAtMs = 0,
    this.deletedRackIds = const <String>[],
    this.deletedBinIds = const <String>[],
    this.deletedItemIds = const <String>[],
    this.deletedVariantIds = const <String>[],
    this.deletedPartyIds = const <String>[],
    this.deletedPartyEntryIds = const <String>[],
    this.deletedReorderIds = const <String>[],
  });

  /// Returns a copy of this store with the given fields replaced.
  GodownStore copyWith({
    String? storeId,
    String? name,
    String? code,
    String? addressNote,
    bool? isArchived,
    int? createdAtMs,
    int? updatedAtMs,
    List<String>? deletedRackIds,
    List<String>? deletedBinIds,
    List<String>? deletedItemIds,
    List<String>? deletedVariantIds,
    List<String>? deletedPartyIds,
    List<String>? deletedPartyEntryIds,
    List<String>? deletedReorderIds,
  }) {
    return GodownStore(
      storeId: storeId ?? this.storeId,
      name: name ?? this.name,
      code: code ?? this.code,
      addressNote: addressNote ?? this.addressNote,
      isArchived: isArchived ?? this.isArchived,
      createdAtMs: createdAtMs ?? this.createdAtMs,
      updatedAtMs: updatedAtMs ?? this.updatedAtMs,
      deletedRackIds: deletedRackIds ?? this.deletedRackIds,
      deletedBinIds: deletedBinIds ?? this.deletedBinIds,
      deletedItemIds: deletedItemIds ?? this.deletedItemIds,
      deletedVariantIds: deletedVariantIds ?? this.deletedVariantIds,
      deletedPartyIds: deletedPartyIds ?? this.deletedPartyIds,
      deletedPartyEntryIds: deletedPartyEntryIds ?? this.deletedPartyEntryIds,
      deletedReorderIds: deletedReorderIds ?? this.deletedReorderIds,
    );
  }

  /// Serializes this store to a Hive/JSON-compatible map.
  Map<String, dynamic> toMap() => <String, dynamic>{
    'storeId': storeId,
    'name': name,
    'code': code,
    'addressNote': addressNote,
    'isArchived': isArchived,
    'createdAtMs': createdAtMs,
    'updatedAtMs': updatedAtMs,
    'deletedRackIds': deletedRackIds,
    'deletedBinIds': deletedBinIds,
    'deletedItemIds': deletedItemIds,
    'deletedVariantIds': deletedVariantIds,
    'deletedPartyIds': deletedPartyIds,
    'deletedPartyEntryIds': deletedPartyEntryIds,
    'deletedReorderIds': deletedReorderIds,
  };

  /// Reconstructs a [GodownStore] defensively from a persisted map.
  static GodownStore fromMap(Map<dynamic, dynamic> map) {
    return GodownStore(
      storeId: MapRead.str(map, 'storeId'),
      name: MapRead.str(map, 'name'),
      code: MapRead.str(map, 'code'),
      addressNote: MapRead.str(map, 'addressNote'),
      isArchived: MapRead.flag(map, 'isArchived'),
      createdAtMs: MapRead.integer(map, 'createdAtMs'),
      updatedAtMs: MapRead.integer(map, 'updatedAtMs'),
      deletedRackIds: MapRead.strList(map, 'deletedRackIds'),
      deletedBinIds: MapRead.strList(map, 'deletedBinIds'),
      deletedItemIds: MapRead.strList(map, 'deletedItemIds'),
      deletedVariantIds: MapRead.strList(map, 'deletedVariantIds'),
      deletedPartyIds: MapRead.strList(map, 'deletedPartyIds'),
      deletedPartyEntryIds: MapRead.strList(map, 'deletedPartyEntryIds'),
      deletedReorderIds: MapRead.strList(map, 'deletedReorderIds'),
    );
  }
}
