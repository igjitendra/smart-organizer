import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:smart_organizer/app/theme/app_tokens.dart';
import 'package:smart_organizer/core/calc/report_calculator.dart';
import 'package:smart_organizer/core/motion/express_motion.dart';
import 'package:smart_organizer/core/utils/formatters.dart';
import 'package:smart_organizer/core/widgets/express_card.dart';
import 'package:smart_organizer/features/khata_reorder/data/party_profile.dart';
import 'package:smart_organizer/features/khata_reorder/state/khata_reorder_controller.dart';
import 'package:smart_organizer/features/khata_reorder/widgets/party_khata_sheet.dart';
import 'package:smart_organizer/features/reports_settings/state/settings_controller.dart';
import 'package:smart_organizer/features/stock/data/size_variant.dart';
import 'package:smart_organizer/features/stock/state/store_controller.dart';
import 'package:smart_organizer/features/stock/widgets/item_detail_sheet.dart';

/// Detailed Low/Out-of-Stock Alert Register and Party Khata pending-items / rupee balance summary.
class ReportAlertsKhataView extends StatelessWidget {
  const ReportAlertsKhataView({
    super.key,
    required this.storeCtrl,
    required this.khataCtrl,
    required this.settings,
    required this.scopeId,
    required this.variants,
  });

  final StoreController storeCtrl;
  final KhataReorderController khataCtrl;
  final SettingsController settings;
  final String scopeId;
  final List<SizeVariant> variants;

  @override
  Widget build(BuildContext context) {
    final strings = settings.strings;
    final tokens = context.tokens;
    final scheme = context.colors;

    final alerts = settings.enableReorderChecklist
        ? ReportCalculator.filterAlerts(variants)
        : const <SizeVariant>[];
    final parties = settings.enablePartyKhata
        ? khataCtrl.partiesForStore(scopeId)
        : const <PartyProfile>[];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        if (settings.enableReorderChecklist) ...<Widget>[
          Row(
            children: <Widget>[
              Icon(LucideIcons.triangleAlert, size: 15, color: tokens.lowStock),
              const SizedBox(width: 6),
              Text(
                '${strings.reportAlertsHeader} (${alerts.length})',
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w800,
                  color: tokens.muted,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (alerts.isEmpty)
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
                for (final v in alerts) _buildAlertTile(context, v, tokens),
              ],
            ),
          const SizedBox(height: 16),
        ],
        if (settings.enablePartyKhata) ...<Widget>[
          Row(
            children: <Widget>[
              Icon(LucideIcons.handCoins, size: 15, color: scheme.primary),
              const SizedBox(width: 6),
              Text(
                '${strings.reportKhataHeader} (${parties.length})',
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w800,
                  color: tokens.muted,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (parties.isEmpty)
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
                for (final party in parties)
                  _buildPartyTile(context, party.partyId, tokens, scheme),
              ],
            ),
        ],
      ],
    );
  }

  Widget _buildAlertTile(
    BuildContext context,
    SizeVariant v,
    AppTokens tokens,
  ) {
    final strings = settings.strings;
    final item = storeCtrl.itemById(v.itemId);
    final bin = (settings.enableLocationsHierarchy && v.binId.isNotEmpty)
        ? storeCtrl.binById(v.binId)
        : null;
    final tint = v.isOutOfStock ? tokens.outOfStock : tokens.lowStock;
    final unitStr = strings.unitLabel(v.unit, v.customUnitLabel);
    final parts = <String>[
      v.label,
      if (v.minStockAlert > 0)
        'Min: ${AppFormatters.formatQty(v.minStockAlert, unitStr)}',
      if (bin != null) bin.binCode,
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
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: tint.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                v.isOutOfStock
                    ? strings.outOfStockBadge
                    : strings.lowStockBadge,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w900,
                  color: tint,
                ),
              ),
            ),
            const SizedBox(width: 10),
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
                  Text(
                    parts.join(' • '),
                    maxLines: 1,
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
            Text(
              AppFormatters.formatQty(v.quantity, unitStr),
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w900,
                color: tint,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPartyTile(
    BuildContext context,
    String partyId,
    AppTokens tokens,
    ColorScheme scheme,
  ) {
    final strings = settings.strings;
    final summary = khataCtrl.summaryForParty(partyId);
    final party = summary.party;
    final pendingItems = summary.unreturnedMaterials;
    final pendingPreview = pendingItems
        .take(2)
        .map(
          (m) =>
              '${m.itemName}: ${AppFormatters.formatNumber(m.pendingQty)} ${m.unit}',
        )
        .join(', ');

    final rupeeColor = summary.netRupees > 0.01
        ? tokens.inStock
        : (summary.netRupees < -0.01 ? tokens.outOfStock : tokens.muted);
    final balanceText = summary.netRupees.abs() <= 0.01
        ? strings.settledLabel
        : '${summary.netRupees >= 0 ? '+' : '-'}${settings.currencySymbol}${AppFormatters.formatNumber(summary.netRupees.abs())}';

    return ExpressSquish(
      onTap: () => PartyKhataSheet.show(context, partyId: partyId),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(
          children: <Widget>[
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: scheme.primary.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(11),
              ),
              child: Icon(LucideIcons.users, size: 18, color: scheme.primary),
            ),
            const SizedBox(width: 11),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    party.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    pendingItems.isEmpty
                        ? strings.partyRoleLabel(party.role)
                        : '${strings.partyRoleLabel(party.role)} • ${pendingItems.length} ${strings.pendingItemsSuffix} ($pendingPreview)',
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
            if (settings.enablePricingValuation) ...<Widget>[
              const SizedBox(width: 8),
              Text(
                balanceText,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w900,
                  color: rupeeColor,
                ),
              ),
            ],
            const SizedBox(width: 4),
            Icon(LucideIcons.chevronRight, size: 16, color: tokens.muted),
          ],
        ),
      ),
    );
  }
}
