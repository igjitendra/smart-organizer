import '../../../core/utils/map_read.dart';

/// Specific shelf, box, or slot inside a [StorageRack].
class StorageBin {
  static const String _qrPrefix = 'so://bin/';

  final String binId;
  final String storeId;
  final String rackId;
  final String shelfLabel;
  final String binCode;
  final String capacityNote;
  final List<String> photoPaths;
  final int createdAtMs;
  final int updatedAtMs;

  /// Creates an immutable [StorageBin] record.
  const StorageBin({
    required this.binId,
    required this.storeId,
    required this.rackId,
    required this.shelfLabel,
    this.binCode = '',
    this.capacityNote = '',
    this.photoPaths = const <String>[],
    this.createdAtMs = 0,
    this.updatedAtMs = 0,
  });

  /// Deterministic QR payload for printing stickers and instant scanning.
  String get qrPayload => '$_qrPrefix$storeId/$binId';

  /// Parses `so://bin/<storeId>/<binId>` payloads, returning `null` if invalid.
  static ({String storeId, String binId})? tryParseBinQr(String raw) {
    final trimmed = raw.trim();
    if (!trimmed.startsWith(_qrPrefix)) return null;
    final body = trimmed.substring(_qrPrefix.length);
    final parts = body.split('/');
    if (parts.length != 2) return null;
    final storeId = parts[0].trim();
    final binId = parts[1].trim();
    if (storeId.isEmpty || binId.isEmpty) return null;
    return (storeId: storeId, binId: binId);
  }

  /// Returns a copy of this bin with the given fields replaced.
  StorageBin copyWith({
    String? binId,
    String? storeId,
    String? rackId,
    String? shelfLabel,
    String? binCode,
    String? capacityNote,
    List<String>? photoPaths,
    int? createdAtMs,
    int? updatedAtMs,
  }) {
    return StorageBin(
      binId: binId ?? this.binId,
      storeId: storeId ?? this.storeId,
      rackId: rackId ?? this.rackId,
      shelfLabel: shelfLabel ?? this.shelfLabel,
      binCode: binCode ?? this.binCode,
      capacityNote: capacityNote ?? this.capacityNote,
      photoPaths: photoPaths ?? this.photoPaths,
      createdAtMs: createdAtMs ?? this.createdAtMs,
      updatedAtMs: updatedAtMs ?? this.updatedAtMs,
    );
  }

  /// Serializes this bin to a Hive/JSON-compatible map.
  Map<String, dynamic> toMap() => <String, dynamic>{
    'binId': binId,
    'storeId': storeId,
    'rackId': rackId,
    'shelfLabel': shelfLabel,
    'binCode': binCode,
    'capacityNote': capacityNote,
    'photoPaths': photoPaths,
    'createdAtMs': createdAtMs,
    'updatedAtMs': updatedAtMs,
  };

  /// Reconstructs a [StorageBin] defensively from a persisted map.
  static StorageBin fromMap(Map<dynamic, dynamic> map) {
    return StorageBin(
      binId: MapRead.str(map, 'binId'),
      storeId: MapRead.str(map, 'storeId'),
      rackId: MapRead.str(map, 'rackId'),
      shelfLabel: MapRead.str(map, 'shelfLabel'),
      binCode: MapRead.str(map, 'binCode'),
      capacityNote: MapRead.str(map, 'capacityNote'),
      photoPaths: MapRead.strList(map, 'photoPaths'),
      createdAtMs: MapRead.integer(map, 'createdAtMs'),
      updatedAtMs: MapRead.integer(map, 'updatedAtMs'),
    );
  }
}
