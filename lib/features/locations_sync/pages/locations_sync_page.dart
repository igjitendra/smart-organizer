import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';
import 'package:smart_organizer/app/theme/app_tokens.dart';
import 'package:smart_organizer/core/motion/express_motion.dart';
import 'package:smart_organizer/core/widgets/express_card.dart';
import 'package:smart_organizer/features/locations_sync/widgets/bin_detail_sheet.dart';
import 'package:smart_organizer/features/locations_sync/widgets/manage_rack_bin_sheet.dart';
import 'package:smart_organizer/features/locations_sync/widgets/manage_store_sheet.dart';
import 'package:smart_organizer/features/locations_sync/widgets/store_qr_scanner_sheet.dart';
import 'package:smart_organizer/features/locations_sync/widgets/store_qr_sync_sheet.dart';
import 'package:smart_organizer/features/reports_settings/state/settings_controller.dart';
import 'package:smart_organizer/features/stock/data/godown_store.dart';
import 'package:smart_organizer/features/stock/data/storage_rack.dart';
import 'package:smart_organizer/features/stock/state/store_controller.dart';
import 'package:smart_organizer/features/stock/widgets/item_detail_sheet.dart';

/// Tab 1: Godown/Store -> Rack -> Shelf/Bin explorer, QR scanner & LAN sync launcher.
class LocationsSyncPage extends StatelessWidget {
  const LocationsSyncPage({super.key, this.onOpenSettings});

  final VoidCallback? onOpenSettings;

