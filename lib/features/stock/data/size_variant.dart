import '../../../core/utils/formatters.dart';
import '../../../core/utils/map_read.dart';
import 'stock_unit.dart';

/// Lifecycle stage of a [SizeVariant] for workshop raw-plate and offcut tracking.
enum MaterialStage {
  fullRaw,
  offcut,
  inProcess,
  finished;

  /// Parses a [MaterialStage] safely from a stored string or enum value.
  static MaterialStage fromName(
    Object? raw, {
    MaterialStage fallback = MaterialStage.fullRaw,
  }) => MapRead.enumByName(MaterialStage.values, raw, fallback);
}

/// Specific size/spec of a [MaterialItem] placed inside a [StorageBin] (or unassigned).
class SizeVariant {
  final String variantId;
  final String itemId;
  final String storeId;
  final String binId;
  final String label;
  final double? length;
  final double? width;
  final double? thickness;
  final double? diameter;
  final DimensionUnit dimensionUnit;
  final double quantity;
  final StockUnit unit;
  final String customUnitLabel;
  final double minStockAlert;
  final double unitRate;
  final String barcodeOrQr;
  final List<String> photoPaths;
  final MaterialStage stage;
  final String drawingRef;
  final String sourceVariantId;
  final int createdAtMs;
  final int updatedAtMs;

  /// Creates an immutable [SizeVariant] record.
  const SizeVariant({
    required this.variantId,
    required this.itemId,
    required this.storeId,
    this.binId = '',
    required this.label,
    this.length,
    this.width,
    this.thickness,
    this.diameter,
    this.dimensionUnit = DimensionUnit.inch,
    this.quantity = 0.0,
    this.unit = StockUnit.pcs,
    this.customUnitLabel = '',
    this.minStockAlert = 0.0,
    this.unitRate = 0.0,
    this.barcodeOrQr = '',
    this.photoPaths = const <String>[],
    this.stage = MaterialStage.fullRaw,
    this.drawingRef = '',
    this.sourceVariantId = '',
    this.createdAtMs = 0,
    this.updatedAtMs = 0,
  });

  /// Returns `true` when quantity is effectively zero or depleted.
  bool get isOutOfStock => quantity <= 0.0001;

  /// Returns `true` when low-stock alerts are enabled and quantity is at/below threshold.
  bool get isLowStock => minStockAlert > 0 && quantity <= minStockAlert;

  /// Display label for the variant's quantity unit.
  String get unitDisplayLabel => unit.displayLabel(customUnitLabel);

  /// Formatted physical dimensions string (empty if no positive dimensions are set).
  String get formattedDimensions => AppFormatters.formatDimensions(
    length: length,
    width: width,
    thickness: thickness,
    diameter: diameter,
    dimUnit: dimensionUnit.name,
  );

  /// Normalized specification key used to match identical variants across bins/godowns.
  String get specSignature {
    final normLabel = label.trim().toLowerCase().replaceAll(
      RegExp(r'\s+'),
      ' ',
    );
    final normCustom = unit == StockUnit.custom
        ? customUnitLabel.trim().toLowerCase()
        : '';
    final stageSuffix = stage == MaterialStage.fullRaw ? '' : '|${stage.name}';
    return '$normLabel|${_fmtDim(length)}|${_fmtDim(width)}|'
        '${_fmtDim(thickness)}|${_fmtDim(diameter)}|'
        '${dimensionUnit.name}|${unit.name}|$normCustom$stageSuffix';
  }

  static String _fmtDim(double? value) {
    if (value == null || !value.isFinite || value <= 0) return '';
    return value.toStringAsFixed(4);
  }

