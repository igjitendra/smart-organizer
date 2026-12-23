import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';
import 'package:smart_organizer/app/theme/app_tokens.dart';
import 'package:smart_organizer/core/widgets/express_card.dart';
import 'package:smart_organizer/core/widgets/qr_code_box.dart';
import 'package:smart_organizer/features/locations_sync/sync/store_lan_sync_service.dart';
import 'package:smart_organizer/features/locations_sync/sync/store_sync_codec.dart';
import 'package:smart_organizer/features/reports_settings/state/settings_controller.dart';
import 'package:smart_organizer/features/stock/state/store_controller.dart';

/// Bottom sheet hosting live Wi-Fi/Hotspot LAN sync server and Offline QR snapshot export.
class StoreQrSyncSheet extends StatefulWidget {
  const StoreQrSyncSheet({super.key, this.initialStoreId});

  final String? initialStoreId;

  static Future<void> show(BuildContext context, {String? initialStoreId}) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => StoreQrSyncSheet(initialStoreId: initialStoreId),
    );
  }

  @override
  State<StoreQrSyncSheet> createState() => _StoreQrSyncSheetState();
}

class _StoreQrSyncSheetState extends State<StoreQrSyncSheet> {
  String _storeId = '';
  bool _liveMode = true;
  bool _starting = false;
  StoreLanSyncServer? _server;
  StreamSubscription<StoreLanSyncLogEntry>? _logSub;
  final List<StoreLanSyncLogEntry> _logs = <StoreLanSyncLogEntry>[];

  @override
  void initState() {
    super.initState();
    final settings = context.read<SettingsController>();
    final storeCtrl = context.read<StoreController>();
    final stores = storeCtrl.activeStores;
    final preferred =
        widget.initialStoreId ??
        (settings.isAllLocationsSelected
            ? (stores.isNotEmpty ? stores.first.storeId : '')
            : settings.activeStoreId);
    _storeId = storeCtrl.storeById(preferred) != null
        ? preferred
        : (stores.isNotEmpty ? stores.first.storeId : '');

    if (_storeId.isNotEmpty && settings.enableLanSync) {
      _startServer();
    } else if (!settings.enableLanSync) {
      _liveMode = false;
    }
  }

  @override
  void dispose() {
    _logSub?.cancel();
    _server?.stop();
    super.dispose();
  }

