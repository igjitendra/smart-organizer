import 'dart:io';

import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';
import 'package:smart_organizer/app/theme/app_tokens.dart';
import 'package:smart_organizer/core/i18n/app_strings.dart';
import 'package:smart_organizer/core/motion/express_motion.dart';
import 'package:smart_organizer/core/utils/date_utils.dart';
import 'package:smart_organizer/core/utils/formatters.dart';
import 'package:smart_organizer/core/widgets/express_card.dart';
import 'package:smart_organizer/core/widgets/photo_viewer_page.dart';
import 'package:smart_organizer/features/reports_settings/state/settings_controller.dart';
import 'package:smart_organizer/features/stock/data/material_item.dart';
import 'package:smart_organizer/features/stock/data/size_variant.dart';
import 'package:smart_organizer/features/stock/data/stock_movement.dart';
import 'package:smart_organizer/features/stock/state/store_controller.dart';
import 'package:smart_organizer/features/stock/widgets/add_edit_item_sheet.dart';
import 'package:smart_organizer/features/stock/widgets/item_detail_sheet.dart';
import 'package:smart_organizer/features/stock/widgets/stock_movement_sheet.dart';
import 'package:smart_organizer/features/stock/widgets/stock_summary_card.dart';

enum _StockFilter { all, lowStock, outOfStock, photos }

/// Primary Stock tab with Company/Shop store switcher, live search, quick IN/OUT/Transfer strip, and variant cards.
class StockHomePage extends StatefulWidget {
  const StockHomePage({super.key, this.onScanQr, this.onOpenSettings});

  final VoidCallback? onScanQr;
  final VoidCallback? onOpenSettings;

  @override
  State<StockHomePage> createState() => _StockHomePageState();
}

