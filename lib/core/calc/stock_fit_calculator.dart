import '../../features/stock/data/material_item.dart';
import '../../features/stock/data/size_variant.dart';
import '../../features/stock/data/stock_unit.dart';
import '../../features/stock/data/storage_bin.dart';
import '../../features/stock/data/storage_rack.dart';

/// Pure-Dart helper for unit conversion, `L x W x T` cut-fit matching, offcut ranking,
/// and normalized multi-token workshop search.
abstract final class StockFitCalculator {
  static const double _dimEpsilon = 1e-4;
  static final RegExp _tokenSeparator = RegExp(
    r'[\s\u00D7,]+|(?<=\d)[xX](?=\d)',
  );
  static final RegExp _hyphenOrUnderscore = RegExp(r'[-_]');
  static final RegExp _digitComma = RegExp(r'(?<=\d),(?=\d)');

  /// Converts a positive finite dimension in [unit] to millimeters, or returns `null`.
  static double? toMillimeters(double? value, DimensionUnit unit) {
    if (value == null || !value.isFinite || value <= 0) return null;
    final factor = switch (unit) {
      DimensionUnit.mm => 1.0,
      DimensionUnit.cm => 10.0,
      DimensionUnit.m => 1000.0,
      DimensionUnit.inch => 25.4,
      DimensionUnit.ft => 304.8,
    };
    return value * factor;
  }

  /// Returns `true` when [variant]'s `L x W x T` dimensions (in mm, rotation-aware)
  /// can accommodate all positive required cut dimensions.
  static bool fitsRequiredCut({
    required SizeVariant variant,
    double? reqLength,
    double? reqWidth,
    double? reqThickness,
    DimensionUnit reqDimUnit = DimensionUnit.mm,
  }) {
    final requiredDims = _sortedPositiveDimsMm(
      length: reqLength,
      width: reqWidth,
      thickness: reqThickness,
      unit: reqDimUnit,
    );
    if (requiredDims.isEmpty) return true;

    final availableDims = _sortedPositiveDimsMm(
      length: variant.length,
      width: variant.width,
      thickness: variant.thickness,
      unit: variant.dimensionUnit,
    );
    if (availableDims.length < requiredDims.length) return false;

    for (var i = 0; i < requiredDims.length; i++) {
      if (availableDims[i] + _dimEpsilon < requiredDims[i]) {
        return false;
      }
    }
    return true;
  }

  /// Returns fitting [variants] ranked with [MaterialStage.offcut] pieces first
  /// and ascending by dimension footprint/volume so smallest usable offcuts win.
  static List<SizeVariant> findFittingVariants({
    required Iterable<SizeVariant> variants,
    double? reqLength,
    double? reqWidth,
    double? reqThickness,
    DimensionUnit reqDimUnit = DimensionUnit.mm,
    MaterialStage? stageFilter,
    bool includeOutOfStock = false,
  }) {
    final requiredDims = _sortedPositiveDimsMm(
      length: reqLength,
      width: reqWidth,
      thickness: reqThickness,
      unit: reqDimUnit,
    );
    final hasDimQuery = requiredDims.isNotEmpty;

    final matches = <({SizeVariant variant, int dimCount, double? measure})>[];
    for (final variant in variants) {
      if (!includeOutOfStock && variant.isOutOfStock) continue;
      if (stageFilter != null && variant.stage != stageFilter) continue;
      if (hasDimQuery &&
          !fitsRequiredCut(
            variant: variant,
            reqLength: reqLength,
            reqWidth: reqWidth,
            reqThickness: reqThickness,
            reqDimUnit: reqDimUnit,
          )) {
        continue;
      }
      final dims = _sortedPositiveDimsMm(
        length: variant.length,
        width: variant.width,
        thickness: variant.thickness,
        unit: variant.dimensionUnit,
      );
      matches.add((
        variant: variant,
        dimCount: dims.length,
        measure: _dimensionMeasure(dims),
      ));
    }

    matches.sort((a, b) {
      final byStage = _stageRank(a.variant.stage)
          .compareTo(_stageRank(b.variant.stage));
      if (byStage != 0) return byStage;

      if (hasDimQuery) {
        final byDimDiff = (a.dimCount - requiredDims.length).abs().compareTo(
          (b.dimCount - requiredDims.length).abs(),
        );
        if (byDimDiff != 0) return byDimDiff;
      }

      final byMeasurePresent = (a.measure != null ? 0 : 1).compareTo(
        b.measure != null ? 0 : 1,
      );
      if (byMeasurePresent != 0) return byMeasurePresent;

      final byDimCount = a.dimCount.compareTo(b.dimCount);
      if (byDimCount != 0) return byDimCount;

      if (a.measure != null && b.measure != null) {
        final byMeasure = a.measure!.compareTo(b.measure!);
        if (byMeasure != 0) return byMeasure;
      }

      final byLabel = a.variant.label.toLowerCase().compareTo(
        b.variant.label.toLowerCase(),
      );
      if (byLabel != 0) return byLabel;
      return a.variant.variantId.compareTo(b.variant.variantId);
    });

    return List<SizeVariant>.unmodifiable(matches.map((m) => m.variant));
  }

