import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';
import 'package:smart_organizer/app/theme/app_tokens.dart';
import 'package:smart_organizer/core/calc/stock_fit_calculator.dart';
import 'package:smart_organizer/core/utils/formatters.dart';
import 'package:smart_organizer/core/widgets/express_expandable_section.dart';
import 'package:smart_organizer/core/widgets/express_sheet_scaffold.dart';
import 'package:smart_organizer/features/reports_settings/state/settings_controller.dart';
import 'package:smart_organizer/features/stock/data/material_item.dart';
import 'package:smart_organizer/features/stock/data/size_variant.dart';
import 'package:smart_organizer/features/stock/data/stock_unit.dart';
import 'package:smart_organizer/features/stock/state/store_controller.dart';

/// Quick status filter applied on [StockHomePage] and configured in [StockFilterSheet].
enum StockFilterStatus { all, lowStock, outOfStock, withPhotos }

/// Criteria returned by [StockFilterSheet] on Apply or Clear All.
typedef StockFilterResult = ({
  StockFilterStatus status,
  String categoryId,
  MaterialStage? stage,
  double? reqLength,
  double? reqWidth,
  double? reqThickness,
  DimensionUnit fitDimUnit,
});

/// Filtered inventory entry pairing a [MaterialItem] with its matched/ranked variants.
typedef FilteredStockEntry = ({MaterialItem item, List<SizeVariant> variants});

/// Applies live [SettingsController] guards, search, status, stage, and `L x W x T` fit ranking.
({
  List<FilteredStockEntry> entries,
  List<String> activeLabels,
  StockFilterStatus effectiveStatus,
})
applyStockFilters({
  required StoreController storeCtrl,
  required SettingsController settings,
  required String scopeId,
  required String query,
  required StockFilterStatus status,
  required String categoryId,
  required MaterialStage? stage,
  required double? reqLength,
  required double? reqWidth,
  required double? reqThickness,
  required DimensionUnit fitDimUnit,
}) {
  final effectiveStatus =
      (status == StockFilterStatus.lowStock &&
              !settings.enableReorderChecklist) ||
          (status == StockFilterStatus.withPhotos &&
              !settings.enablePhotoProofs)
      ? StockFilterStatus.all
      : status;
  final effectiveCategoryId =
      categoryId.isNotEmpty && storeCtrl.categoryById(categoryId) != null
      ? categoryId
      : '';
  final effectiveStage = settings.enableOffcutTracking ? stage : null;
  final fitOn =
      settings.enableDimensionFitSearch && settings.enableSizeVariants;
  final reqL = fitOn ? reqLength : null;
  final reqW = fitOn ? reqWidth : null;
  final reqT = fitOn ? reqThickness : null;
  final hasFit = reqL != null || reqW != null || reqT != null;

  bool matchesStatus(MaterialItem item, SizeVariant v) =>
      switch (effectiveStatus) {
        StockFilterStatus.all => true,
        StockFilterStatus.lowStock => v.isLowStock,
        StockFilterStatus.outOfStock => v.isOutOfStock,
        StockFilterStatus.withPhotos =>
          item.photoPaths.isNotEmpty || v.photoPaths.isNotEmpty,
      };

  final s = settings.strings;
  final cat = effectiveCategoryId.isNotEmpty
      ? storeCtrl.categoryById(effectiveCategoryId)
      : null;
  final dims = AppFormatters.formatDimensions(
    length: reqL,
    width: reqW,
    thickness: reqT,
    dimUnit: fitDimUnit.label,
  );
  final activeLabels = <String>[
    if (effectiveStatus == StockFilterStatus.lowStock) s.filterLowStock,
    if (effectiveStatus == StockFilterStatus.outOfStock) s.filterOutStock,
    if (effectiveStatus == StockFilterStatus.withPhotos) s.filterPhotos,
    if (effectiveStage != null) s.stageLabel(effectiveStage),
    if (cat != null) s.categoryName(cat),
    if (dims.isNotEmpty) s.fitFilterBadge(dims),
  ];

  final searched = storeCtrl.searchItems(activeStoreId: scopeId, query: query);
  final List<FilteredStockEntry> entries;
  if (!hasFit && effectiveStage == null) {
    entries = <FilteredStockEntry>[
      for (final item in searched)
        if (effectiveCategoryId.isEmpty ||
            item.categoryId == effectiveCategoryId)
          if (effectiveStatus == StockFilterStatus.all ||
              storeCtrl
                  .variantsForItem(item.itemId)
                  .any((v) => matchesStatus(item, v)))
            (item: item, variants: storeCtrl.variantsForItem(item.itemId)),
    ];
  } else {
    final itemMap = <String, MaterialItem>{};
    final candidates = <SizeVariant>[];
    for (final item in searched) {
      if (effectiveCategoryId.isNotEmpty &&
          item.categoryId != effectiveCategoryId) {
        continue;
      }
      final hits = storeCtrl
          .variantsForItem(item.itemId)
          .where((v) => matchesStatus(item, v))
          .toList(growable: false);
      if (hits.isEmpty) continue;
      itemMap[item.itemId] = item;
      candidates.addAll(hits);
    }
    final ranked = StockFitCalculator.findFittingVariants(
      variants: candidates,
      reqLength: reqL,
      reqWidth: reqW,
      reqThickness: reqT,
      reqDimUnit: fitDimUnit,
      stageFilter: effectiveStage,
      includeOutOfStock:
          effectiveStatus == StockFilterStatus.outOfStock || !hasFit,
    );
    final grouped = <String, List<SizeVariant>>{};
    for (final v in ranked) {
      grouped.putIfAbsent(v.itemId, () => <SizeVariant>[]).add(v);
    }
    entries = grouped.entries
        .map((e) => (item: itemMap[e.key]!, variants: e.value))
        .toList(growable: false);
  }

  return (
    entries: entries,
    activeLabels: activeLabels,
    effectiveStatus: effectiveStatus,
  );
}

