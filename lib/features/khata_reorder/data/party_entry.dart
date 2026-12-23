import '../../../core/utils/map_read.dart';

/// Ledger entry type for material and cash Khata tracking.
enum PartyEntryType {
  materialIssued,
  materialReturned,
  purchaseIn,
  cashPaid,
  cashReceived;

  /// Parses a [PartyEntryType] safely from a stored string or enum value.
  static PartyEntryType fromName(
    Object? raw, {
    PartyEntryType fallback = PartyEntryType.materialIssued,
  }) => MapRead.enumByName(PartyEntryType.values, raw, fallback);
}

/// Material or cash ledger entry associated with a [PartyProfile].
class PartyEntry {
  final String entryId;
  final String storeId;
  final String partyId;
  final String? movementId;
  final String? itemId;
  final String? variantId;
  final PartyEntryType entryType;
  final String itemSummary;
  final String sizeLabelSnapshot;
  final double quantity;
  final String unit;
  final double amount;
  final String dateKey;
  final String note;
  final int createdAtMs;
  final int updatedAtMs;

  /// Creates an immutable [PartyEntry] record.
  const PartyEntry({
    required this.entryId,
    required this.storeId,
    required this.partyId,
    this.movementId,
    this.itemId,
    this.variantId,
    required this.entryType,
    this.itemSummary = '',
    this.sizeLabelSnapshot = '',
    this.quantity = 0.0,
    this.unit = '',
    this.amount = 0.0,
    required this.dateKey,
    this.note = '',
    this.createdAtMs = 0,
    this.updatedAtMs = 0,
  });

  /// Returns a copy of this entry with the given fields replaced.
  PartyEntry copyWith({
    String? entryId,
    String? storeId,
    String? partyId,
    String? movementId,
    String? itemId,
    String? variantId,
    PartyEntryType? entryType,
    String? itemSummary,
    String? sizeLabelSnapshot,
    double? quantity,
    String? unit,
    double? amount,
    String? dateKey,
    String? note,
    int? createdAtMs,
    int? updatedAtMs,
  }) {
    return PartyEntry(
      entryId: entryId ?? this.entryId,
      storeId: storeId ?? this.storeId,
      partyId: partyId ?? this.partyId,
      movementId: movementId ?? this.movementId,
      itemId: itemId ?? this.itemId,
      variantId: variantId ?? this.variantId,
      entryType: entryType ?? this.entryType,
      itemSummary: itemSummary ?? this.itemSummary,
      sizeLabelSnapshot: sizeLabelSnapshot ?? this.sizeLabelSnapshot,
      quantity: quantity ?? this.quantity,
      unit: unit ?? this.unit,
      amount: amount ?? this.amount,
      dateKey: dateKey ?? this.dateKey,
      note: note ?? this.note,
      createdAtMs: createdAtMs ?? this.createdAtMs,
      updatedAtMs: updatedAtMs ?? this.updatedAtMs,
    );
  }

  /// Serializes this entry to a Hive/JSON-compatible map.
  Map<String, dynamic> toMap() => <String, dynamic>{
    'entryId': entryId,
    'storeId': storeId,
    'partyId': partyId,
    'movementId': movementId,
    'itemId': itemId,
    'variantId': variantId,
    'entryType': entryType.name,
    'itemSummary': itemSummary,
    'sizeLabelSnapshot': sizeLabelSnapshot,
    'quantity': quantity,
    'unit': unit,
    'amount': amount,
    'dateKey': dateKey,
    'note': note,
    'createdAtMs': createdAtMs,
    'updatedAtMs': updatedAtMs,
  };

  /// Reconstructs a [PartyEntry] defensively from a persisted map.
  static PartyEntry fromMap(Map<dynamic, dynamic> map) {
    return PartyEntry(
      entryId: MapRead.str(map, 'entryId'),
      storeId: MapRead.str(map, 'storeId'),
      partyId: MapRead.str(map, 'partyId'),
      movementId: MapRead.nullableStr(map, 'movementId'),
      itemId: MapRead.nullableStr(map, 'itemId'),
      variantId: MapRead.nullableStr(map, 'variantId'),
      entryType: PartyEntryType.fromName(map['entryType']),
      itemSummary: MapRead.str(map, 'itemSummary'),
      sizeLabelSnapshot: MapRead.str(map, 'sizeLabelSnapshot'),
      quantity: MapRead.dbl(map, 'quantity'),
      unit: MapRead.str(map, 'unit'),
      amount: MapRead.dbl(map, 'amount'),
      dateKey: MapRead.str(map, 'dateKey'),
      note: MapRead.str(map, 'note'),
      createdAtMs: MapRead.integer(map, 'createdAtMs'),
      updatedAtMs: MapRead.integer(map, 'updatedAtMs'),
    );
  }
}
