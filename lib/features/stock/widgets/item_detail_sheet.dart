import 'dart:io';

import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';
import 'package:smart_organizer/app/theme/app_tokens.dart';
import 'package:smart_organizer/core/utils/date_utils.dart';
import 'package:smart_organizer/core/utils/formatters.dart';
import 'package:smart_organizer/core/widgets/express_card.dart';
import 'package:smart_organizer/core/widgets/photo_viewer_page.dart';
import 'package:smart_organizer/features/reports_settings/state/settings_controller.dart';
import 'package:smart_organizer/features/stock/data/material_item.dart';
import 'package:smart_organizer/features/stock/data/size_variant.dart';
import 'package:smart_organizer/features/stock/data/stock_movement.dart';
import 'package:smart_organizer/features/stock/state/store_controller.dart';
import 'package:smart_organizer/features/stock/widgets/add_edit_item_sheet.dart';
import 'package:smart_organizer/features/stock/widgets/stock_movement_sheet.dart';
import 'package:smart_organizer/features/stock/widgets/variant_editor_sheet.dart';

/// Full item details bottom sheet showing photos, bin-placed size variants, and movement timeline.
class ItemDetailSheet extends StatelessWidget {
  const ItemDetailSheet({
    super.key,
    required this.itemId,
    this.highlightVariantId,
  });

  final String itemId;
  final String? highlightVariantId;

  static Future<void> show(
    BuildContext context, {
    required String itemId,
    String? highlightVariantId,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => ItemDetailSheet(
        itemId: itemId,
        highlightVariantId: highlightVariantId,
      ),
    );
  }

  Future<void> _confirmDelete(
    BuildContext context,
    StoreController storeCtrl,
    MaterialItem item,
  ) async {
    final strings = context.read<SettingsController>().strings;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(strings.delete),
        content: Text(strings.deleteItemConfirm),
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
    if (ok == true && context.mounted) {
      await storeCtrl.deleteItem(item.itemId);
      if (context.mounted) Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsController>();
    final storeCtrl = context.watch<StoreController>();
    final strings = settings.strings;
    final tokens = context.tokens;
    final scheme = context.colors;

    final item = storeCtrl.itemById(itemId);
    if (item == null) {
      return Padding(
        padding: const EdgeInsets.all(24),
        child: Text(strings.none),
      );
    }

    final store = storeCtrl.storeById(item.storeId);
    final category = storeCtrl.categoryById(item.categoryId);
    final variants = storeCtrl.variantsForItem(item.itemId);
    final movements = storeCtrl.movementsForItem(item.itemId);

    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.78,
      maxChildSize: 0.94,
      minChildSize: 0.45,
      builder: (context, scrollCtrl) {
        return ListView(
          controller: scrollCtrl,
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
          children: <Widget>[
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        item.name,
                        style: const TextStyle(
                          fontSize: 21,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        children: <Widget>[
                          if (store != null)
                            _MetaBadge(
                              label: '${store.name} (${store.code})',
                              color: scheme.primary,
                            ),
                          if (category != null)
                            _MetaBadge(
                              label: strings.categoryName(category),
                              color: tokens.proof,
                            ),
                          if (item.skuOrCode.isNotEmpty)
                            _MetaBadge(
                              label: 'SKU: ${item.skuOrCode}',
                              color: tokens.muted,
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
                IconButton(
                  onPressed: () =>
                      AddEditItemSheet.show(context, existingItem: item),
                  icon: const Icon(LucideIcons.pencil, size: 19),
                ),
                IconButton(
                  onPressed: () => _confirmDelete(context, storeCtrl, item),
                  icon: Icon(
                    LucideIcons.trash2,
                    size: 19,
                    color: tokens.outOfStock,
                  ),
                ),
              ],
            ),
            if (item.brandOrGrade.isNotEmpty ||
                item.description.isNotEmpty) ...<Widget>[
              const SizedBox(height: 6),
              Text(
                <String>[
                  if (item.brandOrGrade.isNotEmpty) item.brandOrGrade,
                  if (item.description.isNotEmpty) item.description,
                ].join(' • '),
                style: TextStyle(fontSize: 13, color: tokens.muted),
              ),
            ],
            if (settings.enablePhotoProofs &&
                item.photoPaths.isNotEmpty) ...<Widget>[
              const SizedBox(height: 12),
              SizedBox(
                height: 76,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: item.photoPaths.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 8),
                  itemBuilder: (context, idx) => GestureDetector(
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => PhotoViewerPage(
                          filePath: item.photoPaths[idx],
                          title: item.name,
                        ),
                      ),
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(14),
                      child: Image.file(
                        File(item.photoPaths[idx]),
                        width: 76,
                        height: 76,
                        fit: BoxFit.cover,
                      ),
                    ),
                  ),
                ),
              ),
            ],
            const SizedBox(height: 16),
            Row(
              children: <Widget>[
                Text(
                  strings.statVariants,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const Spacer(),
                if (settings.enableSizeVariants || variants.isEmpty)
                  TextButton.icon(
                    onPressed: () =>
                        VariantEditorSheet.show(context, item: item),
                    icon: const Icon(LucideIcons.plus, size: 16),
                    label: Text(strings.addVariantTitle),
                  ),
              ],
            ),
            const SizedBox(height: 6),
            ExpressGroup(
              children: <Widget>[
                for (final v in variants)
                  _VariantRowCard(
                    item: item,
                    variant: v,
                    highlighted: v.variantId == highlightVariantId,
                  ),
              ],
            ),
            const SizedBox(height: 18),
            Text(
              strings.movementHistoryTitle,
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w900),
            ),
            const SizedBox(height: 8),
            if (movements.isEmpty)
              ExpressCard(
                child: Text(
                  strings.none,
                  style: TextStyle(color: tokens.muted),
                ),
              )
            else
              ExpressGroup(
                children: <Widget>[
                  for (final mv in movements.take(25))
                    _MovementRow(movement: mv),
                ],
              ),
          ],
        );
      },
    );
  }
}