  /// Returns a copy of this variant with the given fields replaced.
  SizeVariant copyWith({
    String? variantId,
    String? itemId,
    String? storeId,
    String? binId,
    String? label,
    double? length,
    bool clearLength = false,
    double? width,
    bool clearWidth = false,
    double? thickness,
    bool clearThickness = false,
    double? diameter,
    bool clearDiameter = false,
    DimensionUnit? dimensionUnit,
    double? quantity,
    StockUnit? unit,
    String? customUnitLabel,
    double? minStockAlert,
    double? unitRate,
    String? barcodeOrQr,
    List<String>? photoPaths,
    MaterialStage? stage,
    String? drawingRef,
    String? sourceVariantId,
    int? createdAtMs,
    int? updatedAtMs,
  }) {
    return SizeVariant(
      variantId: variantId ?? this.variantId,
      itemId: itemId ?? this.itemId,
      storeId: storeId ?? this.storeId,
      binId: binId ?? this.binId,
      label: label ?? this.label,
      length: clearLength ? null : (length ?? this.length),
      width: clearWidth ? null : (width ?? this.width),
      thickness: clearThickness ? null : (thickness ?? this.thickness),
      diameter: clearDiameter ? null : (diameter ?? this.diameter),
      dimensionUnit: dimensionUnit ?? this.dimensionUnit,
      quantity: quantity ?? this.quantity,
      unit: unit ?? this.unit,
      customUnitLabel: customUnitLabel ?? this.customUnitLabel,
      minStockAlert: minStockAlert ?? this.minStockAlert,
      unitRate: unitRate ?? this.unitRate,
      barcodeOrQr: barcodeOrQr ?? this.barcodeOrQr,
      photoPaths: photoPaths ?? this.photoPaths,
      stage: stage ?? this.stage,
      drawingRef: drawingRef ?? this.drawingRef,
      sourceVariantId: sourceVariantId ?? this.sourceVariantId,
      createdAtMs: createdAtMs ?? this.createdAtMs,
      updatedAtMs: updatedAtMs ?? this.updatedAtMs,
    );
  }

  /// Serializes this variant to a Hive/JSON-compatible map.
  Map<String, dynamic> toMap() => <String, dynamic>{
    'variantId': variantId,
    'itemId': itemId,
    'storeId': storeId,
    'binId': binId,
    'label': label,
    'length': length,
    'width': width,
    'thickness': thickness,
    'diameter': diameter,
    'dimensionUnit': dimensionUnit.name,
    'quantity': quantity,
    'unit': unit.name,
    'customUnitLabel': customUnitLabel,
    'minStockAlert': minStockAlert,
    'unitRate': unitRate,
    'barcodeOrQr': barcodeOrQr,
    'photoPaths': photoPaths,
    'stage': stage.name,
    'drawingRef': drawingRef,
    'sourceVariantId': sourceVariantId,
    'createdAtMs': createdAtMs,
    'updatedAtMs': updatedAtMs,
  };

  /// Reconstructs a [SizeVariant] defensively from a persisted map.
  static SizeVariant fromMap(Map<dynamic, dynamic> map) {
    return SizeVariant(
      variantId: MapRead.str(map, 'variantId'),
      itemId: MapRead.str(map, 'itemId'),
      storeId: MapRead.str(map, 'storeId'),
      binId: MapRead.str(map, 'binId'),
      label: MapRead.str(map, 'label'),
      length: MapRead.nullableDbl(map, 'length'),
      width: MapRead.nullableDbl(map, 'width'),
      thickness: MapRead.nullableDbl(map, 'thickness'),
      diameter: MapRead.nullableDbl(map, 'diameter'),
      dimensionUnit: DimensionUnit.fromName(map['dimensionUnit']),
      quantity: MapRead.dbl(map, 'quantity'),
      unit: StockUnit.fromName(map['unit']),
      customUnitLabel: MapRead.str(map, 'customUnitLabel'),
      minStockAlert: MapRead.dbl(map, 'minStockAlert'),
      unitRate: MapRead.dbl(map, 'unitRate'),
      barcodeOrQr: MapRead.str(map, 'barcodeOrQr'),
      photoPaths: MapRead.strList(map, 'photoPaths'),
      stage: MaterialStage.fromName(map['stage']),
      drawingRef: MapRead.str(map, 'drawingRef'),
      sourceVariantId: MapRead.str(map, 'sourceVariantId'),
      createdAtMs: MapRead.integer(map, 'createdAtMs'),
      updatedAtMs: MapRead.integer(map, 'updatedAtMs'),
    );
  }
}
