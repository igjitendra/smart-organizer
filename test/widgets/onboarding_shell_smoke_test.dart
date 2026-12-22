import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';
import 'package:provider/provider.dart';
import 'package:smart_organizer/app/floating_nav_bar.dart';
import 'package:smart_organizer/app/smart_organizer_app.dart';
import 'package:smart_organizer/core/database/local_store.dart';
import 'package:smart_organizer/features/khata_reorder/state/khata_reorder_controller.dart';
import 'package:smart_organizer/features/reports_settings/state/settings_controller.dart';
import 'package:smart_organizer/features/stock/state/store_controller.dart';

void main() {
  late Directory tempDir;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('so_onb_test_');
    await LocalStore.init(testDir: tempDir.path);
  });

  tearDown(() async {
    await Hive.close();
    if (tempDir.existsSync()) await tempDir.delete(recursive: true);
  });

  Widget buildApp({
    required SettingsController settings,
    required KhataReorderController khata,
    required StoreController store,
  }) {
    return MultiProvider(
      providers: <ChangeNotifierProvider<ChangeNotifier>>[
        ChangeNotifierProvider<SettingsController>.value(value: settings),
        ChangeNotifierProvider<KhataReorderController>.value(value: khata),
        ChangeNotifierProvider<StoreController>.value(value: store),
      ],
      child: const SmartOrganizerApp(),
    );
  }

  testWidgets(
    '4-step Company onboarding creates multiple raw material locations and transitions into HomeShell',
    (tester) async {
      final settings = SettingsController()..load();
      final khata = KhataReorderController()..load();
      final store = StoreController(
        khataController: khata,
        settingsController: settings,
      )..load();

      await tester.pumpWidget(
        buildApp(settings: settings, khata: khata, store: store),
      );
      await tester.pumpAndSettle();

      // Step 0 -> Step 1
      await tester.tap(find.text('Next'));
      await tester.pumpAndSettle();

      // Step 1: Create Company
      expect(find.text('Create Company'), findsOneWidget);
      expect(find.text('Create Shop'), findsOneWidget);
      await tester.tap(find.text('Create Company'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byType(TextField).first,
        'Bharat Fabrication Co',
      );
      await tester.tap(find.text('Next'));
      await tester.pumpAndSettle();

      // Step 2: Add extra raw-material location
      await tester.tap(find.textContaining('Cutting / Fabrication Bay'));
      await tester.pumpAndSettle();
      expect(find.text('Configured Places (3)'), findsOneWidget);
      await tester.tap(find.text('Next'));
      await tester.pumpAndSettle();

      // Step 3: Start Organizing
      await tester.tap(find.text('Start Organizing'));
      await tester.pumpAndSettle();

      expect(settings.onboardingDone, isTrue);
      expect(settings.businessType, BusinessType.company);
      expect(settings.companyName, 'Bharat Fabrication Co');
      expect(settings.isAllLocationsSelected, isTrue);
      expect(store.activeStores.length, 3);
      expect(find.byType(FloatingNavBar), findsOneWidget);

      // Switch all 4 bottom nav tabs
      await tester.tap(find.text('Locations'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Khata'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Reports'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Stock'));
      await tester.pumpAndSettle();
    },
  );
}
