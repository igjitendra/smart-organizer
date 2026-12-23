import 'dart:io';

import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:smart_organizer/app/theme/app_tokens.dart';
import 'package:smart_organizer/core/i18n/app_strings.dart';
import 'package:smart_organizer/core/utils/formatters.dart';
import 'package:smart_organizer/core/widgets/express_card.dart';
import 'package:smart_organizer/core/widgets/photo_viewer_page.dart';
import 'package:smart_organizer/features/reports_settings/state/settings_controller.dart';
import 'package:smart_organizer/features/stock/data/material_item.dart';
import 'package:smart_organizer/features/stock/data/size_variant.dart';
import 'package:smart_organizer/features/stock/state/store_controller.dart';

/// Inventory list card rendering item metadata, compact summary or bordered variant pills,
/// stage/drawing/bin badges, and quick stock IN/OUT controls.
class MaterialItemCard extends StatelessWidget {
  const MaterialItemCard({
    super.key,
    required this.item,
    required this.variants,
    required this.store,
    required this.settings,
    required this.onTap,
    required this.onQuickIn,
    required this.onQuickOut,
  });

  final MaterialItem item;
  final List<SizeVariant> variants;
  final StoreController store;
  final SettingsController settings;
  final VoidCallback onTap;
  final VoidCallback onQuickIn;
  final VoidCallback onQuickOut;

  static String _normalizeDimText(String raw) => raw
      .trim()
      .toLowerCase()
      .replaceAll('\u00D7', 'x')
      .replaceAll(RegExp(r'\s+'), '');

  static String _stageBadgeText(MaterialStage stage, AppStrings strings) {
    if (strings.hindi) {
      return switch (stage) {
        MaterialStage.fullRaw => 'रॉ',
        MaterialStage.offcut => 'ऑफ़कट',
        MaterialStage.inProcess => 'प्रोसेस',
        MaterialStage.finished => 'तैयार',
      };
    }
    return switch (stage) {
      MaterialStage.fullRaw => 'RAW',
      MaterialStage.offcut => 'OFFCUT',
      MaterialStage.inProcess => 'IN PROCESS',
      MaterialStage.finished => 'FINISHED',
    };
  }

  static Color _stageTint(
    MaterialStage stage,
    AppTokens tokens,
    ColorScheme scheme,
  ) => switch (stage) {
    MaterialStage.offcut => tokens.lowStock,
    MaterialStage.inProcess => scheme.primary,
    MaterialStage.finished => tokens.inStock,
    MaterialStage.fullRaw => tokens.muted,
  };

