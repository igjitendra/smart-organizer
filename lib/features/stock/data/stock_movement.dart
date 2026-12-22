import '../../../core/utils/map_read.dart';

/// Audit movement classification for [StockMovement].
enum MovementType {
  opening,
  inPurchase,
  outIssue,
  returnIn,
  transferOut,
  transferIn,
  adjustment;

  /// Parses a [MovementType] safely from a stored string or enum value.
  static MovementType fromName(
    Object? raw, {
    MovementType fallback = MovementType.adjustment,
  }) => MapRead.enumByName(MovementType.values, raw, fallback);
}

/// Append-only audit log entry recording every stock quantity change.
class StockMovement {
  final String movementId;
  final String storeId;
  final String itemId;
  final String variantId;
  final MovementType type;
  final double quantity;
  final double signedDelta;
  final double balanceBefore;
  final double balanceAfter;
  final String fromBinId;
  final String toBinId;
  final String? toStoreId;
  final String? toVariantId;
  final String? transferGroupId;
  final String? partyId;
  final String partyNameSnapshot;
  final String referenceNo;
  final double ratePerUnit;
  final double totalAmount;
  final String note;
  final List<String> photoPaths;
  final String dateKey;
  final int createdAtMs;
  final int updatedAtMs;

  /// Creates an immutable [StockMovement] record.
  const StockMovement({
    required this.movementId,
    required this.storeId,
    required this.itemId,
    required this.variantId,
    required this.type,
    required this.quantity,
    required this.signedDelta,
    this.balanceBefore = 0.0,
    this.balanceAfter = 0.0,
    this.fromBinId = '',
    this.toBinId = '',
    this.toStoreId,
    this.toVariantId,
    this.transferGroupId,
    this.partyId,
    this.partyNameSnapshot = '',
    this.referenceNo = '',
    this.ratePerUnit = 0.0,
    this.totalAmount = 0.0,
    this.note = '',
    this.photoPaths = const <String>[],
    required this.dateKey,
    this.createdAtMs = 0,
    this.updatedAtMs = 0,
  });

  /// Returns a copy of this movement with the given fields replaced.
  StockMovement copyWith({
    String? movementId,
    String? storeId,
    String? itemId,
    String? variantId,
    MovementType? type,
    double? quantity,
    double? signedDelta,
    double? balanceBefore,
    double? balanceAfter,
    String? fromBinId,
    String? toBinId,
    String? toStoreId,
    String? toVariantId,
    String? transferGroupId,
    String? partyId,
    String? partyNameSnapshot,
    String? referenceNo,
    double? ratePerUnit,
    double? totalAmount,
    String? note,
    List<String>? photoPaths,
    String? dateKey,
    int? createdAtMs,
    int? updatedAtMs,
  }) {
    return StockMovement(
      movementId: movementId ?? this.movementId,
      storeId: storeId ?? this.storeId,
      itemId: itemId ?? this.itemId,
      variantId: variantId ?? this.variantId,
      type: type ?? this.type,
      quantity: quantity ?? this.quantity,
      signedDelta: signedDelta ?? this.signedDelta,
      balanceBefore: balanceBefore ?? this.balanceBefore,
      balanceAfter: balanceAfter ?? this.balanceAfter,
      fromBinId: fromBinId ?? this.fromBinId,
      toBinId: toBinId ?? this.toBinId,
      toStoreId: toStoreId ?? this.toStoreId,
      toVariantId: toVariantId ?? this.toVariantId,
      transferGroupId: transferGroupId ?? this.transferGroupId,
      partyId: partyId ?? this.partyId,
      partyNameSnapshot: partyNameSnapshot ?? this.partyNameSnapshot,
      referenceNo: referenceNo ?? this.referenceNo,
      ratePerUnit: ratePerUnit ?? this.ratePerUnit,
      totalAmount: totalAmount ?? this.totalAmount,
      note: note ?? this.note,
      photoPaths: photoPaths ?? this.photoPaths,
      dateKey: dateKey ?? this.dateKey,
      createdAtMs: createdAtMs ?? this.createdAtMs,
      updatedAtMs: updatedAtMs ?? this.updatedAtMs,
    );
  }

  /// Serializes this movement to a Hive/JSON-compatible map.
  Map<String, dynamic> toMap() => <String, dynamic>{
    'movementId': movementId,
    'storeId': storeId,
    'itemId': itemId,
    'variantId': variantId,
    'type': type.name,
    'quantity': quantity,
    'signedDelta': signedDelta,
    'balanceBefore': balanceBefore,
    'balanceAfter': balanceAfter,
    'fromBinId': fromBinId,
    'toBinId': toBinId,
    'toStoreId': toStoreId,
    'toVariantId': toVariantId,
    'transferGroupId': transferGroupId,
    'partyId': partyId,
    'partyNameSnapshot': partyNameSnapshot,
    'referenceNo': referenceNo,
    'ratePerUnit': ratePerUnit,
    'totalAmount': totalAmount,
    'note': note,
    'photoPaths': photoPaths,
    'dateKey': dateKey,
    'createdAtMs': createdAtMs,
    'updatedAtMs': updatedAtMs,
  };

  /// Reconstructs a [StockMovement] defensively from a persisted map.
  static StockMovement fromMap(Map<dynamic, dynamic> map) {
    return StockMovement(
      movementId: MapRead.str(map, 'movementId'),
      storeId: MapRead.str(map, 'storeId'),
      itemId: MapRead.str(map, 'itemId'),
      variantId: MapRead.str(map, 'variantId'),
      type: MovementType.fromName(map['type']),
      quantity: MapRead.dbl(map, 'quantity'),
      signedDelta: MapRead.dbl(map, 'signedDelta'),
      balanceBefore: MapRead.dbl(map, 'balanceBefore'),
      balanceAfter: MapRead.dbl(map, 'balanceAfter'),
      fromBinId: MapRead.str(map, 'fromBinId'),
      toBinId: MapRead.str(map, 'toBinId'),
      toStoreId: MapRead.nullableStr(map, 'toStoreId'),
      toVariantId: MapRead.nullableStr(map, 'toVariantId'),
      transferGroupId: MapRead.nullableStr(map, 'transferGroupId'),
      partyId: MapRead.nullableStr(map, 'partyId'),
      partyNameSnapshot: MapRead.str(map, 'partyNameSnapshot'),
      referenceNo: MapRead.str(map, 'referenceNo'),
      ratePerUnit: MapRead.dbl(map, 'ratePerUnit'),
      totalAmount: MapRead.dbl(map, 'totalAmount'),
      note: MapRead.str(map, 'note'),
      photoPaths: MapRead.strList(map, 'photoPaths'),
      dateKey: MapRead.str(map, 'dateKey'),
      createdAtMs: MapRead.integer(map, 'createdAtMs'),
      updatedAtMs: MapRead.integer(map, 'updatedAtMs'),
    );
  }
}