class _StockHomePageState extends State<StockHomePage> {
  final TextEditingController _searchCtrl = TextEditingController();
  _StockFilter _filter = _StockFilter.all;
  String? _selectedCategoryId;

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickActiveLocation(
    BuildContext context,
    SettingsController settings,
    StoreController storeCtrl,
  ) async {
    final strings = settings.strings;
    final activeStores = storeCtrl.activeStores;
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
          children: <Widget>[
            Text(
              strings.storeOrGodown,
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900),
            ),
            const SizedBox(height: 10),
            ExpressGroup(
              children: <Widget>[
                ExpressGroupTile(
                  icon: LucideIcons.layers,
                  title: strings.allLocationsLabel,
                  subtitle: '${activeStores.length}',
                  trailing: settings.isAllLocationsSelected
                      ? Icon(
                          LucideIcons.check,
                          size: 18,
                          color: ctx.colors.primary,
                        )
                      : null,
                  onTap: () {
                    settings.setActiveStoreId(
                      SettingsController.allLocationsId,
                    );
                    Navigator.of(ctx).pop();
                  },
                ),
                for (final store in activeStores)
                  ExpressGroupTile(
                    icon: LucideIcons.warehouse,
                    title: store.name,
                    subtitle: store.code,
                    trailing: settings.activeStoreId == store.storeId
                        ? Icon(
                            LucideIcons.check,
                            size: 18,
                            color: ctx.colors.primary,
                          )
                        : null,
                    onTap: () {
                      settings.setActiveStoreId(store.storeId);
                      Navigator.of(ctx).pop();
                    },
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsController>();
    final storeCtrl = context.watch<StoreController>();
    final strings = settings.strings;
    final tokens = context.tokens;
    final scheme = context.colors;

    final scopeId = storeCtrl.resolveActiveScopeId(settings.activeStoreId);
    final activeStore = scopeId == StoreController.allLocationsId
        ? null
        : storeCtrl.storeById(scopeId);
    final locationChipLabel = activeStore != null
        ? '${activeStore.name} (${activeStore.code})'
        : strings.allLocationsLabel;

    final allScopedItems = storeCtrl.itemsForScope(scopeId);
    final scopedVariants = storeCtrl.variantsForScope(scopeId);
    final lowVariants = storeCtrl.lowStockVariantsForScope(scopeId);
    final todayKey = AppDateUtils.dayKey(DateTime.now());
    final todayMoves = storeCtrl
        .movementsForScope(scopeId)
        .where((m) => m.dateKey == todayKey)
        .length;

    final searchedItems = storeCtrl.searchItems(
      activeStoreId: scopeId,
      query: _searchCtrl.text,
    );

    final filteredItems = searchedItems
        .where((item) {
          if (_selectedCategoryId != null &&
              item.categoryId != _selectedCategoryId) {
            return false;
          }
          final itemVariants = storeCtrl.variantsForItem(item.itemId);
          return switch (_filter) {
            _StockFilter.all => true,
            _StockFilter.lowStock => itemVariants.any((v) => v.isLowStock),
            _StockFilter.outOfStock => itemVariants.any((v) => v.isOutOfStock),
            _StockFilter.photos => item.photoPaths.isNotEmpty,
          };
        })
        .toList(growable: false);

    final headerTitle = settings.companyName.isNotEmpty
        ? settings.companyName
        : strings.appTitle;

    return CustomScrollView(
      slivers: <Widget>[
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 110),
          sliver: SliverList.list(
            children: <Widget>[
              Row(
                children: <Widget>[
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          headerTitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 24,
                            fontWeight: FontWeight.w900,
                            letterSpacing: -0.5,
                          ),
                        ),
                        const SizedBox(height: 4),
                        ExpressSquish(
                          haptic: true,
                          onTap: () =>
                              _pickActiveLocation(context, settings, storeCtrl),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 5,
                            ),
                            decoration: BoxDecoration(
                              color: scheme.primary.withValues(alpha: 0.13),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: <Widget>[
                                Icon(
                                  LucideIcons.mapPin,
                                  size: 14,
                                  color: scheme.primary,
                                ),
                                const SizedBox(width: 5),
                                Flexible(
                                  child: Text(
                                    locationChipLabel,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w800,
                                      color: scheme.primary,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 4),
                                Icon(
                                  LucideIcons.chevronDown,
                                  size: 14,
                                  color: scheme.primary,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (settings.enableQrScanner &&
                      widget.onScanQr != null) ...<Widget>[
                    const SizedBox(width: 8),
                    ExpressSquish(
                      haptic: true,
                      onTap: widget.onScanQr,
                      child: Container(
                        width: 42,
                        height: 42,
                        decoration: BoxDecoration(
                          color: scheme.surfaceContainer,
                          borderRadius: BorderRadius.circular(13),
                          border: Border.all(color: tokens.cardBorder),
                        ),
                        child: Icon(
                          LucideIcons.qrCode,
                          size: 20,
                          color: scheme.onSurface,
                        ),
                      ),
                    ),
                  ],
                  if (widget.onOpenSettings != null) ...<Widget>[
                    const SizedBox(width: 8),
                    ExpressSquish(
                      haptic: true,
                      onTap: widget.onOpenSettings,
                      child: Container(
                        width: 42,
                        height: 42,
                        decoration: BoxDecoration(
                          color: scheme.surfaceContainer,
                          borderRadius: BorderRadius.circular(13),
                          border: Border.all(color: tokens.cardBorder),
                        ),
                        child: Icon(
                          LucideIcons.settings,
                          size: 20,
                          color: scheme.onSurface,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _searchCtrl,
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                  hintText: strings.searchHint,
                  prefixIcon: const Icon(LucideIcons.search, size: 18),
                  suffixIcon: _searchCtrl.text.isEmpty
                      ? null
                      : IconButton(
                          onPressed: () {
                            _searchCtrl.clear();
                            setState(() {});
                          },
                          icon: const Icon(LucideIcons.x, size: 16),
                        ),
                ),
              ),
              const SizedBox(height: 12),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: <Widget>[
                    FilledButton.icon(
                      onPressed: () => StockMovementSheet.show(
                        context,
                        initialType: MovementType.inPurchase,
                      ),
                      style: FilledButton.styleFrom(
                        backgroundColor: tokens.inStock,
                        foregroundColor: Colors.black,
                      ),
                      icon: const Icon(LucideIcons.arrowDownLeft, size: 16),
                      label: Text(strings.stockInBtn),
                    ),
                    const SizedBox(width: 8),
                    FilledButton.icon(
                      onPressed: () => StockMovementSheet.show(
                        context,
                        initialType: MovementType.outIssue,
                      ),
                      style: FilledButton.styleFrom(
                        backgroundColor: tokens.lowStock,
                        foregroundColor: Colors.black,
                      ),
                      icon: const Icon(LucideIcons.arrowUpRight, size: 16),
                      label: Text(strings.stockOutBtn),
                    ),
                    if (settings.enableLocationsHierarchy ||
                        storeCtrl.activeStores.length > 1) ...<Widget>[
                      const SizedBox(width: 8),
                      OutlinedButton.icon(
                        onPressed: () => StockMovementSheet.show(
                          context,
                          initialType: MovementType.transferOut,
                        ),
                        icon: const Icon(LucideIcons.arrowLeftRight, size: 16),
                        label: Text(strings.transferBtn),
                      ),
                    ],
                    const SizedBox(width: 8),
                    OutlinedButton.icon(
                      onPressed: () => AddEditItemSheet.show(context),
                      icon: const Icon(LucideIcons.plus, size: 16),
                      label: Text(strings.newItemBtn),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              StockSummaryCard(
                strings: strings,
                currencySymbol: settings.currencySymbol,
                itemCount: allScopedItems.length,
                variantCount: scopedVariants.length,
                lowStockCount: lowVariants.length,
                todayMovesCount: todayMoves,
                totalValuation: storeCtrl.totalValuationForScope(scopeId),
                showLowStock: settings.enableReorderChecklist,
                showValuation: settings.enablePricingValuation,
                lowStockFilterActive: _filter == _StockFilter.lowStock,
                onTapLowStock: () => setState(() {
                  _filter = _filter == _StockFilter.lowStock
                      ? _StockFilter.all
                      : _StockFilter.lowStock;
                }),
              ),
              const SizedBox(height: 12),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: <Widget>[
                    ChoiceChip(
                      selected: _filter == _StockFilter.all,
                      label: Text(strings.filterAll),
                      onSelected: (_) =>
                          setState(() => _filter = _StockFilter.all),
                    ),
                    if (settings.enableReorderChecklist) ...<Widget>[
                      const SizedBox(width: 6),
                      ChoiceChip(
                        selected: _filter == _StockFilter.lowStock,
                        label: Text(strings.filterLowStock),
                        onSelected: (_) =>
                            setState(() => _filter = _StockFilter.lowStock),
                      ),
                    ],
                    const SizedBox(width: 6),
                    ChoiceChip(
                      selected: _filter == _StockFilter.outOfStock,
                      label: Text(strings.filterOutStock),
                      onSelected: (_) =>
                          setState(() => _filter = _StockFilter.outOfStock),
                    ),
                    if (settings.enablePhotoProofs) ...<Widget>[
                      const SizedBox(width: 6),
                      ChoiceChip(
                        selected: _filter == _StockFilter.photos,
                        label: Text(strings.filterPhotos),
                        onSelected: (_) =>
                            setState(() => _filter = _StockFilter.photos),
                      ),
                    ],
                    const SizedBox(width: 6),
                    DropdownButton<String?>(
                      value: _selectedCategoryId,
                      underline: const SizedBox.shrink(),
                      hint: Text(strings.filterCategory),
                      items: <DropdownMenuItem<String?>>[
                        DropdownMenuItem<String?>(
                          value: null,
                          child: Text(strings.all),
                        ),
                        for (final cat in storeCtrl.categories)
                          DropdownMenuItem<String?>(
                            value: cat.categoryId,
                            child: Text(strings.categoryName(cat)),
                          ),
                      ],
                      onChanged: (v) => setState(() => _selectedCategoryId = v),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              if (filteredItems.isEmpty)
                ExpressCard(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    children: <Widget>[
                      Icon(
                        LucideIcons.packageOpen,
                        size: 38,
                        color: tokens.muted,
                      ),
                      const SizedBox(height: 10),
                      Text(
                        strings.emptyStockTitle,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        strings.emptyStockDesc,
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 12.5, color: tokens.muted),
                      ),
                    ],
                  ),
                )
              else
                for (var i = 0; i < filteredItems.length; i++)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: _MaterialItemCard(item: filteredItems[i]),
                  ),
            ],
          ),
        ),
      ],
    );
  }
}

class _MaterialItemCard extends StatelessWidget {
  const _MaterialItemCard({required this.item});

  final MaterialItem item;

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsController>();
    final storeCtrl = context.watch<StoreController>();
    final strings = settings.strings;
    final tokens = context.tokens;
    final scheme = context.colors;

    final variants = storeCtrl.variantsForItem(item.itemId);
    final store = storeCtrl.storeById(item.storeId);
    final category = storeCtrl.categoryById(item.categoryId);
    final totalQty = storeCtrl.totalQuantityForItem(item.itemId);
    final firstUnit = variants.isNotEmpty
        ? strings.unitLabel(variants.first.unit, variants.first.customUnitLabel)
        : '';

    return ExpressCard(
      padding: EdgeInsets.all(settings.compactView ? 12 : 14),
      onTap: () => ItemDetailSheet.show(context, itemId: item.itemId),
      haptic: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              if (settings.enablePhotoProofs &&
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
                    Text(
                      item.name,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      children: <Widget>[
                        if (settings.isAllLocationsSelected && store != null)
                          Text(
                            store.code,
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w800,
                              color: scheme.primary,
                            ),
                          ),
                        if (category != null)
                          Text(
                            strings.categoryName(category),
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                              color: tokens.muted,
                            ),
                          ),
                        if (item.brandOrGrade.isNotEmpty)
                          Text(
                            item.brandOrGrade,
                            style: TextStyle(
                              fontSize: 11.5,
                              color: tokens.muted,
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: <Widget>[
                  Text(
                    AppFormatters.formatQty(totalQty, firstUnit),
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w900,
                      color: totalQty <= 0.0001
                          ? tokens.outOfStock
                          : scheme.onSurface,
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
                          visualDensity: VisualDensity.compact,
                          padding: EdgeInsets.zero,
                          onPressed: () => StockMovementSheet.show(
                            context,
                            initialType: MovementType.inPurchase,
                            item: item,
                            variant: variants.first,
                          ),
                          icon: Icon(
                            LucideIcons.circlePlus,
                            size: 19,
                            color: tokens.inStock,
                          ),
                        ),
                        IconButton(
                          visualDensity: VisualDensity.compact,
                          padding: EdgeInsets.zero,
                          onPressed: () => StockMovementSheet.show(
                            context,
                            initialType: MovementType.outIssue,
                            item: item,
                            variant: variants.first,
                          ),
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
          if (variants.isNotEmpty) ...<Widget>[
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: <Widget>[
                for (final v in variants)
                  _VariantPill(
                    variant: v,
                    showSizeLabel: settings.enableSizeVariants,
                    showLocation: settings.enableLocationsHierarchy,
                    showLowBadge: settings.enableReorderChecklist,
                    strings: strings,
                    storeCtrl: storeCtrl,
                    tokens: tokens,
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _VariantPill extends StatelessWidget {
  const _VariantPill({
    required this.variant,
    required this.showSizeLabel,
    required this.showLocation,
    required this.showLowBadge,
    required this.strings,
    required this.storeCtrl,
    required this.tokens,
  });

  final SizeVariant variant;
  final bool showSizeLabel;
  final bool showLocation;
  final bool showLowBadge;
  final AppStrings strings;
  final StoreController storeCtrl;
  final AppTokens tokens;

  @override
  Widget build(BuildContext context) {
    final bin = (showLocation && variant.binId.isNotEmpty)
        ? storeCtrl.binById(variant.binId)
        : null;
    final unitStr = strings.unitLabel(variant.unit, variant.customUnitLabel);
    final Color tint;
    if (variant.isOutOfStock) {
      tint = tokens.outOfStock;
    } else if (showLowBadge && variant.isLowStock) {
      tint = tokens.lowStock;
    } else {
      tint = tokens.inStock;
    }

    final parts = <String>[
      if (showSizeLabel) variant.label,
      AppFormatters.formatQty(variant.quantity, unitStr),
      if (bin != null) bin.binCode,
    ];

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: tint.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: tint.withValues(alpha: 0.28)),
      ),
      child: Text(
        parts.join(' · '),
        style: TextStyle(
          fontSize: 11.5,
          fontWeight: FontWeight.w800,
          color: tint,
          fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
        ),
      ),
    );
  }
}
