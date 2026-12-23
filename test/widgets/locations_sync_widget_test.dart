import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';
import 'package:provider/provider.dart';
import 'package:smart_organizer/app/theme/app_theme.dart';
import 'package:smart_organizer/core/database/local_store.dart';
import 'package:smart_organizer/features/khata_reorder/state/khata_reorder_controller.dart';
import 'package:smart_organizer/features/locations_sync/pages/locations_sync_page.dart';
import 'package:smart_organizer/features/locations_sync/widgets/bin_detail_sheet.dart';
import 'package:smart_organizer/features/locations_sync/widgets/rack_hierarchy_card.dart';
import 'package:smart_organizer/features/locations_sync/widgets/store_qr_scanner_sheet.dart';
import 'package:smart_organizer/features/reports_settings/state/settings_controller.dart';
import 'package:smart_organizer/features/stock/data/stock_unit.dart';
import 'package:smart_organizer/features/stock/state/store_controller.dart';
import 'package:smart_organizer/features/stock/widgets/add_edit_item_sheet.dart';

void main() {
  setUp(() async {
    await LocalStore.init(memoryOnly: true);
  });

  tearDown(() async {
    await Hive.close();
  });

  Widget buildHarness({
    required SettingsController settings,
    required KhataReorderController khata,
    required StoreController storeCtrl,
    required Widget child,
  }) {
    return MultiProvider(
      providers: <ChangeNotifierProvider<ChangeNotifier>>[
        ChangeNotifierProvider<SettingsController>.value(value: settings),
        ChangeNotifierProvider<KhataReorderController>.value(value: khata),
        ChangeNotifierProvider<StoreController>.value(value: storeCtrl),
      ],
      child: MaterialApp(
        theme: AppTheme.light(settings.accentColor),
        home: Scaffold(body: SafeArea(child: child)),
      ),
    );
  }

  testWidgets(
    'LocationsSyncPage renders Store -> Rack -> Bin drill-down, opens BinDetailSheet + AddItem, and switches All overview',
    (tester) async {
      final settings = SettingsController()..load();
      final khata = KhataReorderController()..load();
      final storeCtrl = StoreController(
        khataController: khata,
        settingsController: settings,
      )..load();

      final st = await storeCtrl.createStore(name: 'Main Store', code: 'MAIN');
      final rack = await storeCtrl.saveRack(
        storeId: st.storeId,
        name: 'Rack A',
        code: 'RA',
      );
      final bin1 = await storeCtrl.saveBin(
        storeId: st.storeId,
        rackId: rack.rackId,
        shelfLabel: 'Shelf 1',
        binCode: 'RA-S1',
      );
      await storeCtrl.saveBin(
        storeId: st.storeId,
        rackId: rack.rackId,
        shelfLabel: 'Shelf 2',
        binCode: 'RA-S2',
      );

      final item = await storeCtrl.saveNewItemWithVariant(
        storeId: st.storeId,
        name: 'Steel Rod',
        skuOrCode: 'SKU-ROD-1',
        binId: bin1.binId,
        variantLabel: '12mm',
        initialQty: 15,
        unit: StockUnit.pcs,
        barcodeOrQr: 'BAR-12MM',
      );

      await settings.completeOnboarding(
        businessType: BusinessType.company,
        businessName: 'Bharat Co',
        activeStoreId: st.storeId,
      );

      await tester.pumpWidget(
        buildHarness(
          settings: settings,
          khata: khata,
          storeCtrl: storeCtrl,
          child: const LocationsSyncPage(),
        ),
      );
      await tester.pumpAndSettle();

      // Single-store view shows Rack header, code badge, and structured bin rows.
      expect(find.byType(RackHierarchyCard), findsOneWidget);
      expect(find.text('Rack A'), findsOneWidget);
      expect(find.text('RA'), findsOneWidget);
      expect(find.text('RA-S1 • Shelf 1'), findsOneWidget);
      expect(find.text('Steel Rod • 15 pcs'), findsOneWidget);
      expect(find.text('1'), findsOneWidget);
      expect(find.text('RA-S2 • Shelf 2'), findsOneWidget);
      expect(find.text('0'), findsOneWidget);

      // Tapping bin row opens BinDetailSheet with pre-bound Add Item in This Bin CTA.
      final binRowFinder = find.text('RA-S1 • Shelf 1');
      await tester.ensureVisible(binRowFinder);
      await tester.tap(binRowFinder);
      await tester.pumpAndSettle();

      expect(find.byType(BinDetailSheet), findsOneWidget);
      expect(find.text('Steel Rod'), findsOneWidget);
      expect(storeCtrl.variantById(item.variant.variantId)?.binId, bin1.binId);

      final addItemBtn = find.text('Add Item in This Bin');
      expect(addItemBtn, findsOneWidget);
      await tester.ensureVisible(addItemBtn);
      await tester.tap(addItemBtn);
      await tester.pumpAndSettle();

      final addSheet = tester.widget<AddEditItemSheet>(
        find.byType(AddEditItemSheet),
      );
      expect(addSheet.initialStoreId, st.storeId);
      expect(addSheet.initialBinId, bin1.binId);

      // Close AddEditItemSheet and BinDetailSheet cleanly.
      final navState = tester.state<NavigatorState>(find.byType(Navigator));
      navState.pop();
      await tester.pumpAndSettle();
      navState.pop();
      await tester.pumpAndSettle();

      // Adding a second store enables Store Switcher pills and All Locations Godown summary cards.
      await storeCtrl.createStore(name: 'Branch Yard', code: 'YARD');
      await settings.setActiveStoreId(SettingsController.allLocationsId);
      await tester.pumpAndSettle();

      expect(find.text('All Locations'), findsOneWidget);
      expect(find.byType(RackHierarchyCard), findsNothing);
      expect(find.text('Main Store (MAIN)'), findsOneWidget);
      expect(find.text('1 Rack • 2 Bins • 1 Item'), findsOneWidget);
      expect(find.text('Branch Yard (YARD)'), findsOneWidget);
      expect(find.text('0 Racks • 0 Bins • 0 Items'), findsOneWidget);

      // Tapping a Godown card drills directly into that store.
      final mainCard = find.text('Main Store (MAIN)');
      await tester.ensureVisible(mainCard);
      await tester.tap(mainCard);
      await tester.pumpAndSettle();

      expect(find.byType(RackHierarchyCard), findsOneWidget);
      expect(find.text('Rack A'), findsOneWidget);
    },
  );

  testWidgets(
    'LocationsSyncPage switches title to Stores & Sync when hierarchy is OFF and routes Bin QR',
    (tester) async {
      final settings = SettingsController()..load();
      final khata = KhataReorderController()..load();
      final storeCtrl = StoreController(
        khataController: khata,
        settingsController: settings,
      )..load();

      final st = await storeCtrl.createStore(name: 'Main Store', code: 'MAIN');
      final rack = await storeCtrl.saveRack(
        storeId: st.storeId,
        name: 'Rack A',
        code: 'RA',
      );
      final bin = await storeCtrl.saveBin(
        storeId: st.storeId,
        rackId: rack.rackId,
        shelfLabel: 'Shelf 2',
        binCode: 'RA-S2',
      );

      await settings.completeOnboarding(
        businessType: BusinessType.shop,
        businessName: 'Sharma Shop',
        activeStoreId: st.storeId,
        enableLocationsHierarchy: false,
      );

      await tester.pumpWidget(
        buildHarness(
          settings: settings,
          khata: khata,
          storeCtrl: storeCtrl,
          child: const LocationsSyncPage(),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Stores & Sync'), findsOneWidget);
      expect(find.byType(RackHierarchyCard), findsNothing);

      // Route Bin QR directly to BinDetailSheet.
      final ctx = tester.element(find.byType(LocationsSyncPage));
      StoreQrScannerSheet.routePayload(ctx, raw: bin.qrPayload);
      await tester.pumpAndSettle();

      expect(find.byType(BinDetailSheet), findsOneWidget);
      expect(find.text('RA-S2 • Shelf 2'), findsOneWidget);
    },
  );
}
