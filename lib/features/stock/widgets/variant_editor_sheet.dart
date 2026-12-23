import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';
import 'package:smart_organizer/app/theme/app_tokens.dart';
import 'package:smart_organizer/core/utils/formatters.dart';
import 'package:smart_organizer/core/widgets/express_expandable_section.dart';
import 'package:smart_organizer/core/widgets/express_sheet_scaffold.dart';
import 'package:smart_organizer/features/locations_sync/widgets/location_bin_picker.dart';
import 'package:smart_organizer/features/reports_settings/state/settings_controller.dart';
import 'package:smart_organizer/features/stock/data/material_item.dart';
import 'package:smart_organizer/features/stock/data/size_variant.dart';
import 'package:smart_organizer/features/stock/data/stock_unit.dart';
import 'package:smart_organizer/features/stock/state/store_controller.dart';

/// Docked bottom sheet for adding a new [SizeVariant] to an item or editing variant metadata.
class VariantEditorSheet extends StatefulWidget {
  const VariantEditorSheet({
    super.key,
    required this.item,
    this.existingVariant,
  });

  final MaterialItem item;
  final SizeVariant? existingVariant;

  static Future<SizeVariant?> show(
    BuildContext context, {
    required MaterialItem item,
    SizeVariant? existingVariant,
  }) => showModalBottomSheet<SizeVariant>(
    context: context,
    isScrollControlled: true,
    showDragHandle: false,
    builder: (_) =>
        VariantEditorSheet(item: item, existingVariant: existingVariant),
  );

  @override
  State<VariantEditorSheet> createState() => _VariantEditorSheetState();
}

class _VariantEditorSheetState extends State<VariantEditorSheet> {
  final _labelCtrl = TextEditingController();
  final _qtyCtrl = TextEditingController(text: '0');
  final _minCtrl = TextEditingController(text: '0');
  final _rateCtrl = TextEditingController(text: '0');
  final _customUnitCtrl = TextEditingController();
  final _barcodeCtrl = TextEditingController();
  final _lenCtrl = TextEditingController();
  final _widCtrl = TextEditingController();
  final _thickCtrl = TextEditingController();
  final _diaCtrl = TextEditingController();
  final _drawingRefCtrl = TextEditingController();

  String _binId = '';
  late StockUnit _unit;
  late DimensionUnit _dimUnit;
  MaterialStage _stage = MaterialStage.fullRaw;
  bool _saving = false;
  String? _errorText;

  bool get _isEditing => widget.existingVariant != null;

  static String _fmt(double? value) {
    if (value == null || !value.isFinite || value <= 0) return '';
    return value == value.roundToDouble()
        ? value.round().toString()
        : value.toString();
  }

  @override
  void initState() {
    super.initState();
    final settings = context.read<SettingsController>();
    final v = widget.existingVariant;
    if (v != null) {
      _labelCtrl.text = v.label;
      _binId = v.binId;
      _unit = v.unit;
      _customUnitCtrl.text = v.customUnitLabel;
      _dimUnit = v.dimensionUnit;
      _stage = v.stage;
      _drawingRefCtrl.text = v.drawingRef;
      _minCtrl.text = v.minStockAlert > 0 ? _fmt(v.minStockAlert) : '0';
      _rateCtrl.text = v.unitRate > 0 ? _fmt(v.unitRate) : '0';
      _barcodeCtrl.text = v.barcodeOrQr;
      _lenCtrl.text = _fmt(v.length);
      _widCtrl.text = _fmt(v.width);
      _thickCtrl.text = _fmt(v.thickness);
      _diaCtrl.text = _fmt(v.diameter);
    } else {
      _unit = settings.defaultUnit;
      _customUnitCtrl.text = settings.defaultCustomUnitLabel;
      _dimUnit = settings.defaultDimensionUnit;
      if (settings.defaultMinStockAlert > 0) {
        _minCtrl.text = _fmt(settings.defaultMinStockAlert);
      }
    }
  }

