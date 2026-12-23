/// Defensive pure-Dart map field readers for Hive and JSON serialization.
abstract final class MapRead {
  /// Reads a string value safely, converting non-null scalars or returning [fallback].
  static String str(
    Map<dynamic, dynamic> map,
    String key, [
    String fallback = '',
  ]) {
    final value = map[key];
    if (value == null) return fallback;
    return value.toString();
  }

  /// Reads an optional non-empty string, returning `null` if absent or empty.
  static String? nullableStr(Map<dynamic, dynamic> map, String key) {
    final value = map[key];
    if (value == null) return null;
    final text = value.toString();
    return text.isEmpty ? null : text;
  }

  /// Reads a finite double value safely, returning [fallback] on corrupt input.
  static double dbl(
    Map<dynamic, dynamic> map,
    String key, [
    double fallback = 0.0,
  ]) {
    final value = map[key];
    if (value is num) {
      return value.isFinite ? value.toDouble() : fallback;
    }
    if (value is String) {
      final parsed = double.tryParse(value.trim());
      if (parsed != null && parsed.isFinite) return parsed;
    }
    return fallback;
  }

  /// Reads an optional finite double value, returning `null` if absent or invalid.
  static double? nullableDbl(Map<dynamic, dynamic> map, String key) {
    final value = map[key];
    if (value == null) return null;
    if (value is num) {
      return value.isFinite ? value.toDouble() : null;
    }
    if (value is String) {
      final parsed = double.tryParse(value.trim());
      if (parsed != null && parsed.isFinite) return parsed;
    }
    return null;
  }

  /// Reads an integer value safely, returning [fallback] on corrupt input.
  static int integer(
    Map<dynamic, dynamic> map,
    String key, [
    int fallback = 0,
  ]) {
    final value = map[key];
    if (value is int) return value;
    if (value is num) {
      return value.isFinite ? value.toInt() : fallback;
    }
    if (value is String) {
      return int.tryParse(value.trim()) ?? fallback;
    }
    return fallback;
  }

  /// Reads a boolean value safely from booleans, numbers, or `'true'`/`'false'`.
  static bool flag(
    Map<dynamic, dynamic> map,
    String key, [
    bool fallback = false,
  ]) {
    final value = map[key];
    if (value is bool) return value;
    if (value is num) return value != 0;
    if (value is String) {
      final normalized = value.trim().toLowerCase();
      if (normalized == 'true' || normalized == '1') return true;
      if (normalized == 'false' || normalized == '0') return false;
    }
    return fallback;
  }

  /// Reads an unmodifiable list of non-empty strings safely.
  static List<String> strList(Map<dynamic, dynamic> map, String key) {
    final value = map[key];
    if (value is! Iterable) return const <String>[];
    return List<String>.unmodifiable(
      value
          .where((e) => e != null)
          .map((e) => e.toString())
          .where((s) => s.isNotEmpty),
    );
  }

  /// Parses an enum case-insensitively by name, returning [fallback] if unknown.
  static T enumByName<T extends Enum>(List<T> values, Object? raw, T fallback) {
    if (raw is T) return raw;
    final normalized = raw?.toString().trim().toLowerCase() ?? '';
    for (final value in values) {
      if (value.name.toLowerCase() == normalized) return value;
    }
    return fallback;
  }
}
