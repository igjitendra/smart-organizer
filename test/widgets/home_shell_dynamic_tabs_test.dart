import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';
import 'package:smart_organizer/app/floating_nav_bar.dart';
import 'package:smart_organizer/app/home_shell.dart';
import 'package:smart_organizer/app/smart_organizer_app.dart';
import 'package:smart_organizer/core/database/local_store.dart';
import 'package:smart_organizer/features/khata_reorder/state/khata_reorder_controller.dart';
import 'package:smart_organizer/features/khata_reorder/widgets/reorder_view.dart';
import 'package:smart_organizer/features/reports_settings/pages/reports_settings_page.dart';
import 'package:smart_organizer/features/reports_settings/pages/settings_page.dart';
import 'package:smart_organizer/features/reports_settings/state/settings_controller.dart';
import 'package:smart_organizer/features/stock/pages/stock_home_page.dart';
import 'package:smart_organizer/features/stock/state/store_controller.dart';

void main() {
  setUp(() async {
    await LocalStore.init(memoryOnly: true);
  });

  tearDown(() async {
    await Hive.close();
  });

  test('buildVisibleShellTabKeys filters 1..4 tab keys from SettingsController flags', () async {
    final settings = SettingsController()..load();
    expect(buildVisibleShellTabKeys(settings), <String>[
      'stock',
      'locations',
      'khata',
      'reports',
    ]);

    await settings.setFeatureFlag('enableLocationsHierarchy', false);
    expect(buildVisibleShellTabKeys(settings), <String>[
      'stock',
      'locations',
      'khata',
      'reports',
    ]);

    await settings.setFeatureFlag('enableQrScanner', false);
    await settings.setFeatureFlag('enableLanSync', false);
    expect(buildVisibleShellTabKeys(settings), <String>[
      'stock',
      'khata',
      'reports',
    ]);

    await settings.setFeatureFlag('enablePartyKhata', false);
    expect(buildVisibleShellTabKeys(settings), <String>[
      'stock',
      'khata',
      'reports',
    ]);

    await settings.setFeatureFlag('enableReorderChecklist', false);
    expect(buildVisibleShellTabKeys(settings), <String>['stock', 'reports']);

    await settings.setFeatureFlag('enablePdfReports', false);
    expect(buildVisibleShellTabKeys(settings), <String>['stock']);
  });

  testWidgets(
    'HomeShell dynamically adapts 1-4 tabs, clamps active index when active tab is turned OFF in Settings, and hides redundant Khata toggle',
    (tester) async {
      final settings = SettingsController()..load();
      final khata = KhataReorderController()..load();
      final storeCtrl = StoreController(
        khataController: khata,
        settingsController: settings,
      )..load();

      final st = await storeCtrl.createStore(name: 'Main Store', code: 'MAIN');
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
          child: const SmartOrganizerApp(),
        ),
      );
      await tester.pumpAndSettle();

      final navBar = find.byType(FloatingNavBar);
      expect(navBar, findsOneWidget);

      // 1. All modules ON -> Stock, Locations, Khata, Reports
      expect(
        find.descendant(of: navBar, matching: find.text('Stock')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: navBar, matching: find.text('Locations')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: navBar, matching: find.text('Khata')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: navBar, matching: find.text('Reports')),
        findsOneWidget,
      );
      expect(tester.widget<FloatingNavBar>(navBar).items.length, 4);

      // 2. Hierarchy OFF while QR scanner ON -> 'Stores & Sync' label
      await settings.setFeatureFlag('enableLocationsHierarchy', false);
      await tester.pumpAndSettle();
      expect(
        find.descendant(of: navBar, matching: find.text('Locations')),
        findsNothing,
      );
      expect(
        find.descendant(of: navBar, matching: find.text('Stores & Sync')),
        findsOneWidget,
      );
      expect(tester.widget<FloatingNavBar>(navBar).items.length, 4);

      // 3. QR & LAN Sync OFF too -> Locations tab disappears (3 tabs)
      await settings.setFeatureFlag('enableQrScanner', false);
      await settings.setFeatureFlag('enableLanSync', false);
      await tester.pumpAndSettle();
      expect(
        find.descendant(of: navBar, matching: find.text('Stores & Sync')),
        findsNothing,
      );
      expect(tester.widget<FloatingNavBar>(navBar).items.length, 3);

      // 4. Open Reports tab -> SettingsPage -> turn OFF PDF Reports -> pop back safely to Stock
      await tester.tap(
        find.descendant(of: navBar, matching: find.text('Reports')),
      );
      await tester.pumpAndSettle();
      expect(find.byType(ReportsSettingsPage), findsOneWidget);

      await tester.tap(find.byType(SettingsIconButton));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(find.text('PDF Reports & Charts'), 200);
      await tester.ensureVisible(find.text('PDF Reports & Charts'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('PDF Reports & Charts'));
      await tester.pumpAndSettle();
      expect(settings.enablePdfReports, isFalse);

      await tester.tap(find.byIcon(LucideIcons.arrowLeft));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(
        find.descendant(of: navBar, matching: find.text('Reports')),
        findsNothing,
      );
      expect(tester.widget<FloatingNavBar>(navBar).items.length, 2);
      expect(tester.widget<IndexedStack>(find.byType(IndexedStack)).index, 0);
      expect(find.byType(StockHomePage), findsOneWidget);

      // 5. Disable Party Khata while Reorder List remains ON -> Khata tab stays, toggle auto-hides
      await settings.setFeatureFlag('enablePartyKhata', false);
      await tester.pumpAndSettle();
      expect(
        find.descendant(of: navBar, matching: find.text('Khata')),
        findsOneWidget,
      );

      await tester.tap(
        find.descendant(of: navBar, matching: find.text('Khata')),
      );
      await tester.pumpAndSettle();
      expect(find.byType(SegmentedButton<int>), findsNothing);
      expect(find.text(settings.strings.featReorderDesc), findsOneWidget);
      expect(find.text('Reorder List'), findsOneWidget);
      expect(find.byType(ReorderView), findsOneWidget);

      // 6. Disable Reorder List too -> only Stock tab (1 tab) remains cleanly
      await settings.setFeatureFlag('enableReorderChecklist', false);
      await tester.pumpAndSettle();
      expect(
        find.descendant(of: navBar, matching: find.text('Khata')),
        findsNothing,
      );
      expect(tester.widget<FloatingNavBar>(navBar).items.length, 1);
      expect(tester.widget<IndexedStack>(find.byType(IndexedStack)).index, 0);
      expect(find.byType(StockHomePage), findsOneWidget);
      expect(tester.takeException(), isNull);

      // 7. Bilingual Hindi labels for Locations vs Stores & Sync
      await settings.setLanguage('hi');
      await settings.setFeatureFlag('enableQrScanner', true);
      await tester.pumpAndSettle();
      expect(
        find.descendant(of: navBar, matching: find.text('स्टोर व सिंक')),
        findsOneWidget,
      );
      await settings.setFeatureFlag('enableLocationsHierarchy', true);
      await tester.pumpAndSettle();
      expect(
        find.descendant(of: navBar, matching: find.text('जगह व सिंक')),
        findsOneWidget,
      );
    },
  );
}
