import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:smart_organizer/app/theme/app_tokens.dart';
import 'package:smart_organizer/core/calc/report_calculator.dart';
import 'package:smart_organizer/core/motion/express_motion.dart';
import 'package:smart_organizer/core/utils/date_utils.dart';
import 'package:smart_organizer/core/utils/formatters.dart';
import 'package:smart_organizer/core/widgets/express_card.dart';
import 'package:smart_organizer/features/reports_settings/state/settings_controller.dart';
import 'package:smart_organizer/features/stock/data/material_item.dart';
import 'package:smart_organizer/features/stock/data/size_variant.dart';
import 'package:smart_organizer/features/stock/data/stock_movement.dart';
import 'package:smart_organizer/features/stock/state/store_controller.dart';
import 'package:smart_organizer/features/stock/widgets/item_detail_sheet.dart';

/// Detailed Date-wise Movement Ledger showing IN, OUT, Transfer, Return, and Adjustments.
class ReportMovementsView extends StatefulWidget {
  const ReportMovementsView({
    super.key,
    required this.storeCtrl,
    required this.settings,
    required this.movements,
    required this.onExportChallanPdf,
    required this.busyPdf,
  });

  final StoreController storeCtrl;
  final SettingsController settings;
  final List<StockMovement> movements;
  final ValueChanged<List<StockMovement>> onExportChallanPdf;
  final bool busyPdf;

  @override
  State<ReportMovementsView> createState() => _ReportMovementsViewState();
}

class _ReportMovementsViewState extends State<ReportMovementsView> {
  MovementType? _typeFilter;

  @override
  Widget build(BuildContext context) {
    final strings = widget.settings.strings;
    final tokens = context.tokens;
    final scheme = context.colors;

    final filtered = _typeFilter == null
        ? widget.movements
        : widget.movements
              .where((m) => m.type == _typeFilter)
              .toList(growable: false);
    final summary = ReportCalculator.summarizeMovements(filtered);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: <Widget>[
              Padding(
                padding: const EdgeInsets.only(right: 6),
                child: ChoiceChip(
                  selected: _typeFilter == null,
                  label: Text(strings.all),
                  onSelected: (_) => setState(() => _typeFilter = null),
                ),
              ),
              for (final t in const <MovementType>[
                MovementType.inPurchase,
                MovementType.outIssue,
                MovementType.returnIn,
                MovementType.transferOut,
                MovementType.adjustment,
              ])
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: ChoiceChip(
                    selected: _typeFilter == t,
                    label: Text(strings.movementTypeLabel(t)),
                    onSelected: (_) => setState(() => _typeFilter = t),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        ExpressCard(
          padding: const EdgeInsets.all(14),
          child: Column(
            children: <Widget>[
              MiniStatRow(
                children: <Widget>[
                  MiniStatTile(
                    icon: LucideIcons.arrowDownLeft,
                    value: AppFormatters.formatNumber(summary.totalInQty),
                    label: strings.reportPeriodInLabel,
                    tint: tokens.inStock,
                  ),
                  MiniStatTile(
                    icon: LucideIcons.arrowUpRight,
                    value: AppFormatters.formatNumber(summary.totalOutQty),
                    label: strings.reportPeriodOutLabel,
                    tint: tokens.outOfStock,
                  ),
                  MiniStatTile(
                    icon: LucideIcons.activity,
                    value: '${summary.entryCount}',
                    label: strings.reportEntriesLabel,
                    tint: scheme.primary,
                  ),
                ],
              ),
              const SizedBox(height: 10),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: widget.busyPdf
                      ? null
                      : () => widget.onExportChallanPdf(filtered),
                  icon: const Icon(LucideIcons.receiptText, size: 16),
                  label: Text(strings.challanPdfTitle),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        if (filtered.isEmpty)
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
              for (final m in filtered) _buildMovementTile(context, m),
            ],
          ),
      ],
    );
  }

  Widget _buildMovementTile(BuildContext context, StockMovement m) {
    final strings = widget.settings.strings;
    final tokens = context.tokens;
    final scheme = context.colors;
    final MaterialItem? item = widget.storeCtrl.itemById(m.itemId);
    final SizeVariant? variant = widget.storeCtrl.variantById(m.variantId);
    final unitStr = variant == null
        ? ''
        : strings.unitLabel(variant.unit, variant.customUnitLabel);
    final isIn = m.signedDelta >= 0;
    final tint = switch (m.type) {
      MovementType.transferOut || MovementType.transferIn => tokens.transfer,
      MovementType.adjustment => scheme.primary,
      _ => isIn ? tokens.inStock : tokens.outOfStock,
    };
    final icon = switch (m.type) {
      MovementType.transferOut ||
      MovementType.transferIn => LucideIcons.arrowLeftRight,
      MovementType.adjustment => LucideIcons.slidersHorizontal,
      _ => isIn ? LucideIcons.arrowDownLeft : LucideIcons.arrowUpRight,
    };

    final metaParts = <String>[
      AppDateUtils.formatShortDate(m.dateKey, hindi: strings.hindi),
      strings.movementTypeLabel(m.type),
      if (variant != null && variant.label.isNotEmpty) variant.label,
      if (m.partyNameSnapshot.isNotEmpty) m.partyNameSnapshot,
      if (m.referenceNo.isNotEmpty) m.referenceNo,
      if (m.note.isNotEmpty) m.note,
    ];

    final qtySign = m.signedDelta >= 0 ? '+' : '-';
    final deltaNum = m.type == MovementType.adjustment
        ? m.signedDelta.abs()
        : m.quantity;

    return ExpressSquish(
      onTap: item == null
          ? null
          : () => ItemDetailSheet.show(
              context,
              itemId: item.itemId,
              highlightVariantId: variant?.variantId,
            ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(
          children: <Widget>[
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: tint.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(11),
              ),
              child: Icon(icon, size: 18, color: tint),
            ),
            const SizedBox(width: 11),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    item?.name ?? m.itemId,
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
                  '$qtySign${AppFormatters.formatQty(deltaNum, unitStr)}',
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w900,
                    color: tint,
                    fontFeatures: const <FontFeature>[
                      FontFeature.tabularFigures(),
                    ],
                  ),
                ),
                Text(
                  '${AppFormatters.formatNumber(m.balanceBefore)} -> ${AppFormatters.formatNumber(m.balanceAfter)}',
                  style: TextStyle(
                    fontSize: 11,
                    color: tokens.muted,
                    fontWeight: FontWeight.w600,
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
