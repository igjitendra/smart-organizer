import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';
import 'package:smart_organizer/app/theme/app_tokens.dart';
import 'package:smart_organizer/core/motion/express_motion.dart';
import 'package:smart_organizer/core/utils/date_utils.dart';
import 'package:smart_organizer/core/widgets/express_card.dart';
import 'package:smart_organizer/features/reports_settings/state/settings_controller.dart';
import 'package:smart_organizer/features/stock/data/size_variant.dart';
import 'package:smart_organizer/features/stock/data/stock_movement.dart';
import 'package:smart_organizer/features/stock/data/stock_unit.dart';
import 'package:smart_organizer/features/stock/state/store_controller.dart';
import 'package:smart_organizer/features/stock/widgets/add_edit_item_sheet.dart';
import 'package:smart_organizer/features/stock/widgets/item_detail_sheet.dart';
import 'package:smart_organizer/features/stock/widgets/material_item_card.dart';
import 'package:smart_organizer/features/stock/widgets/stock_filter_sheet.dart';
import 'package:smart_organizer/features/stock/widgets/stock_movement_sheet.dart';
import 'package:smart_organizer/features/stock/widgets/stock_summary_card.dart';

/// Primary Stock tab with location switcher, KPI summary filtering, quick actions,
/// search + [StockFilterSheet], and [MaterialItemCard] list.
class StockHomePage extends StatefulWidget {
  const StockHomePage({super.key, this.onScanQr, this.onOpenSettings});

  final VoidCallback? onScanQr;
  final VoidCallback? onOpenSettings;

  @override
  State<StockHomePage> createState() => _StockHomePageState();
}

class _StockHomePageState extends State<StockHomePage> {
  final TextEditingController _searchCtrl = TextEditingController();
  StockFilterStatus _status = StockFilterStatus.all;
  String _categoryId = '';
  MaterialStage? _stage;
  double? _reqLength;
  double? _reqWidth;
  double? _reqThickness;
  DimensionUnit? _fitDimUnit;

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  void _clearFilters(SettingsController settings) => setState(() {
    _status = StockFilterStatus.all;
    _categoryId = '';
    _stage = null;
    _reqLength = null;
    _reqWidth = null;
    _reqThickness = null;
    _fitDimUnit = settings.defaultDimensionUnit;
  });

  Future<void> _openFilterSheet(SettingsController s) async {
    final r = await StockFilterSheet.show(
      context,
      initialStatus: _status,
      initialCategoryId: _categoryId,
      initialStage: _stage,
      initialReqLength: _reqLength,
      initialReqWidth: _reqWidth,
      initialReqThickness: _reqThickness,
      initialFitDimUnit: _fitDimUnit ?? s.defaultDimensionUnit,
    );
    if (r == null || !mounted) return;
    setState(() {
      _status = r.status;
      _categoryId = r.categoryId;
      _stage = r.stage;
      _reqLength = r.reqLength;
      _reqWidth = r.reqWidth;
      _reqThickness = r.reqThickness;
      _fitDimUnit = r.fitDimUnit;
    });
  }