/// Modal bottom sheet housing status, material stage, category, and `L x W x T` fit-finder filters.
class StockFilterSheet extends StatefulWidget {
  const StockFilterSheet({
    super.key,
    required this.initialStatus,
    required this.initialCategoryId,
    required this.initialStage,
    required this.initialReqLength,
    required this.initialReqWidth,
    required this.initialReqThickness,
    required this.initialFitDimUnit,
  });

  final StockFilterStatus initialStatus;
  final String initialCategoryId;
  final MaterialStage? initialStage;
  final double? initialReqLength;
  final double? initialReqWidth;
  final double? initialReqThickness;
  final DimensionUnit initialFitDimUnit;

  /// Presents [StockFilterSheet] with `showDragHandle: false` to avoid double handles.
  static Future<StockFilterResult?> show(
    BuildContext context, {
    required StockFilterStatus initialStatus,
    required String initialCategoryId,
    MaterialStage? initialStage,
    double? initialReqLength,
    double? initialReqWidth,
    double? initialReqThickness,
    required DimensionUnit initialFitDimUnit,
  }) {
    return showModalBottomSheet<StockFilterResult>(
      context: context,
      isScrollControlled: true,
      showDragHandle: false,
      builder: (_) => StockFilterSheet(
        initialStatus: initialStatus,
        initialCategoryId: initialCategoryId,
        initialStage: initialStage,
        initialReqLength: initialReqLength,
        initialReqWidth: initialReqWidth,
        initialReqThickness: initialReqThickness,
        initialFitDimUnit: initialFitDimUnit,
      ),
    );
  }

  @override
  State<StockFilterSheet> createState() => _StockFilterSheetState();
}

class _StockFilterSheetState extends State<StockFilterSheet> {
  late StockFilterStatus _status = widget.initialStatus;
  late String _categoryId = widget.initialCategoryId;
  late MaterialStage? _stage = widget.initialStage;
  late DimensionUnit _fitDimUnit = widget.initialFitDimUnit;
  late final TextEditingController _reqLengthCtrl = TextEditingController(
    text: _formatDimInput(widget.initialReqLength),
  );
  late final TextEditingController _reqWidthCtrl = TextEditingController(
    text: _formatDimInput(widget.initialReqWidth),
  );
  late final TextEditingController _reqThicknessCtrl = TextEditingController(
    text: _formatDimInput(widget.initialReqThickness),
  );

  @override
  void dispose() {
    _reqLengthCtrl.dispose();
    _reqWidthCtrl.dispose();
    _reqThicknessCtrl.dispose();
    super.dispose();
  }

  static String _formatDimInput(double? value) {
    if (value == null || !value.isFinite || value <= 0) return '';
    return value == value.roundToDouble()
        ? value.round().toString()
        : value.toString();
  }

  static double? _parsePositive(TextEditingController ctrl) {
    final parsed = double.tryParse(ctrl.text.trim());
    if (parsed == null || !parsed.isFinite || parsed <= 0) return null;
    return parsed;
  }

  void _clearAll(SettingsController settings) {
    Navigator.of(context).pop<StockFilterResult>((
      status: StockFilterStatus.all,
      categoryId: '',
      stage: null,
      reqLength: null,
      reqWidth: null,
      reqThickness: null,
      fitDimUnit: settings.defaultDimensionUnit,
    ));
  }

  void _apply(SettingsController settings) {
    final effectiveStatus =
        (_status == StockFilterStatus.lowStock &&
                !settings.enableReorderChecklist) ||
            (_status == StockFilterStatus.withPhotos &&
                !settings.enablePhotoProofs)
        ? StockFilterStatus.all
        : _status;
    final fitEnabled =
        settings.enableDimensionFitSearch && settings.enableSizeVariants;
    Navigator.of(context).pop<StockFilterResult>((
      status: effectiveStatus,
      categoryId: _categoryId,
      stage: settings.enableOffcutTracking ? _stage : null,
      reqLength: fitEnabled ? _parsePositive(_reqLengthCtrl) : null,
      reqWidth: fitEnabled ? _parsePositive(_reqWidthCtrl) : null,
      reqThickness: fitEnabled ? _parsePositive(_reqThicknessCtrl) : null,
      fitDimUnit: _fitDimUnit,
    ));
  }

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsController>();
    final storeCtrl = context.watch<StoreController>();
    final strings = settings.strings;
    final tokens = context.tokens;

