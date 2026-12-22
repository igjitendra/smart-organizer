import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:smart_organizer/app/smart_organizer_app.dart';
import 'package:smart_organizer/core/database/local_store.dart';
import 'package:smart_organizer/features/khata_reorder/state/khata_reorder_controller.dart';
import 'package:smart_organizer/features/reports_settings/state/settings_controller.dart';
import 'package:smart_organizer/features/stock/state/store_controller.dart';
import 'package:smart_organizer/services/photo_proof_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await LocalStore.init();

  final settingsController = SettingsController()..load();
  final khataController = KhataReorderController()..load();
  final storeController = StoreController(
    khataController: khataController,
    settingsController: settingsController,
    onCleanupPhotos: (paths) => PhotoProofService.deleteOrphanedPhotos(paths),
  )..load();

  runApp(
    MultiProvider(
      providers: <ChangeNotifierProvider<ChangeNotifier>>[
        ChangeNotifierProvider<SettingsController>.value(
          value: settingsController,
        ),
        ChangeNotifierProvider<KhataReorderController>.value(
          value: khataController,
        ),
        ChangeNotifierProvider<StoreController>.value(value: storeController),
      ],
      child: const SmartOrganizerApp(),
    ),
  );
}
