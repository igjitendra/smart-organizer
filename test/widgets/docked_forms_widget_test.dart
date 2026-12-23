import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';
import 'package:provider/provider.dart';
import 'package:smart_organizer/app/theme/app_theme.dart';
import 'package:smart_organizer/core/database/local_store.dart';
import 'package:smart_organizer/features/khata_reorder/data/party_profile.dart';
import 'package:smart_organizer/features/khata_reorder/state/khata_reorder_controller.dart';
import 'package:smart_organizer/features/reports_settings/state/settings_controller.dart';
import 'package:smart_organizer/features/stock/data/size_variant.dart';
import 'package:smart_organizer/features/stock/data/stock_movement.dart';
import 'package:smart_organizer/features/stock/data/stock_unit.dart';
import 'package:smart_organizer/features/stock/state/store_controller.dart';
import 'package:smart_organizer/features/stock/widgets/add_edit_item_sheet.dart';
import 'package:smart_organizer/features/stock/widgets/stock_movement_sheet.dart';
import 'package:smart_organizer/features/stock/widgets/variant_editor_sheet.dart';

void main() {
  setUp(() async {
    await LocalStore.init(memoryOnly: true);
  });

  tearDown(() async {
    await Hive.close();
  });

  Future<void> pumpSheetHost(
    WidgetTester tester, {
    required SettingsController settings,
    required KhataReorderController khata,
    required StoreController storeCtrl,
    required Future<void> Function(BuildContext context) onOpen,
    Size surface = const Size(400, 600),
  }) async {
    tester.view.physicalSize = surface;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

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
                  onPressed: () => onOpen(ctx),
                  child: const Text('OpenSheet'),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('OpenSheet'));
    await tester.pumpAndSettle();
  }

  testWidgets(
    'AddEditItemSheet pins Save on 400x600 viewport, collapses More Specs, and auto-labels LxWxT',
    (tester) async {
      final settings = SettingsController()..load();
      final khata = KhataReorderController()..load();
      final storeCtrl = StoreController(
        khataController: khata,
        settingsController: settings,
      )..load();
      await storeCtrl.createStore(name: 'Main Godown', code: 'MAIN');

      await pumpSheetHost(
        tester,
        settings: settings,
        khata: khata,
        storeCtrl: storeCtrl,
        onOpen: (ctx) => AddEditItemSheet.show(ctx),
      );

      final saveBtn = find.widgetWithText(FilledButton, 'Save');
      expect(saveBtn, findsOneWidget);
      final saveRect = tester.getRect(saveBtn);
      expect(saveRect.bottom, lessThanOrEqualTo(600));
      expect(find.text(settings.strings.storeOrGodown), findsNothing);
      final initialNameField = find.widgetWithText(TextField, 'Item Name *');
      final initialLenField = find.widgetWithText(TextField, 'Length');
      expect(
        tester.getRect(initialNameField).bottom,
        lessThanOrEqualTo(saveRect.top),
      );
      expect(
        tester.getRect(initialLenField).bottom,
        lessThanOrEqualTo(saveRect.top),
      );
      expect(
        find.widgetWithText(TextField, 'SKU / Code (Optional)'),
        findsNothing,
      );

      final moreSpecs = find.text('More Specs & Options');
      await tester.ensureVisible(moreSpecs);
      await tester.tap(moreSpecs);
      await tester.pumpAndSettle();
      expect(
        find.widgetWithText(TextField, 'SKU / Code (Optional)'),
        findsOneWidget,
      );
      await tester.tap(moreSpecs);
      await tester.pumpAndSettle();

      final nameField = find.widgetWithText(TextField, 'Item Name *');
      await tester.ensureVisible(nameField);
      await tester.enterText(nameField, 'MS Plate');

      final lenField = find.widgetWithText(TextField, 'Length');
      await tester.ensureVisible(lenField);
      await tester.enterText(lenField, '64');
      await tester.enterText(find.widgetWithText(TextField, 'Width'), '20');
      await tester.enterText(find.widgetWithText(TextField, 'Thickness'), '15');

      final qtyField = find.widgetWithText(TextField, 'Opening Quantity');
      await tester.ensureVisible(qtyField);
      await tester.enterText(qtyField, '5');

      await tester.tap(saveBtn);
      await tester.pumpAndSettle();

      final items = storeCtrl.itemsForScope(StoreController.allLocationsId);
      expect(items, hasLength(1));
      expect(items.single.name, 'MS Plate');
      final variant = storeCtrl.variantsForItem(items.single.itemId).single;
      expect(variant.length, 64);
      expect(variant.width, 20);
      expect(variant.thickness, 15);
      expect(variant.quantity, 5);
      expect(variant.label, startsWith('64 x 20 x 15'));

      await storeCtrl.createStore(name: 'Branch Yard', code: 'YARD');
      await tester.tap(find.text('OpenSheet'));
      await tester.pumpAndSettle();
      expect(find.text(settings.strings.storeOrGodown), findsOneWidget);
      Navigator.of(tester.element(find.byType(AddEditItemSheet))).pop();
      await tester.pumpAndSettle();
    },
  );

  testWidgets(
    'VariantEditorSheet pins Save, collapses More Specs, auto-labels LxWxT, and saves stage & drawing ref',
    (tester) async {
      final settings = SettingsController()..load();
      await settings.setDefaultDimensionUnit(DimensionUnit.mm);
      final khata = KhataReorderController()..load();
      final storeCtrl = StoreController(
        khataController: khata,
        settingsController: settings,
      )..load();
      final st = await storeCtrl.createStore(name: 'Workshop', code: 'WK');
      final item = (await storeCtrl.saveNewItemWithVariant(
        storeId: st.storeId,
        name: 'MS Flat',
        variantLabel: 'Standard',
        initialQty: 2,
      )).item;

      await pumpSheetHost(
        tester,
        settings: settings,
        khata: khata,
        storeCtrl: storeCtrl,
        onOpen: (ctx) => VariantEditorSheet.show(ctx, item: item),
      );

      final saveBtn = find.widgetWithText(FilledButton, 'Save');
      expect(saveBtn, findsOneWidget);
      expect(tester.getRect(saveBtn).bottom, lessThanOrEqualTo(600));
      expect(find.widgetWithText(TextField, 'Diameter'), findsNothing);

      final lenField = find.widgetWithText(TextField, 'Length');
      await tester.ensureVisible(lenField);
      await tester.enterText(lenField, '100');
      await tester.enterText(find.widgetWithText(TextField, 'Width'), '50');
      await tester.enterText(find.widgetWithText(TextField, 'Thickness'), '10');

      final offcutChip = find.widgetWithText(ChoiceChip, 'Offcut');
      await tester.ensureVisible(offcutChip);
      await tester.tap(offcutChip);
      await tester.pumpAndSettle();

      final drawingField = find.widgetWithText(
        TextField,
        'Drawing / Job Ref (Optional)',
      );
      await tester.ensureVisible(drawingField);
      await tester.enterText(drawingField, 'DRG-7');

      await tester.tap(saveBtn);
      await tester.pumpAndSettle();

      final variants = storeCtrl.variantsForItem(item.itemId);
      expect(variants, hasLength(2));
      final added = variants.firstWhere((v) => v.stage == MaterialStage.offcut);
      expect(added.label, '100 x 50 x 10 mm');
      expect(added.drawingRef, 'DRG-7');
    },
  );

  testWidgets(
    'StockMovementSheet hides Rack/Bin on flat transfer and promotes required Party on OUT',
    (tester) async {
      final settings = SettingsController()..load();
      await settings.setFeatureFlag('enableLocationsHierarchy', false);
      await settings.setFeatureFlag('requirePartyOnOut', true);
      final khata = KhataReorderController()..load();
      final storeCtrl = StoreController(
        khataController: khata,
        settingsController: settings,
      )..load();

      final storeA = await storeCtrl.createStore(name: 'Godown A', code: 'GA');
      await storeCtrl.createStore(name: 'Godown B', code: 'GB');
      final pipe = await storeCtrl.saveNewItemWithVariant(
        storeId: storeA.storeId,
        name: 'GI Pipe',
        variantLabel: '1/2"',
        initialQty: 20,
      );
      await khata.saveParty(
        storeId: storeA.storeId,
        name: 'Ramesh',
        role: PartyRole.worker,
      );

      await pumpSheetHost(
        tester,
        settings: settings,
        khata: khata,
        storeCtrl: storeCtrl,
        onOpen: (ctx) => StockMovementSheet.show(
          ctx,
          initialType: MovementType.transferOut,
          item: pipe.item,
          variant: pipe.variant,
        ),
        surface: const Size(400, 760),
      );

      expect(find.text('Destination Store'), findsOneWidget);
      expect(find.textContaining('Godown B'), findsOneWidget);
      expect(find.text('Rack'), findsNothing);
      expect(find.text('Destination Shelf / Bin'), findsNothing);

      final outChip = find.widgetWithText(ChoiceChip, 'Stock OUT');
      await tester.ensureVisible(outChip);
      await tester.tap(outChip);
      await tester.pumpAndSettle();

      expect(find.text('Party / Worker / Supplier'), findsOneWidget);
      expect(
        find.widgetWithText(TextField, 'Note / Cut Details'),
        findsNothing,
      );
    },
  );

  testWidgets(
    'StockMovementSheet captures leftover offcut on OUT and queues auto-reorder with toast',
    (tester) async {
      final settings = SettingsController()..load();
      await settings.setDefaultDimensionUnit(DimensionUnit.mm);
      await settings.setFeatureFlag('autoAddLowStockReorder', true);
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
      final offcutBin = await storeCtrl.saveBin(
        storeId: st.storeId,
        rackId: rack.rackId,
        shelfLabel: 'Offcut Bin',
        binCode: 'RA-OFF',
      );
      final plate = await storeCtrl.saveNewItemWithVariant(
        storeId: st.storeId,
        name: 'MS Plate',
        variantLabel: '1000 x 500 x 15 mm',
        length: 1000,
        width: 500,
        thickness: 15,
        dimensionUnit: DimensionUnit.mm,
        initialQty: 5,
        minStockAlert: 3,
      );

      await pumpSheetHost(
        tester,
        settings: settings,
        khata: khata,
        storeCtrl: storeCtrl,
        onOpen: (ctx) => StockMovementSheet.show(
          ctx,
          initialType: MovementType.outIssue,
          item: plate.item,
          variant: plate.variant,
        ),
        surface: const Size(400, 780),
      );

      final offcutSwitch = find.byType(Switch);
      await tester.ensureVisible(offcutSwitch);
      await tester.tap(offcutSwitch);
      await tester.pumpAndSettle();

      final lenField = find.widgetWithText(TextField, 'Length');
      await tester.ensureVisible(lenField);
      await tester.enterText(lenField, '450');
      await tester.enterText(find.widgetWithText(TextField, 'Width'), '200');
      await tester.enterText(find.widgetWithText(TextField, 'Thickness'), '15');

      final offcutQty = find.widgetWithText(TextField, 'Leftover Qty');
      await tester.ensureVisible(offcutQty);
      await tester.enterText(offcutQty, '1');

      final binDropdown = find.byKey(
        ValueKey<String>('bin-${st.storeId}-${rack.rackId}-'),
      );
      await tester.ensureVisible(binDropdown);
      await tester.tap(binDropdown);
      await tester.pumpAndSettle();
      final offcutBinOption = find.text('RA-OFF • Offcut Bin').last;
      await tester.ensureVisible(offcutBinOption);
      await tester.tap(offcutBinOption);
      await tester.pumpAndSettle();

      await tester.tap(find.widgetWithText(FilledButton, 'Save'));
      await tester.pumpAndSettle();

      expect(storeCtrl.variantById(plate.variant.variantId)?.quantity, 4);
      final offcuts = storeCtrl
          .variantsForItem(plate.item.itemId)
          .where((v) => v.stage == MaterialStage.offcut)
          .toList();
      expect(offcuts, hasLength(1));
      expect(offcuts.single.binId, offcutBin.binId);
      expect(offcuts.single.length, 450);
      expect(offcuts.single.width, 200);
      expect(offcuts.single.thickness, 15);
      expect(offcuts.single.quantity, 1);
      expect(
        find.textContaining('Leftover offcut saved as a new variant'),
        findsOneWidget,
      );

      // Second OUT drops quantity from 4 -> 2 (<= minStockAlert 3) triggering auto-reorder.
      await tester.tap(find.text('OpenSheet'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).first, '2');
      await tester.tap(find.widgetWithText(FilledButton, 'Save'));
      await tester.pumpAndSettle();

      expect(storeCtrl.variantById(plate.variant.variantId)?.quantity, 2);
      expect(
        find.textContaining('Low stock alert: added to Reorder List'),
        findsOneWidget,
      );
      final reorders = khata.reorderItemsForStore(st.storeId, isDone: false);
      expect(reorders.any((r) => r.variantId == plate.variant.variantId), true);
    },
  );

  testWidgets(
    'StockMovementSheet prefills 0 on Adjustment and syncs Return IN bin with Unassigned override',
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
      final zeroPlate = await storeCtrl.saveNewItemWithVariant(
        storeId: st.storeId,
        name: 'Zero Plate',
        binId: bin.binId,
        variantLabel: '100x50',
        initialQty: 0,
      );

      await pumpSheetHost(
        tester,
        settings: settings,
        khata: khata,
        storeCtrl: storeCtrl,
        onOpen: (ctx) => StockMovementSheet.show(
          ctx,
          initialType: MovementType.adjustment,
          item: zeroPlate.item,
          variant: zeroPlate.variant,
        ),
        surface: const Size(400, 760),
      );

      final targetField = tester.widget<TextField>(
        find.widgetWithText(TextField, settings.strings.targetQtyLabel),
      );
      expect(targetField.controller?.text, '0');

      final returnChip = find.widgetWithText(ChoiceChip, 'Return IN');
      await tester.ensureVisible(returnChip);
      await tester.tap(returnChip);
      await tester.pumpAndSettle();
      expect(find.text('RA-S1 • S1'), findsOneWidget);

      final binDropdown = find.byKey(
        ValueKey<String>('bin-${st.storeId}-${rack.rackId}-${bin.binId}'),
      );
      await tester.ensureVisible(binDropdown);
      await tester.tap(binDropdown);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Unassigned').last);
      await tester.pumpAndSettle();

      await tester.enterText(
        find.widgetWithText(TextField, settings.strings.quantityLabel),
        '3',
      );
      await tester.tap(find.widgetWithText(FilledButton, 'Save'));
      await tester.pumpAndSettle();

      expect(storeCtrl.variantById(zeroPlate.variant.variantId)?.quantity, 0);
      final unassigned = storeCtrl
          .variantsForItem(zeroPlate.item.itemId)
          .firstWhere((v) => v.binId.isEmpty);
      expect(unassigned.quantity, 3);
    },
  );
}