  Future<void> _startServer() async {
    if (_storeId.isEmpty) return;
    await _logSub?.cancel();
    await _server?.stop();

    if (!mounted) return;
    setState(() {
      _starting = true;
      _server = null;
      _logs.clear();
    });

    final storeCtrl = context.read<StoreController>();
    final store = storeCtrl.storeById(_storeId);
    if (store == null) {
      if (mounted) setState(() => _starting = false);
      return;
    }

    try {
      final server = await StoreLanSyncServer.start(
        storeId: store.storeId,
        storeName: store.name,
        onExchange: (incoming) async {
          final res = await storeCtrl.applySyncBundle(incoming);
          return res.merged;
        },
      );
      if (!mounted) {
        await server.stop();
        return;
      }
      _logSub = server.logs.listen((entry) {
        if (!mounted) return;
        setState(() {
          _logs.insert(0, entry);
          if (_logs.length > 10) _logs.removeLast();
        });
      });
      setState(() {
        _server = server;
        _starting = false;
      });
    } catch (_) {
      if (mounted) setState(() => _starting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsController>();
    final storeCtrl = context.watch<StoreController>();
    final strings = settings.strings;
    final tokens = context.tokens;
    final scheme = context.colors;

    final stores = storeCtrl.activeStores;
    String? offlineQr;
    bool qrTooLarge = false;
    if (!_liveMode && _storeId.isNotEmpty) {
      try {
        final bundle = storeCtrl.exportStoreBundle(_storeId);
        offlineQr = StoreSyncCodec.encodeSnapshotQr(bundle);
      } on QrCapacityExceededException {
        qrTooLarge = true;
      }
    }

    return Padding(
      padding: EdgeInsets.only(
        left: 16,
        right: 16,
        bottom: MediaQuery.viewInsetsOf(context).bottom + 20,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Text(
              strings.lanSyncBtn,
              style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w900),
            ),
            const SizedBox(height: 10),
            if (stores.length > 1) ...<Widget>[
              DropdownButtonFormField<String>(
                initialValue: stores.any((s) => s.storeId == _storeId)
                    ? _storeId
                    : stores.first.storeId,
                decoration: InputDecoration(labelText: strings.storeOrGodown),
                items: <DropdownMenuItem<String>>[
                  for (final s in stores)
                    DropdownMenuItem<String>(
                      value: s.storeId,
                      child: Text('${s.name} (${s.code})'),
                    ),
                ],
                onChanged: (v) {
                  if (v != null && v != _storeId) {
                    setState(() => _storeId = v);
                    if (_liveMode) _startServer();
                  }
                },
              ),
              const SizedBox(height: 10),
            ],
            if (settings.enableLanSync)
              SegmentedButton<bool>(
                showSelectedIcon: false,
                segments: <ButtonSegment<bool>>[
                  ButtonSegment<bool>(
                    value: true,
                    icon: const Icon(LucideIcons.wifi, size: 15),
                    label: Text(strings.liveLanSyncTab),
                  ),
                  ButtonSegment<bool>(
                    value: false,
                    icon: const Icon(LucideIcons.qrCode, size: 15),
                    label: Text(strings.offlineSnapshotTab),
                  ),
                ],
                selected: <bool>{_liveMode},
                onSelectionChanged: (s) {
                  setState(() => _liveMode = s.first);
                  if (_liveMode && _server == null) _startServer();
                },
              ),
            const SizedBox(height: 14),
            if (_liveMode) ...<Widget>[
              if (_starting)
                const Padding(
                  padding: EdgeInsets.all(24),
                  child: Center(child: CircularProgressIndicator()),
                )
              else if (_server == null || _server!.hosts.isEmpty)
                ExpressCard(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    children: <Widget>[
                      Icon(
                        LucideIcons.wifiOff,
                        size: 34,
                        color: tokens.lowStock,
                      ),
                      const SizedBox(height: 10),
                      Text(
                        strings.noWifiHotspotDetected,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        strings.wifiHotspotSteps,
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 12.5, color: tokens.muted),
                      ),
                      const SizedBox(height: 12),
                      FilledButton.icon(
                        onPressed: _startServer,
                        icon: const Icon(LucideIcons.refreshCw, size: 16),
                        label: Text(strings.retry),
                      ),
                    ],
                  ),
                )
              else ...<Widget>[
                Center(child: QrCodeBox(data: _server!.qrPayload, size: 205)),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: tokens.inStock.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: <Widget>[
                      Icon(LucideIcons.wifi, size: 16, color: tokens.inStock),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Text(
                          '${strings.syncServerActive} • ${_server!.hosts.first}:${_server!.port}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                            color: tokens.inStock,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  strings.liveSyncGuide,
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 12, color: tokens.muted),
                ),
                if (_logs.isNotEmpty) ...<Widget>[
                  const SizedBox(height: 12),
                  for (final log in _logs.take(4))
                    Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: scheme.surfaceContainerHigh,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Row(
                          children: <Widget>[
                            Icon(
                              log.isError
                                  ? LucideIcons.triangleAlert
                                  : LucideIcons.circleCheckBig,
                              size: 16,
                              color: log.isError
                                  ? tokens.outOfStock
                                  : tokens.inStock,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                '${log.remoteAddress} • ${log.message}',
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ],
            ] else ...<Widget>[
              if (qrTooLarge)
                ExpressCard(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    children: <Widget>[
                      Icon(
                        LucideIcons.triangleAlert,
                        size: 32,
                        color: tokens.lowStock,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        strings.qrTooLargeError,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                )
              else if (offlineQr != null) ...<Widget>[
                Center(child: QrCodeBox(data: offlineQr, size: 220)),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: () {
                    Clipboard.setData(ClipboardData(text: offlineQr!));
                    AppToast.show(context, strings.syncCodeCopied);
                  },
                  icon: const Icon(LucideIcons.copy, size: 16),
                  label: Text(strings.share),
                ),
              ],
            ],
          ],
        ),
      ),
    );
  }
}
