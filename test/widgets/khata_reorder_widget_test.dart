import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';
import 'package:provider/provider.dart';
import 'package:smart_organizer/app/theme/app_theme.dart';
import 'package:smart_organizer/core/database/local_store.dart';
import 'package:smart_organizer/features/khata_reorder/data/party_profile.dart';
import 'package:smart_organizer/features/khata_reorder/pages/tools_organizer_page.dart';
import 'package:smart_organizer/features/khata_reorder/state/khata_reorder_controller.dart';
import 'package:smart_organizer/features/khata_reorder/widgets/party_khata_sheet.dart';
import 'package:smart_organizer/features/reports_settings/state/settings_controller.dart';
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

  testWidgets(
    'ToolsOrganizerPage toggles Party Khata and Reorder List, shows low stock, and records worker return into bin',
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
        shelfLabel: 'S1',
        binCode: 'RA-S1',
      );

      final pipe = await storeCtrl.saveNewItemWithVariant(
        storeId: st.storeId,
        name: 'GI Pipe',
        binId: bin.binId,
        variantLabel: '1/2"',
        initialQty: 10,
        unit: StockUnit.pcs,
        minStockAlert: 8,
      );

      final worker = await khata.saveParty(
        storeId: st.storeId,
        name: 'Ramesh',
        role: PartyRole.worker,
      );

      await storeCtrl.recordMovement(
        MovementInput(
          storeId: st.storeId,
          itemId: pipe.item.itemId,
          variantId: pipe.variant.variantId,
          type: MovementType.outIssue,
          quantity: 4,
          party: worker,
        ),
      );
      // Pipe qty is now 6 <= minStockAlert 8 (Low stock!)

      await khata.saveReorderItem(
        storeId: st.storeId,
        title: 'Welding Rods',
        neededQty: 2,
        unit: 'box',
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
            home: const Scaffold(body: SafeArea(child: ToolsOrganizerPage())),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Ramesh'), findsOneWidget);
      expect(find.textContaining('1 pending items'), findsOneWidget);

      // Switch to Reorder List segment
      await tester.tap(find.text('Reorder List'));
      await tester.pumpAndSettle();
      expect(find.textContaining('GI Pipe'), findsOneWidget);
      expect(find.text('Welding Rods'), findsOneWidget);

      // Toggle manual item done
      await tester.tap(find.byType(Checkbox).first);
      await tester.pumpAndSettle();
      expect(khata.reorderItemsForStore(st.storeId).first.isDone, isTrue);

      // Open PartyKhataSheet and record return of 2 pcs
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
                    onPressed: () =>
                        PartyKhataSheet.show(ctx, partyId: worker.partyId),
                    child: const Text('OpenKhata'),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('OpenKhata'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Pending: 4 pcs'), findsOneWidget);

      await tester.tap(find.text('Record Return').first);
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).first, '2');
      await tester.ensureVisible(find.text('Save'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();

      expect(storeCtrl.variantById(pipe.variant.variantId)?.quantity, 8);
      expect(
        khata
            .summaryForParty(worker.partyId)
            .unreturnedMaterials
            .single
            .pendingQty,
        2,
      );
    },
  );

  testWidgets(
    'ToolsOrganizerPage auto-hides segmented sub-tab toggle when only one module is enabled',
    (tester) async {
      final settings = SettingsController()..load();
      final khata = KhataReorderController()..load();
      final storeCtrl = StoreController(
        khataController: khata,
        settingsController: settings,
      )..load();

      final st = await storeCtrl.createStore(name: 'Main Store', code: 'MAIN');
      await khata.saveParty(
        storeId: st.storeId,
        name: 'Ramesh',
        role: PartyRole.worker,
      );
      await khata.saveReorderItem(
        storeId: st.storeId,
        title: 'Welding Rods',
        neededQty: 2,
        unit: 'box',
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
            home: const Scaffold(body: SafeArea(child: ToolsOrganizerPage())),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Both enabled -> SegmentedButton visible
      expect(find.byType(SegmentedButton<int>), findsOneWidget);

      // Only Reorder enabled -> toggle hidden, Reorder List header & item shown directly
      await settings.setFeatureFlag('enablePartyKhata', false);
      await tester.pumpAndSettle();
      expect(find.byType(SegmentedButton<int>), findsNothing);
      expect(find.text(settings.strings.featReorderDesc), findsOneWidget);
      expect(find.text('Reorder List'), findsOneWidget);
      expect(find.text('Welding Rods'), findsOneWidget);
      expect(find.text('Ramesh'), findsNothing);

      // Only Khata enabled -> toggle hidden, Party Khata header & party shown directly
      await settings.setFeatureFlag('enablePartyKhata', true);
      await settings.setFeatureFlag('enableReorderChecklist', false);
      await tester.pumpAndSettle();
      expect(find.byType(SegmentedButton<int>), findsNothing);
      expect(find.text(settings.strings.featPartyKhataDesc), findsOneWidget);
      expect(find.text('Party Khata'), findsAtLeastNWidgets(1));
      expect(find.text('Ramesh'), findsOneWidget);
      expect(find.text('Welding Rods'), findsNothing);
    },
  );
}
