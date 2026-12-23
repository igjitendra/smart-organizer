import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:path_provider/path_provider.dart';
import 'package:smart_organizer/app/theme/app_tokens.dart';
import 'package:smart_organizer/core/i18n/app_strings.dart';
import 'package:smart_organizer/core/widgets/express_card.dart';
import 'package:smart_organizer/features/locations_sync/widgets/bin_detail_sheet.dart';
import 'package:smart_organizer/features/locations_sync/widgets/manage_rack_bin_sheet.dart';
import 'package:smart_organizer/features/locations_sync/widgets/manage_store_sheet.dart';
import 'package:smart_organizer/features/locations_sync/widgets/rack_hierarchy_card.dart';
import 'package:smart_organizer/features/locations_sync/widgets/store_qr_scanner_sheet.dart';
import 'package:smart_organizer/features/locations_sync/widgets/store_qr_sync_sheet.dart';
import 'package:smart_organizer/features/reports_settings/state/settings_controller.dart';
import 'package:smart_organizer/features/stock/data/godown_store.dart';
import 'package:smart_organizer/features/stock/data/storage_rack.dart';
import 'package:smart_organizer/features/stock/state/store_controller.dart';
import 'package:smart_organizer/features/stock/widgets/item_detail_sheet.dart';
import 'package:smart_organizer/services/pdf_report_service.dart';

/// Builds a concise localized summary line for [store] respecting hierarchy settings.
String formatStoreSummary(
  GodownStore store,
  StoreController storeCtrl,
  SettingsController settings,
) {
  final strings = settings.strings;
  final items = storeCtrl.itemsForScope(store.storeId).length;
  if (settings.enableLocationsHierarchy) {
    final racks = storeCtrl.racksForStore(store.storeId).length;
    final bins = storeCtrl.binsForStore(store.storeId).length;
    return '${strings.racksCountLabel(racks)} • ${strings.binsCountLabel(bins)} • ${strings.itemsCountLabel(items)}';
  }
  final variants = storeCtrl.variantsForScope(store.storeId).length;
  return '${strings.itemsCountLabel(items)} • $variants ${strings.statVariants}';
}

/// Single-store drill-down view displaying the store summary card, racks/bins, or flat sync notice.
class SelectedStoreSection extends StatelessWidget {
  const SelectedStoreSection({
    super.key,
    required this.store,
    required this.storeCtrl,
    required this.settings,
    required this.canArchive,
    required this.onArchive,
    required this.onDeleteRack,
    this.onOpenSettings,
  });

  final GodownStore store;
  final StoreController storeCtrl;
  final SettingsController settings;
  final bool canArchive;
  final VoidCallback onArchive;
  final void Function(StorageRack rack, int binCount) onDeleteRack;
  final VoidCallback? onOpenSettings;

