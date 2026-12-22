import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';
import 'package:smart_organizer/app/theme/app_tokens.dart';
import 'package:smart_organizer/core/calc/party_khata_calculator.dart';
import 'package:smart_organizer/core/utils/date_utils.dart';
import 'package:smart_organizer/core/utils/formatters.dart';
import 'package:smart_organizer/core/widgets/express_card.dart';
import 'package:smart_organizer/features/khata_reorder/data/party_entry.dart';
import 'package:smart_organizer/features/khata_reorder/data/party_profile.dart';
import 'package:smart_organizer/features/khata_reorder/state/khata_reorder_controller.dart';
import 'package:smart_organizer/features/khata_reorder/widgets/add_party_sheet.dart';
import 'package:smart_organizer/features/khata_reorder/widgets/khata_share_card.dart';
import 'package:smart_organizer/features/reports_settings/state/settings_controller.dart';
import 'package:smart_organizer/features/stock/data/stock_movement.dart';
import 'package:smart_organizer/features/stock/state/store_controller.dart';
import 'package:smart_organizer/features/stock/widgets/stock_movement_sheet.dart';
import 'package:smart_organizer/services/share_card_service.dart';

/// Party ledger sheet showing unreturned material quantities, cash balance, return trigger, and timeline.
class PartyKhataSheet extends StatelessWidget {
  const PartyKhataSheet({super.key, required this.partyId});

  final String partyId;

