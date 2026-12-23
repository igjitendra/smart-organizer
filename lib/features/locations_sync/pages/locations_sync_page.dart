import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';
import 'package:smart_organizer/app/theme/app_tokens.dart';
import 'package:smart_organizer/core/i18n/app_strings.dart';
import 'package:smart_organizer/core/motion/express_motion.dart';
import 'package:smart_organizer/core/widgets/express_card.dart';
import 'package:smart_organizer/features/locations_sync/widgets/manage_store_sheet.dart';
import 'package:smart_organizer/features/locations_sync/widgets/selected_store_section.dart';
import 'package:smart_organizer/features/locations_sync/widgets/store_qr_scanner_sheet.dart';
import 'package:smart_organizer/features/locations_sync/widgets/store_qr_sync_sheet.dart';
import 'package:smart_organizer/features/reports_settings/state/settings_controller.dart';
import 'package:smart_organizer/features/stock/data/godown_store.dart';
import 'package:smart_organizer/features/stock/data/storage_rack.dart';
import 'package:smart_organizer/features/stock/state/store_controller.dart';

/// Tab 1: Store -> Rack -> Shelf/Bin drill-down, QR scanner & LAN sync launcher.
class LocationsSyncPage extends StatefulWidget {
  const LocationsSyncPage({super.key, this.onOpenSettings});

  final VoidCallback? onOpenSettings;

  @override
  State<LocationsSyncPage> createState() => _LocationsSyncPageState();
}

class _LocationsSyncPageState extends State<LocationsSyncPage> {
  bool _showingArchived = false;

