import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:provider/provider.dart';
import 'package:smart_organizer/app/theme/app_tokens.dart';
import 'package:smart_organizer/core/widgets/express_card.dart';
import 'package:smart_organizer/features/locations_sync/sync/store_lan_sync_service.dart';
import 'package:smart_organizer/features/locations_sync/sync/store_sync_codec.dart';
import 'package:smart_organizer/features/locations_sync/widgets/bin_detail_sheet.dart';
import 'package:smart_organizer/features/reports_settings/state/settings_controller.dart';
import 'package:smart_organizer/features/stock/data/storage_bin.dart';
import 'package:smart_organizer/features/stock/state/store_controller.dart';
import 'package:smart_organizer/features/stock/widgets/item_detail_sheet.dart';

/// Camera + Gallery + Manual QR/Barcode scanner routing Bin QRs, Item barcodes, and LAN/Offline Sync codes.
class StoreQrScannerSheet extends StatefulWidget {
  const StoreQrScannerSheet({super.key});

  static Future<void> show(BuildContext context) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => const StoreQrScannerSheet(),
    );
  }

  /// Processes a scanned or pasted QR/barcode payload against [storeCtrl].
  static Future<String?> routePayload(
    BuildContext context, {
    required String raw,
    bool closeSheetOnMatch = false,
  }) async {
    final clean = raw.trim();
    if (clean.isEmpty) return null;

    final storeCtrl = context.read<StoreController>();
    final settings = context.read<SettingsController>();
    final strings = settings.strings;

    void popIfSheet() {
      if (closeSheetOnMatch &&
          context.mounted &&
          Navigator.of(context).canPop()) {
        Navigator.of(context).pop();
      }
    }

    // 1. Bin QR (`so://bin/<storeId>/<binId>`)
    final binRef = StorageBin.tryParseBinQr(clean);
    if (binRef != null) {
      final bin = storeCtrl.binById(binRef.binId);
      if (bin == null) return strings.binNotFoundLocal;
      if (context.mounted) {
        popIfSheet();
        await BinDetailSheet.show(context, binId: bin.binId);
      }
      return 'bin:${bin.binCode}';
    }

    // 2. Live LAN Sync QR (`so-sync://...`)
    final liveEndpoint = StoreSyncCodec.decodeLiveSyncQr(clean);
    if (liveEndpoint != null) {
      if (!settings.enableLanSync) return strings.lanSyncDisabledMsg;
      final localBundle = storeCtrl.exportOrBootstrapBundle(
        liveEndpoint.storeId,
        storeName: liveEndpoint.storeName,
      );
      final peerMerged = await StoreLanSyncClient.syncWithEndpoint(
        endpoint: liveEndpoint,
        localBundle: localBundle,
      );
      final res = await storeCtrl.applySyncBundle(peerMerged);
      if (context.mounted) {
        popIfSheet();
        final warn = res.clampedConflictCount > 0
            ? ' (${res.clampedConflictCount} conflict clamped >= 0)'
            : '';
        AppToast.show(
          context,
          'Synced ${res.merged.store.name} (+${res.addedItems} items, +${res.addedMovements} moves)$warn',
        );
      }
      return 'sync:${res.merged.store.storeId}';
    }

    // 3. Offline Snapshot QR (`so-snap://...`)
    final snapBundle = StoreSyncCodec.decodeSnapshotQr(clean);
    if (snapBundle != null) {
      final res = await storeCtrl.applySyncBundle(snapBundle);
      if (context.mounted) {
        popIfSheet();
        AppToast.show(
          context,
          'Merged ${res.merged.store.name} (+${res.addedItems} items)',
        );
      }
      return 'snap:${res.merged.store.storeId}';
    }

    // 4. Variant barcode -> Item SKU -> Bin code fallback
    final variant = storeCtrl.findVariantByBarcode(clean);
    if (variant != null) {
      if (context.mounted) {
        popIfSheet();
        await ItemDetailSheet.show(
          context,
          itemId: variant.itemId,
          highlightVariantId: variant.variantId,
        );
      }
      return 'variant:${variant.variantId}';
    }

    final item = storeCtrl.findItemBySku(clean);
    if (item != null) {
      if (context.mounted) {
        popIfSheet();
        await ItemDetailSheet.show(context, itemId: item.itemId);
      }
      return 'item:${item.itemId}';
    }

    final binByCode = storeCtrl.findBinByCode(clean);
    if (binByCode != null) {
      if (context.mounted) {
        popIfSheet();
        await BinDetailSheet.show(context, binId: binByCode.binId);
      }
      return 'bin:${binByCode.binCode}';
    }

    return '${strings.unrecognizedCodeMsg} $clean';
  }

  @override
  State<StoreQrScannerSheet> createState() => _StoreQrScannerSheetState();
}

