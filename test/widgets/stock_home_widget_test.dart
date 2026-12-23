import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';
import 'package:smart_organizer/app/theme/app_theme.dart';
import 'package:smart_organizer/core/database/local_store.dart';
import 'package:smart_organizer/features/khata_reorder/state/khata_reorder_controller.dart';
import 'package:smart_organizer/features/reports_settings/state/settings_controller.dart';
import 'package:smart_organizer/features/stock/data/size_variant.dart';
import 'package:smart_organizer/features/stock/data/stock_movement.dart';
import 'package:smart_organizer/features/stock/data/stock_unit.dart';
import 'package:smart_organizer/features/stock/pages/stock_home_page.dart';
import 'package:smart_organizer/features/stock/state/store_controller.dart';
import 'package:smart_organizer/features/stock/widgets/material_item_card.dart';
import 'package:smart_organizer/features/stock/widgets/stock_filter_sheet.dart';
import 'package:smart_organizer/features/stock/widgets/stock_movement_sheet.dart';
import 'package:smart_organizer/features/stock/widgets/stock_summary_card.dart';

void main() {
  setUp(() async {
    await LocalStore.init(memoryOnly: true);
  });

  tearDown(() async {
    await Hive.close();
  });

  testWidgets(
    'StockHomePage KPI filtering, StockFilterSheet stage & fit-finder, search, and live Settings toggles',
    (tester) async {
      tester.view.physicalSize = const Size(1080, 2800);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(tester.view.reset);

      final settings = SettingsController()..load();
      await settings.setDefaultDimensionUnit(DimensionUnit.mm);
      final khata = KhataReorderController()..load();
      final storeCtrl = StoreController(
        khataController: khata,
        settingsController: settings,
      )..load();

      final st = await storeCtrl.createStore(name: 'Main Godown', code: 'MAIN');
      final rack = await storeCtrl.saveRack(
        storeId: st.storeId,
        name: 'Rack A',
        code: 'RA',
      );
      final bin1 = await storeCtrl.saveBin(
        storeId: st.storeId,
        rackId: rack.rackId,
        shelfLabel: 'S1',
        binCode: 'RA-S1',
      );
      final bin2 = await storeCtrl.saveBin(
        storeId: st.storeId,
        rackId: rack.rackId,
        shelfLabel: 'S2',
        binCode: 'RA-S2',
      );
      final bin3 = await storeCtrl.saveBin(
        storeId: st.storeId,
        rackId: rack.rackId,
        shelfLabel: 'S3',
        binCode: 'RA-S3',
      );

      await storeCtrl.saveNewItemWithVariant(
        storeId: st.storeId,
        name: 'GI Pipe',
        categoryId: 'pipes',
        binId: bin1.binId,
        variantLabel: '1/2"',
        initialQty: 25,
        unit: StockUnit.pcs,
        minStockAlert: 10,
        unitRate: 120,
      );
      await storeCtrl.saveNewItemWithVariant(
        storeId: st.storeId,
        name: 'Brass Valve',
        categoryId: 'hardware',
        binId: bin2.binId,
        variantLabel: '1"',
        initialQty: 4,
        unit: StockUnit.pcs,
        minStockAlert: 5,
        unitRate: 300,
      );
      await storeCtrl.saveNewItemWithVariant(
        storeId: st.storeId,
        name: 'EN-31 Full Plate',
        categoryId: 'general',
        binId: bin3.binId,
        variantLabel: 'Full Plate',
        length: 2000,
        width: 1000,
        thickness: 20,
        dimensionUnit: DimensionUnit.mm,
        initialQty: 2,
        unit: StockUnit.pcs,
        unitRate: 5000,
      );
      final remnant = await storeCtrl.saveNewItemWithVariant(
        storeId: st.storeId,
        name: 'EN-31 Cut Remnant',
        categoryId: 'general',
        binId: bin2.binId,
        variantLabel: 'Offcut #1',
        length: 120,
        width: 80,
        thickness: 20,
        dimensionUnit: DimensionUnit.mm,
        initialQty: 1,
        unit: StockUnit.pcs,
        unitRate: 400,
      );
      await storeCtrl.updateVariantMetadata(
        remnant.variant.copyWith(
          stage: MaterialStage.offcut,
          drawingRef: 'DWG-42',
        ),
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
          child: MaterialApp(
            theme: AppTheme.light(settings.accentColor),
            home: Scaffold(
              body: SafeArea(
                child: StockHomePage(onScanQr: () {}, onOpenSettings: () {}),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Clean Lebar layout: summary, quick actions, search bar, zero home ChoiceChips
      expect(find.byType(StockSummaryCard), findsOneWidget);
      expect(find.text('+ Stock IN'), findsOneWidget);
      expect(find.text('- Stock OUT'), findsOneWidget);
      expect(find.text('+ New Item'), findsOneWidget);
      expect(find.text('⇄ Transfer'), findsOneWidget);
      expect(find.byType(ChoiceChip), findsNothing);
      expect(find.byIcon(LucideIcons.qrCode), findsOneWidget);

      // MaterialItemCard details including offcut stage, dimensions, drawing ref, bin, valuation
      expect(find.byType(MaterialItemCard), findsNWidgets(4));
      expect(find.text('GI Pipe'), findsOneWidget);
      expect(find.text('Brass Valve'), findsOneWidget);
      expect(find.text('1/2"'), findsOneWidget);
      expect(find.text('RA-S1'), findsOneWidget);
      expect(find.text('OFFCUT'), findsOneWidget);
      expect(find.textContaining('120 x 80 x 20 mm'), findsOneWidget);
      expect(find.text('DWG-42'), findsOneWidget);
      expect(find.textContaining('₹'), findsWidgets);

      // Tapping Low Stock KPI tile inside StockSummaryCard filters to Brass Valve
      final lowStockKpi = find.descendant(
        of: find.byType(StockSummaryCard),
        matching: find.text('Low Stock'),
      );
      await tester.ensureVisible(lowStockKpi);
      await tester.tap(lowStockKpi);
      await tester.pumpAndSettle();
      expect(find.text('Brass Valve'), findsOneWidget);
      expect(find.text('GI Pipe'), findsNothing);

      // Active filter Clear All restores all items
      await tester.ensureVisible(find.text('Clear All'));
      await tester.tap(find.text('Clear All'));
      await tester.pumpAndSettle();
      expect(find.byType(MaterialItemCard), findsNWidgets(4));

      // Filter by Material Stage -> Offcut inside StockFilterSheet
      await tester.tap(find.byIcon(LucideIcons.slidersHorizontal));
      await tester.pumpAndSettle();
      final offcutChip = find.descendant(
        of: find.byType(StockFilterSheet),
        matching: find.text('Offcut'),
      );
      await tester.ensureVisible(offcutChip);
      await tester.tap(offcutChip);
      await tester.pumpAndSettle();
      await tester.tap(
        find.descendant(
          of: find.byType(StockFilterSheet),
          matching: find.text('Apply'),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('EN-31 Cut Remnant'), findsOneWidget);
      expect(find.text('EN-31 Full Plate'), findsNothing);
      expect(find.text('GI Pipe'), findsNothing);

      // Clear All inside StockFilterSheet restores all items
      await tester.tap(find.byIcon(LucideIcons.slidersHorizontal));
      await tester.pumpAndSettle();
      await tester.tap(
        find.descendant(
          of: find.byType(StockFilterSheet),
          matching: find.text('Clear All'),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(MaterialItemCard), findsNWidgets(4));

      // Fit-Finder 64 x 20 x 15 mm ranks Offcut above Full Plate
      await tester.tap(find.byIcon(LucideIcons.slidersHorizontal));
      await tester.pumpAndSettle();
      final fitFinderHeader = find.text('Dimension Fit Finder (L x W x T)');
      await tester.ensureVisible(fitFinderHeader);
      await tester.tap(fitFinderHeader);
      await tester.pumpAndSettle();
      await tester.enterText(
        find.widgetWithText(TextField, 'Min Length'),
        '64',
      );
      await tester.enterText(find.widgetWithText(TextField, 'Min Width'), '20');
      await tester.enterText(
        find.widgetWithText(TextField, 'Min Thickness'),
        '15',
      );
      await tester.tap(
        find.descendant(
          of: find.byType(StockFilterSheet),
          matching: find.text('Apply'),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('EN-31 Cut Remnant'), findsOneWidget);
      expect(find.text('EN-31 Full Plate'), findsOneWidget);
      expect(find.text('GI Pipe'), findsNothing);
      expect(
        tester.getTopLeft(find.text('EN-31 Cut Remnant')).dy,
        lessThan(tester.getTopLeft(find.text('EN-31 Full Plate')).dy),
      );

      // Clear active Fit-Finder filter
      await tester.ensureVisible(find.text('Clear All'));
      await tester.tap(find.text('Clear All'));
      await tester.pumpAndSettle();
      expect(find.byType(MaterialItemCard), findsNWidgets(4));

      // Search by bin code, normalized grade, and dimensions
      final searchField = find.byType(TextField).first;
      await tester.enterText(searchField, 'RA-S1');
      await tester.pumpAndSettle();
      expect(find.text('GI Pipe'), findsOneWidget);
      expect(find.text('Brass Valve'), findsNothing);

      await tester.enterText(searchField, 'en31');
      await tester.pumpAndSettle();
      expect(find.text('EN-31 Cut Remnant'), findsOneWidget);
      expect(find.text('EN-31 Full Plate'), findsOneWidget);
      expect(find.text('GI Pipe'), findsNothing);

      await tester.enterText(searchField, '120 80');
      await tester.pumpAndSettle();
      expect(find.text('EN-31 Cut Remnant'), findsOneWidget);
      expect(find.text('EN-31 Full Plate'), findsNothing);

      await tester.enterText(searchField, '');
      await tester.pumpAndSettle();

      // Live Settings toggles
      await settings.setFeatureFlag('enablePricingValuation', false);
      await tester.pumpAndSettle();
      expect(find.textContaining('₹'), findsNothing);

      await settings.setFeatureFlag('enableLocationsHierarchy', false);
      await tester.pumpAndSettle();
      expect(find.text('RA-S1'), findsNothing);
      expect(find.text('⇄ Transfer'), findsNothing);

      await settings.setFeatureFlag('enableDrawingRefField', false);
      await tester.pumpAndSettle();
      expect(find.text('DWG-42'), findsNothing);

      await settings.setFeatureFlag('enableQrScanner', false);
      await tester.pumpAndSettle();
      expect(find.byIcon(LucideIcons.qrCode), findsNothing);

      await settings.setFeatureFlag('enableReorderChecklist', false);
      await tester.pumpAndSettle();
      expect(
        find.descendant(
          of: find.byType(StockSummaryCard),
          matching: find.text('Low Stock'),
        ),
        findsNothing,
      );

      await settings.setFeatureFlag('enableOffcutTracking', false);
      await tester.pumpAndSettle();
      expect(find.text('OFFCUT'), findsNothing);
      await tester.tap(find.byIcon(LucideIcons.slidersHorizontal));
      await tester.pumpAndSettle();
      expect(find.text('Material Stage'), findsNothing);
      await tester.tap(
        find.descendant(
          of: find.byType(StockFilterSheet),
          matching: find.text('Apply'),
        ),
      );
      await tester.pumpAndSettle();

      await settings.setFeatureFlag('compactView', true);
      await tester.pumpAndSettle();
      expect(find.byIcon(LucideIcons.circlePlus), findsNothing);
      expect(find.text('GI Pipe'), findsOneWidget);
    },
  );

  testWidgets('StockMovementSheet records OUT movement from initial variant', (
    tester,
  ) async {
    final settings = SettingsController()..load();
    final khata = KhataReorderController()..load();
    final storeCtrl = StoreController(
      khataController: khata,
      settingsController: settings,
    )..load();

    final st = await storeCtrl.createStore(name: 'Main Godown', code: 'MAIN');
    final pipe = await storeCtrl.saveNewItemWithVariant(
      storeId: st.storeId,
      name: 'GI Pipe',
      categoryId: 'pipes',
      variantLabel: '1/2"',
      initialQty: 25,
      unit: StockUnit.pcs,
    );

    await tester.pumpWidget(
      MultiProvider(
        providers: <ChangeNotifierProvider<ChangeNotifier>>[
          ChangeNotifierProvider<SettingsController>.value(value: settings),
          ChangeNotifierProvider<KhataReorderController>.value(value: khata),
          ChangeNotifierProvider<StoreController>.value(value: storeCtrl),
        ],
        child: MaterialApp(
          theme: AppTheme.light(settings.accentColor),
          home: Scaffold(
            body: Builder(
              builder: (ctx) => Center(
                child: FilledButton(
                  onPressed: () => StockMovementSheet.show(
                    ctx,
                    initialType: MovementType.outIssue,
                    item: pipe.item,
                    variant: pipe.variant,
                  ),
                  child: const Text('OpenMove'),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('OpenMove'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, '10');
    await tester.ensureVisible(find.text('Save'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    expect(storeCtrl.variantById(pipe.variant.variantId)?.quantity, 15);
  });
}
