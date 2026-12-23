import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';
import 'package:provider/provider.dart';
import 'package:smart_organizer/app/theme/app_palette.dart';
import 'package:smart_organizer/app/theme/app_theme.dart';
import 'package:smart_organizer/core/database/local_store.dart';
import 'package:smart_organizer/features/khata_reorder/data/party_profile.dart';
import 'package:smart_organizer/features/khata_reorder/state/khata_reorder_controller.dart';
import 'package:smart_organizer/features/reports_settings/pages/reports_settings_page.dart';
import 'package:smart_organizer/features/reports_settings/pages/settings_page.dart';
import 'package:smart_organizer/features/reports_settings/state/settings_controller.dart';
import 'package:smart_organizer/features/reports_settings/widgets/setup_guide_sheet.dart';
import 'package:smart_organizer/features/stock/data/size_variant.dart';
import 'package:smart_organizer/features/stock/data/stock_movement.dart';
import 'package:smart_organizer/features/stock/data/stock_unit.dart';
import 'package:smart_organizer/features/stock/state/store_controller.dart';

void main() {
  setUp(() async {
    await LocalStore.init(memoryOnly: true);
  });

  tearDown(() async {
    await Hive.close();
  });

  Future<({SettingsController settings, StoreController store})> pumpReports(
    WidgetTester tester,
  ) async {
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
            home: const Scaffold(body: SafeArea(child: ReportsSettingsPage())),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return (settings: settings, store: storeCtrl);
  }

  testWidgets(
    'ReportsSettingsPage and SettingsPage toggle features ON/OFF, switch Hindi/English, and reset defaults',
    (tester) async {
      final ctx = await pumpReports(tester);
      final settings = ctx.settings;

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

  testWidgets(
    'SetupGuideSheet opens read-only, Backup stays visible when PDF Reports is OFF, and Workshop toggles/presets work',
    (tester) async {
      final ctx = await pumpReports(tester);
      final settings = ctx.settings;

      await tester.tap(find.byType(SettingsIconButton));
      await tester.pumpAndSettle();

      // Open SetupGuideSheet via View Setup & Workflow Guide row
      final beforeLoc = settings.enableLocationsHierarchy;
      final beforeOffcut = settings.enableOffcutTracking;
      final beforePdf = settings.enablePdfReports;
      final guideTile = find.text('View Setup & Workflow Guide');
      await tester.ensureVisible(guideTile);
      await tester.pumpAndSettle();
      await tester.tap(guideTile);
      await tester.pumpAndSettle();

      expect(find.byType(SetupGuideSheet), findsOneWidget);
      expect(
        find.text('Company / Shop -> Godown -> Rack -> Shelf/Bin -> Size'),
        findsOneWidget,
      );
      expect(
        find.text('+ New Item -> Stock IN/OUT -> Party Khata -> Auto Reorder'),
        findsOneWidget,
      );

      final gotIt = find.widgetWithText(FilledButton, 'Got It');
      expect(gotIt, findsOneWidget);
      await tester.tap(gotIt);
      await tester.pumpAndSettle();
      expect(find.byType(SetupGuideSheet), findsNothing);
      expect(settings.enableLocationsHierarchy, beforeLoc);
      expect(settings.enableOffcutTracking, beforeOffcut);
      expect(settings.enablePdfReports, beforePdf);

      // Toggle Leftover Offcut Tracking updates settings.enableOffcutTracking
      final offcutToggle = find.text('Leftover Offcut Tracking');
      await tester.scrollUntilVisible(offcutToggle, 250);
      await tester.ensureVisible(offcutToggle);
      await tester.pumpAndSettle();
      await tester.tap(offcutToggle);
      await tester.pumpAndSettle();
      expect(settings.enableOffcutTracking, isFalse);

      // Toggle PDF Reports & Charts OFF and verify Backup tiles remain visible
      final pdfToggle = find.text('PDF Reports & Charts');
      await tester.scrollUntilVisible(pdfToggle, 250);
      await tester.ensureVisible(pdfToggle);
      await tester.pumpAndSettle();
      await tester.tap(pdfToggle);
      await tester.pumpAndSettle();
      expect(settings.enablePdfReports, isFalse);

      final exportTile = find.text('Export Full .zip Backup');
      await tester.scrollUntilVisible(exportTile, 300);
      await tester.ensureVisible(exportTile);
      await tester.pumpAndSettle();
      expect(exportTile, findsOneWidget);

      final restoreTile = find.text('Restore from .zip Backup');
      await tester.scrollUntilVisible(restoreTile, 300);
      await tester.ensureVisible(restoreTile);
      await tester.pumpAndSettle();
      expect(restoreTile, findsOneWidget);

      // Scroll back up to Quick Shop Presets and test Workshop vs General Store presets
      final generalBtn = find.text('General Store Preset');
      await tester.scrollUntilVisible(generalBtn, -300);
      await tester.ensureVisible(generalBtn);
      await tester.pumpAndSettle();
      await tester.tap(generalBtn);
      await tester.pumpAndSettle();
      expect(settings.enableOffcutTracking, isFalse);
      expect(settings.enableDimensionFitSearch, isFalse);
      expect(settings.enableDrawingRefField, isFalse);

      final workshopBtn = find.text('Workshop Preset');
      await tester.ensureVisible(workshopBtn);
      await tester.pumpAndSettle();
      await tester.tap(workshopBtn);
      await tester.pumpAndSettle();
      expect(settings.defaultDimensionUnit, DimensionUnit.mm);
      expect(settings.enableOffcutTracking, isTrue);
      expect(settings.enableDimensionFitSearch, isTrue);
      expect(settings.enableDrawingRefField, isTrue);
    },
  );

  testWidgets(
    'Reports tab removes Backup/Settings clutter and shows Stock Register, Movements, Offcuts, Alerts & Khata views',
    (tester) async {
      final settings = SettingsController()..load();
      final khata = KhataReorderController()..load();
      final storeCtrl = StoreController(
        khataController: khata,
        settingsController: settings,
      )..load();

      final st = await storeCtrl.createStore(
        name: 'Main Plate Yard',
        code: 'PLT',
      );
      final rack = await storeCtrl.saveRack(
        storeId: st.storeId,
        name: 'Rack R1',
        code: 'R1',
      );
      final bin = await storeCtrl.saveBin(
        storeId: st.storeId,
        rackId: rack.rackId,
        shelfLabel: 'Offcut Shelf',
        binCode: 'PLT-OFF1',
      );
      final plate = await storeCtrl.saveNewItemWithVariant(
        storeId: st.storeId,
        name: 'EN-31 Plate',
        binId: bin.binId,
        variantLabel: '1000x500x20 mm',
        length: 1000,
        width: 500,
        thickness: 20,
        dimensionUnit: DimensionUnit.mm,
        initialQty: 2,
        minStockAlert: 5,
        unit: StockUnit.sheet,
        unitRate: 2500,
      );
      await storeCtrl.addVariantToItem(
        itemId: plate.item.itemId,
        binId: bin.binId,
        label: '120x80x20 mm',
        length: 120,
        width: 80,
        thickness: 20,
        dimensionUnit: DimensionUnit.mm,
        initialQty: 1,
        unit: StockUnit.pcs,
        stage: MaterialStage.offcut,
        drawingRef: 'JT-2026-208',
      );
      final ramesh = await khata.saveParty(
        storeId: st.storeId,
        name: 'Ramesh',
        role: PartyRole.worker,
      );
      await storeCtrl.recordMovement(
        MovementInput(
          storeId: st.storeId,
          itemId: plate.item.itemId,
          variantId: plate.variant.variantId,
          type: MovementType.outIssue,
          quantity: 1,
          party: ramesh,
          referenceNo: 'JT-2026-208',
        ),
      );

      await settings.completeOnboarding(
        businessType: BusinessType.company,
        businessName: 'Jampi Workshop',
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
              home: const Scaffold(
                body: SafeArea(child: ReportsSettingsPage()),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Backup, QR Stickers PDF, and redundant Settings tile must NOT appear inside Reports.
      expect(find.text('Export Full .zip Backup'), findsNothing);
      expect(find.text('Restore from .zip Backup'), findsNothing);
      expect(find.text('Rack / Bin QR Stickers PDF'), findsNothing);
      expect(find.text('Feature Modules (ON / OFF)'), findsNothing);

      // Overview renders KPI summary & PDF exports cleanly.
      expect(find.text('Reports & Analytics'), findsOneWidget);
      expect(find.text('6-Month Stock IN vs OUT'), findsOneWidget);
      expect(find.text('Stock Valuation & Location PDF'), findsOneWidget);
      expect(find.text('Movement / Issue Challan PDF'), findsOneWidget);

      // Switch to Stock Register view.
      final stockTab = find.widgetWithText(ChoiceChip, 'Stock Register');
      await tester.ensureVisible(stockTab);
      await tester.tap(stockTab);
      await tester.pumpAndSettle();
      expect(find.textContaining('PLT-OFF1'), findsAtLeastNWidgets(1));

      // Switch to Movements view and verify movement ledger entry + ref.
      final moveTab = find.widgetWithText(ChoiceChip, 'Movements');
      await tester.ensureVisible(moveTab);
      await tester.tap(moveTab);
      await tester.pumpAndSettle();
      expect(find.textContaining('Ramesh'), findsAtLeastNWidgets(1));
      expect(find.textContaining('JT-2026-208'), findsAtLeastNWidgets(1));

      // Switch to Offcuts view.
      final offcutsTab = find.widgetWithText(ChoiceChip, 'Offcuts');
      await tester.ensureVisible(offcutsTab);
      await tester.tap(offcutsTab);
      await tester.pumpAndSettle();
      expect(find.textContaining('120 x 80 x 20 mm'), findsOneWidget);

      // Switch to Alerts & Khata view and verify low-stock + party pending items.
      final alertsTab = find.widgetWithText(ChoiceChip, 'Alerts & Khata');
      await tester.ensureVisible(alertsTab);
      await tester.tap(alertsTab);
      await tester.pumpAndSettle();
      expect(find.textContaining('Low & Out-of-Stock Alerts'), findsOneWidget);
      expect(
        find.textContaining('Party & Worker Khata Summary'),
        findsOneWidget,
      );
      expect(find.text('Ramesh'), findsOneWidget);

      // Turning Offcut Tracking OFF hides Offcuts pill & falls back to Overview cleanly.
      await tester.ensureVisible(offcutsTab);
      await tester.tap(offcutsTab);
      await tester.pumpAndSettle();
      await settings.setFeatureFlag('enableOffcutTracking', false);
      await tester.pumpAndSettle();
      expect(find.widgetWithText(ChoiceChip, 'Offcuts'), findsNothing);
      expect(find.text('6-Month Stock IN vs OUT'), findsOneWidget);
    },
  );
}