class _VariantRowCard extends StatelessWidget {
  const _VariantRowCard({
    required this.item,
    required this.variant,
    required this.highlighted,
  });

  final MaterialItem item;
  final SizeVariant variant;
  final bool highlighted;

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsController>();
    final storeCtrl = context.watch<StoreController>();
    final strings = settings.strings;
    final tokens = context.tokens;
    final scheme = context.colors;

    final bin = variant.binId.isEmpty ? null : storeCtrl.binById(variant.binId);
    final rack = bin == null ? null : storeCtrl.rackById(bin.rackId);
    final unitStr = strings.unitLabel(variant.unit, variant.customUnitLabel);
    final statusColor = variant.isOutOfStock
        ? tokens.outOfStock
        : (variant.isLowStock && settings.enableReorderChecklist
              ? tokens.lowStock
              : tokens.inStock);

    return ExpressCard(
      padding: const EdgeInsets.all(12),
      borderColor: highlighted ? scheme.primary : null,
      color: highlighted ? scheme.primary.withValues(alpha: 0.08) : null,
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
                      variant.label,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    if (settings.enableSizeVariants &&
                        variant.formattedDimensions.isNotEmpty)
                      Text(
                        variant.formattedDimensions,
                        style: TextStyle(fontSize: 12, color: tokens.muted),
                      ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: statusColor.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  AppFormatters.formatQty(variant.quantity, unitStr),
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w900,
                    color: statusColor,
                    fontFeatures: const <FontFeature>[
                      FontFeature.tabularFigures(),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 4,
            children: <Widget>[
              if (settings.enableLocationsHierarchy)
                _MetaBadge(
                  label: bin == null
                      ? strings.unassignedBin
                      : '${rack != null ? '${rack.code} · ' : ''}${bin.binCode}',
                  color: tokens.proof,
                ),
              if (settings.enablePricingValuation && variant.unitRate > 0)
                _MetaBadge(
                  label:
                      '${settings.currencySymbol}${AppFormatters.formatNumber(variant.unitRate)}/$unitStr',
                  color: tokens.muted,
                ),
              if (settings.enableReorderChecklist && variant.minStockAlert > 0)
                _MetaBadge(
                  label:
                      'Min ${AppFormatters.formatNumber(variant.minStockAlert)}',
                  color: tokens.lowStock,
                ),
            ],
          ),
          const SizedBox(height: 10),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: <Widget>[
                OutlinedButton(
                  onPressed: () => StockMovementSheet.show(
                    context,
                    initialType: MovementType.inPurchase,
                    item: item,
                    variant: variant,
                  ),
                  child: const Text('+ IN'),
                ),
                const SizedBox(width: 6),
                OutlinedButton(
                  onPressed: () => StockMovementSheet.show(
                    context,
                    initialType: MovementType.outIssue,
                    item: item,
                    variant: variant,
                  ),
                  child: const Text('- OUT'),
                ),
                if (settings.enableLocationsHierarchy ||
                    storeCtrl.activeStores.length > 1) ...<Widget>[
                  const SizedBox(width: 6),
                  OutlinedButton(
                    onPressed: () => StockMovementSheet.show(
                      context,
                      initialType: MovementType.transferOut,
                      item: item,
                      variant: variant,
                    ),
                    child: Text(strings.transferBtn),
                  ),
                ],
                const SizedBox(width: 6),
                IconButton(
                  onPressed: () => VariantEditorSheet.show(
                    context,
                    item: item,
                    existingVariant: variant,
                  ),
                  icon: const Icon(LucideIcons.pencil, size: 17),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _MovementRow extends StatelessWidget {
  const _MovementRow({required this.movement});

  final StockMovement movement;

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsController>();
    final strings = settings.strings;
    final tokens = context.tokens;
    final isPos = movement.signedDelta >= 0;
    final tint = isPos ? tokens.inStock : tokens.outOfStock;

    return ExpressCard(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      child: Row(
        children: <Widget>[
          Icon(
            isPos ? LucideIcons.arrowDownLeft : LucideIcons.arrowUpRight,
            size: 18,
            color: tint,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  '${strings.movementTypeLabel(movement.type)}'
                  '${movement.partyNameSnapshot.isNotEmpty ? ' • ${movement.partyNameSnapshot}' : ''}',
                  style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                Text(
                  <String>[
                    AppDateUtils.formatShortDate(
                      movement.dateKey,
                      hindi: strings.hindi,
                    ),
                    if (movement.note.isNotEmpty) movement.note,
                    if (movement.referenceNo.isNotEmpty)
                      '#${movement.referenceNo}',
                  ].join(' • '),
                  style: TextStyle(fontSize: 11.5, color: tokens.muted),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: <Widget>[
              Text(
                '${isPos ? '+' : '-'}${AppFormatters.formatNumber(movement.quantity)}',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w900,
                  color: tint,
                  fontFeatures: const <FontFeature>[
                    FontFeature.tabularFigures(),
                  ],
                ),
              ),
              Text(
                '-> ${AppFormatters.formatNumber(movement.balanceAfter)}',
                style: TextStyle(
                  fontSize: 11,
                  color: tokens.muted,
                  fontFeatures: const <FontFeature>[
                    FontFeature.tabularFigures(),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _MetaBadge extends StatelessWidget {
  const _MetaBadge({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w700,
          color: color,
        ),
      ),
    );
  }
}
