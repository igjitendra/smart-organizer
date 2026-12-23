import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:smart_organizer/app/theme/app_tokens.dart';
import 'package:smart_organizer/core/calc/report_calculator.dart';
import 'package:smart_organizer/core/motion/express_motion.dart';
import 'package:smart_organizer/core/utils/formatters.dart';
import 'package:smart_organizer/core/widgets/express_card.dart';
import 'package:smart_organizer/features/reports_settings/state/settings_controller.dart';
import 'package:smart_organizer/features/stock/data/size_variant.dart';
import 'package:smart_organizer/features/stock/state/store_controller.dart';
import 'package:smart_organizer/features/stock/widgets/item_detail_sheet.dart';

/// Detailed Leftover Offcuts & In-Process Cut Pieces report showing exact dimensions and Rack/Bin locations.
class ReportOffcutsView extends StatefulWidget {
  const ReportOffcutsView({
    super.key,
    required this.storeCtrl,
    required this.settings,
    required this.variants,
  });

  final StoreController storeCtrl;
  final SettingsController settings;
  final List<SizeVariant> variants;

  @override
  State<ReportOffcutsView> createState() => _ReportOffcutsViewState();
}

class _ReportOffcutsViewState extends State<ReportOffcutsView> {
  bool _includeUsed = false;

  @override
  Widget build(BuildContext context) {
    final strings = widget.settings.strings;
    final tokens = context.tokens;
    final scheme = context.colors;

    final list = ReportCalculator.filterOffcutVariants(
      widget.variants,
      includeEmpty: _includeUsed,
    );
    final inStockCount = ReportCalculator.filterOffcutVariants(widget.variants)
        .length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        ExpressCard(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          child: Row(
            children: <Widget>[
              Icon(LucideIcons.layers, size: 17, color: tokens.lowStock),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  '$inStockCount ${strings.reportTabOffcuts}',
                  style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              FilterChip(
                selected: _includeUsed,
                label: Text(strings.reportShowUsedOffcuts),
                onSelected: (v) => setState(() => _includeUsed = v),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        if (list.isEmpty)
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
              for (final v in list)
                _buildOffcutTile(context, v, tokens, scheme),
            ],
          ),
      ],
    );
  }

  Widget _buildOffcutTile(
    BuildContext context,
    SizeVariant v,
    AppTokens tokens,
    ColorScheme scheme,
  ) {
    final strings = widget.settings.strings;
    final item = widget.storeCtrl.itemById(v.itemId);
    final store = widget.storeCtrl.storeById(v.storeId);
    final bin = v.binId.isNotEmpty ? widget.storeCtrl.binById(v.binId) : null;
    final rack = bin != null ? widget.storeCtrl.rackById(bin.rackId) : null;

    final dims = v.formattedDimensions;
    final locLine = widget.settings.enableLocationsHierarchy
        ? (bin == null
              ? '${store?.name ?? ''} • ${strings.unassignedBin}'
              : '${store?.code ?? ''} • ${rack != null ? '${rack.name} -> ' : ''}${bin.binCode} • ${bin.shelfLabel}')
        : (store?.name ?? '');
    final stageColor = v.isOutOfStock
        ? tokens.outOfStock
        : (v.stage == MaterialStage.offcut ? tokens.lowStock : scheme.primary);

    final subParts = <String>[
      strings.stageLabel(v.stage),
      if (item != null && item.brandOrGrade.isNotEmpty) item.brandOrGrade,
      if (dims.isNotEmpty) dims else v.label,
      if (locLine.isNotEmpty) locLine,
      if (widget.settings.enableDrawingRefField && v.drawingRef.isNotEmpty)
        v.drawingRef,
    ];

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
                color: stageColor.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(11),
              ),
              child: Icon(LucideIcons.ruler, size: 18, color: stageColor),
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
                    subParts.join(' • '),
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
                    color: stageColor,
                  ),
                ),
                Icon(LucideIcons.chevronRight, size: 16, color: tokens.muted),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
