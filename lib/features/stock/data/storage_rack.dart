import '../../../core/utils/map_read.dart';

/// Physical rack or section inside a [GodownStore].
class StorageRack {
  final String rackId;
  final String storeId;
  final String name;
  final String code;
  final String zoneLabel;
  final int sortOrder;
  final List<String> photoPaths;
  final int createdAtMs;
  final int updatedAtMs;

  /// Creates an immutable [StorageRack] record.
  const StorageRack({
    required this.rackId,
    required this.storeId,
    required this.name,
    this.code = '',
    this.zoneLabel = '',
    this.sortOrder = 0,
    this.photoPaths = const <String>[],
    this.createdAtMs = 0,
    this.updatedAtMs = 0,
  });

  /// Returns a copy of this rack with the given fields replaced.
  StorageRack copyWith({
    String? rackId,
    String? storeId,
    String? name,
    String? code,
    String? zoneLabel,
    int? sortOrder,
    List<String>? photoPaths,
    int? createdAtMs,
    int? updatedAtMs,
  }) {
    return StorageRack(
      rackId: rackId ?? this.rackId,
      storeId: storeId ?? this.storeId,
      name: name ?? this.name,
      code: code ?? this.code,
      zoneLabel: zoneLabel ?? this.zoneLabel,
      sortOrder: sortOrder ?? this.sortOrder,
      photoPaths: photoPaths ?? this.photoPaths,
      createdAtMs: createdAtMs ?? this.createdAtMs,
      updatedAtMs: updatedAtMs ?? this.updatedAtMs,
    );
  }

  /// Serializes this rack to a Hive/JSON-compatible map.
  Map<String, dynamic> toMap() => <String, dynamic>{
    'rackId': rackId,
    'storeId': storeId,
    'name': name,
    'code': code,
    'zoneLabel': zoneLabel,
    'sortOrder': sortOrder,
    'photoPaths': photoPaths,
    'createdAtMs': createdAtMs,
    'updatedAtMs': updatedAtMs,
  };

  /// Reconstructs a [StorageRack] defensively from a persisted map.
  static StorageRack fromMap(Map<dynamic, dynamic> map) {
    return StorageRack(
      rackId: MapRead.str(map, 'rackId'),
      storeId: MapRead.str(map, 'storeId'),
      name: MapRead.str(map, 'name'),
      code: MapRead.str(map, 'code'),
      zoneLabel: MapRead.str(map, 'zoneLabel'),
      sortOrder: MapRead.integer(map, 'sortOrder'),
      photoPaths: MapRead.strList(map, 'photoPaths'),
      createdAtMs: MapRead.integer(map, 'createdAtMs'),
      updatedAtMs: MapRead.integer(map, 'updatedAtMs'),
    );
  }
}
