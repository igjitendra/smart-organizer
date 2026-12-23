import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:smart_organizer/app/theme/app_tokens.dart';
import 'package:smart_organizer/core/motion/express_motion.dart';
import 'package:smart_organizer/core/utils/formatters.dart';
import 'package:smart_organizer/core/widgets/express_card.dart';
import 'package:smart_organizer/features/reports_settings/state/settings_controller.dart';
import 'package:smart_organizer/features/stock/data/material_item.dart';
import 'package:smart_organizer/features/stock/data/size_variant.dart';
import 'package:smart_organizer/features/stock/state/store_controller.dart';
import 'package:smart_organizer/features/stock/widgets/item_detail_sheet.dart';

/// Detailed Stock & Location Register report with category filter and tap-to-inspect drill-down.
class ReportStockRegisterView extends StatefulWidget {
  const ReportStockRegisterView({
    super.key,
    required this.storeCtrl,
    required this.settings,
    required this.items,
    required this.variants,
  });

  final StoreController storeCtrl;
  final SettingsController settings;
  final List<MaterialItem> items;
  final List<SizeVariant> variants;

  @override
  State<ReportStockRegisterView> createState() =>
      _ReportStockRegisterViewState();
}

class _ReportStockRegisterViewState extends State<ReportStockRegisterView> {
  String _selectedCategoryId = '';

  @override
  Widget build(BuildContext context) {
    final strings = widget.settings.strings;
    final tokens = context.tokens;
    final scheme = context.colors;

    final itemById = <String, MaterialItem>{
      for (final item in widget.items) item.itemId: item,
    };
    final usedCatIds = widget.items.map((i) => i.categoryId).toSet();
    final categories = widget.storeCtrl.categories
        .where((c) => usedCatIds.contains(c.categoryId))
        .toList(growable: false);

    if (_selectedCategoryId.isNotEmpty &&
        !usedCatIds.contains(_selectedCategoryId)) {
      _selectedCategoryId = '';
    }

    final filteredVariants =
        widget.variants
            .where((v) {
              if (_selectedCategoryId.isEmpty) return true;
              return itemById[v.itemId]?.categoryId == _selectedCategoryId;
            })
            .toList(growable: false)
          ..sort((a, b) {
            final nameA = itemById[a.itemId]?.name.toLowerCase() ?? '';
            final nameB = itemById[b.itemId]?.name.toLowerCase() ?? '';
            final byItem = nameA.compareTo(nameB);
            return byItem != 0
                ? byItem
                : a.label.toLowerCase().compareTo(b.label.toLowerCase());
          });

    var totalQty = 0.0;
    var totalVal = 0.0;
    for (final v in filteredVariants) {
      totalQty += v.quantity;
      totalVal += v.quantity * v.unitRate;
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        if (categories.length > 1) ...<Widget>[
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: <Widget>[
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: ChoiceChip(
                    selected: _selectedCategoryId.isEmpty,
                    label: Text(strings.all),
                    onSelected: (_) => setState(() => _selectedCategoryId = ''),
                  ),
                ),
                for (final cat in categories)
                  Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: ChoiceChip(
                      selected: _selectedCategoryId == cat.categoryId,
                      label: Text(strings.categoryName(cat)),
                      onSelected: (_) =>
                          setState(() => _selectedCategoryId = cat.categoryId),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 10),
        ],
        ExpressCard(
          padding: const EdgeInsets.all(12),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: <Widget>[
              Flexible(
                child: Text(
                  '${filteredVariants.length} ${strings.statVariants} • ${AppFormatters.formatNumber(totalQty)}',
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              if (widget.settings.enablePricingValuation) ...<Widget>[
                const SizedBox(width: 8),
                Text(
                  '${widget.settings.currencySymbol}${AppFormatters.formatNumber(totalVal)}',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w900,
                    color: scheme.primary,
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 10),
        if (filteredVariants.isEmpty)
          ExpressCard(
            child: Text(
              strings.reportNoDataMsg,
              style: TextStyle(
                color: tokens.muted,
                fontWeight: FontWeight.w600,
              ),
            ),
          )
        else
          ExpressGroup(
            children: <Widget>[
              for (final v in filteredVariants)
                _buildRegisterTile(context, v, itemById[v.itemId]),
            ],
          ),
      ],
    );
  }

  Widget _buildRegisterTile(
    BuildContext context,
    SizeVariant v,
    MaterialItem? item,
  ) {
    final strings = widget.settings.strings;
    final tokens = context.tokens;
    final scheme = context.colors;
    final store = widget.storeCtrl.storeById(v.storeId);
    final bin = v.binId.isNotEmpty ? widget.storeCtrl.binById(v.binId) : null;
    final rack = bin != null ? widget.storeCtrl.rackById(bin.rackId) : null;
    final cat = item != null
        ? widget.storeCtrl.categoryById(item.categoryId)
        : null;

    final locText = widget.settings.enableLocationsHierarchy
        ? (bin == null
              ? '${store?.code ?? ''} • ${strings.unassignedBin}'
              : '${rack != null ? '${rack.name} -> ' : ''}${bin.binCode} (${bin.shelfLabel})')
        : (store?.name ?? '');

    final dims = widget.settings.enableSizeVariants
        ? v.formattedDimensions
        : '';
    final stageText =
        widget.settings.enableOffcutTracking && v.stage != MaterialStage.fullRaw
        ? strings.stageLabel(v.stage)
        : '';

    final metaParts = <String>[
      if (cat != null) strings.categoryName(cat),
      if (item != null && item.brandOrGrade.isNotEmpty) item.brandOrGrade,
      if (v.label.isNotEmpty) v.label,
      if (dims.isNotEmpty && !v.label.contains(dims)) dims,
      if (stageText.isNotEmpty) stageText,
      if (locText.isNotEmpty) locText,
      if (widget.settings.enableDrawingRefField && v.drawingRef.isNotEmpty)
        v.drawingRef,
    ];

    final qtyColor = v.isOutOfStock
        ? tokens.outOfStock
        : (widget.settings.enableReorderChecklist && v.isLowStock
              ? tokens.lowStock
              : scheme.primary);

    return ExpressSquish(
      onTap: item == null
          ? null
          : () => ItemDetailSheet.show(
              context,
              itemId: item.itemId,
              highlightVariantId: v.variantId,
            ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(
          children: <Widget>[
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: qtyColor.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(11),
              ),
              child: Icon(LucideIcons.package, size: 18, color: qtyColor),
            ),
            const SizedBox(width: 11),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    item?.name ?? v.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    metaParts.join(' • '),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11.8,
                      color: tokens.muted,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: <Widget>[
                Text(
                  AppFormatters.formatQty(
                    v.quantity,
                    strings.unitLabel(v.unit, v.customUnitLabel),
                  ),
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w900,
                    color: qtyColor,
                    fontFeatures: const <FontFeature>[
                      FontFeature.tabularFigures(),
                    ],
                  ),
                ),
                if (widget.settings.enablePricingValuation && v.unitRate > 0)
                  Text(
                    '${widget.settings.currencySymbol}${AppFormatters.formatNumber(v.quantity * v.unitRate)}',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: tokens.muted,
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
