import 'package:flutter_test/flutter_test.dart';
import 'package:smart_organizer/core/utils/date_utils.dart';
import 'package:smart_organizer/core/utils/formatters.dart';

void main() {
  test(
    'AppFormatters formats Indian numbers, quantities, ASCII Rs, and dimensions',
    () {
      expect(AppFormatters.formatNumber(125000), '1,25,000');
      expect(AppFormatters.formatNumber(12.5), '12.50');
      expect(AppFormatters.formatQty(24.0, 'pcs'), '24 pcs');
      expect(AppFormatters.formatQty(12.5, 'ft'), '12.50 ft');
      expect(AppFormatters.formatInr(1500), '\u20B91,500');
      expect(AppFormatters.formatAsciiInr(1500), 'Rs. 1,500');
      expect(
        AppFormatters.formatDimensions(
          length: 20,
          width: 0.5,
          thickness: 2,
          dimUnit: 'inch',
        ),
        '20 x 0.50 x 2 inch',
      );
      expect(
        AppFormatters.formatDimensions(
          diameter: 1.5,
          length: 10,
          dimUnit: 'ft',
        ),
        'Dia 1.50 x 10 ft',
      );
    },
  );

  test(
    'AppDateUtils builds and parses dayKey and bilingual month labels',
    () {
      final dt = DateTime(2026, 12, 22, 14, 5);
      expect(AppDateUtils.dayKey(dt), '2026-12-22');
      expect(AppDateUtils.monthKey(dt), '2026-12');
      expect(
        AppDateUtils.tryParseDayKey('2026-12-22'),
        DateTime(2026, 12, 22),
      );
      expect(AppDateUtils.tryParseDayKey('bad'), isNull);
      expect(
        AppDateUtils.formatMonthYear(2026, 12, hindi: false),
        'December 2026',
      );
      expect(
        AppDateUtils.formatTimestampBanner(dt),
        '22 Dec 2026 • 02:05 PM',
      );
    },
  );
}