  @override
  Widget build(BuildContext context) {
    final strings = settings.strings;
    final tokens = context.tokens;
    final scheme = context.colors;
    final note = store.addressNote.trim();
    final itemsCount = storeCtrl.itemsForScope(store.storeId).length;
    final variantsCount = storeCtrl.variantsForScope(store.storeId).length;
    final summary = settings.enableLocationsHierarchy
        ? formatStoreSummary(store, storeCtrl, settings)
        : '';
    final subtitleText = <String>[
      if (note.isNotEmpty) note,
      if (summary.isNotEmpty) summary,
    ].join(' • ');

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        ExpressCard(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                children: <Widget>[
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: scheme.primary.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: store.code.trim().isNotEmpty
                        ? Text(
                            store.code.trim(),
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w900,
                              color: scheme.primary,
                            ),
                          )
                        : Icon(
                            LucideIcons.warehouse,
                            size: 16,
                            color: scheme.primary,
                          ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          store.name,
                          style: const TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        if (subtitleText.isNotEmpty)
                          Text(
                            subtitleText,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: tokens.muted,
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: <Widget>[
                  if (settings.enableLocationsHierarchy)
                    FilledButton.icon(
                      onPressed: () =>
                          ManageRackSheet.show(context, storeId: store.storeId),
                      icon: const Icon(LucideIcons.plus, size: 16),
                      label: Text(strings.addRackBtn),
                    ),
                  OutlinedButton.icon(
                    onPressed: () =>
                        ManageStoreSheet.showEditStore(context, store),
                    icon: const Icon(LucideIcons.pencil, size: 15),
                    label: Text(strings.edit),
                  ),
                  if (settings.enableLocationsHierarchy &&
                      (settings.enableLanSync || settings.enableQrScanner))
                    OutlinedButton.icon(
                      onPressed: () => StoreQrSyncSheet.show(
                        context,
                        initialStoreId: store.storeId,
                      ),
                      icon: Icon(
                        settings.enableLanSync
                            ? LucideIcons.wifi
                            : LucideIcons.qrCode,
                        size: 15,
                      ),
                      label: Text(
                        settings.enableLanSync
                            ? strings.lanSyncBtn
                            : strings.offlineSnapshotTab,
                      ),
                    ),
                  if (settings.enableQrScanner &&
                      settings.enableLocationsHierarchy &&
                      settings.enablePdfReports &&
                      storeCtrl.binsForStore(store.storeId).isNotEmpty)
                    OutlinedButton.icon(
                      onPressed: () => _exportStoreQrStickers(context, strings),
                      icon: const Icon(LucideIcons.printer, size: 15),
                      label: Text(strings.qrStickersPdfTitle),
                    ),
                  if (canArchive)
                    OutlinedButton.icon(
                      onPressed: onArchive,
                      icon: const Icon(LucideIcons.archive, size: 15),
                      label: Text(strings.archiveLabel),
                    ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        if (!settings.enableLocationsHierarchy)
          ExpressCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  strings.featLocations,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  strings.featLocationsDesc,
                  style: TextStyle(fontSize: 12.5, color: tokens.muted),
                ),
                const SizedBox(height: 14),
                MiniStatRow(
                  children: <Widget>[
                    MiniStatTile(
                      icon: LucideIcons.package,
                      value: '$itemsCount',
                      label: strings.statItems,
                      tint: scheme.primary,
                    ),
                    MiniStatTile(
                      icon: LucideIcons.layers,
                      value: '$variantsCount',
                      label: strings.statVariants,
                      tint: tokens.muted,
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: <Widget>[
                    if (settings.enableQrScanner)
                      OutlinedButton.icon(
                        onPressed: () => StoreQrScannerSheet.show(context),
                        icon: const Icon(LucideIcons.qrCode, size: 15),
                        label: Text(strings.scanQrBtn),
                      ),
                    if (settings.enableLanSync || settings.enableQrScanner)
                      OutlinedButton.icon(
                        onPressed: () => StoreQrSyncSheet.show(
                          context,
                          initialStoreId: store.storeId,
                        ),
                        icon: Icon(
                          settings.enableLanSync
                              ? LucideIcons.wifi
                              : LucideIcons.qrCode,
                          size: 15,
                        ),
                        label: Text(
                          settings.enableLanSync
                              ? strings.lanSyncBtn
                              : strings.offlineSnapshotTab,
                        ),
                      ),
                    if (onOpenSettings != null)
                      OutlinedButton.icon(
                        onPressed: onOpenSettings,
                        icon: const Icon(LucideIcons.settings, size: 15),
                        label: Text(strings.openSettings),
                      ),
                  ],
                ),
              ],
            ),
          )
        else
          _buildRacksBody(context, strings),
      ],
    );
  }

  Future<void> _exportStoreQrStickers(
    BuildContext context,
    AppStrings strings,
  ) async {
    try {
      final tmp = await getTemporaryDirectory();
      final racks = storeCtrl.racksForStore(store.storeId);
      final bins = storeCtrl.binsForStore(store.storeId);
      final file = await PdfReportService.generateQrStickersPdf(
        outDirPath: tmp.path,
        storeName: store.name,
        bins: bins,
        racksById: <String, StorageRack>{for (final r in racks) r.rackId: r},
      );
      await PdfReportService.sharePdf(
        file,
        title: 'Smart Organizer - ${store.name} QR Stickers',
      );
    } catch (_) {
      if (context.mounted) {
        AppToast.show(context, strings.pdfExportFailed, isError: true);
      }
    }
  }

  Widget _buildRacksBody(BuildContext context, AppStrings strings) {
    final racks = storeCtrl.racksForStore(store.storeId);
    final unassigned = storeCtrl.variantsInBin('', storeId: store.storeId);
    final tokens = context.tokens;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        if (racks.isEmpty)
          ExpressCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  strings.noRacksYetHint,
                  style: TextStyle(fontSize: 12.5, color: tokens.muted),
                ),
                const SizedBox(height: 10),
                OutlinedButton.icon(
                  onPressed: () =>
                      ManageRackSheet.show(context, storeId: store.storeId),
                  icon: const Icon(LucideIcons.plus, size: 16),
                  label: Text(strings.addRackBtn),
                ),
              ],
            ),
          )
        else
          for (var i = 0; i < racks.length; i++) ...<Widget>[
            if (i > 0) const SizedBox(height: 12),
            RackHierarchyCard(
              rack: racks[i],
              bins: storeCtrl.binsForRack(racks[i].rackId),
              store: storeCtrl,
              strings: strings,
              onEditRack: () => ManageRackSheet.show(
                context,
                storeId: store.storeId,
                existingRack: racks[i],
              ),
              onAddBin: () => ManageBinSheet.show(
                context,
                storeId: store.storeId,
                rackId: racks[i].rackId,
              ),
              onDeleteRack: () => onDeleteRack(
                racks[i],
                storeCtrl.binsForRack(racks[i].rackId).length,
              ),
              onOpenBin: (bin) =>
                  BinDetailSheet.show(context, binId: bin.binId),
            ),
          ],
        if (unassigned.isNotEmpty) ...<Widget>[
          const SizedBox(height: 12),
          ExpressCard(
            padding: const EdgeInsets.all(14),
            borderColor: tokens.lowStock.withValues(alpha: 0.45),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  '${strings.unassignedBin} (${unassigned.length})',
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                    color: tokens.lowStock,
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: <Widget>[
                    for (final v in unassigned)
                      ActionChip(
                        label: Text(
                          '${storeCtrl.itemById(v.itemId)?.name ?? v.label} (${v.label})',
                        ),
                        onPressed: () => ItemDetailSheet.show(
                          context,
                          itemId: v.itemId,
                          highlightVariantId: v.variantId,
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}