    final effectiveStatus =
        (_status == StockFilterStatus.lowStock &&
                !settings.enableReorderChecklist) ||
            (_status == StockFilterStatus.withPhotos &&
                !settings.enablePhotoProofs)
        ? StockFilterStatus.all
        : _status;
    final fitEnabled =
        settings.enableDimensionFitSearch && settings.enableSizeVariants;
    final hasInitialFit =
        _reqLengthCtrl.text.isNotEmpty ||
        _reqWidthCtrl.text.isNotEmpty ||
        _reqThicknessCtrl.text.isNotEmpty;

    return ExpressSheetScaffold(
      title: strings.filtersTitle,
      primaryLabel: strings.applyBtn,
      onPrimaryPressed: () => _apply(settings),
      secondaryLabel: strings.clearAllLabel,
      onSecondaryPressed: () => _clearAll(settings),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: <Widget>[
              ChoiceChip(
                selected: effectiveStatus == StockFilterStatus.all,
                label: Text(strings.filterAll),
                onSelected: (_) =>
                    setState(() => _status = StockFilterStatus.all),
              ),
              if (settings.enableReorderChecklist)
                ChoiceChip(
                  selected: effectiveStatus == StockFilterStatus.lowStock,
                  label: Text(strings.filterLowStock),
                  onSelected: (_) =>
                      setState(() => _status = StockFilterStatus.lowStock),
                ),
              ChoiceChip(
                selected: effectiveStatus == StockFilterStatus.outOfStock,
                label: Text(strings.filterOutStock),
                onSelected: (_) =>
                    setState(() => _status = StockFilterStatus.outOfStock),
              ),
              if (settings.enablePhotoProofs)
                ChoiceChip(
                  selected: effectiveStatus == StockFilterStatus.withPhotos,
                  label: Text(strings.filterPhotos),
                  onSelected: (_) =>
                      setState(() => _status = StockFilterStatus.withPhotos),
                ),
            ],
          ),
          if (settings.enableOffcutTracking) ...<Widget>[
            const SizedBox(height: 16),
            _SectionLabel(label: strings.stageSectionLabel, tokens: tokens),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: <Widget>[
                ChoiceChip(
                  selected: _stage == null,
                  label: Text(strings.filterAll),
                  onSelected: (_) => setState(() => _stage = null),
                ),
                for (final stage in MaterialStage.values)
                  ChoiceChip(
                    selected: _stage == stage,
                    label: Text(strings.stageLabel(stage)),
                    onSelected: (_) => setState(() => _stage = stage),
                  ),
              ],
            ),
          ],
          const SizedBox(height: 16),
          _SectionLabel(label: strings.filterCategory, tokens: tokens),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: <Widget>[
              ChoiceChip(
                selected: _categoryId.isEmpty,
                label: Text(strings.filterAll),
                onSelected: (_) => setState(() => _categoryId = ''),
              ),
              for (final cat in storeCtrl.categories)
                ChoiceChip(
                  selected: _categoryId == cat.categoryId,
                  label: Text(strings.categoryName(cat)),
                  onSelected: (_) =>
                      setState(() => _categoryId = cat.categoryId),
                ),
            ],
          ),
          if (fitEnabled) ...<Widget>[
            const SizedBox(height: 16),
            ExpressExpandableSection(
              icon: LucideIcons.ruler,
              title: strings.fitFinderTitle,
              summary: strings.fitFinderSubtitle,
              initiallyExpanded: hasInitialFit,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: TextField(
                          controller: _reqLengthCtrl,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          decoration: InputDecoration(
                            labelText: strings.reqLengthLabel,
                            isDense: true,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          controller: _reqWidthCtrl,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          decoration: InputDecoration(
                            labelText: strings.reqWidthLabel,
                            isDense: true,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: TextField(
                          controller: _reqThicknessCtrl,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          decoration: InputDecoration(
                            labelText: strings.reqThicknessLabel,
                            isDense: true,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: DropdownButtonFormField<DimensionUnit>(
                          initialValue: _fitDimUnit,
                          isExpanded: true,
                          decoration: InputDecoration(
                            labelText: strings.defaultDimUnitLabel,
                            isDense: true,
                          ),
                          items: <DropdownMenuItem<DimensionUnit>>[
                            for (final unit in DimensionUnit.values)
                              DropdownMenuItem<DimensionUnit>(
                                value: unit,
                                child: Text(unit.label),
                              ),
                          ],
                          onChanged: (value) {
                            if (value != null) {
                              setState(() => _fitDimUnit = value);
                            }
                          },
                        ),
                      ),
                    ],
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

class _SectionLabel extends StatelessWidget {
  const _SectionLabel({required this.label, required this.tokens});

  final String label;
  final AppTokens tokens;

  @override
  Widget build(BuildContext context) {
    return Text(
      label,
      style: TextStyle(
        fontSize: 12.5,
        fontWeight: FontWeight.w800,
        color: tokens.muted,
      ),
    );
  }
}
