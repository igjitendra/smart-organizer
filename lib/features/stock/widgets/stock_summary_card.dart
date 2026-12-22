import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:smart_organizer/app/theme/app_tokens.dart';
import 'package:smart_organizer/core/i18n/app_strings.dart';
import 'package:smart_organizer/core/utils/formatters.dart';
import 'package:smart_organizer/core/widgets/express_card.dart';

/// Top summary KPI card displaying item count, variants, low stock, today's moves, and optional valuation.
class StockSummaryCard extends StatelessWidget {
  const StockSummaryCard({
    super.key,
    required this.strings,
    required this.currencySymbol,
    required this.itemCount,
    required this.variantCount,
    required this.lowStockCount,
    required this.todayMovesCount,
    required this.totalValuation,
    required this.showLowStock,
    required this.showValuation,
    required this.lowStockFilterActive,
    required this.onTapLowStock,
  });

  final AppStrings strings;
  final String currencySymbol;
  final int itemCount;
  final int variantCount;
  final int lowStockCount;
  final int todayMovesCount;
  final double totalValuation;
  final bool showLowStock;
  final bool showValuation;
  final bool lowStockFilterActive;
  final VoidCallback onTapLowStock;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final scheme = context.colors;

    return ExpressCard(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      child: Column(
        children: <Widget>[
          MiniStatRow(
            children: <Widget>[
              MiniStatTile(
                icon: LucideIcons.boxes,
                value: '$itemCount',
                label: strings.statItems,
                tint: scheme.primary,
              ),
              MiniStatTile(
                icon: LucideIcons.layers,
                value: '$variantCount',
                label: strings.statVariants,
                tint: tokens.proof,
              ),
              if (showLowStock)
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: onTapLowStock,
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 2),
                    decoration: lowStockFilterActive
                        ? BoxDecoration(
                            color: tokens.lowStock.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(10),
                          )
                        : null,
                    child: MiniStatTile(
                      icon: LucideIcons.triangleAlert,
                      value: '$lowStockCount',
                      label: strings.statLowStock,
                      tint: lowStockCount > 0 ? tokens.lowStock : tokens.muted,
                    ),
                  ),
                ),
              MiniStatTile(
                icon: LucideIcons.activity,
                value: '$todayMovesCount',
                label: strings.statTodayMoves,
                tint: tokens.inStock,
              ),
            ],
          ),
          if (showValuation) ...<Widget>[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: scheme.surfaceContainerHigh,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                children: <Widget>[
                  Icon(LucideIcons.indianRupee, size: 15, color: tokens.muted),
                  const SizedBox(width: 6),
                  Text(
                    strings.statTotalValue,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: tokens.muted,
                    ),
                  ),
                  const Spacer(),
                  Text(
                    '$currencySymbol${AppFormatters.formatNumber(totalValuation)}',
                    style: TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w900,
                      color: scheme.onSurface,
                      fontFeatures: const <FontFeature>[
                        FontFeature.tabularFigures(),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}