  /// Matches multi-word / `x` / `×` / hyphen-insensitive queries across item, variant, and location text.
  static bool matchesSearchQuery({
    required String query,
    required MaterialItem item,
    SizeVariant? variant,
    StorageBin? bin,
    StorageRack? rack,
  }) {
    final trimmed = query.trim().toLowerCase();
    if (trimmed.isEmpty) return true;

    final parts = <String>[
      item.name,
      item.brandOrGrade,
      item.skuOrCode,
      item.description,
      ...item.tags,
      if (variant != null) ...<String>[
        variant.label,
        variant.drawingRef,
        variant.formattedDimensions,
        variant.barcodeOrQr,
      ],
      if (bin != null) ...<String>[bin.binCode, bin.shelfLabel],
      if (rack != null) ...<String>[rack.code, rack.name],
    ];

    final haystackRaw = parts.join(' ').toLowerCase();
    final haystackNormalized = haystackRaw
        .replaceAll(_digitComma, '')
        .replaceAll(_hyphenOrUnderscore, '');
    final normalizedQuery = trimmed.replaceAll(_digitComma, '');

    final tokens = normalizedQuery
        .split(_tokenSeparator)
        .map((t) => t.trim())
        .where((t) => t.isNotEmpty)
        .toList(growable: false);
    if (tokens.isEmpty) {
      return haystackRaw.contains(trimmed) ||
          haystackNormalized.contains(
            normalizedQuery.replaceAll(_hyphenOrUnderscore, ''),
          );
    }

    for (final token in tokens) {
      final tokenNormalized = token.replaceAll(_hyphenOrUnderscore, '');
      final hit =
          haystackRaw.contains(token) ||
          (tokenNormalized.isNotEmpty &&
              haystackNormalized.contains(tokenNormalized));
      if (!hit) return false;
    }
    return true;
  }

  static List<double> _sortedPositiveDimsMm({
    double? length,
    double? width,
    double? thickness,
    required DimensionUnit unit,
  }) {
    final dims = <double>[];
    final l = toMillimeters(length, unit);
    final w = toMillimeters(width, unit);
    final t = toMillimeters(thickness, unit);
    if (l != null) dims.add(l);
    if (w != null) dims.add(w);
    if (t != null) dims.add(t);
    dims.sort((a, b) => b.compareTo(a));
    return dims;
  }

  static double? _dimensionMeasure(List<double> dims) {
    if (dims.isEmpty) return null;
    var product = 1.0;
    for (final dim in dims) {
      product *= dim;
    }
    return product;
  }

  static int _stageRank(MaterialStage stage) => switch (stage) {
    MaterialStage.offcut => 0,
    MaterialStage.fullRaw => 1,
    MaterialStage.inProcess => 2,
    MaterialStage.finished => 3,
  };
}
