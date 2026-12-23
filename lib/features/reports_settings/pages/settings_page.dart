import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';
import 'package:smart_organizer/app/theme/app_tokens.dart';
import 'package:smart_organizer/core/motion/express_motion.dart';
import 'package:smart_organizer/core/utils/formatters.dart';
import 'package:smart_organizer/core/widgets/express_card.dart';
import 'package:smart_organizer/features/locations_sync/widgets/manage_store_sheet.dart';
import 'package:smart_organizer/features/reports_settings/state/settings_controller.dart';
import 'package:smart_organizer/features/reports_settings/widgets/backup_actions_helper.dart';
import 'package:smart_organizer/features/reports_settings/widgets/settings_appearance_card.dart';
import 'package:smart_organizer/features/reports_settings/widgets/settings_dialogs.dart';
import 'package:smart_organizer/features/reports_settings/widgets/setup_guide_sheet.dart';
import 'package:smart_organizer/features/stock/data/stock_unit.dart';
import 'package:smart_organizer/features/stock/state/store_controller.dart';

/// Reusable Settings gear icon button matching Lebar Book's header style.
class SettingsIconButton extends StatelessWidget {
  const SettingsIconButton({super.key});

  @override
  Widget build(BuildContext context) {
    final strings = context.watch<SettingsController>().strings;
    final tokens = context.tokens;
    final scheme = context.colors;

    return ExpressSquish(
      haptic: true,
      scale: 0.92,
      onTap: () => SettingsPage.open(context),
      child: Tooltip(
        message: strings.settingsTitle,
        child: Container(
          width: 42,
          height: 42,
          decoration: BoxDecoration(
            color: scheme.surfaceContainer,
            borderRadius: BorderRadius.circular(13),
            border: Border.all(color: tokens.cardBorder),
          ),
          child: Icon(LucideIcons.settings, size: 20, color: scheme.onSurface),
        ),
      ),
    );
  }
}

