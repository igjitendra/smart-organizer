import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:path_provider/path_provider.dart';
import 'package:provider/provider.dart';
import 'package:smart_organizer/app/theme/app_tokens.dart';
import 'package:smart_organizer/core/calc/report_calculator.dart';
import 'package:smart_organizer/core/i18n/app_strings.dart';
import 'package:smart_organizer/core/utils/formatters.dart';
import 'package:smart_organizer/core/widgets/express_card.dart';
import 'package:smart_organizer/features/khata_reorder/state/khata_reorder_controller.dart';
import 'package:smart_organizer/features/reports_settings/pages/settings_page.dart';
import 'package:smart_organizer/features/reports_settings/state/settings_controller.dart';
import 'package:smart_organizer/features/reports_settings/widgets/category_breakdown_card.dart';
import 'package:smart_organizer/features/reports_settings/widgets/report_alerts_khata_view.dart';
import 'package:smart_organizer/features/reports_settings/widgets/report_movements_view.dart';
import 'package:smart_organizer/features/reports_settings/widgets/report_offcuts_view.dart';
import 'package:smart_organizer/features/reports_settings/widgets/report_stock_register_view.dart';
import 'package:smart_organizer/features/reports_settings/widgets/stock_activity_chart.dart';
import 'package:smart_organizer/features/stock/data/material_category.dart';
import 'package:smart_organizer/features/stock/data/material_item.dart';
import 'package:smart_organizer/features/stock/data/size_variant.dart';
import 'package:smart_organizer/features/stock/data/stock_movement.dart';
import 'package:smart_organizer/features/stock/data/storage_rack.dart';
import 'package:smart_organizer/features/stock/state/store_controller.dart';
import 'package:smart_organizer/services/pdf_report_service.dart';

/// Tab 3: Dedicated Reports & Analytics center with Store/Date filters, detailed views, and PDF exports.
class ReportsSettingsPage extends StatefulWidget {
  const ReportsSettingsPage({super.key});

  @override
  State<ReportsSettingsPage> createState() => _ReportsSettingsPageState();
}

class _ReportsSettingsPageState extends State<ReportsSettingsPage> {
  ReportDateRange _range = ReportDateRange.days30;
  String _activeSection = 'overview';
  bool _busyPdf = false;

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

