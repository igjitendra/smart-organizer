/// Pure-Dart Indian number, quantity, currency, and dimension formatters.
abstract final class AppFormatters {
  /// Formats [value] with Indian lakh/crore comma grouping.
  static String formatNumber(
    double value, {
    bool decimalIfNeeded = true,
  }) {
    if (!value.isFinite) return '0';
    final isNegative = value < 0;
    final abs = value.abs();
    final isWhole = (abs - abs.roundToDouble()).abs() < 0.005;

    final String formatted;
    if (!decimalIfNeeded || isWhole) {
      formatted = _groupIndian(abs.round().toString());
    } else {
      final parts = abs.toStringAsFixed(2).split('.');
      formatted = '${_groupIndian(parts[0])}.${parts[1]}';
    }
    return isNegative && formatted != '0' ? '-$formatted' : formatted;
  }

  /// Formats a quantity paired with its unit label (e.g. `24 pcs`).
  static String formatQty(
    double value,
    String unitLabel, {
    bool decimalIfNeeded = true,
  }) {
    final numberText = formatNumber(value, decimalIfNeeded: decimalIfNeeded);
    final unit = unitLabel.trim();
    return unit.isEmpty ? numberText : '$numberText $unit';
  }

  /// Formats a Rupee amount with `₹` and Indian grouping.
  static String formatInr(
    double value, {
    bool showPlus = false,
    bool decimalIfNeeded = true,
  }) {
    final absFormatted = formatNumber(
      value.abs(),
      decimalIfNeeded: decimalIfNeeded,
    );
    final sign = _signPrefix(value, showPlus: showPlus);
    return '$sign\u20B9$absFormatted';
  }

  /// Formats an ASCII-safe Rupee amount (`Rs. 1,500`) for PDFs and photo strips.
  static String formatAsciiInr(
    double value, {
    bool showPlus = false,
    bool decimalIfNeeded = true,
  }) {
    final absFormatted = formatNumber(
      value.abs(),
      decimalIfNeeded: decimalIfNeeded,
    );
    final sign = _signPrefix(value, showPlus: showPlus);
    return '${sign}Rs. $absFormatted';
  }

  /// Formats physical dimensions, omitting null or non-positive values.
  static String formatDimensions({
    double? length,
    double? width,
    double? thickness,
    double? diameter,
    required String dimUnit,
  }) {
    final parts = <String>[];
    if (diameter != null && diameter > 0) {
      parts.add('Dia ${formatNumber(diameter)}');
    }
    if (length != null && length > 0) {
      parts.add(formatNumber(length));
    }
    if (width != null && width > 0) {
      parts.add(formatNumber(width));
    }
    if (thickness != null && thickness > 0) {
      parts.add(formatNumber(thickness));
    }
    if (parts.isEmpty) return '';
    final unit = dimUnit.trim();
    final body = parts.join(' x ');
    return unit.isEmpty ? body : '$body $unit';
  }

  static String _signPrefix(double value, {required bool showPlus}) {
    if (value < -0.004) return '-';
    if (showPlus && value > 0.004) return '+';
    return '';
  }

  static String _groupIndian(String digits) {
    if (digits.length <= 3) return digits;
    final lastThree = digits.substring(digits.length - 3);
    var rest = digits.substring(0, digits.length - 3);
    final buffer = StringBuffer();
    while (rest.length > 2) {
      final chunk = rest.substring(rest.length - 2);
      rest = rest.substring(0, rest.length - 2);
      final existing = buffer.toString();
      buffer.clear();
      buffer.write(existing.isEmpty ? chunk : '$chunk,$existing');
    }
    final prefix = buffer.isEmpty ? rest : '$rest,$buffer';
    return '$prefix,$lastThree';
  }
}
