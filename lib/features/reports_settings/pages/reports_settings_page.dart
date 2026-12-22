import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:path_provider/path_provider.dart';
import 'package:provider/provider.dart';
import 'package:smart_organizer/app/theme/app_tokens.dart';
import 'package:smart_organizer/core/widgets/express_card.dart';
import 'package:smart_organizer/features/khata_reorder/state/khata_reorder_controller.dart';
import 'package:smart_organizer/features/reports_settings/pages/settings_page.dart';
import 'package:smart_organizer/features/reports_settings/state/settings_controller.dart';
import 'package:smart_organizer/features/reports_settings/widgets/category_breakdown_card.dart';
import 'package:smart_organizer/features/reports_settings/widgets/stock_activity_chart.dart';
import 'package:smart_organizer/features/stock/data/material_category.dart';
import 'package:smart_organizer/features/stock/data/material_item.dart';
import 'package:smart_organizer/features/stock/data/size_variant.dart';
import 'package:smart_organizer/features/stock/data/storage_rack.dart';
import 'package:smart_organizer/features/stock/state/store_controller.dart';
import 'package:smart_organizer/services/backup_service.dart';
import 'package:smart_organizer/services/pdf_report_service.dart';

/// Tab 3: Stock Analytics Charts, ASCII-safe PDF Exports, QR Stickers PDF, and Full Backup/Restore.
class ReportsSettingsPage extends StatefulWidget {
  const ReportsSettingsPage({super.key});

  @override
  State<ReportsSettingsPage> createState() => _ReportsSettingsPageState();
}

class _ReportsSettingsPageState extends State<ReportsSettingsPage> {
  bool _busyPdf = false;
  bool _busyBackup = false;

  Future<void> _exportStockPdf() async {
    if (_busyPdf) return;
    final strings = context.read<SettingsController>().strings;
    setState(() => _busyPdf = true);
    try {
      final settings = context.read<SettingsController>();
      final storeCtrl = context.read<StoreController>();
      final tmp = await getTemporaryDirectory();
      final scopeId = storeCtrl.resolveActiveScopeId(settings.activeStoreId);
      final store = scopeId == StoreController.allLocationsId
          ? null
          : storeCtrl.storeById(scopeId);
      final racks = storeCtrl.racksForScope(scopeId);
      final cats = storeCtrl.categories;

      final file = await PdfReportService.generateStockReportPdf(
        outDirPath: tmp.path,
        storeName: store?.name ?? settings.companyName,
        items: storeCtrl.itemsForScope(scopeId),
        variants: storeCtrl.variantsForScope(scopeId),
        bins: storeCtrl.binsForScope(scopeId),
        racksById: <String, StorageRack>{for (final r in racks) r.rackId: r},
        categoriesById: <String, MaterialCategory>{
          for (final c in cats) c.categoryId: c,
        },
        includePricing: settings.enablePricingValuation,
      );
      await PdfReportService.sharePdf(
        file,
        title: 'Smart Organizer - Stock Report',
      );
    } catch (_) {
      if (mounted) {
        AppToast.show(context, strings.pdfExportFailed, isError: true);
      }
    } finally {
      if (mounted) setState(() => _busyPdf = false);
    }
  }

  Future<void> _exportChallanPdf() async {
    if (_busyPdf) return;
    final strings = context.read<SettingsController>().strings;
    setState(() => _busyPdf = true);
    try {
      final settings = context.read<SettingsController>();
      final storeCtrl = context.read<StoreController>();
      final tmp = await getTemporaryDirectory();
      final scopeId = storeCtrl.resolveActiveScopeId(settings.activeStoreId);
      final store = scopeId == StoreController.allLocationsId
          ? null
          : storeCtrl.storeById(scopeId);
      final items = storeCtrl.itemsForScope(scopeId);
      final variants = storeCtrl.variantsForScope(scopeId);

      final file = await PdfReportService.generateChallanPdf(
        outDirPath: tmp.path,
        storeName: store?.name ?? settings.companyName,
        movements: storeCtrl.movementsForScope(scopeId),
        itemsById: <String, MaterialItem>{for (final i in items) i.itemId: i},
        variantsById: <String, SizeVariant>{
          for (final v in variants) v.variantId: v,
        },
        includePricing: settings.enablePricingValuation,
      );
      await PdfReportService.sharePdf(
        file,
        title: 'Smart Organizer - Movement Challan',
      );
    } catch (_) {
      if (mounted) {
        AppToast.show(context, strings.pdfExportFailed, isError: true);
      }
    } finally {
      if (mounted) setState(() => _busyPdf = false);
    }
  }