  Future<void> _exportChallanPdf(List<StockMovement> periodMovements) async {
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
        movements: periodMovements,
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

  String _rangeLabel(AppStrings s, ReportDateRange r) => switch (r) {
    ReportDateRange.today => s.reportRangeToday,
    ReportDateRange.week7 => s.reportRange7d,
    ReportDateRange.days30 => s.reportRange30d,
    ReportDateRange.allTime => s.reportRangeAll,
  };

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsController>();
    final storeCtrl = context.watch<StoreController>();
    final khataCtrl = context.watch<KhataReorderController>();
    final strings = settings.strings;
    final tokens = context.tokens;
    final scheme = context.colors;

    final stores = storeCtrl.activeStores;
    final scopeId = storeCtrl.resolveActiveScopeId(settings.activeStoreId);
    final selectedStore = scopeId == StoreController.allLocationsId
        ? null
        : storeCtrl.storeById(scopeId);
    final items = storeCtrl.itemsForScope(scopeId);
    final variants = storeCtrl.variantsForScope(scopeId);
    final allMovements = storeCtrl.movementsForScope(scopeId);
    final periodMovements = ReportCalculator.filterMovementsByDate(
      allMovements,
      _range,
    );
    final alertsCount = ReportCalculator.filterAlerts(variants).length;
    final offcutsCount = ReportCalculator.filterOffcutVariants(variants).length;
    final valuation = storeCtrl.totalValuationForScope(scopeId);

    final sections = <({String key, String label})>[
      (key: 'overview', label: strings.reportTabOverview),
      (key: 'stock', label: strings.reportTabStock),
      (key: 'movements', label: strings.reportTabMovements),
      if (settings.enableOffcutTracking)
        (key: 'offcuts', label: strings.reportTabOffcuts),
      if (settings.enableReorderChecklist || settings.enablePartyKhata)
        (key: 'alerts', label: strings.reportTabAlertsKhata),
    ];

    final activeKey = sections.any((s) => s.key == _activeSection)
        ? _activeSection
        : 'overview';
    if (activeKey != _activeSection) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) setState(() => _activeSection = activeKey);
      });
    }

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
            if (stores.length > 1) ...<Widget>[
              const SizedBox(width: 8),
              PopupMenuButton<String>(
                initialValue: scopeId,
                onSelected: settings.setActiveStoreId,
                itemBuilder: (_) => <PopupMenuEntry<String>>[
                  PopupMenuItem<String>(
                    value: StoreController.allLocationsId,
                    child: Text(strings.allLocationsLabel),
                  ),
                  for (final st in stores)
                    PopupMenuItem<String>(
                      value: st.storeId,
                      child: Text(st.name),
                    ),
                ],
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: scheme.surfaceContainer,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: tokens.cardBorder),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Icon(LucideIcons.mapPin, size: 14, color: scheme.primary),
                      const SizedBox(width: 5),
                      ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 96),
                        child: Text(
                          selectedStore?.code.isNotEmpty == true
                              ? selectedStore!.code
                              : (selectedStore?.name ?? strings.all),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      const SizedBox(width: 2),
                      Icon(
                        LucideIcons.chevronDown,
                        size: 14,
                        color: tokens.muted,
                      ),
                    ],
                  ),
                ),
              ),
            ],
            const SizedBox(width: 8),
            const SettingsIconButton(),
          ],
        ),
        const SizedBox(height: 12),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: <Widget>[
              for (final r in ReportDateRange.values)
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: ChoiceChip(
                    selected: _range == r,
                    label: Text(_rangeLabel(strings, r)),
                    onSelected: (_) => setState(() => _range = r),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        ExpressCard(
          padding: const EdgeInsets.all(14),
          child: MiniStatRow(
            children: <Widget>[
              MiniStatTile(
                icon: LucideIcons.package,
                value: '${items.length}',
                label: strings.statItems,
                tint: scheme.primary,
                onTap: () => setState(() => _activeSection = 'stock'),
              ),
              if (settings.enableOffcutTracking)
                MiniStatTile(
                  icon: LucideIcons.layers,
                  value: '$offcutsCount',
                  label: strings.reportTabOffcuts,
                  tint: tokens.lowStock,
                  onTap: () => setState(() => _activeSection = 'offcuts'),
                )
              else if (settings.enableReorderChecklist)
                MiniStatTile(
                  icon: LucideIcons.triangleAlert,
                  value: '$alertsCount',
                  label: strings.statLowStock,
                  tint: tokens.outOfStock,
                  onTap: () => setState(() => _activeSection = 'alerts'),
                ),
              MiniStatTile(
                icon: LucideIcons.activity,
                value: '${periodMovements.length}',
                label: strings.reportEntriesLabel,
                tint: tokens.transfer,
                onTap: () => setState(() => _activeSection = 'movements'),
              ),
              if (settings.enablePricingValuation)
                MiniStatTile(
                  icon: LucideIcons.indianRupee,
                  value:
                      '${settings.currencySymbol}${AppFormatters.formatNumber(valuation)}',
                  label: strings.statTotalValue,
                  tint: tokens.inStock,
                ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: <Widget>[
              for (final sec in sections)
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: ChoiceChip(
                    selected: activeKey == sec.key,
                    label: Text(sec.label),
                    onSelected: (_) => setState(() => _activeSection = sec.key),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        switch (activeKey) {
          'stock' => ReportStockRegisterView(
            storeCtrl: storeCtrl,
            settings: settings,
            items: items,
            variants: variants,
          ),
          'movements' => ReportMovementsView(
            storeCtrl: storeCtrl,
            settings: settings,
            movements: periodMovements,
            onExportChallanPdf: _exportChallanPdf,
            busyPdf: _busyPdf,
          ),
          'offcuts' => ReportOffcutsView(
            storeCtrl: storeCtrl,
            settings: settings,
            variants: variants,
          ),
          'alerts' => ReportAlertsKhataView(
            storeCtrl: storeCtrl,
            khataCtrl: khataCtrl,
            settings: settings,
            scopeId: scopeId,
            variants: variants,
          ),
          _ => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              StockActivityChart(movements: allMovements, strings: strings),
              const SizedBox(height: 12),
              CategoryBreakdownCard(
                items: items,
                variants: variants,
                categories: storeCtrl.categories,
                strings: strings,
                currencySymbol: settings.currencySymbol,
                showPricing: settings.enablePricingValuation,
              ),
              const SizedBox(height: 12),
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
                    subtitle: _rangeLabel(strings, _range),
                    busy: _busyPdf,
                    onTap: () => _exportChallanPdf(periodMovements),
                  ),
                ],
              ),
            ],
          ),
        },
      ],
    );
  }
}
