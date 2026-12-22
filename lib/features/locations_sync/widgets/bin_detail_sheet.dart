import 'dart:io';

import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:path_provider/path_provider.dart';
import 'package:provider/provider.dart';
import 'package:smart_organizer/app/theme/app_tokens.dart';
import 'package:smart_organizer/core/utils/formatters.dart';
import 'package:smart_organizer/core/widgets/express_card.dart';
import 'package:smart_organizer/core/widgets/photo_viewer_page.dart';
import 'package:smart_organizer/core/widgets/qr_code_box.dart';
import 'package:smart_organizer/features/locations_sync/widgets/manage_rack_bin_sheet.dart';
import 'package:smart_organizer/features/reports_settings/state/settings_controller.dart';
import 'package:smart_organizer/features/stock/data/stock_movement.dart';
import 'package:smart_organizer/features/stock/data/storage_bin.dart';
import 'package:smart_organizer/features/stock/data/storage_rack.dart';
import 'package:smart_organizer/features/stock/state/store_controller.dart';
import 'package:smart_organizer/features/stock/widgets/add_edit_item_sheet.dart';
import 'package:smart_organizer/features/stock/widgets/item_detail_sheet.dart';
import 'package:smart_organizer/features/stock/widgets/stock_movement_sheet.dart';
import 'package:smart_organizer/services/pdf_report_service.dart';

/// Detailed view of a [StorageBin] listing its contents, QR sticker, transfers, and safe deletion.
class BinDetailSheet extends StatelessWidget {
  const BinDetailSheet({super.key, required this.binId});

  final String binId;

