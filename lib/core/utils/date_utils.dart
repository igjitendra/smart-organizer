/// Pure-Dart date formatting and day-key utilities for Smart Organizer.
abstract final class AppDateUtils {
  static const List<String> _enMonthsFull = <String>[
    'January',
    'February',
    'March',
    'April',
    'May',
    'June',
    'July',
    'August',
    'September',
    'October',
    'November',
    'December',
  ];

  static const List<String> _hiMonthsFull = <String>[
    'जनवरी',
    'फरवरी',
    'मार्च',
    'अप्रैल',
    'मई',
    'जून',
    'जुलाई',
    'अगस्त',
    'सितंबर',
    'अक्टूबर',
    'नवंबर',
    'दिसंबर',
  ];

  static const List<String> _enMonthsShort = <String>[
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];

  static const List<String> _hiMonthsShort = <String>[
    'जन',
    'फर',
    'मार्च',
    'अप्रै',
    'मई',
    'जून',
    'जुल',
    'अग',
    'सित',
    'अक्टू',
    'नव',
    'दिस',
  ];

  /// Returns a canonical `yyyy-MM-dd` day key for [dt].
  static String dayKey(DateTime dt) {
    final y = dt.year.toString().padLeft(4, '0');
    final m = dt.month.toString().padLeft(2, '0');
    final d = dt.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  /// Returns a canonical `yyyy-MM` month key for [dt].
  static String monthKey(DateTime dt) {
    final y = dt.year.toString().padLeft(4, '0');
    final m = dt.month.toString().padLeft(2, '0');
    return '$y-$m';
  }

  /// Parses a `yyyy-MM-dd` string into a local midnight [DateTime], or null.
  static DateTime? tryParseDayKey(String key) {
    final parts = key.trim().split('-');
    if (parts.length != 3) return null;
    final y = int.tryParse(parts[0]);
    final m = int.tryParse(parts[1]);
    final d = int.tryParse(parts[2]);
    if (y == null || m == null || d == null) return null;
    if (m < 1 || m > 12 || d < 1 || d > 31) return null;
    final dt = DateTime(y, m, d);
    if (dt.year != y || dt.month != m || dt.day != d) return null;
    return dt;
  }

  /// Strips the time component from [dt].
  static DateTime dateOnly(DateTime dt) => DateTime(dt.year, dt.month, dt.day);

  /// Formats [year] and 1-based [month] as e.g. `December 2026` or `दिसंबर 2026`.
  static String formatMonthYear(
    int year,
    int month, {
    bool hindi = false,
  }) {
    final index = (month - 1).clamp(0, 11);
    final label = hindi ? _hiMonthsFull[index] : _enMonthsFull[index];
    return '$label $year';
  }

  /// Formats a `yyyy-MM-dd` [dateKey] as e.g. `22 Dec 2026` or `22 दिस 2026`.
  static String formatShortDate(
    String dateKey, {
    bool hindi = false,
  }) {
    final dt = tryParseDayKey(dateKey);
    if (dt == null) return dateKey;
    final monthName =
        hindi ? _hiMonthsShort[dt.month - 1] : _enMonthsShort[dt.month - 1];
    final day = dt.day.toString().padLeft(2, '0');
    return '$day $monthName ${dt.year}';
  }

  /// Formats an ASCII-safe timestamp strip (`dd MMM yyyy • hh:mm a`) for photo proofs.
  static String formatTimestampBanner(DateTime dt) {
    final day = dt.day.toString().padLeft(2, '0');
    final month = _enMonthsShort[dt.month - 1];
    final rawHour = dt.hour % 12;
    final hour12 = (rawHour == 0 ? 12 : rawHour).toString().padLeft(2, '0');
    final minute = dt.minute.toString().padLeft(2, '0');
    final meridiem = dt.hour >= 12 ? 'PM' : 'AM';
    return '$day $month ${dt.year} • $hour12:$minute $meridiem';
  }
}