/// Complete Settings & Customization control center with ON/OFF feature toggles,
/// business/multi-location management, setup guide, presets, appearance, lock, and backup.
class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key});

  static Future<void> open(BuildContext context) {
    return Navigator.of(context)
        .push(MaterialPageRoute<void>(builder: (_) => const SettingsPage()));
  }

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  bool _busyBackup = false;

  Future<void> _editBusinessProfile(SettingsController settings) async {
    final res =
        await showDialog<({BusinessType type, String name, String owner})>(
          context: context,
          builder: (_) => BusinessProfileDialog(
            initialType: settings.businessType,
            initialName: settings.companyName,
            initialOwner: settings.userName,
          ),
        );
    if (res != null && mounted) {
      await settings.setBusinessProfile(
        businessType: res.type,
        businessName: res.name,
        userName: res.owner,
      );
    }
  }

  Future<void> _editCurrency(SettingsController settings) async {
    final res = await showDialog<String>(
      context: context,
      builder: (_) => CurrencyDialog(initialSymbol: settings.currencySymbol),
    );
    if (res != null && mounted) {
      await settings.setCurrencySymbol(res);
    }
  }

  Future<void> _editDefaultsDialog(SettingsController settings) async {
    final res =
        await showDialog<
          ({
            StockUnit unit,
            DimensionUnit dimUnit,
            String customLabel,
            double minAlert,
            List<double> presets,
          })
        >(
          context: context,
          builder: (_) => DefaultsDialog(
            initialUnit: settings.defaultUnit,
            initialDimUnit: settings.defaultDimensionUnit,
            initialCustomLabel: settings.defaultCustomUnitLabel,
            initialMinAlert: settings.defaultMinStockAlert,
            initialPresets: settings.quickQtyPresets,
          ),
        );
    if (res != null && mounted) {
      await settings.setDefaultUnit(res.unit, customLabel: res.customLabel);
      await settings.setDefaultDimensionUnit(res.dimUnit);
      await settings.setDefaultMinStockAlert(res.minAlert);
      if (res.presets.isNotEmpty) {
        await settings.setQuickQtyPresets(res.presets);
      }
    }
  }

  Future<void> _manageCategoriesSheet(BuildContext context) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => const ManageCategoriesSheet(),
    );
  }

  void _setBusyBackup(bool busy) {
    if (mounted) setState(() => _busyBackup = busy);
  }

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsController>();
    final storeCtrl = context.watch<StoreController>();
    final strings = settings.strings;
    final tokens = context.tokens;
    final scheme = context.colors;

    final businessTitle = settings.companyName.isNotEmpty
        ? settings.companyName
        : (settings.businessType == BusinessType.company
              ? strings.createCompanyLabel
              : strings.createShopLabel);

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 4,
        leading: IconButton(
          onPressed: () => Navigator.of(context).pop(),
          icon: const Icon(LucideIcons.arrowLeft, size: 20),
        ),
        title: Row(
          children: <Widget>[
            Icon(LucideIcons.settings, size: 19, color: scheme.primary),
            const SizedBox(width: 8),
            Text(
              strings.settingsTitle,
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900),
            ),
          ],
        ),
      ),
      body: SafeArea(
        top: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 36),
          children: <Widget>[
            SettingsSectionHeader(
              icon: LucideIcons.building2,
              text: strings.settingsBusinessSection,
            ),
            const SizedBox(height: 8),
            ExpressGroup(
              children: <Widget>[
                ExpressGroupTile(
                  icon: settings.businessType == BusinessType.company
                      ? LucideIcons.factory
                      : LucideIcons.store,
                  tint: scheme.primary,
                  title: businessTitle,
                  subtitle:
                      '${settings.businessType == BusinessType.company ? strings.createCompanyLabel : strings.createShopLabel}'
                      '${settings.userName.isNotEmpty ? ' • ${settings.userName}' : ''}',
                  trailing: const Icon(LucideIcons.pencil, size: 17),
                  onTap: () => _editBusinessProfile(settings),
                ),
                ExpressGroupTile(
                  icon: LucideIcons.warehouse,
                  tint: tokens.proof,
                  title: strings.storeOrGodown,
                  subtitle:
                      '${storeCtrl.activeStores.length} ${strings.allLocationsLabel}',
                  onTap: () => ManageStoreSheet.show(context),
                ),
                ExpressGroupTile(
                  icon: LucideIcons.layers,
                  tint: tokens.inStock,
                  title: strings.viewSetupGuideTitle,
                  subtitle: strings.viewSetupGuideSubtitle,
                  onTap: () => SetupGuideSheet.show(context),
                ),
              ],
            ),
            const SizedBox(height: 18),
            SettingsSectionHeader(
              icon: LucideIcons.toggleRight,
              text: strings.settingsFeaturesSection,
            ),
            const SizedBox(height: 8),
            ExpressGroup(
              children: <Widget>[
                SettingsFeatureToggleTile(
                  icon: LucideIcons.mapPin,
                  tint: tokens.proof,
                  title: strings.featLocations,
                  subtitle: strings.featLocationsDesc,
                  value: settings.enableLocationsHierarchy,
                  onChanged: (v) =>
                      settings.setFeatureFlag('enableLocationsHierarchy', v),
                ),
                SettingsFeatureToggleTile(
                  icon: LucideIcons.ruler,
                  tint: scheme.primary,
                  title: strings.featSizeVariants,
                  subtitle: strings.featSizeVariantsDesc,
                  value: settings.enableSizeVariants,
                  onChanged: (v) =>
                      settings.setFeatureFlag('enableSizeVariants', v),
                ),
                SettingsFeatureToggleTile(
                  icon: LucideIcons.layers,
                  tint: tokens.lowStock,
                  title: strings.featOffcutTracking,
                  subtitle: strings.featOffcutTrackingDesc,
                  value: settings.enableOffcutTracking,
                  onChanged: (v) =>
                      settings.setFeatureFlag('enableOffcutTracking', v),
                ),
                SettingsFeatureToggleTile(
                  icon: LucideIcons.search,
                  tint: scheme.primary,
                  title: strings.featFitFinder,
                  subtitle: strings.featFitFinderDesc,
                  value: settings.enableDimensionFitSearch,
                  onChanged: (v) =>
                      settings.setFeatureFlag('enableDimensionFitSearch', v),
                ),
                SettingsFeatureToggleTile(
                  icon: LucideIcons.fileText,
                  tint: tokens.proof,
                  title: strings.featDrawingRef,
                  subtitle: strings.featDrawingRefDesc,
                  value: settings.enableDrawingRefField,
                  onChanged: (v) =>
                      settings.setFeatureFlag('enableDrawingRefField', v),
                ),
                SettingsFeatureToggleTile(
                  icon: LucideIcons.camera,
                  tint: tokens.transfer,
                  title: strings.featPhotoProofs,
                  subtitle: strings.featPhotoProofsDesc,
                  value: settings.enablePhotoProofs,
                  onChanged: (v) =>
                      settings.setFeatureFlag('enablePhotoProofs', v),
                ),
                SettingsFeatureToggleTile(
                  icon: LucideIcons.handCoins,
                  tint: tokens.lowStock,
                  title: strings.featPartyKhata,
                  subtitle: strings.featPartyKhataDesc,
                  value: settings.enablePartyKhata,
                  onChanged: (v) =>
                      settings.setFeatureFlag('enablePartyKhata', v),
                ),
                SettingsFeatureToggleTile(
                  icon: LucideIcons.listChecks,
                  tint: tokens.outOfStock,
                  title: strings.featReorder,
                  subtitle: strings.featReorderDesc,
                  value: settings.enableReorderChecklist,
                  onChanged: (v) =>
                      settings.setFeatureFlag('enableReorderChecklist', v),
                ),
                SettingsFeatureToggleTile(
                  icon: LucideIcons.qrCode,
                  tint: scheme.primary,
                  title: strings.featQr,
                  subtitle: strings.featQrDesc,
                  value: settings.enableQrScanner,
                  onChanged: (v) =>
                      settings.setFeatureFlag('enableQrScanner', v),
                ),
                SettingsFeatureToggleTile(
                  icon: LucideIcons.wifi,
                  tint: tokens.inStock,
                  title: strings.featLanSync,
                  subtitle: strings.featLanSyncDesc,
                  value: settings.enableLanSync,
                  onChanged: (v) => settings.setFeatureFlag('enableLanSync', v),
                ),
                SettingsFeatureToggleTile(
                  icon: LucideIcons.fileText,
                  tint: tokens.proof,
                  title: strings.featPdf,
                  subtitle: strings.featPdfDesc,
                  value: settings.enablePdfReports,
                  onChanged: (v) =>
                      settings.setFeatureFlag('enablePdfReports', v),
                ),
                SettingsFeatureToggleTile(
                  icon: LucideIcons.indianRupee,
                  tint: tokens.inStock,
                  title: strings.featPricing,
                  subtitle: strings.featPricingDesc,
                  value: settings.enablePricingValuation,
                  onChanged: (v) =>
                      settings.setFeatureFlag('enablePricingValuation', v),
                ),
              ],
            ),
            const SizedBox(height: 18),
            SettingsSectionHeader(
              icon: LucideIcons.slidersHorizontal,
              text: strings.settingsSystemSection,
            ),
            const SizedBox(height: 8),
            ExpressGroup(
              children: <Widget>[
                SettingsQuickPresetsCard(settings: settings),
                SettingsFeatureToggleTile(
                  icon: LucideIcons.userCheck,
                  tint: tokens.lowStock,
                  title: strings.ruleRequireParty,
                  value: settings.requirePartyOnOut,
                  onChanged: (v) =>
                      settings.setFeatureFlag('requirePartyOnOut', v),
                ),
                SettingsFeatureToggleTile(
                  icon: LucideIcons.bellRing,
                  tint: tokens.lowStock,
                  title: strings.ruleAutoReorder,
                  value: settings.autoAddLowStockReorder,
                  onChanged: (v) =>
                      settings.setFeatureFlag('autoAddLowStockReorder', v),
                ),
                SettingsFeatureToggleTile(
                  icon: LucideIcons.layoutList,
                  tint: tokens.muted,
                  title: strings.ruleCompactView,
                  value: settings.compactView,
                  onChanged: (v) => settings.setFeatureFlag('compactView', v),
                ),
                ExpressGroupTile(
                  icon: LucideIcons.coins,
                  tint: scheme.primary,
                  title: strings.currencyLabel,
                  subtitle: settings.currencySymbol,
                  onTap: () => _editCurrency(settings),
                ),
                ExpressGroupTile(
                  icon: LucideIcons.scale,
                  tint: tokens.proof,
                  title: strings.settingsCategoriesSection,
                  subtitle:
                      '${strings.unitLabel(settings.defaultUnit, settings.defaultCustomUnitLabel)} • ${settings.defaultDimensionUnit.name} • ${settings.quickQtyPresets.map((p) => AppFormatters.formatNumber(p)).join(', ')}',
                  onTap: () => _editDefaultsDialog(settings),
                ),
                ExpressGroupTile(
                  icon: LucideIcons.tags,
                  tint: tokens.inStock,
                  title: strings.manageCategoriesTitle,
                  subtitle:
                      '${storeCtrl.categories.length} ${strings.activeCategoriesSuffix}',
                  onTap: () => _manageCategoriesSheet(context),
                ),
                ExpressGroupTile(
                  icon: LucideIcons.rotateCcw,
                  tint: tokens.outOfStock,
                  title: strings.resetDefaultsBtn,
                  onTap: () => settings.resetFeatureDefaults(),
                ),
              ],
            ),
            const SizedBox(height: 18),
            SettingsSectionHeader(
              icon: LucideIcons.palette,
              text: strings.settingsAppearanceSection,
            ),
            const SizedBox(height: 8),
            ExpressGroup(
              children: <Widget>[
                SettingsAppearanceCard(settings: settings),
                SettingsFeatureToggleTile(
                  icon: LucideIcons.lock,
                  tint: scheme.primary,
                  title: strings.appLockLabel,
                  value: settings.appLockEnabled,
                  onChanged: (v) => settings.setAppLock(v),
                ),
                ExpressGroupTile(
                  icon: LucideIcons.download,
                  tint: tokens.inStock,
                  title: strings.backupExportTitle,
                  busy: _busyBackup,
                  onTap: () => BackupActionsHelper.exportZip(
                    context,
                    onBusyChanged: _setBusyBackup,
                  ),
                ),
                ExpressGroupTile(
                  icon: LucideIcons.upload,
                  tint: tokens.proof,
                  title: strings.backupRestoreTitle,
                  busy: _busyBackup,
                  onTap: () => BackupActionsHelper.restoreZip(
                    context,
                    onBusyChanged: _setBusyBackup,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