  static Future<void> show(BuildContext context, {required String partyId}) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => PartyKhataSheet(partyId: partyId),
    );
  }

  Future<void> _recordCashDialog(
    BuildContext context,
    PartyProfile party,
    SettingsController settings,
  ) async {
    final result =
        await showDialog<
          ({PartyEntryType entryType, double amount, String note})
        >(
          context: context,
          builder: (_) =>
              _CashEntryDialog(currencySymbol: settings.currencySymbol),
        );

    if (result != null && result.amount > 0 && context.mounted) {
      await context.read<KhataReorderController>().addCashEntry(
        storeId: party.storeId,
        partyId: party.partyId,
        entryType: result.entryType,
        amount: result.amount,
        note: result.note,
      );
    }
  }

  void _openReturnSheet(
    BuildContext context,
    PartyProfile party,
    PartyMaterialBalance? row,
    StoreController storeCtrl,
  ) {
    final item = row?.itemId != null ? storeCtrl.itemById(row!.itemId!) : null;
    final variant = row?.variantId != null
        ? storeCtrl.variantById(row!.variantId!)
        : null;
    StockMovementSheet.show(
      context,
      initialType: MovementType.returnIn,
      item: item,
      variant: variant,
      preselectedParty: party,
      maxReturnHintQty: row?.pendingQty,
    );
  }

  Future<void> _confirmDeleteParty(
    BuildContext context,
    PartyProfile party,
    SettingsController settings,
  ) async {
    final strings = settings.strings;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(strings.delete),
        content: Text(strings.deletePartyConfirm(party.name)),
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
      await context.read<KhataReorderController>().deleteParty(party.partyId);
      if (context.mounted) Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsController>();
    final khataCtrl = context.watch<KhataReorderController>();
    final storeCtrl = context.watch<StoreController>();
    final strings = settings.strings;
    final tokens = context.tokens;
    final scheme = context.colors;

    final party = khataCtrl.partyById(partyId);
    if (party == null) {
      return Padding(
        padding: const EdgeInsets.all(24),
        child: Text(strings.none),
      );
    }

    final summary = khataCtrl.summaryForParty(party.partyId);
    final entries = khataCtrl.entriesForParty(party.partyId);
    final netLabel = summary.netRupees > 0.005
        ? '${strings.dueLabel}: ${settings.currencySymbol}${AppFormatters.formatNumber(summary.netRupees)}'
        : (summary.netRupees < -0.005
              ? '${strings.payableLabel}: ${settings.currencySymbol}${AppFormatters.formatNumber(summary.netRupees.abs())}'
              : strings.settledLabel);

    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.78,
      maxChildSize: 0.94,
      minChildSize: 0.45,
      builder: (context, scrollCtrl) => ListView(
        controller: scrollCtrl,
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      party.name,
                      style: const TextStyle(
                        fontSize: 21,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    Text(
                      <String>[
                        strings.partyRoleLabel(party.role),
                        if (party.phone.isNotEmpty) party.phone,
                        if (party.siteOrDept.isNotEmpty) party.siteOrDept,
                      ].join(' · '),
                      style: TextStyle(fontSize: 12.5, color: tokens.muted),
                    ),
                  ],
                ),
              ),
              IconButton(
                onPressed: () =>
                    AddPartySheet.show(context, existingParty: party),
                icon: const Icon(LucideIcons.pencil, size: 19),
              ),
              IconButton(
                onPressed: () => _confirmDeleteParty(context, party, settings),
                icon: Icon(
                  LucideIcons.trash2,
                  size: 19,
                  color: tokens.outOfStock,
                ),
              ),
            ],
          ),
          if (settings.enablePricingValuation) ...<Widget>[
            const SizedBox(height: 10),
            ExpressCard(
              padding: const EdgeInsets.all(14),
              child: Row(
                children: <Widget>[
                  Icon(
                    LucideIcons.wallet,
                    size: 20,
                    color: summary.netRupees >= 0
                        ? tokens.inStock
                        : tokens.lowStock,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      netLabel,
                      style: const TextStyle(
                        fontSize: 16.5,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 10),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: <Widget>[
                FilledButton.icon(
                  onPressed: () => _openReturnSheet(
                    context,
                    party,
                    summary.unreturnedMaterials.isNotEmpty
                        ? summary.unreturnedMaterials.first
                        : null,
                    storeCtrl,
                  ),
                  icon: const Icon(LucideIcons.rotateCcw, size: 16),
                  label: Text(strings.recordReturnBtn),
                ),
                if (settings.enablePricingValuation) ...<Widget>[
                  const SizedBox(width: 8),
                  OutlinedButton.icon(
                    onPressed: () =>
                        _recordCashDialog(context, party, settings),
                    icon: const Icon(LucideIcons.indianRupee, size: 16),
                    label: Text(strings.cashEntryBtn),
                  ),
                ],
                const SizedBox(width: 8),
                OutlinedButton.icon(
                  onPressed: () => ShareCardService.shareText(
                    KhataShareCard.buildWhatsAppText(
                      summary: summary,
                      strings: strings,
                      businessName: settings.companyName,
                      currencySymbol: settings.currencySymbol,
                      showPricing: settings.enablePricingValuation,
                    ),
                    subject: party.name,
                  ),
                  icon: const Icon(LucideIcons.share2, size: 16),
                  label: Text(strings.shareWhatsApp),
                ),
              ],
            ),
          ),
          if (summary.unreturnedMaterials.isNotEmpty) ...<Widget>[
            const SizedBox(height: 16),
            Text(
              strings.unreturnedItemsTitle,
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w900),
            ),
            const SizedBox(height: 8),
            ExpressGroup(
              children: <Widget>[
                for (final row in summary.unreturnedMaterials)
                  ExpressCard(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    child: Row(
                      children: <Widget>[
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Text(
                                '${row.itemName}${row.sizeLabel.isNotEmpty ? ' (${row.sizeLabel})' : ''}',
                                style: const TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              Text(
                                '${strings.pendingLabel}: ${AppFormatters.formatQty(row.pendingQty, row.unit)}',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: tokens.lowStock,
                                ),
                              ),
                            ],
                          ),
                        ),
                        TextButton(
                          onPressed: () =>
                              _openReturnSheet(context, party, row, storeCtrl),
                          child: Text(strings.recordReturnBtn),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ],
          const SizedBox(height: 16),
          Text(
            strings.movementHistoryTitle,
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w900),
          ),
          const SizedBox(height: 8),
          if (entries.isEmpty)
            ExpressCard(
              child: Text(strings.none, style: TextStyle(color: tokens.muted)),
            )
          else
            ExpressGroup(
              children: <Widget>[
                for (final e in entries.take(30))
                  ExpressCard(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    child: Row(
                      children: <Widget>[
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Text(
                                '${strings.partyEntryTypeLabel(e.entryType)}'
                                '${e.itemSummary.isNotEmpty ? ' • ${e.itemSummary}' : ''}',
                                style: const TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              Text(
                                <String>[
                                  AppDateUtils.formatShortDate(
                                    e.dateKey,
                                    hindi: strings.hindi,
                                  ),
                                  if (e.quantity > 0)
                                    AppFormatters.formatQty(e.quantity, e.unit),
                                  if (e.note.isNotEmpty) e.note,
                                ].join(' · '),
                                style: TextStyle(
                                  fontSize: 11.5,
                                  color: tokens.muted,
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (settings.enablePricingValuation && e.amount > 0)
                          Text(
                            '${settings.currencySymbol}${AppFormatters.formatNumber(e.amount)}',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w900,
                              color: scheme.onSurface,
                            ),
                          ),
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

class _CashEntryDialog extends StatefulWidget {
  const _CashEntryDialog({required this.currencySymbol});

  final String currencySymbol;

  @override
  State<_CashEntryDialog> createState() => _CashEntryDialogState();
}

class _CashEntryDialogState extends State<_CashEntryDialog> {
  final TextEditingController _amountCtrl = TextEditingController();
  final TextEditingController _noteCtrl = TextEditingController();
  PartyEntryType _entryType = PartyEntryType.cashReceived;

  @override
  void dispose() {
    _amountCtrl.dispose();
    _noteCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final strings = context.read<SettingsController>().strings;
    return AlertDialog(
      title: Text(strings.cashEntryBtn),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          SegmentedButton<PartyEntryType>(
            showSelectedIcon: false,
            segments: <ButtonSegment<PartyEntryType>>[
              ButtonSegment<PartyEntryType>(
                value: PartyEntryType.cashReceived,
                label: Text(
                  strings.partyEntryTypeLabel(PartyEntryType.cashReceived),
                ),
              ),
              ButtonSegment<PartyEntryType>(
                value: PartyEntryType.cashPaid,
                label: Text(
                  strings.partyEntryTypeLabel(PartyEntryType.cashPaid),
                ),
              ),
            ],
            selected: <PartyEntryType>{_entryType},
            onSelectionChanged: (s) => setState(() => _entryType = s.first),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _amountCtrl,
            autofocus: true,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(
              labelText: '${strings.amountLabel} (${widget.currencySymbol})',
            ),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _noteCtrl,
            decoration: InputDecoration(labelText: strings.noteLabel),
          ),
        ],
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(strings.cancel),
        ),
        FilledButton(
          onPressed: () {
            final amount = double.tryParse(_amountCtrl.text.trim()) ?? 0.0;
            Navigator.of(context).pop((
              entryType: _entryType,
              amount: amount,
              note: _noteCtrl.text.trim(),
            ));
          },
          child: Text(strings.save),
        ),
      ],
    );
  }
}