  @override
  Widget build(BuildContext context) {
    final strings = settings.strings;
    final tokens = context.tokens;
    final scheme = context.colors;

    final category = store.categoryById(item.categoryId);
    final itemStore = store.storeById(item.storeId);
    final isAllLocations =
        store.resolveActiveScopeId(settings.activeStoreId) ==
        StoreController.allLocationsId;
    final totalQty = store.totalQuantityForItem(item.itemId);
    final totalValue = variants.fold<double>(
      0,
      (sum, v) => sum + (v.quantity * v.unitRate),
    );
    final primaryVariant = variants.isNotEmpty ? variants.first : null;
    final firstUnit = primaryVariant != null
        ? strings.unitLabel(primaryVariant.unit, primaryVariant.customUnitLabel)
        : '';
    final isAllOut =
        variants.isNotEmpty && variants.every((v) => v.isOutOfStock);
    final hasLow = variants.any((v) => v.isLowStock);

    final metaParts = <String>[
      if (item.skuOrCode.trim().isNotEmpty) item.skuOrCode.trim(),
      if (item.brandOrGrade.trim().isNotEmpty) item.brandOrGrade.trim(),
    ];

    return ExpressCard(
      padding: EdgeInsets.all(settings.compactView ? 12 : 14),
      onTap: onTap,
      haptic: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              if (!settings.compactView &&
                  settings.enablePhotoProofs &&
                  item.photoPaths.isNotEmpty) ...<Widget>[
                GestureDetector(
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => PhotoViewerPage(
                        filePath: item.photoPaths.first,
                        title: item.name,
                      ),
                    ),
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: Image.file(
                      File(item.photoPaths.first),
                      width: 48,
                      height: 48,
                      fit: BoxFit.cover,
                      errorBuilder: (_, _, _) => Container(
                        width: 48,
                        height: 48,
                        color: scheme.surfaceContainerHigh,
                        child: Icon(
                          LucideIcons.package,
                          size: 20,
                          color: tokens.muted,
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
              ],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: <Widget>[
                        if (category != null)
                          _MiniTag(
                            text: strings.categoryName(category),
                            color: tokens.muted,
                            background: scheme.surfaceContainerHigh,
                          ),
                        if (settings.enableReorderChecklist &&
                            (isAllOut || hasLow))
                          _MiniTag(
                            text: isAllOut
                                ? strings.outOfStockBadge
                                : strings.lowStockBadge,
                            color: isAllOut
                                ? tokens.outOfStock
                                : tokens.lowStock,
                          ),
                        if (settings.compactView &&
                            isAllLocations &&
                            itemStore != null)
                          _MiniTag(text: itemStore.code, color: scheme.primary),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      item.name,
                      maxLines: settings.compactView ? 1 : 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 15.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    if (!settings.compactView && metaParts.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: Text(
                          metaParts.join(' · '),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 12, color: tokens.muted),
                        ),
                      ),
                    if (settings.compactView)
                      Padding(
                        padding: const EdgeInsets.only(top: 3),
                        child: Text(
                          _buildCompactSubline(
                            strings: strings,
                            primaryVariant: primaryVariant,
                            totalQty: totalQty,
                            firstUnit: firstUnit,
                            totalValue: totalValue,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                            color: tokens.muted,
                            fontFeatures: const <FontFeature>[
                              FontFeature.tabularFigures(),
                            ],
                          ),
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
                    AppFormatters.formatQty(totalQty, firstUnit),
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w900,
                      color:
                          settings.enableReorderChecklist && totalQty <= 0.0001
                          ? tokens.outOfStock
                          : scheme.onSurface,
                      fontFeatures: const <FontFeature>[
                        FontFeature.tabularFigures(),
                      ],
                    ),
                  ),
                  if (!settings.compactView &&
                      settings.enablePricingValuation &&
                      totalValue > 0)
                    Text(
                      '${settings.currencySymbol}${AppFormatters.formatNumber(totalValue)}',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: tokens.muted,
                        fontFeatures: const <FontFeature>[
                          FontFeature.tabularFigures(),
                        ],
                      ),
                    ),
                  if (!settings.compactView && variants.isNotEmpty)
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        IconButton(
                          tooltip: strings.stockInBtn,
                          visualDensity: VisualDensity.compact,
                          padding: EdgeInsets.zero,
                          onPressed: onQuickIn,
                          icon: Icon(
                            LucideIcons.circlePlus,
                            size: 19,
                            color: tokens.inStock,
                          ),
                        ),
                        IconButton(
                          tooltip: strings.stockOutBtn,
                          visualDensity: VisualDensity.compact,
                          padding: EdgeInsets.zero,
                          onPressed: onQuickOut,
                          icon: Icon(
                            LucideIcons.circleMinus,
                            size: 19,
                            color: tokens.lowStock,
                          ),
                        ),
                      ],
                    ),
                ],
              ),
            ],
          ),
          if (!settings.compactView && variants.isNotEmpty) ...<Widget>[
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: <Widget>[
                for (final v in variants)
                  _VariantPill(
                    variant: v,
                    store: store,
                    settings: settings,
                    strings: strings,
                    tokens: tokens,
                    showStoreCode: isAllLocations,
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  String _buildCompactSubline({
    required AppStrings strings,
    required SizeVariant? primaryVariant,
    required double totalQty,
    required String firstUnit,
    required double totalValue,
  }) {
    final parts = <String>[AppFormatters.formatQty(totalQty, firstUnit)];
    if (settings.enableSizeVariants && variants.length > 1) {
      parts.add('${variants.length} ${strings.statVariants}');
    } else if (settings.enableSizeVariants && primaryVariant != null) {
      parts.add(primaryVariant.label);
      if (settings.enableOffcutTracking &&
          primaryVariant.stage != MaterialStage.fullRaw) {
        parts.add(_stageBadgeText(primaryVariant.stage, strings));
      }
      final dims = primaryVariant.formattedDimensions;
      if (dims.isNotEmpty &&
          !_normalizeDimText(primaryVariant.label)
              .contains(_normalizeDimText(dims))) {
        parts.add(dims);
      }
    }
    if (settings.enableDrawingRefField &&
        primaryVariant != null &&
        primaryVariant.drawingRef.trim().isNotEmpty) {
      parts.add(primaryVariant.drawingRef.trim());
    }
    if (settings.enableLocationsHierarchy &&
        primaryVariant != null &&
        primaryVariant.binId.isNotEmpty) {
      final bin = store.binById(primaryVariant.binId);
      if (bin != null) {
        parts.add(bin.binCode.isNotEmpty ? bin.binCode : bin.shelfLabel);
      }
    }
    if (settings.enablePricingValuation && totalValue > 0) {
      parts.add(
        '${settings.currencySymbol}${AppFormatters.formatNumber(totalValue)}',
      );
    }
    return parts.join(' · ');
  }
}

class _VariantPill extends StatelessWidget {
  const _VariantPill({
    required this.variant,
    required this.store,
    required this.settings,
    required this.strings,
    required this.tokens,
    required this.showStoreCode,
  });

  final SizeVariant variant;
  final StoreController store;
  final SettingsController settings;
  final AppStrings strings;
  final AppTokens tokens;
  final bool showStoreCode;

  @override
  Widget build(BuildContext context) {
    final scheme = context.colors;
    final bin = (settings.enableLocationsHierarchy && variant.binId.isNotEmpty)
        ? store.binById(variant.binId)
        : null;
    final variantStore = showStoreCode
        ? store.storeById(variant.storeId)
        : null;
    final unitStr = strings.unitLabel(variant.unit, variant.customUnitLabel);
    final dims = settings.enableSizeVariants ? variant.formattedDimensions : '';
    final showDims =
        dims.isNotEmpty &&
        !MaterialItemCard._normalizeDimText(variant.label)
            .contains(MaterialItemCard._normalizeDimText(dims));

    final Color tint;
    if (settings.enableReorderChecklist && variant.isOutOfStock) {
      tint = tokens.outOfStock;
    } else if (settings.enableReorderChecklist && variant.isLowStock) {
      tint = tokens.lowStock;
    } else {
      tint = tokens.inStock;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: tint.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: tint.withValues(alpha: 0.28)),
      ),
      child: Wrap(
        spacing: 5,
        runSpacing: 3,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: <Widget>[
          if (settings.enableSizeVariants)
            Text(
              showDims ? '${variant.label} · $dims' : variant.label,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w800,
                color: scheme.onSurface,
              ),
            ),
          if (settings.enableOffcutTracking &&
              variant.stage != MaterialStage.fullRaw)
            _MiniTag(
              text: MaterialItemCard._stageBadgeText(variant.stage, strings),
              color: MaterialItemCard._stageTint(variant.stage, tokens, scheme),
            ),
          if (settings.enableDrawingRefField &&
              variant.drawingRef.trim().isNotEmpty)
            _IconMiniTag(
              icon: LucideIcons.tag,
              text: variant.drawingRef.trim(),
              color: tokens.muted,
            ),
          Text(
            AppFormatters.formatQty(variant.quantity, unitStr),
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w900,
              color: tint,
              fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
            ),
          ),
          if (bin != null)
            _IconMiniTag(
              icon: LucideIcons.mapPin,
              text: bin.binCode.isNotEmpty ? bin.binCode : bin.shelfLabel,
              color: scheme.primary,
            ),
          if (settings.enablePricingValuation && variant.unitRate > 0)
            Text(
              '${settings.currencySymbol}${AppFormatters.formatNumber(variant.unitRate)}',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: tokens.muted,
                fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
              ),
            ),
          if (settings.enablePhotoProofs && variant.photoPaths.isNotEmpty)
            Icon(LucideIcons.camera, size: 11.5, color: tokens.muted),
          if (variantStore != null)
            _MiniTag(text: variantStore.code, color: scheme.primary),
        ],
      ),
    );
  }
}

class _MiniTag extends StatelessWidget {
  const _MiniTag({required this.text, required this.color, this.background});

  final String text;
  final Color color;
  final Color? background;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: background ?? color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.w800,
          color: color,
        ),
      ),
    );
  }
}

class _IconMiniTag extends StatelessWidget {
  const _IconMiniTag({
    required this.icon,
    required this.text,
    required this.color,
  });

  final IconData icon;
  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(icon, size: 10.5, color: color),
          const SizedBox(width: 3),
          Text(
            text,
            style: TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w700,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}