class _StoreQrScannerSheetState extends State<StoreQrScannerSheet> {
  final MobileScannerController _scanner = MobileScannerController(
    detectionSpeed: DetectionSpeed.normal,
  );
  bool _busy = false;
  bool _torchOn = false;
  String? _statusMsg;

  @override
  void dispose() {
    _scanner.dispose();
    super.dispose();
  }

  Future<void> _onDetect(BarcodeCapture capture) async {
    if (_busy) return;
    for (final barcode in capture.barcodes) {
      final raw = barcode.rawValue;
      if (raw != null && raw.trim().isNotEmpty) {
        await _handlePayload(raw);
        return;
      }
    }
  }

  Future<void> _handlePayload(String raw) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _statusMsg = null;
    });
    try {
      final outcome = await StoreQrScannerSheet.routePayload(
        context,
        raw: raw,
        closeSheetOnMatch: true,
      );
      if (mounted && outcome != null && !_isMatchedOutcome(outcome)) {
        setState(() => _statusMsg = outcome);
      }
    } catch (e) {
      if (mounted) {
        setState(() => _statusMsg = e.toString());
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _pickImageAndScan() async {
    if (_busy) return;
    final strings = context.read<SettingsController>().strings;
    final picked = await ImagePicker().pickImage(source: ImageSource.gallery);
    if (picked == null || !mounted) return;
    final capture = await _scanner.analyzeImage(picked.path);
    if (!mounted) return;
    final code = capture == null
        ? ''
        : capture.barcodes
              .map((b) => b.rawValue)
              .whereType<String>()
              .firstWhere((v) => v.trim().isNotEmpty, orElse: () => '');
    if (code.isEmpty) {
      setState(() => _statusMsg = strings.galleryNoQrFound);
      return;
    }
    await _handlePayload(code);
  }

  bool _isMatchedOutcome(String outcome) {
    return outcome.startsWith('bin:') ||
        outcome.startsWith('sync:') ||
        outcome.startsWith('snap:') ||
        outcome.startsWith('variant:') ||
        outcome.startsWith('item:');
  }

  Future<void> _pasteCodeDialog() async {
    final raw = await showDialog<String>(
      context: context,
      builder: (_) => const _PasteCodeDialog(),
    );
    if (raw != null && raw.isNotEmpty && mounted) {
      await _handlePayload(raw);
    }
  }

  @override
  Widget build(BuildContext context) {
    final strings = context.watch<SettingsController>().strings;
    final tokens = context.tokens;

    return Padding(
      padding: EdgeInsets.only(
        left: 16,
        right: 16,
        bottom: MediaQuery.viewInsetsOf(context).bottom + 20,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              Text(
                strings.scanQrBtn,
                style: const TextStyle(
                  fontSize: 19,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const Spacer(),
              IconButton(
                onPressed: () async {
                  await _scanner.toggleTorch();
                  if (mounted) setState(() => _torchOn = !_torchOn);
                },
                icon: Icon(
                  _torchOn ? LucideIcons.flashlightOff : LucideIcons.flashlight,
                  size: 20,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(20),
            child: SizedBox(
              height: 240,
              child: MobileScanner(controller: _scanner, onDetect: _onDetect),
            ),
          ),
          if (_statusMsg != null) ...<Widget>[
            const SizedBox(height: 10),
            Text(
              _statusMsg!,
              style: TextStyle(
                color: tokens.outOfStock,
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
          const SizedBox(height: 12),
          Row(
            children: <Widget>[
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _busy ? null : _pickImageAndScan,
                  icon: const Icon(LucideIcons.image, size: 16),
                  label: Text(strings.pickGallery),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _busy ? null : _pasteCodeDialog,
                  icon: const Icon(LucideIcons.clipboardPaste, size: 16),
                  label: Text(strings.pasteSyncCode),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _PasteCodeDialog extends StatefulWidget {
  const _PasteCodeDialog();

  @override
  State<_PasteCodeDialog> createState() => _PasteCodeDialogState();
}

class _PasteCodeDialogState extends State<_PasteCodeDialog> {
  final TextEditingController _ctrl = TextEditingController();

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final strings = context.read<SettingsController>().strings;
    return AlertDialog(
      title: Text(strings.pasteSyncCode),
      content: TextField(
        controller: _ctrl,
        maxLines: 3,
        autofocus: true,
        decoration: const InputDecoration(
          hintText: 'so://bin/... or barcode / SKU',
        ),
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(strings.cancel),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(_ctrl.text.trim()),
          child: Text(strings.applySyncCode),
        ),
      ],
    );
  }
}