  static Future<void> show(BuildContext context, {required String binId}) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => BinDetailSheet(binId: binId),
    );
  }

  Future<void> _shareQrSticker(
    BuildContext context,
    StorageBin bin,
    StoreController storeCtrl,
  ) async {
    final store = storeCtrl.storeById(bin.storeId);
    final tmpDir = await getTemporaryDirectory();
    final rack = storeCtrl.rackById(bin.rackId);
    final file = await PdfReportService.generateQrStickersPdf(
      outDirPath: tmpDir.path,
      storeName: store?.name ?? 'Smart Organizer',
      bins: <StorageBin>[bin],
      racksById: <String, StorageRack>{if (rack != null) bin.rackId: rack},
    );
    await PdfReportService.sharePdf(file, title: 'QR Sticker - ${bin.binCode}');
  }

  Future<void> _deleteBin(
    BuildContext context,
    StorageBin bin,
    StoreController storeCtrl,
    SettingsController settings,
  ) async {
    final strings = settings.strings;
    try {
      await storeCtrl.deleteBin(bin.binId);
      if (context.mounted) Navigator.of(context).pop();
    } on BinNotEmptyException {
      if (!context.mounted) return;
      final otherBins = storeCtrl
          .binsForStore(bin.storeId)
          .where((b) => b.binId != bin.binId)
          .toList(growable: false);
      var targetBinId = '';
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (ctx) => StatefulBuilder(
          builder: (ctx, setStateDialog) => AlertDialog(
            title: Text(strings.deleteBinRelocateTitle),
            content: DropdownButtonFormField<String>(
              initialValue: targetBinId,
              items: <DropdownMenuItem<String>>[
                DropdownMenuItem<String>(
                  value: '',
                  child: Text(strings.unassignedBin),
                ),
                for (final b in otherBins)
                  DropdownMenuItem<String>(
                    value: b.binId,
                    child: Text('${b.binCode} • ${b.shelfLabel}'),
                  ),
              ],
              onChanged: (v) => setStateDialog(() => targetBinId = v ?? ''),
            ),
            actions: <Widget>[
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(false),
                child: Text(strings.cancel),
              ),
              FilledButton(
                onPressed: () => Navigator.of(ctx).pop(true),
                child: Text(strings.confirm),
              ),
            ],
          ),
        ),
      );
      if (confirmed == true && context.mounted) {
        await storeCtrl.deleteBin(bin.binId, moveVariantsToBinId: targetBinId);
        if (context.mounted) Navigator.of(context).pop();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsController>();
    final storeCtrl = context.watch<StoreController>();
    final strings = settings.strings;
    final tokens = context.tokens;
    final scheme = context.colors;

    final bin = storeCtrl.binById(binId);
    if (bin == null) {
      return Padding(
        padding: const EdgeInsets.all(24),
        child: Text(strings.none),
      );
    }

    final store = storeCtrl.storeById(bin.storeId);
    final rack = storeCtrl.rackById(bin.rackId);
    final variants = storeCtrl.variantsInBin(bin.binId, storeId: bin.storeId);

    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.78,
      maxChildSize: 0.94,
      minChildSize: 0.45,
      builder: (context, scrollCtrl) => ListView(
        controller: scrollCtrl,
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      '${bin.binCode} • ${bin.shelfLabel}',
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    Text(
                      <String>[
                        if (store != null) store.name,
                        if (rack != null) rack.name,
                        if (bin.capacityNote.isNotEmpty) bin.capacityNote,
                      ].join(' · '),
                      style: TextStyle(fontSize: 12.5, color: tokens.muted),
                    ),
                  ],
                ),
              ),
              IconButton(
                onPressed: () => ManageBinSheet.show(
                  context,
                  storeId: bin.storeId,
                  rackId: bin.rackId,
                  existingBin: bin,
                ),
                icon: const Icon(LucideIcons.pencil, size: 19),
              ),
              IconButton(
                onPressed: () => _deleteBin(context, bin, storeCtrl, settings),
                icon: Icon(
                  LucideIcons.trash2,
                  size: 19,
                  color: tokens.outOfStock,
                ),
              ),
            ],
          ),
          if (settings.enablePhotoProofs &&
              bin.photoPaths.isNotEmpty) ...<Widget>[
            const SizedBox(height: 10),
            SizedBox(
              height: 68,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: bin.photoPaths.length,
                separatorBuilder: (_, _) => const SizedBox(width: 8),
                itemBuilder: (context, idx) => GestureDetector(
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => PhotoViewerPage(
                        filePath: bin.photoPaths[idx],
                        title: bin.binCode,
                      ),
                    ),
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: Image.file(
                      File(bin.photoPaths[idx]),
                      width: 68,
                      height: 68,
                      fit: BoxFit.cover,
                    ),
                  ),
                ),
              ),
            ),
          ],
          if (settings.enableQrScanner) ...<Widget>[
            const SizedBox(height: 14),
            ExpressCard(
              padding: const EdgeInsets.all(14),
              child: Row(
                children: <Widget>[
                  QrCodeBox(data: bin.qrPayload, size: 94),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          bin.binCode,
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          bin.qrPayload,
                          style: TextStyle(fontSize: 11, color: tokens.muted),
                        ),
                        if (settings.enablePdfReports) ...<Widget>[
                          const SizedBox(height: 8),
                          OutlinedButton.icon(
                            onPressed: () =>
                                _shareQrSticker(context, bin, storeCtrl),
                            icon: const Icon(LucideIcons.printer, size: 15),
                            label: Text(strings.printQrSticker),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 14),
          Row(
            children: <Widget>[
              Text(
                '${strings.binContentsTitle} (${variants.length})',
                style: const TextStyle(
                  fontSize: 15.5,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const Spacer(),
              TextButton.icon(
                onPressed: () => AddEditItemSheet.show(
                  context,
                  initialStoreId: bin.storeId,
                  initialBinId: bin.binId,
                ),
                icon: const Icon(LucideIcons.plus, size: 16),
                label: Text(strings.newItemBtn),
              ),
            ],
          ),
          const SizedBox(height: 6),
          if (variants.isEmpty)
            ExpressCard(
              child: Text(
                strings.emptyStockTitle,
                style: TextStyle(color: tokens.muted),
              ),
            )
          else
            ExpressGroup(
              children: <Widget>[
                for (final v in variants)
                  () {
                    final item = storeCtrl.itemById(v.itemId);
                    final unitStr = strings.unitLabel(
                      v.unit,
                      v.customUnitLabel,
                    );
                    return ExpressCard(
                      padding: const EdgeInsets.all(12),
                      onTap: item == null
                          ? null
                          : () => ItemDetailSheet.show(
                              context,
                              itemId: item.itemId,
                              highlightVariantId: v.variantId,
                            ),
                      child: Row(
                        children: <Widget>[
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Text(
                                  item?.name ?? v.itemId,
                                  style: const TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                Text(
                                  '${v.label} • ${AppFormatters.formatQty(v.quantity, unitStr)}',
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w700,
                                    color: v.isLowStock
                                        ? tokens.lowStock
                                        : scheme.primary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (item != null) ...<Widget>[
                            IconButton(
                              onPressed: () => StockMovementSheet.show(
                                context,
                                initialType: MovementType.inPurchase,
                                item: item,
                                variant: v,
                              ),
                              icon: Icon(
                                LucideIcons.circlePlus,
                                size: 19,
                                color: tokens.inStock,
                              ),
                            ),
                            IconButton(
                              onPressed: () => StockMovementSheet.show(
                                context,
                                initialType: MovementType.transferOut,
                                item: item,
                                variant: v,
                              ),
                              icon: Icon(
                                LucideIcons.arrowLeftRight,
                                size: 18,
                                color: tokens.transfer,
                              ),
                            ),
                          ],
                        ],
                      ),
                    );
                  }(),
              ],
            ),
        ],
      ),
    );
  }
}