  Future<void> _exportQrStickersPdf() async {
    if (_busyPdf) return;
    final strings = context.read<SettingsController>().strings;
    setState(() => _busyPdf = true);
    try {
      final settings = context.read<SettingsController>();
      final storeCtrl = context.read<StoreController>();
      final tmp = await getTemporaryDirectory();
      final scopeId = storeCtrl.resolveActiveScopeId(settings.activeStoreId);
      final store = scopeId == StoreController.allLocationsId
          ? null
          : storeCtrl.storeById(scopeId);
      final racks = storeCtrl.racksForScope(scopeId);

      final file = await PdfReportService.generateQrStickersPdf(
        outDirPath: tmp.path,
        storeName: store?.name ?? settings.companyName,
        bins: storeCtrl.binsForScope(scopeId),
        racksById: <String, StorageRack>{for (final r in racks) r.rackId: r},
      );
      await PdfReportService.sharePdf(
        file,
        title: 'Smart Organizer - QR Bin Stickers',
      );
    } catch (_) {
      if (mounted) {
        AppToast.show(context, strings.pdfExportFailed, isError: true);
      }
    } finally {
      if (mounted) setState(() => _busyPdf = false);
    }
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

    final scopeId = storeCtrl.resolveActiveScopeId(settings.activeStoreId);
    final items = storeCtrl.itemsForScope(scopeId);
    final variants = storeCtrl.variantsForScope(scopeId);
    final movements = storeCtrl.movementsForScope(scopeId);

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 110),
      children: <Widget>[
        Row(
          children: <Widget>[
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    strings.reportsTitle,
                    style: const TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.w900,
                      letterSpacing: -0.5,
                    ),
                  ),
                  Text(
                    strings.reportsSubtitle,
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: tokens.muted,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            const SettingsIconButton(),
          ],
        ),
        const SizedBox(height: 14),
        if (settings.enablePdfReports) ...<Widget>[
          StockActivityChart(movements: movements, strings: strings),
          const SizedBox(height: 12),
          CategoryBreakdownCard(
            items: items,
            variants: variants,
            categories: storeCtrl.categories,
            strings: strings,
            currencySymbol: settings.currencySymbol,
            showPricing: settings.enablePricingValuation,
          ),
          const SizedBox(height: 14),
          ExpressGroup(
            children: <Widget>[
              ExpressGroupTile(
                icon: LucideIcons.fileSpreadsheet,
                tint: scheme.primary,
                title: strings.stockPdfTitle,
                busy: _busyPdf,
                onTap: _exportStockPdf,
              ),
              ExpressGroupTile(
                icon: LucideIcons.receiptText,
                tint: tokens.lowStock,
                title: strings.challanPdfTitle,
                busy: _busyPdf,
                onTap: _exportChallanPdf,
              ),
              if (settings.enableQrScanner && settings.enableLocationsHierarchy)
                ExpressGroupTile(
                  icon: LucideIcons.qrCode,
                  tint: tokens.proof,
                  title: strings.qrStickersPdfTitle,
                  busy: _busyPdf,
                  onTap: _exportQrStickersPdf,
                ),
            ],
          ),
          const SizedBox(height: 14),
        ],
        ExpressGroup(
          children: <Widget>[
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
            ExpressGroupTile(
              icon: LucideIcons.slidersHorizontal,
              tint: scheme.primary,
              title: strings.settingsTitle,
              subtitle: strings.settingsFeaturesSection,
              onTap: () => SettingsPage.open(context),
            ),
          ],
        ),
      ],
    );
  }
}
