import '../../../core/utils/map_read.dart';

/// Role classification for a Khata contact.
enum PartyRole {
  worker,
  contractor,
  supplier,
  customer;

  /// Parses a [PartyRole] safely from a stored string or enum value.
  static PartyRole fromName(
    Object? raw, {
    PartyRole fallback = PartyRole.worker,
  }) => MapRead.enumByName(PartyRole.values, raw, fallback);
}

/// Worker, contractor, supplier, or customer linked to a [GodownStore] Khata.
class PartyProfile {
  final String partyId;
  final String storeId;
  final String name;
  final String phone;
  final PartyRole role;
  final String siteOrDept;
  final String note;
  final int createdAtMs;
  final int updatedAtMs;

  /// Creates an immutable [PartyProfile] record.
  const PartyProfile({
    required this.partyId,
    required this.storeId,
    required this.name,
    this.phone = '',
    this.role = PartyRole.worker,
    this.siteOrDept = '',
    this.note = '',
    this.createdAtMs = 0,
    this.updatedAtMs = 0,
  });

  /// Returns a copy of this profile with the given fields replaced.
  PartyProfile copyWith({
    String? partyId,
    String? storeId,
    String? name,
    String? phone,
    PartyRole? role,
    String? siteOrDept,
    String? note,
    int? createdAtMs,
    int? updatedAtMs,
  }) {
    return PartyProfile(
      partyId: partyId ?? this.partyId,
      storeId: storeId ?? this.storeId,
      name: name ?? this.name,
      phone: phone ?? this.phone,
      role: role ?? this.role,
      siteOrDept: siteOrDept ?? this.siteOrDept,
      note: note ?? this.note,
      createdAtMs: createdAtMs ?? this.createdAtMs,
      updatedAtMs: updatedAtMs ?? this.updatedAtMs,
    );
  }

  /// Serializes this profile to a Hive/JSON-compatible map.
  Map<String, dynamic> toMap() => <String, dynamic>{
    'partyId': partyId,
    'storeId': storeId,
    'name': name,
    'phone': phone,
    'role': role.name,
    'siteOrDept': siteOrDept,
    'note': note,
    'createdAtMs': createdAtMs,
    'updatedAtMs': updatedAtMs,
  };

  /// Reconstructs a [PartyProfile] defensively from a persisted map.
  static PartyProfile fromMap(Map<dynamic, dynamic> map) {
    return PartyProfile(
      partyId: MapRead.str(map, 'partyId'),
      storeId: MapRead.str(map, 'storeId'),
      name: MapRead.str(map, 'name'),
      phone: MapRead.str(map, 'phone'),
      role: PartyRole.fromName(map['role']),
      siteOrDept: MapRead.str(map, 'siteOrDept'),
      note: MapRead.str(map, 'note'),
      createdAtMs: MapRead.integer(map, 'createdAtMs'),
      updatedAtMs: MapRead.integer(map, 'updatedAtMs'),
    );
  }
}
