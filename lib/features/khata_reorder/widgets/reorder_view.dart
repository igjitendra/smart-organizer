import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';
import 'package:smart_organizer/app/theme/app_tokens.dart';
import 'package:smart_organizer/core/utils/formatters.dart';
import 'package:smart_organizer/core/widgets/express_card.dart';
import 'package:smart_organizer/features/khata_reorder/state/khata_reorder_controller.dart';
import 'package:smart_organizer/features/khata_reorder/widgets/add_reorder_sheet.dart';
import 'package:smart_organizer/features/khata_reorder/widgets/reorder_share_card.dart';
import 'package:smart_organizer/features/reports_settings/state/settings_controller.dart';
import 'package:smart_organizer/features/stock/data/stock_movement.dart';
import 'package:smart_organizer/features/stock/state/store_controller.dart';
import 'package:smart_organizer/features/stock/widgets/stock_movement_sheet.dart';
import 'package:smart_organizer/services/share_card_service.dart';

/// Combined Auto Low-Stock Alert + Manual Reorder Checklist view inside Tab 2.
class ReorderView extends StatelessWidget {
  const ReorderView({super.key});

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsController>();
    final storeCtrl = context.watch<StoreController>();
    final khataCtrl = context.watch<KhataReorderController>();
    final strings = settings.strings;
    final tokens = context.tokens;

    final lowVariants = storeCtrl.lowStockVariantsForScope(
      settings.activeStoreId,
    );
    final manualItems = khataCtrl.reorderItemsForStore(settings.activeStoreId);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Row(
          children: <Widget>[
            Expanded(
              child: Text(
                '${strings.autoLowStockHeader} (${lowVariants.length})',
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ),
            if (manualItems.any((i) => !i.isDone))
              OutlinedButton.icon(
                onPressed: () => ShareCardService.shareText(
                  ReorderShareCard.buildWhatsAppText(
                    items: manualItems,
                    strings: strings,
                    businessName: settings.companyName,
                    currencySymbol: settings.currencySymbol,
                    showPricing: settings.enablePricingValuation,
                  ),
                  subject: strings.reorderTabLabel,
                ),
                icon: const Icon(LucideIcons.share2, size: 15),
                label: Text(strings.shareWhatsApp),
              ),
          ],
        ),
        const SizedBox(height: 8),
        if (lowVariants.isEmpty)
          ExpressCard(
            child: Text(strings.none, style: TextStyle(color: tokens.muted)),
          )
        else
          ExpressGroup(
            children: <Widget>[
              for (final v in lowVariants)
                () {
                  final item = storeCtrl.itemById(v.itemId);
                  final unitStr = strings.unitLabel(v.unit, v.customUnitLabel);
                  final isOut = v.isOutOfStock;
                  final color = isOut ? tokens.outOfStock : tokens.lowStock;
                  final deficit = (v.minStockAlert - v.quantity).clamp(
                    1.0,
                    1000000.0,
                  );

                  return ExpressCard(
                    padding: const EdgeInsets.all(12),
                    child: Row(
                      children: <Widget>[
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Text(
                                '${item?.name ?? v.itemId} (${v.label})',
                                style: const TextStyle(
                                  fontSize: 14.5,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              Text(
                                '${AppFormatters.formatQty(v.quantity, unitStr)} / Min ${AppFormatters.formatNumber(v.minStockAlert)}',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: color,
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (item != null)
                          TextButton(
                            onPressed: () => StockMovementSheet.show(
                              context,
                              initialType: MovementType.inPurchase,
                              item: item,
                              variant: v,
                            ),
                            child: Text(strings.restockInBtn),
                          ),
                        IconButton(
                          tooltip: strings.addToBuyListBtn,
                          onPressed: () async {
                            await khataCtrl.saveReorderItem(
                              storeId: v.storeId,
                              itemId: v.itemId,
                              variantId: v.variantId,
                              title: item?.name ?? v.label,
                              sizeLabel: v.label,
                              neededQty: deficit,
                              unit: v.unitDisplayLabel,
                              estimatedCost: deficit * v.unitRate,
                              isAutoLowStock: true,
                            );
                            if (context.mounted) {
                              AppToast.show(context, strings.addToBuyListBtn);
                            }
                          },
                          icon: const Icon(LucideIcons.listPlus, size: 18),
                        ),
                      ],
                    ),
                  );
                }(),
            ],
          ),
        const SizedBox(height: 18),
        Row(
          children: <Widget>[
            Expanded(
              child: Text(
                '${strings.manualBuyListHeader} (${manualItems.length})',
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ),
            FilledButton.icon(
              onPressed: () => AddReorderSheet.show(context),
              icon: const Icon(LucideIcons.plus, size: 16),
              label: Text(strings.addToBuyListBtn),
            ),
          ],
        ),
        const SizedBox(height: 8),
        if (manualItems.isEmpty)
          ExpressCard(
            child: Text(strings.none, style: TextStyle(color: tokens.muted)),
          )
        else
          ExpressGroup(
            children: <Widget>[
              for (final r in manualItems)
                ExpressCard(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  child: Row(
                    children: <Widget>[
                      Checkbox(
                        value: r.isDone,
                        onChanged: (_) =>
                            khataCtrl.toggleReorderDone(r.reorderId),
                      ),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              '${r.title}${r.sizeLabel.isNotEmpty ? ' (${r.sizeLabel})' : ''}',
                              style: TextStyle(
                                fontSize: 14.5,
                                fontWeight: FontWeight.w800,
                                decoration: r.isDone
                                    ? TextDecoration.lineThrough
                                    : null,
                                color: r.isDone ? tokens.muted : null,
                              ),
                            ),
                            Text(
                              <String>[
                                AppFormatters.formatQty(r.neededQty, r.unit),
                                if (settings.enablePricingValuation &&
                                    r.estimatedCost > 0)
                                  '${settings.currencySymbol}${AppFormatters.formatNumber(r.estimatedCost)}',
                                if (r.preferredSupplier.isNotEmpty)
                                  r.preferredSupplier,
                              ].join(' · '),
                              style: TextStyle(
                                fontSize: 12,
                                color: tokens.muted,
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        onPressed: () =>
                            khataCtrl.deleteReorderItem(r.reorderId),
                        icon: Icon(
                          LucideIcons.trash2,
                          size: 17,
                          color: tokens.muted,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
      ],
    );
  }
}
