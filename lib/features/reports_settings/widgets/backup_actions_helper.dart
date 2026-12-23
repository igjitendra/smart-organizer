import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:smart_organizer/core/widgets/express_card.dart';
import 'package:smart_organizer/features/khata_reorder/state/khata_reorder_controller.dart';
import 'package:smart_organizer/features/reports_settings/state/settings_controller.dart';
import 'package:smart_organizer/features/stock/state/store_controller.dart';
import 'package:smart_organizer/services/backup_service.dart';

/// Shared `.zip` backup export and restore handlers used by both [SettingsPage] and [ReportsSettingsPage].
abstract final class BackupActionsHelper {
  /// Exports a full `.zip` backup and shares it, managing busy state and toast feedback.
  static Future<void> exportZip(
    BuildContext context, {
    required ValueChanged<bool> onBusyChanged,
  }) async {
    final strings = context.read<SettingsController>().strings;
    onBusyChanged(true);
    try {
      await BackupService.exportAndShareZip();
      if (context.mounted) {
        AppToast.show(context, strings.backupExported);
      }
    } catch (_) {
      if (context.mounted) {
        AppToast.show(context, strings.restoreFailed, isError: true);
      }
    } finally {
      if (context.mounted) {
        onBusyChanged(false);
      }
    }
  }

  /// Picks and restores a `.zip` backup, reloading all controllers on success.
  static Future<void> restoreZip(
    BuildContext context, {
    required ValueChanged<bool> onBusyChanged,
  }) async {
    final settings = context.read<SettingsController>();
    final storeCtrl = context.read<StoreController>();
    final khataCtrl = context.read<KhataReorderController>();
    final strings = settings.strings;

    onBusyChanged(true);
    try {
      final restored = await BackupService.pickAndRestoreBackup();
      if (!restored || !context.mounted) return;
      settings.load();
      khataCtrl.load();
      storeCtrl.load();
      AppToast.show(context, settings.strings.restoreSuccess);
    } catch (_) {
      if (context.mounted) {
        AppToast.show(context, strings.restoreFailed, isError: true);
      }
    } finally {
      if (context.mounted) {
        onBusyChanged(false);
      }
    }
  }
}