  Future<void> _confirmDeleteRack(
    StorageRack rack,
    int binCount,
    StoreController storeCtrl,
    AppStrings strings,
  ) async {
    if (binCount > 0) {
      AppToast.show(
        context,
        '${rack.name}: ${strings.binsCountLabel(binCount)}',
        isError: true,
      );
      return;
    }
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('${strings.delete} ${rack.name}?'),
        content: Text(strings.binsCountLabel(0)),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(strings.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(strings.delete),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    try {
      await storeCtrl.deleteRack(rack.rackId);
    } on RackNotEmptyException catch (e) {
      if (mounted) {
        AppToast.show(
          context,
          '${rack.name}: ${strings.binsCountLabel(e.binCount)}',
          isError: true,
        );
      }
    }
  }

  Future<void> _archiveStore(
    GodownStore store,
    StoreController storeCtrl,
    SettingsController settings,
  ) async {
    await storeCtrl.setStoreArchived(store.storeId, true);
    if (settings.activeStoreId == store.storeId) {
      await settings.setActiveStoreId(SettingsController.allLocationsId);
    }
  }

  Widget _headerIcon(IconData icon, String tooltip, VoidCallback onTap) {
    final scheme = context.colors;
    return Tooltip(
      message: tooltip,
      child: ExpressSquish(
        haptic: true,
        onTap: onTap,
        child: Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: scheme.surfaceContainer,
            borderRadius: BorderRadius.circular(13),
            border: Border.all(color: context.tokens.cardBorder),
          ),
          child: Icon(icon, size: 19, color: scheme.onSurface),
        ),
      ),
    );
  }

  Widget _storePill({
    required String label,
    required IconData icon,
    required bool selected,
    required VoidCallback onTap,
    bool outlined = false,
  }) {
    final scheme = context.colors;
    final bg = selected
        ? scheme.primary
        : (outlined ? Colors.transparent : scheme.surfaceContainer);
    final fg = selected ? scheme.onPrimary : scheme.onSurface;
    return ExpressSquish(
      haptic: true,
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 9),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: selected ? scheme.primary : context.tokens.cardBorder,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(icon, size: 15, color: fg),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w800,
                color: fg,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildGodownTile(
    GodownStore store,
    StoreController storeCtrl,
    SettingsController settings,
  ) {
    final strings = settings.strings;
    final muted = context.tokens.muted;
    final showSync = settings.enableLanSync || settings.enableQrScanner;
    return ExpressGroupTile(
      icon: LucideIcons.warehouse,
      title: store.code.trim().isNotEmpty
          ? '${store.name} (${store.code})'
          : store.name,
      subtitle: formatStoreSummary(store, storeCtrl, settings),
      onTap: () => settings.setActiveStoreId(store.storeId),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          if (showSync)
            IconButton(
              tooltip: settings.enableLanSync
                  ? strings.lanSyncBtn
                  : strings.offlineSnapshotTab,
              visualDensity: VisualDensity.compact,
              onPressed: () =>
                  StoreQrSyncSheet.show(context, initialStoreId: store.storeId),
              icon: Icon(
                settings.enableLanSync ? LucideIcons.wifi : LucideIcons.qrCode,
                size: 18,
                color: muted,
              ),
            ),
          Icon(LucideIcons.chevronRight, size: 19, color: muted),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsController>();
    final storeCtrl = context.watch<StoreController>();
    final strings = settings.strings;
    final tokens = context.tokens;

    final activeStores = storeCtrl.activeStores;
    final archivedStores = storeCtrl.archivedStores;
    final showArchived = _showingArchived && archivedStores.isNotEmpty;
    final scopeId = storeCtrl.resolveActiveScopeId(settings.activeStoreId);
    final selectedStore = activeStores.length == 1
        ? activeStores.first
        : (scopeId == StoreController.allLocationsId
              ? null
              : storeCtrl.storeById(scopeId));
    final title = settings.enableLocationsHierarchy
        ? strings.tabLocations
        : strings.storesAndSyncTab;
    final subtitle = settings.enableLocationsHierarchy
        ? strings.locationsSubtitle
        : '${strings.storeOrGodown} (${activeStores.length})';

    return CustomScrollView(
      slivers: <Widget>[
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 110),
          sliver: SliverList.list(
            children: <Widget>[
              Row(
                children: <Widget>[
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 24,
                            fontWeight: FontWeight.w900,
                            letterSpacing: -0.5,
                          ),
                        ),
                        Text(
                          subtitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: tokens.muted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (settings.enableQrScanner) ...<Widget>[
                    const SizedBox(width: 6),
                    _headerIcon(
                      LucideIcons.qrCode,
                      strings.scanQrBtn,
                      () => StoreQrScannerSheet.show(context),
                    ),
                  ],
                  if (settings.enableLanSync) ...<Widget>[
                    const SizedBox(width: 6),
                    _headerIcon(
                      LucideIcons.wifi,
                      strings.lanSyncBtn,
                      () => StoreQrSyncSheet.show(
                        context,
                        initialStoreId: selectedStore?.storeId,
                      ),
                    ),
                  ],
                  if (widget.onOpenSettings != null) ...<Widget>[
                    const SizedBox(width: 6),
                    _headerIcon(
                      LucideIcons.settings,
                      strings.openSettings,
                      widget.onOpenSettings!,
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 12),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: <Widget>[
                    if (activeStores.length > 1) ...<Widget>[
                      _storePill(
                        label: strings.allLocationsLabel,
                        icon: LucideIcons.layers,
                        selected: !showArchived && selectedStore == null,
                        onTap: () {
                          setState(() => _showingArchived = false);
                          settings.setActiveStoreId(
                            SettingsController.allLocationsId,
                          );
                        },
                      ),
                      const SizedBox(width: 8),
                    ],
                    for (final s in activeStores) ...<Widget>[
                      _storePill(
                        label: s.code.trim().isNotEmpty
                            ? '${s.name} • ${s.code}'
                            : s.name,
                        icon: LucideIcons.warehouse,
                        selected:
                            !showArchived &&
                            selectedStore?.storeId == s.storeId,
                        onTap: () {
                          setState(() => _showingArchived = false);
                          settings.setActiveStoreId(s.storeId);
                        },
                      ),
                      const SizedBox(width: 8),
                    ],
                    _storePill(
                      label: strings.addStoreBtn,
                      icon: LucideIcons.plus,
                      selected: false,
                      outlined: true,
                      onTap: () => ManageStoreSheet.show(context),
                    ),
                    if (archivedStores.isNotEmpty) ...<Widget>[
                      const SizedBox(width: 8),
                      _storePill(
                        label:
                            '${strings.archiveLabel} (${archivedStores.length})',
                        icon: LucideIcons.archive,
                        selected: showArchived,
                        outlined: !showArchived,
                        onTap: () => setState(
                          () => _showingArchived = !_showingArchived,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 14),
              if (showArchived)
                ExpressGroup(
                  children: <Widget>[
                    for (final s in archivedStores)
                      ExpressGroupTile(
                        icon: LucideIcons.archiveRestore,
                        tint: tokens.muted,
                        title: s.code.trim().isNotEmpty
                            ? '${s.name} (${s.code})'
                            : s.name,
                        subtitle: s.addressNote.trim().isNotEmpty
                            ? s.addressNote
                            : null,
                        trailing: TextButton(
                          onPressed: () async {
                            await storeCtrl.setStoreArchived(s.storeId, false);
                            if (mounted && storeCtrl.archivedStores.isEmpty) {
                              setState(() => _showingArchived = false);
                            }
                          },
                          child: Text(strings.restoreLabel),
                        ),
                      ),
                  ],
                )
              else if (activeStores.isEmpty)
                ExpressCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      Text(
                        strings.locationsTitle,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        strings.locationsSubtitle,
                        style: TextStyle(fontSize: 12.5, color: tokens.muted),
                      ),
                      const SizedBox(height: 12),
                      FilledButton.icon(
                        onPressed: () => ManageStoreSheet.show(context),
                        icon: const Icon(LucideIcons.plus, size: 17),
                        label: Text(strings.addStoreBtn),
                      ),
                    ],
                  ),
                )
              else if (selectedStore == null) ...<Widget>[
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Text(
                    strings.tapStoreToExploreHint,
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: tokens.muted,
                    ),
                  ),
                ),
                ExpressGroup(
                  children: <Widget>[
                    for (final s in activeStores)
                      _buildGodownTile(s, storeCtrl, settings),
                  ],
                ),
              ] else
                SelectedStoreSection(
                  store: selectedStore,
                  storeCtrl: storeCtrl,
                  settings: settings,
                  canArchive: activeStores.length > 1,
                  onOpenSettings: widget.onOpenSettings,
                  onArchive: () =>
                      _archiveStore(selectedStore, storeCtrl, settings),
                  onDeleteRack: (rack, binCount) =>
                      _confirmDeleteRack(rack, binCount, storeCtrl, strings),
                ),
            ],
          ),
        ),
      ],
    );
  }
}