  Future<void> _deleteRack(
    BuildContext context,
    StorageRack rack,
    StoreController storeCtrl,
  ) async {
    try {
      await storeCtrl.deleteRack(rack.rackId);
    } on RackNotEmptyException catch (e) {
      if (context.mounted) AppToast.show(context, e.message, isError: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsController>();
    final storeCtrl = context.watch<StoreController>();
    final strings = settings.strings;
    final tokens = context.tokens;
    final scheme = context.colors;

    final activeStores = storeCtrl.activeStores;
    final scopeId = storeCtrl.resolveActiveScopeId(settings.activeStoreId);
    final selectedStore = scopeId == StoreController.allLocationsId
        ? null
        : storeCtrl.storeById(scopeId);
    final displayStores = selectedStore != null
        ? <GodownStore>[selectedStore]
        : activeStores;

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
                          strings.locationsTitle,
                          style: const TextStyle(
                            fontSize: 24,
                            fontWeight: FontWeight.w900,
                            letterSpacing: -0.5,
                          ),
                        ),
                        Text(
                          strings.locationsSubtitle,
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: tokens.muted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (onOpenSettings != null) ...<Widget>[
                    const SizedBox(width: 8),
                    ExpressSquish(
                      haptic: true,
                      onTap: onOpenSettings,
                      child: Container(
                        width: 42,
                        height: 42,
                        decoration: BoxDecoration(
                          color: scheme.surfaceContainer,
                          borderRadius: BorderRadius.circular(13),
                          border: Border.all(color: tokens.cardBorder),
                        ),
                        child: Icon(
                          LucideIcons.settings,
                          size: 20,
                          color: scheme.onSurface,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 12),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: <Widget>[
                    FilledButton.icon(
                      onPressed: () => ManageStoreSheet.show(context),
                      icon: const Icon(LucideIcons.warehouse, size: 16),
                      label: Text(
                        selectedStore != null
                            ? '${selectedStore.name} (${selectedStore.code})'
                            : '${strings.allLocationsLabel} (${activeStores.length})',
                      ),
                    ),
                    if (settings.enableQrScanner) ...<Widget>[
                      const SizedBox(width: 8),
                      OutlinedButton.icon(
                        onPressed: () => StoreQrScannerSheet.show(context),
                        icon: const Icon(LucideIcons.qrCode, size: 16),
                        label: Text(strings.scanQrBtn),
                      ),
                    ],
                    if (settings.enableLanSync ||
                        settings.enableQrScanner) ...<Widget>[
                      const SizedBox(width: 8),
                      OutlinedButton.icon(
                        onPressed: () => StoreQrSyncSheet.show(
                          context,
                          initialStoreId: selectedStore?.storeId,
                        ),
                        icon: const Icon(LucideIcons.wifi, size: 16),
                        label: Text(strings.lanSyncBtn),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 14),
              if (!settings.enableLocationsHierarchy) ...<Widget>[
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
                      if (onOpenSettings != null) ...<Widget>[
                        const SizedBox(height: 10),
                        OutlinedButton.icon(
                          onPressed: onOpenSettings,
                          icon: const Icon(LucideIcons.settings, size: 16),
                          label: Text(strings.openSettings),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                ExpressGroup(
                  children: <Widget>[
                    for (final s in displayStores)
                      ExpressGroupTile(
                        icon: LucideIcons.warehouse,
                        title: '${s.name} (${s.code})',
                        subtitle:
                            '${storeCtrl.itemsForScope(s.storeId).length} ${strings.statItems} • ${storeCtrl.variantsForScope(s.storeId).length} ${strings.statVariants}',
                        onTap: () => ManageStoreSheet.show(context),
                      ),
                  ],
                ),
              ] else ...<Widget>[
                for (final store in displayStores) ...<Widget>[
                  _StoreHierarchySection(
                    store: store,
                    onDeleteRack: (r) => _deleteRack(context, r, storeCtrl),
                  ),
                  const SizedBox(height: 14),
                ],
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _StoreHierarchySection extends StatelessWidget {
  const _StoreHierarchySection({
    required this.store,
    required this.onDeleteRack,
  });

  final GodownStore store;
  final ValueChanged<StorageRack> onDeleteRack;

  @override
  Widget build(BuildContext context) {
    final storeCtrl = context.watch<StoreController>();
    final strings = context.watch<SettingsController>().strings;
    final tokens = context.tokens;
    final scheme = context.colors;

    final racks = storeCtrl.racksForStore(store.storeId);
    final unassigned = storeCtrl.variantsInBin('', storeId: store.storeId);

    return ExpressCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: scheme.primary.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  store.code,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w900,
                    color: scheme.primary,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  store.name,
                  style: const TextStyle(
                    fontSize: 16.5,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
              TextButton.icon(
                onPressed: () =>
                    ManageRackSheet.show(context, storeId: store.storeId),
                icon: const Icon(LucideIcons.plus, size: 15),
                label: Text(strings.addRackBtn),
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (racks.isEmpty)
            Text(
              strings.noRacksYetHint,
              style: TextStyle(fontSize: 12.5, color: tokens.muted),
            )
          else
            ExpressGroup(
              children: <Widget>[
                for (final rack in racks)
                  () {
                    final bins = storeCtrl.binsForRack(rack.rackId);
                    return ExpressCard(
                      padding: const EdgeInsets.all(12),
                      color: scheme.surfaceContainerHigh,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Row(
                            children: <Widget>[
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: <Widget>[
                                    Text(
                                      '${rack.name} (${rack.code})',
                                      style: const TextStyle(
                                        fontSize: 14.5,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                    if (rack.zoneLabel.isNotEmpty)
                                      Text(
                                        rack.zoneLabel,
                                        style: TextStyle(
                                          fontSize: 11.5,
                                          color: tokens.muted,
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                              TextButton(
                                onPressed: () => ManageBinSheet.show(
                                  context,
                                  storeId: store.storeId,
                                  rackId: rack.rackId,
                                ),
                                child: Text(strings.addBinBtn),
                              ),
                              IconButton(
                                visualDensity: VisualDensity.compact,
                                onPressed: () => ManageRackSheet.show(
                                  context,
                                  storeId: store.storeId,
                                  existingRack: rack,
                                ),
                                icon: const Icon(LucideIcons.pencil, size: 16),
                              ),
                              if (bins.isEmpty)
                                IconButton(
                                  visualDensity: VisualDensity.compact,
                                  onPressed: () => onDeleteRack(rack),
                                  icon: Icon(
                                    LucideIcons.trash2,
                                    size: 16,
                                    color: tokens.outOfStock,
                                  ),
                                ),
                            ],
                          ),
                          if (bins.isNotEmpty) ...<Widget>[
                            const SizedBox(height: 8),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: <Widget>[
                                for (final bin in bins)
                                  () {
                                    final count = storeCtrl
                                        .variantsInBin(
                                          bin.binId,
                                          storeId: store.storeId,
                                        )
                                        .length;
                                    return ActionChip(
                                      avatar: const Icon(
                                        LucideIcons.box,
                                        size: 14,
                                      ),
                                      label: Text('${bin.binCode} ($count)'),
                                      onPressed: () => BinDetailSheet.show(
                                        context,
                                        binId: bin.binId,
                                      ),
                                    );
                                  }(),
                              ],
                            ),
                          ],
                        ],
                      ),
                    );
                  }(),
              ],
            ),
          if (unassigned.isNotEmpty) ...<Widget>[
            const SizedBox(height: 10),
            Text(
              '${strings.unassignedBin}: ${unassigned.length}',
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w800,
                color: tokens.lowStock,
              ),
            ),
            const SizedBox(height: 4),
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
        ],
      ),
    );
  }
}
