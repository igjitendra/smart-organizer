import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';
import 'package:provider/provider.dart';
import 'package:smart_organizer/app/theme/app_palette.dart';
import 'package:smart_organizer/app/theme/app_theme.dart';
import 'package:smart_organizer/core/database/local_store.dart';
import 'package:smart_organizer/features/khata_reorder/state/khata_reorder_controller.dart';
import 'package:smart_organizer/features/locations_sync/widgets/location_bin_picker.dart';
import 'package:smart_organizer/features/reports_settings/state/settings_controller.dart';
import 'package:smart_organizer/features/stock/state/store_controller.dart';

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
    String? initialStoreId,
    String initialBinId = '',
    bool allowStoreSelection = true,
    bool allowUnassignedBin = true,
    required ValueChanged<LocationSelection> onChanged,
  }) {
    return MultiProvider(
      providers: <ChangeNotifierProvider<ChangeNotifier>>[
        ChangeNotifierProvider<SettingsController>.value(value: settings),
        ChangeNotifierProvider<KhataReorderController>.value(value: khata),
        ChangeNotifierProvider<StoreController>.value(value: storeCtrl),
      ],
      child: MaterialApp(
        theme: AppTheme.light(AppPalette.emerald),
        home: Scaffold(
          body: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: LocationBinPicker(
              initialStoreId: initialStoreId,
              initialBinId: initialBinId,
              allowStoreSelection: allowStoreSelection,
              allowUnassignedBin: allowUnassignedBin,
              onChanged: onChanged,
            ),
          ),
        ),
      ),
    );
  }

  testWidgets(
    'LocationBinPicker cascades Store -> Rack -> Bin and supports inline + Rack / + Bin creation',
    (tester) async {
      final settings = SettingsController()..load();
      final khata = KhataReorderController()..load();
      final storeCtrl = StoreController(
        khataController: khata,
        settingsController: settings,
      )..load();

      final storeA = await storeCtrl.createStore(name: 'Godown A', code: 'GDA');
      final storeB = await storeCtrl.createStore(name: 'Godown B', code: 'GDB');
      final storeEmpty = await storeCtrl.createStore(
        name: 'Godown C',
        code: 'GDC',
      );

      final rack1 = await storeCtrl.saveRack(
        storeId: storeA.storeId,
        name: 'Rack 1',
        code: 'R1',
      );
      final rack2 = await storeCtrl.saveRack(
        storeId: storeA.storeId,
        name: 'Rack 2',
        code: 'R2',
      );
      final rackB = await storeCtrl.saveRack(
        storeId: storeB.storeId,
        name: 'Rack B1',
        code: 'RB1',
      );

      final bin1 = await storeCtrl.saveBin(
        storeId: storeA.storeId,
        rackId: rack1.rackId,
        shelfLabel: 'Shelf B1',
        binCode: 'B1',
      );
      final bin2 = await storeCtrl.saveBin(
        storeId: storeA.storeId,
        rackId: rack2.rackId,
        shelfLabel: 'Shelf B2',
        binCode: 'B2',
      );
      final binB = await storeCtrl.saveBin(
        storeId: storeB.storeId,
        rackId: rackB.rackId,
        shelfLabel: 'Shelf B3',
        binCode: 'B3',
      );

      final selections = <LocationSelection>[];

      await tester.pumpWidget(
        buildHarness(
          settings: settings,
          khata: khata,
          storeCtrl: storeCtrl,
          initialStoreId: storeA.storeId,
          onChanged: selections.add,
        ),
      );
      await tester.pumpAndSettle();

      // Case 1: Selecting Rack 1 shows B1 (+ Unassigned), not B2
      final binDropdownFinder = find.byKey(
        ValueKey<String>('bin-${storeA.storeId}-${rack1.rackId}-'),
      );
      expect(binDropdownFinder, findsOneWidget);
      await tester.ensureVisible(binDropdownFinder);
      await tester.tap(binDropdownFinder);
      await tester.pumpAndSettle();
      expect(find.text('B1 • Shelf B1'), findsWidgets);
      expect(find.text('B2 • Shelf B2'), findsNothing);
      await tester.tap(find.text('B1 • Shelf B1').last);
      await tester.pumpAndSettle();
      expect(selections.last.binId, bin1.binId);
      expect(selections.last.rackId, rack1.rackId);
      expect(bin2.binId, isNotEmpty);

      // Switching Store from Godown A to Godown B clears rackId & binId cleanly
      final storeDropdownFinder = find.byKey(
        ValueKey<String>('store-${storeA.storeId}'),
      );
      await tester.ensureVisible(storeDropdownFinder);
      await tester.tap(storeDropdownFinder);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Godown B (GDB)').last);
      await tester.pumpAndSettle();

      expect(selections.last.storeId, storeB.storeId);
      expect(selections.last.rackId, '');
      expect(selections.last.binId, '');

      // Selecting Rack B1 in Godown B exposes Shelf B3
      final rackBDropdown = find.byKey(
        ValueKey<String>('rack-${storeB.storeId}-'),
      );
      await tester.ensureVisible(rackBDropdown);
      await tester.tap(rackBDropdown);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Rack B1 (RB1)').last);
      await tester.pumpAndSettle();
      expect(selections.last.rackId, rackB.rackId);

      final binBDropdown = find.byKey(
        ValueKey<String>('bin-${storeB.storeId}-${rackB.rackId}-'),
      );
      await tester.ensureVisible(binBDropdown);
      await tester.tap(binBDropdown);
      await tester.pumpAndSettle();
      await tester.tap(find.text('B3 • Shelf B3').last);
      await tester.pumpAndSettle();
      expect(selections.last.binId, binB.binId);

      // Switch back to Godown A for inline + Rack / + Bin checks
      await tester.ensureVisible(
        find.byKey(ValueKey<String>('store-${storeB.storeId}')),
      );
      await tester.tap(find.byKey(ValueKey<String>('store-${storeB.storeId}')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Godown A (GDA)').last);
      await tester.pumpAndSettle();

      // Case 2a: Inline + Rack creates and auto-selects new Rack
      await tester.ensureVisible(find.text('+ Rack'));
      await tester.tap(find.text('+ Rack'));
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextField).first, 'Heavy Pipes Rack');
      await tester.ensureVisible(find.text('Save'));
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();

      final newRack = storeCtrl
          .racksForStore(storeA.storeId)
          .firstWhere((r) => r.name == 'Heavy Pipes Rack');
      expect(selections.last.storeId, storeA.storeId);
      expect(selections.last.rackId, newRack.rackId);
      expect(selections.last.binId, '');

      // Case 2b: Inline + Bin creates and auto-selects new Bin under new Rack
      await tester.ensureVisible(find.text('+ Bin'));
      await tester.tap(find.text('+ Bin'));
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextField).first, 'Shelf S9');
      await tester.ensureVisible(find.text('Save'));
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();

      final newBin = storeCtrl
          .binsForRack(newRack.rackId)
          .firstWhere((b) => b.shelfLabel == 'Shelf S9');
      expect(selections.last.storeId, storeA.storeId);
      expect(selections.last.rackId, newRack.rackId);
      expect(selections.last.binId, newBin.binId);

      // Case 2c: Store with 0 racks allows creating both Rack & Bin inside + Bin dialog
      await tester.ensureVisible(
        find.byKey(ValueKey<String>('store-${storeA.storeId}')),
      );
      await tester.tap(find.byKey(ValueKey<String>('store-${storeA.storeId}')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Godown C (GDC)').last);
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.text('+ Bin'));
      await tester.tap(find.text('+ Bin'));
      await tester.pumpAndSettle();

      final fields = find.byType(TextField);
      await tester.enterText(fields.at(0), 'Bay 1');
      await tester.enterText(fields.at(1), 'Top Shelf');
      await tester.ensureVisible(find.text('Save'));
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();

      final createdRacksC = storeCtrl.racksForStore(storeEmpty.storeId);
      expect(createdRacksC.map((r) => r.name), contains('Bay 1'));
      final createdBinsC = storeCtrl.binsForStore(storeEmpty.storeId);
      expect(createdBinsC.map((b) => b.shelfLabel), contains('Top Shelf'));
      expect(selections.last.storeId, storeEmpty.storeId);
      expect(selections.last.rackId, createdRacksC.first.rackId);
      expect(selections.last.binId, createdBinsC.first.binId);
    },
  );

  testWidgets(
    'LocationBinPicker hides Rack/Bin controls when enableLocationsHierarchy is false and supports Hindi',
    (tester) async {
      final settings = SettingsController()..load();
      final khata = KhataReorderController()..load();
      final storeCtrl = StoreController(
        khataController: khata,
        settingsController: settings,
      )..load();

      final storeA = await storeCtrl.createStore(name: 'Godown A', code: 'GDA');
      final storeB = await storeCtrl.createStore(name: 'Godown B', code: 'GDB');
      final rack = await storeCtrl.saveRack(
        storeId: storeA.storeId,
        name: 'Rack 1',
      );
      final bin = await storeCtrl.saveBin(
        storeId: storeA.storeId,
        rackId: rack.rackId,
        shelfLabel: 'Shelf 1',
      );

      final selections = <LocationSelection>[];
      await settings.setFeatureFlag('enableLocationsHierarchy', false);

      await tester.pumpWidget(
        buildHarness(
          settings: settings,
          khata: khata,
          storeCtrl: storeCtrl,
          initialStoreId: storeA.storeId,
          initialBinId: bin.binId,
          onChanged: selections.add,
        ),
      );
      await tester.pumpAndSettle();

      // Rack & Bin selectors and inline + Rack / + Bin buttons must NOT render
      expect(find.text('+ Rack'), findsNothing);
      expect(find.text('+ Bin'), findsNothing);
      expect(find.text('Rack'), findsNothing);
      expect(find.text('Shelf / Bin'), findsNothing);
      expect(find.text('Store / Godown'), findsOneWidget);

      // Switching store emits empty rackId and binId
      await tester.tap(find.byKey(ValueKey<String>('store-${storeA.storeId}')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Godown B (GDB)').last);
      await tester.pumpAndSettle();

      expect(selections.last.storeId, storeB.storeId);
      expect(selections.last.rackId, '');
      expect(selections.last.binId, '');

      // Re-enable hierarchy and switch to Hindi to verify bilingual copy
      await settings.setFeatureFlag('enableLocationsHierarchy', true);
      await settings.setLanguage('hi');
      await tester.pumpAndSettle();

      expect(find.text('+ रैक'), findsOneWidget);
      expect(find.text('+ बिन'), findsOneWidget);
      expect(find.text('गोदाम / जगह'), findsOneWidget);
      expect(find.text('रैक / अलमारी'), findsOneWidget);
      expect(find.text('शेल्फ / बिन / बॉक्स'), findsOneWidget);

      // External initialStoreId/initialBinId updates via didUpdateWidget sync dropdowns
      await tester.pumpWidget(
        buildHarness(
          settings: settings,
          khata: khata,
          storeCtrl: storeCtrl,
          initialStoreId: storeB.storeId,
          initialBinId: '',
          onChanged: selections.add,
        ),
      );
      await tester.pumpAndSettle();
      expect(
        find.byKey(ValueKey<String>('store-${storeB.storeId}')),
        findsOneWidget,
      );
      expect(
        find.byKey(ValueKey<String>('bin-${storeB.storeId}--')),
        findsOneWidget,
      );

      await tester.pumpWidget(
        buildHarness(
          settings: settings,
          khata: khata,
          storeCtrl: storeCtrl,
          initialStoreId: storeA.storeId,
          initialBinId: bin.binId,
          onChanged: selections.add,
        ),
      );
      await tester.pumpAndSettle();
      expect(
        find.byKey(
          ValueKey<String>('bin-${storeA.storeId}-${rack.rackId}-${bin.binId}'),
        ),
        findsOneWidget,
      );

      // Tapping Unassigned after didUpdateWidget emits selection from storeA
      final binDropdownAfterUpdate = find.byKey(
        ValueKey<String>('bin-${storeA.storeId}-${rack.rackId}-${bin.binId}'),
      );
      await tester.ensureVisible(binDropdownAfterUpdate);
      await tester.tap(binDropdownAfterUpdate);
      await tester.pumpAndSettle();
      await tester.tap(find.text('बिना रैक (Unassigned)').last);
      await tester.pumpAndSettle();
      expect(selections.last.storeId, storeA.storeId);
      expect(selections.last.rackId, rack.rackId);
      expect(selections.last.binId, '');
    },
  );

  testWidgets(
    'LocationBinPicker with allowUnassignedBin false syncs first bin across store and rack switches',
    (tester) async {
      final settings = SettingsController()..load();
      final khata = KhataReorderController()..load();
      final storeCtrl = StoreController(
        khataController: khata,
        settingsController: settings,
      )..load();

      final storeA = await storeCtrl.createStore(name: 'Godown A', code: 'GDA');
      final storeB = await storeCtrl.createStore(name: 'Godown B', code: 'GDB');
      final rackA1 = await storeCtrl.saveRack(
        storeId: storeA.storeId,
        name: 'Rack A1',
      );
      final rackA2 = await storeCtrl.saveRack(
        storeId: storeA.storeId,
        name: 'Rack A2',
      );
      final rackB1 = await storeCtrl.saveRack(
        storeId: storeB.storeId,
        name: 'Rack B1',
      );
      final binA1 = await storeCtrl.saveBin(
        storeId: storeA.storeId,
        rackId: rackA1.rackId,
        shelfLabel: 'Shelf A1',
        binCode: 'A1',
      );
      final binA2 = await storeCtrl.saveBin(
        storeId: storeA.storeId,
        rackId: rackA2.rackId,
        shelfLabel: 'Shelf A2',
        binCode: 'A2',
      );
      final binB1 = await storeCtrl.saveBin(
        storeId: storeB.storeId,
        rackId: rackB1.rackId,
        shelfLabel: 'Shelf B1',
        binCode: 'B1',
      );

      final selections = <LocationSelection>[];
      await tester.pumpWidget(
        buildHarness(
          settings: settings,
          khata: khata,
          storeCtrl: storeCtrl,
          initialStoreId: storeA.storeId,
          allowUnassignedBin: false,
          onChanged: selections.add,
        ),
      );
      await tester.pumpAndSettle();

      // Unassigned is absent and initial bin matches Rack A1's first bin
      expect(find.text('Unassigned'), findsNothing);
      expect(
        find.byKey(
          ValueKey<String>(
            'bin-${storeA.storeId}-${rackA1.rackId}-${binA1.binId}',
          ),
        ),
        findsOneWidget,
      );

      // Switching Rack to Rack A2 auto-selects binA2 and emits matching LocationSelection
      final rackDropdown = find.byKey(
        ValueKey<String>('rack-${storeA.storeId}-${rackA1.rackId}'),
      );
      await tester.ensureVisible(rackDropdown);
      await tester.tap(rackDropdown);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Rack A2').last);
      await tester.pumpAndSettle();

      expect(
        selections.last,
        LocationSelection(
          storeId: storeA.storeId,
          rackId: rackA2.rackId,
          binId: binA2.binId,
        ),
      );
      expect(
        find.byKey(
          ValueKey<String>(
            'bin-${storeA.storeId}-${rackA2.rackId}-${binA2.binId}',
          ),
        ),
        findsOneWidget,
      );

      // Switching Store to Godown B auto-selects Godown B's first bin and emits matching LocationSelection
      final storeDropdown = find.byKey(
        ValueKey<String>('store-${storeA.storeId}'),
      );
      await tester.ensureVisible(storeDropdown);
      await tester.tap(storeDropdown);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Godown B (GDB)').last);
      await tester.pumpAndSettle();

      expect(
        selections.last,
        LocationSelection(
          storeId: storeB.storeId,
          rackId: rackB1.rackId,
          binId: binB1.binId,
        ),
      );
      expect(
        find.byKey(
          ValueKey<String>(
            'bin-${storeB.storeId}-${rackB1.rackId}-${binB1.binId}',
          ),
        ),
        findsOneWidget,
      );
    },
  );
}
