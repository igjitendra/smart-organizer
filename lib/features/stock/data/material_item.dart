import '../../../core/utils/map_read.dart';

/// Master material or product item scoped to a [GodownStore].
class MaterialItem {
  final String itemId;
  final String storeId;
  final String name;
  final String skuOrCode;
  final String categoryId;
  final String brandOrGrade;
  final String description;
  final List<String> tags;
  final List<String> photoPaths;
  final int createdAtMs;
  final int updatedAtMs;

  /// Creates an immutable [MaterialItem] record.
  const MaterialItem({
    required this.itemId,
    required this.storeId,
    required this.name,
    this.skuOrCode = '',
    this.categoryId = 'general',
    this.brandOrGrade = '',
    this.description = '',
    this.tags = const <String>[],
    this.photoPaths = const <String>[],
    this.createdAtMs = 0,
    this.updatedAtMs = 0,
  });

  /// Returns a copy of this item with the given fields replaced.
  MaterialItem copyWith({
    String? itemId,
    String? storeId,
    String? name,
    String? skuOrCode,
    String? categoryId,
    String? brandOrGrade,
    String? description,
    List<String>? tags,
    List<String>? photoPaths,
    int? createdAtMs,
    int? updatedAtMs,
  }) {
    return MaterialItem(
      itemId: itemId ?? this.itemId,
      storeId: storeId ?? this.storeId,
      name: name ?? this.name,
      skuOrCode: skuOrCode ?? this.skuOrCode,
      categoryId: categoryId ?? this.categoryId,
      brandOrGrade: brandOrGrade ?? this.brandOrGrade,
      description: description ?? this.description,
      tags: tags ?? this.tags,
      photoPaths: photoPaths ?? this.photoPaths,
      createdAtMs: createdAtMs ?? this.createdAtMs,
      updatedAtMs: updatedAtMs ?? this.updatedAtMs,
    );
  }

  /// Serializes this item to a Hive/JSON-compatible map.
  Map<String, dynamic> toMap() => <String, dynamic>{
    'itemId': itemId,
    'storeId': storeId,
    'name': name,
    'skuOrCode': skuOrCode,
    'categoryId': categoryId,
    'brandOrGrade': brandOrGrade,
    'description': description,
    'tags': tags,
    'photoPaths': photoPaths,
    'createdAtMs': createdAtMs,
    'updatedAtMs': updatedAtMs,
  };

  /// Reconstructs a [MaterialItem] defensively from a persisted map.
  static MaterialItem fromMap(Map<dynamic, dynamic> map) {
    return MaterialItem(
      itemId: MapRead.str(map, 'itemId'),
      storeId: MapRead.str(map, 'storeId'),
      name: MapRead.str(map, 'name'),
      skuOrCode: MapRead.str(map, 'skuOrCode'),
      categoryId: MapRead.str(map, 'categoryId', 'general'),
      brandOrGrade: MapRead.str(map, 'brandOrGrade'),
      description: MapRead.str(map, 'description'),
      tags: MapRead.strList(map, 'tags'),
      photoPaths: MapRead.strList(map, 'photoPaths'),
      createdAtMs: MapRead.integer(map, 'createdAtMs'),
      updatedAtMs: MapRead.integer(map, 'updatedAtMs'),
    );
  }
}