  Future<void> _pickActiveLocation(
    BuildContext context,
    SettingsController settings,
    StoreController storeCtrl,
  ) async {
    final activeStores = storeCtrl.activeStores;
    final strings = settings.strings;
    Widget? checkIf(bool selected, BuildContext c) => selected
        ? Icon(LucideIcons.check, size: 18, color: c.colors.primary)
        : null;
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
                  trailing: checkIf(settings.isAllLocationsSelected, ctx),
                  onTap: () => _selectStore(
                    ctx,
                    settings,
                    SettingsController.allLocationsId,
                  ),
                ),
                for (final st in activeStores)
                  ExpressGroupTile(
                    icon: LucideIcons.warehouse,
                    title: st.name,
                    subtitle: st.code,
                    trailing: checkIf(
                      settings.activeStoreId == st.storeId,
                      ctx,
                    ),
                    onTap: () => _selectStore(ctx, settings, st.storeId),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  void _selectStore(BuildContext ctx, SettingsController s, String id) {
    s.setActiveStoreId(id);
    Navigator.of(ctx).pop();
  }

  void _openQuickMove(
    BuildContext context,
    FilteredStockEntry entry,
    MovementType type,
  ) {
    if (entry.variants.isEmpty) return;
    StockMovementSheet.show(
      context,
      initialType: type,
      item: entry.item,
      variant: entry.variants.first,
    );
  }

  Widget _iconTile(
    IconData icon,
    VoidCallback onTap,
    AppTokens tokens,
    ColorScheme scheme,
  ) => ExpressSquish(
    haptic: true,
    onTap: onTap,
    child: Container(
      width: 42,
      height: 42,
      decoration: BoxDecoration(
        color: scheme.surfaceContainer,
        borderRadius: BorderRadius.circular(13),
        border: Border.all(color: tokens.cardBorder),
      ),
      child: Icon(icon, size: 20, color: scheme.onSurface),
    ),
  );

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
    final locationLabel = activeStore != null
        ? '${activeStore.name} (${activeStore.code})'
        : strings.allLocationsLabel;
    final todayKey = AppDateUtils.dayKey(DateTime.now());
    final todayMoves = storeCtrl
        .movementsForScope(scopeId)
        .where((m) => m.dateKey == todayKey)
        .length;
    final filtered = applyStockFilters(
      storeCtrl: storeCtrl,
      settings: settings,
      scopeId: scopeId,
      query: _searchCtrl.text,
      status: _status,
      categoryId: _categoryId,
      stage: _stage,
      reqLength: _reqLength,
      reqWidth: _reqWidth,
      reqThickness: _reqThickness,
      fitDimUnit: _fitDimUnit ?? settings.defaultDimensionUnit,
    );
    final hasFilters = filtered.activeLabels.isNotEmpty;
    final entries = filtered.entries;
    final title = settings.companyName.isNotEmpty
        ? settings.companyName
        : strings.appTitle;

    return CustomScrollView(
      slivers: <Widget>[
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
          sliver: SliverList.list(
            children: <Widget>[
              Row(
                children: <Widget>[
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          title,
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
                                    locationLabel,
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
                    _iconTile(
                      LucideIcons.qrCode,
                      widget.onScanQr!,
                      tokens,
                      scheme,
                    ),
                  ],
                  if (widget.onOpenSettings != null) ...<Widget>[
                    const SizedBox(width: 8),
                    _iconTile(
                      LucideIcons.settings,
                      widget.onOpenSettings!,
                      tokens,
                      scheme,
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 12),
              StockSummaryCard(
                strings: strings,
                currencySymbol: settings.currencySymbol,
                itemCount: storeCtrl.itemsForScope(scopeId).length,
                variantCount: storeCtrl.variantsForScope(scopeId).length,
                lowStockCount: storeCtrl
                    .lowStockVariantsForScope(scopeId)
                    .length,
                todayMovesCount: todayMoves,
                totalValuation: storeCtrl.totalValuationForScope(scopeId),
                showVariants: settings.enableSizeVariants,
                showLowStock: settings.enableReorderChecklist,
                showValuation: settings.enablePricingValuation,
                lowStockFilterActive:
                    filtered.effectiveStatus == StockFilterStatus.lowStock,
                onLowStockTap: () => setState(() {
                  _status =
                      filtered.effectiveStatus == StockFilterStatus.lowStock
                      ? StockFilterStatus.all
                      : StockFilterStatus.lowStock;
                }),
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
                    const SizedBox(width: 8),
                    OutlinedButton.icon(
                      onPressed: () => AddEditItemSheet.show(context),
                      icon: const Icon(LucideIcons.plus, size: 16),
                      label: Text(strings.newItemBtn),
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
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: <Widget>[
                  Expanded(
                    child: TextField(
                      controller: _searchCtrl,
                      onChanged: (_) => setState(() {}),
                      decoration: InputDecoration(
                        hintText: strings.searchHint,
                        prefixIcon: const Icon(LucideIcons.search, size: 18),
                        suffixIcon: _searchCtrl.text.isEmpty
                            ? null
                            : IconButton(
                                onPressed: () => setState(_searchCtrl.clear),
                                icon: const Icon(LucideIcons.x, size: 16),
                              ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Tooltip(
                    message: strings.filtersTitle,
                    child: ExpressSquish(
                      haptic: true,
                      onTap: () => _openFilterSheet(settings),
                      child: Stack(
                        clipBehavior: Clip.none,
                        children: <Widget>[
                          Container(
                            width: 46,
                            height: 46,
                            decoration: BoxDecoration(
                              color: hasFilters
                                  ? scheme.primary.withValues(alpha: 0.14)
                                  : scheme.surfaceContainer,
                              borderRadius: BorderRadius.circular(13),
                              border: Border.all(
                                color: hasFilters
                                    ? scheme.primary
                                    : tokens.cardBorder,
                              ),
                            ),
                            child: Icon(
                              LucideIcons.slidersHorizontal,
                              size: 19,
                              color: hasFilters
                                  ? scheme.primary
                                  : scheme.onSurface,
                            ),
                          ),
                          if (hasFilters)
                            Positioned(
                              top: 8,
                              right: 8,
                              child: Container(
                                width: 8,
                                height: 8,
                                decoration: BoxDecoration(
                                  color: scheme.primary,
                                  shape: BoxShape.circle,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
              if (hasFilters) ...<Widget>[
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: <Widget>[
                    for (final label in filtered.activeLabels)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 9,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: scheme.primary.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          label,
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w800,
                            color: scheme.primary,
                          ),
                        ),
                      ),
                    TextButton(
                      onPressed: () => _clearFilters(settings),
                      style: TextButton.styleFrom(
                        visualDensity: VisualDensity.compact,
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                      ),
                      child: Text(strings.clearAllLabel),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
        if (entries.isEmpty)
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 110),
            sliver: SliverToBoxAdapter(
              child: ExpressCard(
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
              ),
            ),
          )
        else
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 110),
            sliver: SliverList.builder(
              itemCount: entries.length,
              itemBuilder: (context, index) {
                final entry = entries[index];
                return Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: MaterialItemCard(
                    item: entry.item,
                    variants: entry.variants,
                    store: storeCtrl,
                    settings: settings,
                    onTap: () => ItemDetailSheet.show(
                      context,
                      itemId: entry.item.itemId,
                    ),
                    onQuickIn: () =>
                        _openQuickMove(context, entry, MovementType.inPurchase),
                    onQuickOut: () =>
                        _openQuickMove(context, entry, MovementType.outIssue),
                  ),
                );
              },
            ),
          ),
      ],
    );
  }
}
