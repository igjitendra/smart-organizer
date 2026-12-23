import '../../../core/utils/map_read.dart';

/// Standard units of measurement for inventory quantities.
enum StockUnit {
  pcs,
  inch,
  ft,
  mm,
  cm,
  m,
  kg,
  g,
  liter,
  ml,
  roll,
  box,
  bundle,
  sheet,
  custom;

  /// Returns the display unit label, falling back to [customLabel] for [custom].
  String displayLabel([String customLabel = '']) {
    if (this == StockUnit.custom) {
      final trimmed = customLabel.trim();
      return trimmed.isEmpty ? 'unit' : trimmed;
    }
    return name;
  }

  /// Parses a [StockUnit] safely from a stored string or enum value.
  static StockUnit fromName(
    Object? raw, {
    StockUnit fallback = StockUnit.pcs,
  }) => MapRead.enumByName(StockUnit.values, raw, fallback);
}

/// Physical dimension units for size variant specs.
enum DimensionUnit {
  inch,
  ft,
  mm,
  cm,
  m;

  /// Returns the canonical unit label.
  String get label => name;

  /// Parses a [DimensionUnit] safely from a stored string or enum value.
  static DimensionUnit fromName(
    Object? raw, {
    DimensionUnit fallback = DimensionUnit.inch,
  }) => MapRead.enumByName(DimensionUnit.values, raw, fallback);
}
