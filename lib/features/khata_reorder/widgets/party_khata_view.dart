import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';
import 'package:smart_organizer/app/theme/app_tokens.dart';
import 'package:smart_organizer/core/utils/formatters.dart';
import 'package:smart_organizer/core/widgets/express_card.dart';
import 'package:smart_organizer/features/khata_reorder/data/party_profile.dart';
import 'package:smart_organizer/features/khata_reorder/state/khata_reorder_controller.dart';
import 'package:smart_organizer/features/khata_reorder/widgets/add_party_sheet.dart';
import 'package:smart_organizer/features/khata_reorder/widgets/party_khata_sheet.dart';
import 'package:smart_organizer/features/reports_settings/state/settings_controller.dart';

/// Party / Worker / Supplier / Customer ledger list view inside Tab 2.
class PartyKhataView extends StatefulWidget {
  const PartyKhataView({super.key});

  @override
  State<PartyKhataView> createState() => _PartyKhataViewState();
}

class _PartyKhataViewState extends State<PartyKhataView> {
  PartyRole? _roleFilter;

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsController>();
    final khataCtrl = context.watch<KhataReorderController>();
    final strings = settings.strings;
    final tokens = context.tokens;
    final scheme = context.colors;

    final parties = khataCtrl.partiesForStore(
      settings.activeStoreId,
      role: _roleFilter,
    );

    var totalDue = 0.0;
    var totalPayable = 0.0;
    for (final p in parties) {
      final sum = khataCtrl.summaryForParty(p.partyId);
      if (sum.netRupees > 0) {
        totalDue += sum.netRupees;
      } else {
        totalPayable += sum.netRupees.abs();
      }
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Row(
          children: <Widget>[
            Expanded(
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: <Widget>[
                    ChoiceChip(
                      selected: _roleFilter == null,
                      label: Text(strings.all),
                      onSelected: (_) => setState(() => _roleFilter = null),
                    ),
                    for (final role in PartyRole.values) ...<Widget>[
                      const SizedBox(width: 6),
                      ChoiceChip(
                        selected: _roleFilter == role,
                        label: Text(strings.partyRoleLabel(role)),
                        onSelected: (_) => setState(() => _roleFilter = role),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            const SizedBox(width: 8),
            FilledButton.icon(
              onPressed: () => AddPartySheet.show(context),
              icon: const Icon(LucideIcons.userPlus, size: 16),
              label: Text(strings.addPartyBtn),
            ),
          ],
        ),
        const SizedBox(height: 12),
        if (settings.enablePricingValuation) ...<Widget>[
          ExpressCard(
            padding: const EdgeInsets.all(14),
            child: MiniStatRow(
              children: <Widget>[
                MiniStatTile(
                  icon: LucideIcons.users,
                  value: '${parties.length}',
                  label: strings.khataTabLabel,
                  tint: scheme.primary,
                ),
                MiniStatTile(
                  icon: LucideIcons.arrowDownLeft,
                  value:
                      '${settings.currencySymbol}${AppFormatters.formatNumber(totalDue)}',
                  label: strings.dueLabel,
                  tint: tokens.inStock,
                ),
                MiniStatTile(
                  icon: LucideIcons.arrowUpRight,
                  value:
                      '${settings.currencySymbol}${AppFormatters.formatNumber(totalPayable)}',
                  label: strings.payableLabel,
                  tint: tokens.lowStock,
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
        ],
        if (parties.isEmpty)
          ExpressCard(
            padding: const EdgeInsets.all(20),
            child: Text(
              strings.none,
              textAlign: TextAlign.center,
              style: TextStyle(color: tokens.muted),
            ),
          )
        else
          ExpressGroup(
            children: <Widget>[
              for (final p in parties)
                () {
                  final sum = khataCtrl.summaryForParty(p.partyId);
                  final pendingItems = sum.unreturnedMaterials.length;
                  final subtitle = <String>[
                    strings.partyRoleLabel(p.role),
                    if (pendingItems > 0)
                      '$pendingItems ${strings.pendingItemsSuffix}',
                    if (p.siteOrDept.isNotEmpty) p.siteOrDept,
                  ].join(' · ');

                  return ExpressGroupTile(
                    icon: LucideIcons.user,
                    title: p.name,
                    subtitle: subtitle,
                    trailing: settings.enablePricingValuation
                        ? Text(
                            '${settings.currencySymbol}${AppFormatters.formatNumber(sum.netRupees)}',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w900,
                              color: sum.netRupees >= 0
                                  ? tokens.inStock
                                  : tokens.lowStock,
                            ),
                          )
                        : (pendingItems > 0
                              ? Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: tokens.lowStock.withValues(
                                      alpha: 0.14,
                                    ),
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Text(
                                    '$pendingItems',
                                    style: TextStyle(
                                      fontWeight: FontWeight.w900,
                                      color: tokens.lowStock,
                                    ),
                                  ),
                                )
                              : null),
                    onTap: () =>
                        PartyKhataSheet.show(context, partyId: p.partyId),
                  );
                }(),
            ],
          ),
      ],
    );
  }
}
