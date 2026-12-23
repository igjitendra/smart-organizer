import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:smart_organizer/app/theme/app_tokens.dart';
import 'package:smart_organizer/core/i18n/app_strings.dart';
import 'package:smart_organizer/core/motion/express_motion.dart';
import 'package:smart_organizer/core/utils/formatters.dart';
import 'package:smart_organizer/core/widgets/express_card.dart';
import 'package:smart_organizer/features/stock/data/storage_bin.dart';
import 'package:smart_organizer/features/stock/data/storage_rack.dart';
import 'package:smart_organizer/features/stock/state/store_controller.dart';

/// Lebar-style card representing one [StorageRack] and its structured [StorageBin] rows.
class RackHierarchyCard extends StatelessWidget {
  const RackHierarchyCard({
    super.key,
    required this.rack,
    required this.bins,
    required this.store,
    required this.strings,
    required this.onEditRack,
    required this.onAddBin,
    required this.onDeleteRack,
    required this.onOpenBin,
  });

  final StorageRack rack;
  final List<StorageBin> bins;
  final StoreController store;
  final AppStrings strings;
  final VoidCallback onEditRack;
  final VoidCallback onAddBin;
  final VoidCallback onDeleteRack;
  final ValueChanged<StorageBin> onOpenBin;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final scheme = context.colors;

    final subtitleParts = <String>[
      strings.binsCountLabel(bins.length),
      if (rack.zoneLabel.trim().isNotEmpty) rack.zoneLabel.trim(),
    ];

    return ExpressCard(
      padding: const EdgeInsets.all(14),
      borderColor: tokens.cardBorder,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: scheme.primary.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  LucideIcons.layers,
                  size: 19,
                  color: scheme.primary,
                ),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        Flexible(
                          child: Text(
                            rack.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 15.5,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        if (rack.code.trim().isNotEmpty) ...<Widget>[
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: scheme.primary.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              rack.code.trim(),
                              style: TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w900,
                                color: scheme.primary,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitleParts.join(' • '),
                      maxLines: 1,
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
              IconButton(
                tooltip: strings.addBinBtn,
                visualDensity: VisualDensity.compact,
                onPressed: onAddBin,
                icon: Icon(
                  LucideIcons.circlePlus,
                  size: 19,
                  color: scheme.primary,
                ),
              ),
              IconButton(
                tooltip: strings.edit,
                visualDensity: VisualDensity.compact,
                onPressed: onEditRack,
                icon: const Icon(LucideIcons.pencil, size: 17),
              ),
              if (bins.isEmpty)
                IconButton(
                  tooltip: strings.delete,
                  visualDensity: VisualDensity.compact,
                  onPressed: onDeleteRack,
                  icon: Icon(
                    LucideIcons.trash2,
                    size: 17,
                    color: tokens.outOfStock,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),
          if (bins.isEmpty)
            ExpressSquish(
              haptic: true,
              onTap: onAddBin,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 12,
                ),
                decoration: BoxDecoration(
                  color: scheme.surfaceContainerLow,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: tokens.cardBorder),
                ),
                child: Row(
                  children: <Widget>[
                    Icon(
                      LucideIcons.packageOpen,
                      size: 18,
                      color: tokens.muted,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        '${strings.binsCountLabel(0)} • ${strings.addBinBtn}',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: tokens.muted,
                        ),
                      ),
                    ),
                    Icon(
                      LucideIcons.circlePlus,
                      size: 17,
                      color: scheme.primary,
                    ),
                  ],
                ),
              ),
            )
          else
            ExpressGroup(
              color: scheme.surfaceContainerLow,
              children: <Widget>[
                for (final bin in bins)
                  _BinRowTile(
                    bin: bin,
                    store: store,
                    strings: strings,
                    onTap: () => onOpenBin(bin),
                  ),
              ],
            ),
        ],
      ),
    );
  }
}

class _BinRowTile extends StatelessWidget {
  const _BinRowTile({
    required this.bin,
    required this.store,
    required this.strings,
    required this.onTap,
  });

  final StorageBin bin;
  final StoreController store;
  final AppStrings strings;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final scheme = context.colors;

    final variants = store.variantsInBin(bin.binId, storeId: bin.storeId);
    final count = variants.length;
    final code = bin.binCode.trim();
    final shelf = bin.shelfLabel.trim();
    final title = code.isNotEmpty && shelf.isNotEmpty && code != shelf
        ? '$code • $shelf'
        : (code.isNotEmpty ? code : shelf);

    final String subtitle;
    if (variants.isEmpty) {
      subtitle = bin.capacityNote.trim().isNotEmpty
          ? bin.capacityNote.trim()
          : strings.emptyStockTitle;
    } else {
      final first = variants.first;
      final firstItem = store.itemById(first.itemId);
      final unitStr = strings.unitLabel(first.unit, first.customUnitLabel);
      final name = firstItem?.name ?? first.label;
      final qtyText = AppFormatters.formatQty(first.quantity, unitStr);
      final extra = count > 1 ? ' +${count - 1}' : '';
      subtitle = '$name • $qtyText$extra';
    }

    final hasItems = count > 0;
    final tint = hasItems ? scheme.primary : tokens.muted;

    return ExpressSquish(
      haptic: true,
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
        child: Row(
          children: <Widget>[
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: tint.withValues(alpha: hasItems ? 0.14 : 0.12),
                borderRadius: BorderRadius.circular(11),
              ),
              child: Icon(
                hasItems ? LucideIcons.box : LucideIcons.packageOpen,
                size: 17,
                color: tint,
              ),
            ),
            const SizedBox(width: 11),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: hasItems ? FontWeight.w600 : FontWeight.w500,
                      color: tokens.muted,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: tint.withValues(alpha: hasItems ? 0.14 : 0.1),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                '$count',
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w800,
                  color: tint,
                  fontFeatures: const <FontFeature>[
                    FontFeature.tabularFigures(),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 4),
            Icon(LucideIcons.chevronRight, size: 17, color: tokens.muted),
          ],
        ),
      ),
    );
  }
}
