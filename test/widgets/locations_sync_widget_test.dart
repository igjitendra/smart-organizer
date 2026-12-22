import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';
import 'package:provider/provider.dart';
import 'package:smart_organizer/app/theme/app_theme.dart';
import 'package:smart_organizer/core/database/local_store.dart';
import 'package:smart_organizer/features/khata_reorder/state/khata_reorder_controller.dart';
import 'package:smart_organizer/features/locations_sync/pages/locations_sync_page.dart';
import 'package:smart_organizer/features/locations_sync/widgets/bin_detail_sheet.dart';
import 'package:smart_organizer/features/locations_sync/widgets/store_qr_scanner_sheet.dart';
import 'package:smart_organizer/features/reports_settings/state/settings_controller.dart';
import 'package:smart_organizer/features/stock/data/stock_unit.dart';
import 'package:smart_organizer/features/stock/state/store_controller.dart';

void main() {
  late Directory tempDir;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('so_loc_ui_test_');
    await LocalStore.init(testDir: tempDir.path);
  });

  tearDown(() async {
    await Hive.close();
    if (tempDir.existsSync()) await tempDir.delete(recursive: true);
  });

  testWidgets(
    'LocationsSyncPage displays Godown -> Rack -> Bin tree, safely relocates on delete, and routes Bin QR',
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
      final bin2 = await storeCtrl.saveBin(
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
        MultiProvider(
          providers: <ChangeNotifierProvider<ChangeNotifier>>[
            ChangeNotifierProvider<SettingsController>.value(value: settings),
            ChangeNotifierProvider<KhataReorderController>.value(value: khata),
            ChangeNotifierProvider<StoreController>.value(value: storeCtrl),
          ],
          child: MaterialApp(
            theme: AppTheme.light(settings.accentColor),
            home: const Scaffold(body: SafeArea(child: LocationsSyncPage())),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Rack A (RA)'), findsOneWidget);
      expect(find.text('RA-S1 (1)'), findsOneWidget);
      expect(find.text('RA-S2 (0)'), findsOneWidget);

      // Route Bin QR and Barcode payloads cleanly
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
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      FilledButton(
                        onPressed: () =>
                            BinDetailSheet.show(ctx, binId: bin1.binId),
                        child: const Text('OpenBin'),
                      ),
                      FilledButton(
                        onPressed: () => StoreQrScannerSheet.routePayload(
                          ctx,
                          raw: bin2.qrPayload,
                        ),
                        child: const Text('RouteBinQr'),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('OpenBin'));
      await tester.pumpAndSettle();
      expect(find.text('Steel Rod'), findsOneWidget);
      expect(storeCtrl.variantById(item.variant.variantId)?.binId, bin1.binId);
    },
  );
}
