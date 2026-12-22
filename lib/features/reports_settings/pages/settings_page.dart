import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';
import 'package:smart_organizer/app/theme/app_palette.dart';
import 'package:smart_organizer/app/theme/app_tokens.dart';
import 'package:smart_organizer/core/motion/express_motion.dart';
import 'package:smart_organizer/core/utils/formatters.dart';
import 'package:smart_organizer/core/widgets/express_card.dart';
import 'package:smart_organizer/features/khata_reorder/state/khata_reorder_controller.dart';
import 'package:smart_organizer/features/locations_sync/widgets/manage_store_sheet.dart';
import 'package:smart_organizer/features/reports_settings/state/settings_controller.dart';
import 'package:smart_organizer/features/stock/data/material_category.dart';
import 'package:smart_organizer/features/stock/data/size_variant.dart';
import 'package:smart_organizer/features/stock/data/stock_unit.dart';
import 'package:smart_organizer/features/stock/state/store_controller.dart';
import 'package:smart_organizer/services/backup_service.dart';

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
/// business/multi-location management, category/unit customization, appearance, lock, and backup.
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
    final strings = settings.strings;
    final nameCtrl = TextEditingController(text: settings.companyName);
    final ownerCtrl = TextEditingController(text: settings.userName);
    var type = settings.businessType;

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setStateDialog) => AlertDialog(
          title: Text(strings.settingsBusinessSection),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              SegmentedButton<BusinessType>(
                showSelectedIcon: false,
                segments: <ButtonSegment<BusinessType>>[
                  ButtonSegment<BusinessType>(
                    value: BusinessType.company,
                    label: Text(strings.createCompanyLabel),
                  ),
                  ButtonSegment<BusinessType>(
                    value: BusinessType.shop,
                    label: Text(strings.createShopLabel),
                  ),
                ],
                selected: <BusinessType>{type},
                onSelectionChanged: (v) => setStateDialog(() => type = v.first),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: nameCtrl,
                decoration: InputDecoration(
                  labelText: strings.businessNameLabel,
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: ownerCtrl,
                decoration: InputDecoration(
                  labelText: strings.ownerManagerLabel,
                ),
              ),
            ],
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: Text(strings.cancel),
            ),
            FilledButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              child: Text(strings.save),
            ),
          ],
        ),
      ),
    );
    if (ok == true && mounted) {
      await settings.setBusinessProfile(
        businessType: type,
        businessName: nameCtrl.text,
        userName: ownerCtrl.text,
      );
    }
  }

  Future<void> _editCurrency(SettingsController settings) async {
    final strings = settings.strings;
    final ctrl = TextEditingController(text: settings.currencySymbol);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(strings.currencyLabel),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Wrap(
              spacing: 8,
              children: <Widget>[
                for (final sym in const <String>[
                  '\u20B9',
                  'Rs.',
                  r'$',
                  '€',
                  '£',
                ])
                  ActionChip(
                    label: Text(sym),
                    onPressed: () => ctrl.text = sym,
                  ),
              ],
            ),
            const SizedBox(height: 10),
            TextField(
              controller: ctrl,
              decoration: InputDecoration(labelText: strings.currencyLabel),
            ),
          ],
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(strings.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(strings.save),
          ),
        ],
      ),
    );
    if (ok == true && mounted) {
      await settings.setCurrencySymbol(ctrl.text);
    }
  }

  Future<void> _editDefaultsDialog(SettingsController settings) async {
    final strings = settings.strings;
    var unit = settings.defaultUnit;
    var dimUnit = settings.defaultDimensionUnit;
    final customCtrl = TextEditingController(
      text: settings.defaultCustomUnitLabel,
    );
    final minCtrl = TextEditingController(
      text: settings.defaultMinStockAlert > 0
          ? settings.defaultMinStockAlert.toString()
          : '0',
    );
    final presetsCtrl = TextEditingController(
      text: settings.quickQtyPresets
          .map((p) => AppFormatters.formatNumber(p))
          .join(', '),
    );

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setStateDialog) => AlertDialog(
          title: Text(strings.settingsCategoriesSection),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                DropdownButtonFormField<StockUnit>(
                  initialValue: unit,
                  decoration: InputDecoration(
                    labelText: strings.defaultUnitLabel,
                  ),
                  items: <DropdownMenuItem<StockUnit>>[
                    for (final u in StockUnit.values)
                      DropdownMenuItem<StockUnit>(
                        value: u,
                        child: Text(strings.unitLabel(u)),
                      ),
                  ],
                  onChanged: (v) {
                    if (v != null) setStateDialog(() => unit = v);
                  },
                ),
                if (unit == StockUnit.custom) ...<Widget>[
                  const SizedBox(height: 8),
                  TextField(
                    controller: customCtrl,
                    decoration: InputDecoration(
                      labelText: strings.customUnitField,
                    ),
                  ),
                ],
                const SizedBox(height: 8),
                DropdownButtonFormField<DimensionUnit>(
                  initialValue: dimUnit,
                  decoration: const InputDecoration(
                    labelText: 'Default Dimension Unit',
                  ),
                  items: <DropdownMenuItem<DimensionUnit>>[
                    for (final d in DimensionUnit.values)
                      DropdownMenuItem<DimensionUnit>(
                        value: d,
                        child: Text(d.name),
                      ),
                  ],
                  onChanged: (v) {
                    if (v != null) setStateDialog(() => dimUnit = v);
                  },
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: minCtrl,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: InputDecoration(labelText: strings.minAlertLabel),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: presetsCtrl,
                  decoration: InputDecoration(
                    labelText: strings.quickPresetsLabel,
                  ),
                ),
              ],
            ),
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: Text(strings.cancel),
            ),
            FilledButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              child: Text(strings.save),
            ),
          ],
        ),
      ),
    );
    if (ok == true && mounted) {
      await settings.setDefaultUnit(unit, customLabel: customCtrl.text);
      await settings.setDefaultDimensionUnit(dimUnit);
      final minVal = double.tryParse(minCtrl.text.trim()) ?? 0.0;
      await settings.setDefaultMinStockAlert(minVal);
      final parsedPresets = presetsCtrl.text
          .split(',')
          .map((s) => double.tryParse(s.trim()))
          .whereType<double>()
          .toList();
      if (parsedPresets.isNotEmpty) {
        await settings.setQuickQtyPresets(parsedPresets);
      }
    }
  }

  Future<void> _manageCategoriesSheet(
    BuildContext context,
    StoreController storeCtrl,
    SettingsController settings,
  ) async {
    final strings = settings.strings;
    final enCtrl = TextEditingController();
    final hiCtrl = TextEditingController();

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => Padding(
        padding: EdgeInsets.only(
          left: 16,
          right: 16,
          bottom: MediaQuery.viewInsetsOf(ctx).bottom + 20,
        ),
        child: Consumer<StoreController>(
          builder: (ctx, sc, _) => SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Text(
                  strings.manageCategoriesTitle,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: <Widget>[
                    Expanded(
                      child: TextField(
                        controller: enCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Name (English)',
                          isDense: true,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: hiCtrl,
                        decoration: const InputDecoration(
                          labelText: 'नाम (Hindi)',
                          isDense: true,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: <Widget>[
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: () async {
                          final en = enCtrl.text.trim();
                          if (en.isEmpty) return;
                          await sc.saveCategory(
                            nameEn: en,
                            nameHi: hiCtrl.text.trim(),
                            sortOrder: sc.categories.length + 1,
                          );
                          enCtrl.clear();
                          hiCtrl.clear();
                        },
                        icon: const Icon(LucideIcons.plus, size: 16),
                        label: Text(strings.add),
                      ),
                    ),
                    const SizedBox(width: 8),
                    OutlinedButton(
                      onPressed: () async {
                        for (final preset
                            in MaterialCategory.builtInPresets()) {
                          if (sc.categoryById(preset.categoryId) == null) {
                            await sc.saveCategory(
                              categoryId: preset.categoryId,
                              nameEn: preset.nameEn,
                              nameHi: preset.nameHi,
                              iconKey: preset.iconKey,
                              colorHex: preset.colorHex,
                              isBuiltIn: true,
                              sortOrder: preset.sortOrder,
                            );
                          }
                        }
                      },
                      child: Text(strings.restoreDefaultCats),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                ExpressGroup(
                  children: <Widget>[
                    for (final cat in sc.categories)
                      ExpressGroupTile(
                        icon: LucideIcons.tag,
                        title: strings.categoryName(cat),
                        subtitle: cat.nameEn,
                        trailing: IconButton(
                          onPressed: sc.categories.length <= 1
                              ? null
                              : () => sc.deleteCategory(cat.categoryId),
                          icon: const Icon(LucideIcons.trash2, size: 17),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _exportBackup() async {
    final strings = context.read<SettingsController>().strings;
    setState(() => _busyBackup = true);
    try {
      await BackupService.exportAndShareZip();
      if (mounted) AppToast.show(context, strings.backupExported);
    } catch (_) {
      if (mounted) AppToast.show(context, strings.restoreFailed, isError: true);
    } finally {
      if (mounted) setState(() => _busyBackup = false);
    }
  }

  Future<void> _restoreBackup() async {
    final settings = context.read<SettingsController>();
    final storeCtrl = context.read<StoreController>();
    final khataCtrl = context.read<KhataReorderController>();
    final strings = settings.strings;

    setState(() => _busyBackup = true);
    try {
      final restored = await BackupService.pickAndRestoreBackup();
      if (!restored || !mounted) return;
      settings.load();
      khataCtrl.load();
      storeCtrl.load();
      AppToast.show(context, settings.strings.restoreSuccess);
    } catch (_) {
      if (mounted) AppToast.show(context, strings.restoreFailed, isError: true);
    } finally {
      if (mounted) setState(() => _busyBackup = false);
    }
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
            _SectionHeader(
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
              ],
            ),
            const SizedBox(height: 18),
            _SectionHeader(
              icon: LucideIcons.toggleRight,
              text: strings.settingsFeaturesSection,
            ),
            const SizedBox(height: 8),
            ExpressGroup(
              children: <Widget>[
                _FeatureToggleTile(
                  icon: LucideIcons.mapPin,
                  tint: tokens.proof,
                  title: strings.featLocations,
                  subtitle: strings.featLocationsDesc,
                  value: settings.enableLocationsHierarchy,
                  onChanged: (v) =>
                      settings.setFeatureFlag('enableLocationsHierarchy', v),
                ),
                _FeatureToggleTile(
                  icon: LucideIcons.ruler,
                  tint: scheme.primary,
                  title: strings.featSizeVariants,
                  subtitle: strings.featSizeVariantsDesc,
                  value: settings.enableSizeVariants,
                  onChanged: (v) =>
                      settings.setFeatureFlag('enableSizeVariants', v),
                ),
                _FeatureToggleTile(
                  icon: LucideIcons.camera,
                  tint: tokens.transfer,
                  title: strings.featPhotoProofs,
                  subtitle: strings.featPhotoProofsDesc,
                  value: settings.enablePhotoProofs,
                  onChanged: (v) =>
                      settings.setFeatureFlag('enablePhotoProofs', v),
                ),
                _FeatureToggleTile(
                  icon: LucideIcons.handCoins,
                  tint: tokens.lowStock,
                  title: strings.featPartyKhata,
                  subtitle: strings.featPartyKhataDesc,
                  value: settings.enablePartyKhata,
                  onChanged: (v) =>
                      settings.setFeatureFlag('enablePartyKhata', v),
                ),
                _FeatureToggleTile(
                  icon: LucideIcons.listChecks,
                  tint: tokens.outOfStock,
                  title: strings.featReorder,
                  subtitle: strings.featReorderDesc,
                  value: settings.enableReorderChecklist,
                  onChanged: (v) =>
                      settings.setFeatureFlag('enableReorderChecklist', v),
                ),
                _FeatureToggleTile(
                  icon: LucideIcons.qrCode,
                  tint: scheme.primary,
                  title: strings.featQr,
                  subtitle: strings.featQrDesc,
                  value: settings.enableQrScanner,
                  onChanged: (v) =>
                      settings.setFeatureFlag('enableQrScanner', v),
                ),
                _FeatureToggleTile(
                  icon: LucideIcons.wifi,
                  tint: tokens.inStock,
                  title: strings.featLanSync,
                  subtitle: strings.featLanSyncDesc,
                  value: settings.enableLanSync,
                  onChanged: (v) => settings.setFeatureFlag('enableLanSync', v),
                ),
                _FeatureToggleTile(
                  icon: LucideIcons.fileText,
                  tint: tokens.proof,
                  title: strings.featPdf,
                  subtitle: strings.featPdfDesc,
                  value: settings.enablePdfReports,
                  onChanged: (v) =>
                      settings.setFeatureFlag('enablePdfReports', v),
                ),
                _FeatureToggleTile(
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
            _SectionHeader(
              icon: LucideIcons.slidersHorizontal,
              text: strings.settingsSystemSection,
            ),
            const SizedBox(height: 8),
            ExpressGroup(
              children: <Widget>[
                _FeatureToggleTile(
                  icon: LucideIcons.userCheck,
                  tint: tokens.lowStock,
                  title: strings.ruleRequireParty,
                  value: settings.requirePartyOnOut,
                  onChanged: (v) =>
                      settings.setFeatureFlag('requirePartyOnOut', v),
                ),
                _FeatureToggleTile(
                  icon: LucideIcons.bellRing,
                  tint: tokens.lowStock,
                  title: strings.ruleAutoReorder,
                  value: settings.autoAddLowStockReorder,
                  onChanged: (v) =>
                      settings.setFeatureFlag('autoAddLowStockReorder', v),
                ),
                _FeatureToggleTile(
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
                      '${strings.unitLabel(settings.defaultUnit, settings.defaultCustomUnitLabel)} • ${settings.defaultDimensionUnit.name} • Presets: ${settings.quickQtyPresets.map((p) => AppFormatters.formatNumber(p)).join(', ')}',
                  onTap: () => _editDefaultsDialog(settings),
                ),
                ExpressGroupTile(
                  icon: LucideIcons.tags,
                  tint: tokens.inStock,
                  title: strings.manageCategoriesTitle,
                  subtitle: '${storeCtrl.categories.length} active categories',
                  onTap: () =>
                      _manageCategoriesSheet(context, storeCtrl, settings),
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
            _SectionHeader(
              icon: LucideIcons.palette,
              text: strings.settingsAppearanceSection,
            ),
            const SizedBox(height: 8),
            ExpressGroup(
              children: <Widget>[
                ExpressCard(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        strings.languageLabel,
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 8),
                      SegmentedButton<String>(
                        showSelectedIcon: false,
                        segments: const <ButtonSegment<String>>[
                          ButtonSegment<String>(
                            value: 'hi',
                            label: Text('हिंदी'),
                          ),
                          ButtonSegment<String>(
                            value: 'en',
                            label: Text('English'),
                          ),
                        ],
                        selected: <String>{settings.languageCode},
                        onSelectionChanged: (v) =>
                            settings.setLanguage(v.first),
                      ),
                      const SizedBox(height: 14),
                      Text(
                        strings.themeLabel,
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 8),
                      SegmentedButton<int>(
                        showSelectedIcon: false,
                        segments: <ButtonSegment<int>>[
                          ButtonSegment<int>(
                            value: 0,
                            label: Text(strings.themeSystem),
                          ),
                          ButtonSegment<int>(
                            value: 1,
                            label: Text(strings.themeLight),
                          ),
                          ButtonSegment<int>(
                            value: 2,
                            label: Text(strings.themeDark),
                          ),
                        ],
                        selected: <int>{settings.themeModeIndex},
                        onSelectionChanged: (v) =>
                            settings.setThemeModeIndex(v.first),
                      ),
                      const SizedBox(height: 14),
                      Row(
                        children: <Widget>[
                          Expanded(
                            child: Text(
                              strings.accentColorLabel,
                              style: const TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: <Widget>[
                              for (final color in AppPalette.accentOptions)
                                GestureDetector(
                                  onTap: () {
                                    HapticFeedback.selectionClick();
                                    settings.setAccentColor(color);
                                  },
                                  child: AnimatedScale(
                                    scale:
                                        settings.accentColor.toARGB32() ==
                                            color.toARGB32()
                                        ? 1.15
                                        : 1.0,
                                    duration: Express.fast,
                                    child: Container(
                                      width: 28,
                                      height: 28,
                                      margin: const EdgeInsets.only(left: 8),
                                      decoration: BoxDecoration(
                                        color: color,
                                        shape: BoxShape.circle,
                                        border: Border.all(
                                          color:
                                              settings.accentColor.toARGB32() ==
                                                  color.toARGB32()
                                              ? scheme.onSurface
                                              : Colors.transparent,
                                          width: 2.5,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                _FeatureToggleTile(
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
                  onTap: _exportBackup,
                ),
                ExpressGroupTile(
                  icon: LucideIcons.upload,
                  tint: tokens.proof,
                  title: strings.backupRestoreTitle,
                  busy: _busyBackup,
                  onTap: _restoreBackup,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    return Row(
      children: <Widget>[
        Icon(icon, size: 15, color: tokens.muted),
        const SizedBox(width: 6),
        Text(
          text,
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w800,
            color: tokens.muted,
          ),
        ),
      ],
    );
  }
}

class _FeatureToggleTile extends StatelessWidget {
  const _FeatureToggleTile({
    required this.icon,
    required this.tint,
    required this.title,
    this.subtitle,
    required this.value,
    required this.onChanged,
  });

  final IconData icon;
  final Color tint;
  final String title;
  final String? subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    return ExpressCard(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
      child: SwitchListTile(
        contentPadding: EdgeInsets.zero,
        secondary: Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: tint.withValues(alpha: 0.14),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(icon, size: 19, color: tint),
        ),
        title: Text(
          title,
          style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800),
        ),
        subtitle: subtitle == null
            ? null
            : Text(
                subtitle!,
                style: TextStyle(fontSize: 12, color: tokens.muted),
              ),
        value: value,
        onChanged: onChanged,
      ),
    );
  }
}
