import '../lib/core/utils/date_utils.dart';
import '../lib/core/utils/formatters.dart';

void _expectEqual(Object? actual, Object? expected, String label) {
  if (actual != expected) {
    throw AssertionError('$label: expected <$expected>, got <$actual>');
  }
}

void main() {
  // AppFormatters checks
  _expectEqual(
    AppFormatters.formatNumber(125000),
    '1,25,000',
    'formatNumber(125000)',
  );
  _expectEqual(
    AppFormatters.formatNumber(12.5),
    '12.50',
    'formatNumber(12.5)',
  );
  _expectEqual(
    AppFormatters.formatNumber(-125000),
    '-1,25,000',
    'formatNumber(-125000)',
  );
  _expectEqual(
    AppFormatters.formatQty(24.0, 'pcs'),
    '24 pcs',
    'formatQty(24.0, pcs)',
  );
  _expectEqual(
    AppFormatters.formatQty(12.5, 'ft'),
    '12.50 ft',
    'formatQty(12.5, ft)',
  );
  _expectEqual(
    AppFormatters.formatInr(1500),
    '\u20B91,500',
    'formatInr(1500)',
  );
  _expectEqual(
    AppFormatters.formatInr(1500, showPlus: true),
    '+\u20B91,500',
    'formatInr(1500, showPlus: true)',
  );
  _expectEqual(
    AppFormatters.formatInr(-1500),
    '-\u20B91,500',
    'formatInr(-1500)',
  );
  _expectEqual(
    AppFormatters.formatAsciiInr(1500),
    'Rs. 1,500',
    'formatAsciiInr(1500)',
  );
  _expectEqual(
    AppFormatters.formatAsciiInr(-1500),
    '-Rs. 1,500',
    'formatAsciiInr(-1500)',
  );
  _expectEqual(
    AppFormatters.formatDimensions(
      length: 20,
      width: 0.5,
      thickness: 2,
      dimUnit: 'inch',
    ),
    '20 x 0.50 x 2 inch',
    'formatDimensions(L/W/T)',
  );
  _expectEqual(
    AppFormatters.formatDimensions(
      diameter: 1.5,
      length: 10,
      dimUnit: 'ft',
    ),
    'Dia 1.50 x 10 ft',
    'formatDimensions(Dia/L)',
  );
  _expectEqual(
    AppFormatters.formatDimensions(
      length: 0,
      width: null,
      dimUnit: 'mm',
    ),
    '',
    'formatDimensions(empty)',
  );

  // AppDateUtils checks
  final dt = DateTime(2026, 12, 22, 14, 5);
  _expectEqual(AppDateUtils.dayKey(dt), '2026-12-22', 'dayKey');
  _expectEqual(AppDateUtils.monthKey(dt), '2026-12', 'monthKey');
  _expectEqual(
    AppDateUtils.tryParseDayKey('2026-12-22'),
    DateTime(2026, 12, 22),
    'tryParseDayKey(valid)',
  );
  _expectEqual(AppDateUtils.tryParseDayKey('bad'), null, 'tryParseDayKey(bad)');
  _expectEqual(
    AppDateUtils.dateOnly(dt),
    DateTime(2026, 12, 22),
    'dateOnly',
  );
  _expectEqual(
    AppDateUtils.formatMonthYear(2026, 12, hindi: false),
    'December 2026',
    'formatMonthYear(en)',
  );
  _expectEqual(
    AppDateUtils.formatMonthYear(2026, 12, hindi: true),
    'दिसंबर 2026',
    'formatMonthYear(hi)',
  );
  _expectEqual(
    AppDateUtils.formatShortDate('2026-12-22', hindi: false),
    '22 Dec 2026',
    'formatShortDate(en)',
  );
  _expectEqual(
    AppDateUtils.formatShortDate('2026-12-22', hindi: true),
    '22 दिस 2026',
    'formatShortDate(hi)',
  );
  _expectEqual(
    AppDateUtils.formatTimestampBanner(dt),
    '22 Dec 2026 • 02:05 PM',
    'formatTimestampBanner',
  );

  print('ALL PURE DART CHECKS PASSED (23 assertions)');
}
