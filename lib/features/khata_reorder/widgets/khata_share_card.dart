import 'package:flutter/material.dart';
import 'package:smart_organizer/core/calc/party_khata_calculator.dart';
import 'package:smart_organizer/core/i18n/app_strings.dart';
import 'package:smart_organizer/core/utils/formatters.dart';

/// Branded card widget rendered into a PNG via `ShareCardService` for Party Khata WhatsApp sharing.
class KhataShareCard extends StatelessWidget {
  const KhataShareCard({
    super.key,
    required this.summary,
    required this.strings,
    required this.businessName,
    required this.currencySymbol,
    required this.showPricing,
  });

  final PartyBalanceSummary summary;
  final AppStrings strings;
  final String businessName;
  final String currencySymbol;
  final bool showPricing;

  /// Builds a concise plain-text WhatsApp summary for [summary].
  static String buildWhatsAppText({
    required PartyBalanceSummary summary,
    required AppStrings strings,
    required String businessName,
    required String currencySymbol,
    required bool showPricing,
  }) {
    final buf = StringBuffer()
      ..writeln(
        '${businessName.isNotEmpty ? businessName : strings.appTitle} — ${summary.party.name} (${strings.partyRoleLabel(summary.party.role)})',
      );
    if (summary.unreturnedMaterials.isNotEmpty) {
      buf.writeln('${strings.unreturnedItemsTitle}:');
      for (final row in summary.unreturnedMaterials) {
        buf.writeln(
          '• ${row.itemName}${row.sizeLabel.isNotEmpty ? ' (${row.sizeLabel})' : ''}: ${AppFormatters.formatQty(row.pendingQty, row.unit)}',
        );
      }
    }
    if (showPricing) {
      final balLabel = summary.netRupees > 0.005
          ? 'Due: $currencySymbol${AppFormatters.formatNumber(summary.netRupees)}'
          : (summary.netRupees < -0.005
                ? 'Payable: $currencySymbol${AppFormatters.formatNumber(summary.netRupees.abs())}'
                : 'Settled');
      buf.writeln('Balance: $balLabel');
    }
    return buf.toString().trim();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 340,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: const Color(0xFF141815),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFF2B352D)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            businessName.isNotEmpty ? businessName : strings.appTitle,
            style: const TextStyle(
              color: Color(0xFF22C55E),
              fontSize: 12,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            summary.party.name,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 20,
              fontWeight: FontWeight.w900,
            ),
          ),
          Text(
            strings.partyRoleLabel(summary.party.role),
            style: const TextStyle(color: Color(0xFF9CA3AF), fontSize: 12),
          ),
          if (summary.unreturnedMaterials.isNotEmpty) ...<Widget>[
            const SizedBox(height: 12),
            Text(
              strings.unreturnedItemsTitle,
              style: const TextStyle(
                color: Color(0xFFF59E0B),
                fontSize: 12,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 6),
            for (final row in summary.unreturnedMaterials.take(6))
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Row(
                  children: <Widget>[
                    Expanded(
                      child: Text(
                        '${row.itemName} ${row.sizeLabel}',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 12.5,
                        ),
                      ),
                    ),
                    Text(
                      AppFormatters.formatQty(row.pendingQty, row.unit),
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ),
          ],
          if (showPricing) ...<Widget>[
            const Divider(color: Color(0xFF2B352D), height: 20),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: <Widget>[
                const Text(
                  'Net Balance',
                  style: TextStyle(color: Color(0xFF9CA3AF), fontSize: 12.5),
                ),
                Text(
                  '$currencySymbol${AppFormatters.formatNumber(summary.netRupees)}',
                  style: const TextStyle(
                    color: Color(0xFF22C55E),
                    fontSize: 18,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
