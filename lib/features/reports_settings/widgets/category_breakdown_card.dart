import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:smart_organizer/app/theme/app_tokens.dart';
import 'package:smart_organizer/core/i18n/app_strings.dart';
import 'package:smart_organizer/core/utils/formatters.dart';
import 'package:smart_organizer/core/widgets/express_card.dart';
import 'package:smart_organizer/features/stock/data/material_category.dart';
import 'package:smart_organizer/features/stock/data/material_item.dart';
import 'package:smart_organizer/features/stock/data/size_variant.dart';

class _CategoryStat {
  final String label;
  int itemCount = 0;
  double totalQty = 0;
  double totalValue = 0;

  _CategoryStat(this.label);
}

/// Breakdown card summarizing items, quantity, and valuation by material category.
class CategoryBreakdownCard extends StatelessWidget {
  const CategoryBreakdownCard({
    super.key,
    required this.items,
    required this.variants,
    required this.categories,
    required this.strings,
    required this.currencySymbol,
    required this.showPricing,
  });

  final List<MaterialItem> items;
  final List<SizeVariant> variants;
  final List<MaterialCategory> categories;
  final AppStrings strings;
  final String currencySymbol;
  final bool showPricing;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final scheme = context.colors;

    final catById = <String, MaterialCategory>{
      for (final c in categories) c.categoryId: c,
    };
    final itemCat = <String, String>{
      for (final i in items) i.itemId: i.categoryId,
    };
    final stats = <String, _CategoryStat>{};

    for (final item in items) {
      final cat = catById[item.categoryId];
      final label = cat != null ? strings.categoryName(cat) : item.categoryId;
      stats
          .putIfAbsent(item.categoryId, () => _CategoryStat(label))
          .itemCount++;
    }
    for (final v in variants) {
      final cid = itemCat[v.itemId] ?? 'general';
      final cat = catById[cid];
      final label = cat != null ? strings.categoryName(cat) : cid;
      final row = stats.putIfAbsent(cid, () => _CategoryStat(label));
      row.totalQty += v.quantity;
      row.totalValue += v.quantity * v.unitRate;
    }

    final rows = stats.values.toList()
      ..sort((a, b) => b.itemCount.compareTo(a.itemCount));
    final maxItems = rows.isEmpty
        ? 1
        : rows.map((r) => r.itemCount).reduce((a, b) => a > b ? a : b);

    return ExpressCard(
      padding: const EdgeInsets.all(15),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Icon(LucideIcons.chartPie, size: 16, color: scheme.primary),
              const SizedBox(width: 7),
              Text(
                strings.categoryChartTitle,
                style: const TextStyle(
                  fontSize: 15.5,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (rows.isEmpty)
            Text(strings.none, style: TextStyle(color: tokens.muted))
          else
            for (final row in rows.take(6))
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: Text(
                            row.label,
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        Text(
                          '${row.itemCount} ${strings.statItems}'
                          '${showPricing ? ' • $currencySymbol${AppFormatters.formatNumber(row.totalValue)}' : ' • ${AppFormatters.formatNumber(row.totalQty)}'}',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: tokens.muted,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(4),
                      child: LinearProgressIndicator(
                        value: (row.itemCount / (maxItems == 0 ? 1 : maxItems))
                            .clamp(0.05, 1.0),
                        minHeight: 6,
                        backgroundColor: scheme.surfaceContainerHigh,
                        valueColor: AlwaysStoppedAnimation<Color>(
                          scheme.primary,
                        ),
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
