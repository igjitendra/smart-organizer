import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';
import 'package:provider/provider.dart';
import 'package:smart_organizer/app/theme/app_palette.dart';
import 'package:smart_organizer/app/theme/app_theme.dart';
import 'package:smart_organizer/core/database/local_store.dart';
import 'package:smart_organizer/features/khata_reorder/state/khata_reorder_controller.dart';
import 'package:smart_organizer/features/reports_settings/pages/reports_settings_page.dart';
import 'package:smart_organizer/features/reports_settings/pages/settings_page.dart';
import 'package:smart_organizer/features/reports_settings/state/settings_controller.dart';
import 'package:smart_organizer/features/stock/data/stock_unit.dart';
import 'package:smart_organizer/features/stock/state/store_controller.dart';

void main() {
  setUp(() async {
    await LocalStore.init(memoryOnly: true);
  });

  tearDown(() async {
    await Hive.close();
  });

  testWidgets(
    'ReportsSettingsPage and SettingsPage toggle features ON/OFF, switch Hindi/English, and reset defaults',
    (tester) async {
      final settings = SettingsController()..load();
      final khata = KhataReorderController()..load();
      final storeCtrl = StoreController(
        khataController: khata,
        settingsController: settings,
      )..load();

      final st = await storeCtrl.createStore(name: 'Main Store', code: 'MAIN');
      await storeCtrl.saveNewItemWithVariant(
        storeId: st.storeId,
        name: 'Steel Plate',
        variantLabel: '4mm',
        initialQty: 12,
        unit: StockUnit.sheet,
        unitRate: 900,
      );
      await settings.completeOnboarding(
        businessType: BusinessType.company,
        businessName: 'Bharat Co',
        activeStoreId: st.storeId,
      );

      await tester.pumpWidget(
        MultiProvider(
          providers: <ChangeNotifierProvider<ChangeNotifier>>[
            ChangeNotifierProvider<SettingsController>.value(value: settings),
            ChangeNotifierProvider<KhataReorderController>.value(value: khata),
            ChangeNotifierProvider<StoreController>.value(value: storeCtrl),
          ],
          child: Consumer<SettingsController>(
            builder: (_, s, _) => MaterialApp(
              theme: AppTheme.light(s.accentColor),
              darkTheme: AppTheme.dark(s.accentColor),
              themeMode: s.themeMode,
              home: const Scaffold(
                body: SafeArea(child: ReportsSettingsPage()),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('6-Month Stock IN vs OUT'), findsOneWidget);
      expect(find.text('Stock Valuation & Location PDF'), findsOneWidget);

      // Navigate into SettingsPage via SettingsIconButton
      await tester.tap(find.byType(SettingsIconButton));
      await tester.pumpAndSettle();
      expect(find.text('Feature Modules (ON / OFF)'), findsOneWidget);

      // Toggle Rack & Bin Hierarchy OFF
      await tester.ensureVisible(find.text('Rack & Shelf/Bin Hierarchy'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Rack & Shelf/Bin Hierarchy'));
      await tester.pumpAndSettle();
      expect(settings.enableLocationsHierarchy, isFalse);

      // Scroll down to Language & Theme controls and switch to Hindi
      await tester.scrollUntilVisible(find.text('हिंदी'), 300);
      await tester.ensureVisible(find.text('हिंदी'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('हिंदी'));
      await tester.pumpAndSettle();
      expect(settings.isHindi, isTrue);
      expect(find.text('सेटिंग्स व कस्टमाइज़ेशन'), findsOneWidget);

      // Switch accent color
      await settings.setAccentColor(AppPalette.blue);
      expect(settings.accentColor, AppPalette.blue);

      // Reset Feature Defaults restores enableLocationsHierarchy == true
      await settings.resetFeatureDefaults();
      expect(settings.enableLocationsHierarchy, isTrue);
    },
  );
}
