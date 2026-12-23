import '../../../core/utils/map_read.dart';

/// Manual or low-stock-triggered shopping/reorder checklist entry.
class ReorderItem {
  final String reorderId;
  final String storeId;
  final String? itemId;
  final String? variantId;
  final String title;
  final String sizeLabel;
  final double neededQty;
  final String unit;
  final double estimatedCost;
  final String preferredSupplier;
  final bool isAutoLowStock;
  final bool isDone;
  final int createdAtMs;
  final int updatedAtMs;

  /// Creates an immutable [ReorderItem] record.
  const ReorderItem({
    required this.reorderId,
    required this.storeId,
    this.itemId,
    this.variantId,
    required this.title,
    this.sizeLabel = '',
    this.neededQty = 0.0,
    this.unit = 'pcs',
    this.estimatedCost = 0.0,
    this.preferredSupplier = '',
    this.isAutoLowStock = false,
    this.isDone = false,
    this.createdAtMs = 0,
    this.updatedAtMs = 0,
  });

  /// Returns a copy of this reorder item with the given fields replaced.
  ReorderItem copyWith({
    String? reorderId,
    String? storeId,
    String? itemId,
    String? variantId,
    String? title,
    String? sizeLabel,
    double? neededQty,
    String? unit,
    double? estimatedCost,
    String? preferredSupplier,
    bool? isAutoLowStock,
    bool? isDone,
    int? createdAtMs,
    int? updatedAtMs,
  }) {
    return ReorderItem(
      reorderId: reorderId ?? this.reorderId,
      storeId: storeId ?? this.storeId,
      itemId: itemId ?? this.itemId,
      variantId: variantId ?? this.variantId,
      title: title ?? this.title,
      sizeLabel: sizeLabel ?? this.sizeLabel,
      neededQty: neededQty ?? this.neededQty,
      unit: unit ?? this.unit,
      estimatedCost: estimatedCost ?? this.estimatedCost,
      preferredSupplier: preferredSupplier ?? this.preferredSupplier,
      isAutoLowStock: isAutoLowStock ?? this.isAutoLowStock,
      isDone: isDone ?? this.isDone,
      createdAtMs: createdAtMs ?? this.createdAtMs,
      updatedAtMs: updatedAtMs ?? this.updatedAtMs,
    );
  }

  /// Serializes this reorder item to a Hive/JSON-compatible map.
  Map<String, dynamic> toMap() => <String, dynamic>{
    'reorderId': reorderId,
    'storeId': storeId,
    'itemId': itemId,
    'variantId': variantId,
    'title': title,
    'sizeLabel': sizeLabel,
    'neededQty': neededQty,
    'unit': unit,
    'estimatedCost': estimatedCost,
    'preferredSupplier': preferredSupplier,
    'isAutoLowStock': isAutoLowStock,
    'isDone': isDone,
    'createdAtMs': createdAtMs,
    'updatedAtMs': updatedAtMs,
  };

  /// Reconstructs a [ReorderItem] defensively from a persisted map.
  static ReorderItem fromMap(Map<dynamic, dynamic> map) {
    return ReorderItem(
      reorderId: MapRead.str(map, 'reorderId'),
      storeId: MapRead.str(map, 'storeId'),
      itemId: MapRead.nullableStr(map, 'itemId'),
      variantId: MapRead.nullableStr(map, 'variantId'),
      title: MapRead.str(map, 'title'),
      sizeLabel: MapRead.str(map, 'sizeLabel'),
      neededQty: MapRead.dbl(map, 'neededQty'),
      unit: MapRead.str(map, 'unit', 'pcs'),
      estimatedCost: MapRead.dbl(map, 'estimatedCost'),
      preferredSupplier: MapRead.str(map, 'preferredSupplier'),
      isAutoLowStock: MapRead.flag(map, 'isAutoLowStock'),
      isDone: MapRead.flag(map, 'isDone'),
      createdAtMs: MapRead.integer(map, 'createdAtMs'),
      updatedAtMs: MapRead.integer(map, 'updatedAtMs'),
    );
  }
}
