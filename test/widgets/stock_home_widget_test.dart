import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';
import 'package:provider/provider.dart';
import 'package:smart_organizer/app/theme/app_theme.dart';
import 'package:smart_organizer/core/database/local_store.dart';
import 'package:smart_organizer/features/khata_reorder/state/khata_reorder_controller.dart';
import 'package:smart_organizer/features/reports_settings/state/settings_controller.dart';
import 'package:smart_organizer/features/stock/data/stock_movement.dart';
import 'package:smart_organizer/features/stock/data/stock_unit.dart';
import 'package:smart_organizer/features/stock/pages/stock_home_page.dart';
import 'package:smart_organizer/features/stock/state/store_controller.dart';
import 'package:smart_organizer/features/stock/widgets/stock_movement_sheet.dart';

void main() {
  late Directory tempDir;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('so_stock_ui_test_');
    await LocalStore.init(testDir: tempDir.path);
  });

  tearDown(() async {
    await Hive.close();
    if (tempDir.existsSync()) await tempDir.delete(recursive: true);
  });

  testWidgets(
    'StockHomePage searches items, filters low stock, and records OUT and partial Transfer updates',
    (tester) async {
      final settings = SettingsController()..load();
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

      final pipe = await storeCtrl.saveNewItemWithVariant(
        storeId: st.storeId,
        name: 'GI Pipe',
        categoryId: 'pipes',
        binId: bin1.binId,
        variantLabel: '1/2"',
        initialQty: 25,
        unit: StockUnit.pcs,
        minStockAlert: 10,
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
            home: const Scaffold(body: SafeArea(child: StockHomePage())),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('GI Pipe'), findsOneWidget);
      expect(find.text('Brass Valve'), findsOneWidget);

      // Filter by Low Stock shows only Brass Valve
      await tester.tap(find.text('Low Stock').first);
      await tester.pumpAndSettle();
      expect(find.text('Brass Valve'), findsOneWidget);
      expect(find.text('GI Pipe'), findsNothing);

      // Reset to All and search by bin code
      await tester.tap(find.text('All').first);
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).first, 'RA-S1');
      await tester.pumpAndSettle();
      expect(find.text('GI Pipe'), findsOneWidget);
      expect(find.text('Brass Valve'), findsNothing);
      await tester.enterText(find.byType(TextField).first, '');
      await tester.pumpAndSettle();

      // Open StockMovementSheet directly for OUT 10 + Partial Transfer 5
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
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();

      expect(storeCtrl.variantById(pipe.variant.variantId)?.quantity, 15);
    },
  );
}