  @override
  void dispose() {
    for (final c in <TextEditingController>[
      _labelCtrl,
      _qtyCtrl,
      _minCtrl,
      _rateCtrl,
      _customUnitCtrl,
      _barcodeCtrl,
      _lenCtrl,
      _widCtrl,
      _thickCtrl,
      _diaCtrl,
      _drawingRefCtrl,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving) return;
    final storeCtrl = context.read<StoreController>();
    final settings = context.read<SettingsController>();
    final existing = widget.existingVariant;
    final szOn = settings.enableSizeVariants;
    final len = szOn ? double.tryParse(_lenCtrl.text.trim()) : existing?.length;
    final wid = szOn ? double.tryParse(_widCtrl.text.trim()) : existing?.width;
    final thick = szOn
        ? double.tryParse(_thickCtrl.text.trim())
        : existing?.thickness;
    final dia = szOn
        ? double.tryParse(_diaCtrl.text.trim())
        : existing?.diameter;
    final dimUnit = szOn ? _dimUnit : (existing?.dimensionUnit ?? _dimUnit);
    final autoDims = szOn
        ? AppFormatters.formatDimensions(
            length: len,
            width: wid,
            thickness: thick,
            diameter: dia,
            dimUnit: dimUnit.name,
          )
        : '';
    final rawLabel = _labelCtrl.text.trim();
    final label = rawLabel.isNotEmpty
        ? rawLabel
        : (autoDims.isNotEmpty
              ? autoDims
              : (!szOn ? (existing?.label ?? 'Standard') : ''));
    if (label.isEmpty) {
      setState(() => _errorText = settings.strings.sizeLabelField);
      return;
    }

    final minAlert = settings.enableReorderChecklist
        ? (double.tryParse(_minCtrl.text.trim()) ?? 0.0)
        : (existing?.minStockAlert ?? 0.0);
    final rate = settings.enablePricingValuation
        ? (double.tryParse(_rateCtrl.text.trim()) ?? 0.0)
        : (existing?.unitRate ?? 0.0);
    if (minAlert < 0 || rate < 0) {
      setState(
        () => _errorText = 'Min stock alert and rate cannot be negative.',
      );
      return;
    }

    final validBinId = settings.enableLocationsHierarchy
        ? ((_binId.isNotEmpty &&
                  storeCtrl.binById(_binId)?.storeId == widget.item.storeId)
              ? _binId
              : '')
        : (existing?.binId ?? '');
    final stage = settings.enableOffcutTracking
        ? _stage
        : (existing?.stage ?? MaterialStage.fullRaw);
    final drg = settings.enableDrawingRefField
        ? _drawingRefCtrl.text.trim()
        : (existing?.drawingRef ?? '');
    final barcode = settings.enableQrScanner
        ? _barcodeCtrl.text.trim()
        : (existing?.barcodeOrQr ?? '');

    setState(() {
      _saving = true;
      _errorText = null;
    });
    try {
      if (_isEditing && existing != null) {
        final updated = await storeCtrl.updateVariantMetadata(
          existing.copyWith(
            binId: validBinId,
            label: label,
            length: len,
            clearLength: szOn && len == null,
            width: wid,
            clearWidth: szOn && wid == null,
            thickness: thick,
            clearThickness: szOn && thick == null,
            diameter: dia,
            clearDiameter: szOn && dia == null,
            dimensionUnit: dimUnit,
            unit: _unit,
            customUnitLabel: _customUnitCtrl.text.trim(),
            minStockAlert: minAlert,
            unitRate: rate,
            barcodeOrQr: barcode,
            stage: stage,
            drawingRef: drg,
          ),
        );
        if (mounted) Navigator.of(context).pop(updated);
        return;
      }

      final qty = double.tryParse(_qtyCtrl.text.trim()) ?? 0.0;
      if (qty < 0) {
        setState(() {
          _saving = false;
          _errorText = 'Opening quantity cannot be negative.';
        });
        return;
      }

      final created = await storeCtrl.addVariantToItem(
        itemId: widget.item.itemId,
        binId: validBinId,
        label: label,
        length: len,
        width: wid,
        thickness: thick,
        diameter: dia,
        dimensionUnit: dimUnit,
        initialQty: qty,
        unit: _unit,
        customUnitLabel: _customUnitCtrl.text.trim(),
        minStockAlert: minAlert,
        unitRate: rate,
        barcodeOrQr: barcode,
        stage: stage,
        drawingRef: drg,
      );
      if (mounted) Navigator.of(context).pop(created.variant);
    } catch (e) {
      if (mounted) {
        setState(() {
          _saving = false;
          _errorText = e.toString();
        });
      }
    }
  }

  Widget _txt(
    TextEditingController c,
    String label, {
    bool num = false,
    bool autoFocus = false,
    String? hint,
  }) => TextField(
    controller: c,
    autofocus: autoFocus,
    keyboardType: num
        ? const TextInputType.numberWithOptions(decimal: true)
        : null,
    decoration: InputDecoration(
      labelText: label,
      hintText: hint,
      isDense: true,
    ),
  );

  Widget? _buildMoreSpecs(SettingsController settings) {
    final s = settings.strings;
    final hasAny =
        settings.enableSizeVariants ||
        settings.enableReorderChecklist ||
        settings.enablePricingValuation ||
        settings.enableQrScanner;
    if (!hasAny) return null;

    return ExpressExpandableSection(
      title: s.moreSpecsLabel,
      icon: LucideIcons.slidersHorizontal,
      initiallyExpanded: false,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          if (settings.enableSizeVariants) ...<Widget>[
            _txt(_diaCtrl, s.diameterLabel, num: true),
            if (settings.enableReorderChecklist ||
                settings.enablePricingValuation ||
                settings.enableQrScanner)
              const SizedBox(height: 10),
          ],
          if (settings.enableReorderChecklist ||
              settings.enablePricingValuation) ...<Widget>[
            Row(
              children: <Widget>[
                if (settings.enableReorderChecklist)
                  Expanded(child: _txt(_minCtrl, s.minAlertLabel, num: true)),
                if (settings.enableReorderChecklist &&
                    settings.enablePricingValuation)
                  const SizedBox(width: 10),
                if (settings.enablePricingValuation)
                  Expanded(
                    child: _txt(
                      _rateCtrl,
                      '${s.ratePerUnitLabel} (${settings.currencySymbol})',
                      num: true,
                    ),
                  ),
              ],
            ),
            if (settings.enableQrScanner) const SizedBox(height: 10),
          ],
          if (settings.enableQrScanner)
            _txt(_barcodeCtrl, s.barcodeOverrideLabel),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsController>();
    final s = settings.strings;
    final tokens = context.tokens;
    final moreSpecs = _buildMoreSpecs(settings);

    return ExpressSheetScaffold(
      title: _isEditing ? s.editVariantTitle : s.addVariantTitle,
      primaryLabel: s.save,
      primaryBusy: _saving,
      errorText: _errorText,
      onPrimaryPressed: _save,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          if (settings.enableSizeVariants) ...<Widget>[
            Row(
              children: <Widget>[
                Expanded(child: _txt(_lenCtrl, s.lengthLabel, num: true)),
                const SizedBox(width: 6),
                Expanded(child: _txt(_widCtrl, s.widthLabel, num: true)),
                const SizedBox(width: 6),
                Expanded(child: _txt(_thickCtrl, s.thicknessLabel, num: true)),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: <Widget>[
                Expanded(
                  child: _txt(
                    _labelCtrl,
                    s.sizeLabelField,
                    autoFocus: !_isEditing,
                    hint: s.hindi
                        ? 'खाली छोड़ने पर L x W x T से भर जाएगा'
                        : 'Auto-filled from L x W x T if blank',
                  ),
                ),
                const SizedBox(width: 8),
                SizedBox(
                  width: 96,
                  child: DropdownButtonFormField<DimensionUnit>(
                    initialValue: _dimUnit,
                    isExpanded: true,
                    decoration: const InputDecoration(isDense: true),
                    items: [
                      for (final du in DimensionUnit.values)
                        DropdownMenuItem(
                          value: du,
                          child: Text(
                            du.name,
                            overflow: TextOverflow.ellipsis,
                            maxLines: 1,
                          ),
                        ),
                    ],
                    onChanged: (v) {
                      if (v != null) setState(() => _dimUnit = v);
                    },
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
          ],
          if (settings.enableOffcutTracking) ...<Widget>[
            Text(
              s.stageSectionLabel,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: tokens.muted,
              ),
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final stage in MaterialStage.values)
                  ChoiceChip(
                    selected: _stage == stage,
                    label: Text(s.stageLabel(stage)),
                    onSelected: (_) => setState(() => _stage = stage),
                  ),
              ],
            ),
            const SizedBox(height: 10),
          ],
          if (settings.enableDrawingRefField) ...<Widget>[
            _txt(_drawingRefCtrl, s.drawingRefLabel),
            const SizedBox(height: 10),
          ],
          if (settings.enableLocationsHierarchy) ...<Widget>[
            LocationBinPicker(
              allowStoreSelection: false,
              initialStoreId: widget.item.storeId,
              initialBinId: _binId,
              onChanged: (sel) => setState(() => _binId = sel.binId),
            ),
            const SizedBox(height: 10),
          ],
          Row(
            children: <Widget>[
              if (!_isEditing) ...<Widget>[
                Expanded(child: _txt(_qtyCtrl, s.openingQtyLabel, num: true)),
                const SizedBox(width: 10),
              ],
              Expanded(
                child: DropdownButtonFormField<StockUnit>(
                  initialValue: _unit,
                  isExpanded: true,
                  decoration: InputDecoration(
                    labelText: s.defaultUnitLabel,
                    isDense: true,
                  ),
                  items: [
                    for (final u in StockUnit.values)
                      DropdownMenuItem(
                        value: u,
                        child: Text(
                          s.unitLabel(u),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                  ],
                  onChanged: (v) {
                    if (v != null) setState(() => _unit = v);
                  },
                ),
              ),
            ],
          ),
          if (_unit == StockUnit.custom) ...<Widget>[
            const SizedBox(height: 10),
            _txt(_customUnitCtrl, s.customUnitField),
          ],
          if (moreSpecs != null) ...<Widget>[
            const SizedBox(height: 12),
            moreSpecs,
          ],
        ],
      ),
    );
  }
}
