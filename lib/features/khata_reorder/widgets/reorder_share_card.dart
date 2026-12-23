import 'package:flutter/material.dart';
import 'package:smart_organizer/core/i18n/app_strings.dart';
import 'package:smart_organizer/core/utils/formatters.dart';
import 'package:smart_organizer/features/khata_reorder/data/reorder_item.dart';

/// Branded card and plain-text WhatsApp builder for sharing pending Reorder Checklist items.
class ReorderShareCard extends StatelessWidget {
  const ReorderShareCard({
    super.key,
    required this.items,
    required this.strings,
    required this.businessName,
    required this.currencySymbol,
    required this.showPricing,
  });

  final List<ReorderItem> items;
  final AppStrings strings;
  final String businessName;
  final String currencySymbol;
  final bool showPricing;

  /// Builds formatted WhatsApp purchase list text for [items].
  static String buildWhatsAppText({
    required List<ReorderItem> items,
    required AppStrings strings,
    required String businessName,
    required String currencySymbol,
    required bool showPricing,
  }) {
    final pending = items.where((i) => !i.isDone).toList(growable: false);
    final buf = StringBuffer()
      ..writeln(
        '${businessName.isNotEmpty ? businessName : strings.appTitle} — ${strings.reorderTabLabel}:',
      );
    var total = 0.0;
    for (var i = 0; i < pending.length; i++) {
      final item = pending[i];
      total += item.estimatedCost;
      final sizePart = item.sizeLabel.isNotEmpty ? ' (${item.sizeLabel})' : '';
      buf.writeln(
        '${i + 1}. ${item.title}$sizePart — ${AppFormatters.formatQty(item.neededQty, item.unit)}',
      );
    }
    if (showPricing && total > 0) {
      buf.writeln(
        'Est. Total: $currencySymbol${AppFormatters.formatNumber(total)}',
      );
    }
    return buf.toString().trim();
  }

  @override
  Widget build(BuildContext context) {
    final pending = items.where((i) => !i.isDone).toList(growable: false);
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
            strings.reorderTabLabel,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 19,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 10),
          for (final item in pending.take(8))
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Row(
                children: <Widget>[
                  Expanded(
                    child: Text(
                      '${item.title} ${item.sizeLabel}',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 12.5,
                      ),
                    ),
                  ),
                  Text(
                    AppFormatters.formatQty(item.neededQty, item.unit),
                    style: const TextStyle(
                      color: Color(0xFFF59E0B),
                      fontSize: 12.5,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
