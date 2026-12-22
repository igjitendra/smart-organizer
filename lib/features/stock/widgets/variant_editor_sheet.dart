import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';
import 'package:smart_organizer/app/theme/app_tokens.dart';
import 'package:smart_organizer/features/reports_settings/state/settings_controller.dart';
import 'package:smart_organizer/features/stock/data/material_item.dart';
import 'package:smart_organizer/features/stock/data/size_variant.dart';
import 'package:smart_organizer/features/stock/data/stock_unit.dart';
import 'package:smart_organizer/features/stock/state/store_controller.dart';

/// Bottom sheet for adding a new [SizeVariant] to an item or editing variant metadata.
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
  }) {
    return showModalBottomSheet<SizeVariant>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) =>
          VariantEditorSheet(item: item, existingVariant: existingVariant),
    );
  }

  @override
  State<VariantEditorSheet> createState() => _VariantEditorSheetState();
}

class _VariantEditorSheetState extends State<VariantEditorSheet> {
  final TextEditingController _labelCtrl = TextEditingController();
  final TextEditingController _qtyCtrl = TextEditingController(text: '0');
  final TextEditingController _minCtrl = TextEditingController(text: '0');
  final TextEditingController _rateCtrl = TextEditingController(text: '0');
  final TextEditingController _customUnitCtrl = TextEditingController();
  final TextEditingController _barcodeCtrl = TextEditingController();
  final TextEditingController _lenCtrl = TextEditingController();
  final TextEditingController _widCtrl = TextEditingController();
  final TextEditingController _thickCtrl = TextEditingController();
  final TextEditingController _diaCtrl = TextEditingController();

  String _binId = '';
  late StockUnit _unit;
  late DimensionUnit _dimUnit;
  bool _saving = false;
  String? _errorText;

  bool get _isEditing => widget.existingVariant != null;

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
      _minCtrl.text = v.minStockAlert > 0 ? v.minStockAlert.toString() : '0';
      _rateCtrl.text = v.unitRate > 0 ? v.unitRate.toString() : '0';
      _barcodeCtrl.text = v.barcodeOrQr;
      if (v.length != null) _lenCtrl.text = v.length.toString();
      if (v.width != null) _widCtrl.text = v.width.toString();
      if (v.thickness != null) _thickCtrl.text = v.thickness.toString();
      if (v.diameter != null) _diaCtrl.text = v.diameter.toString();
    } else {
      _unit = settings.defaultUnit;
      _customUnitCtrl.text = settings.defaultCustomUnitLabel;
      _dimUnit = settings.defaultDimensionUnit;
      if (settings.defaultMinStockAlert > 0) {
        _minCtrl.text = settings.defaultMinStockAlert.toString();
      }
    }
  }

  @override
  void dispose() {
    _labelCtrl.dispose();
    _qtyCtrl.dispose();
    _minCtrl.dispose();
    _rateCtrl.dispose();
    _customUnitCtrl.dispose();
    _barcodeCtrl.dispose();
    _lenCtrl.dispose();
    _widCtrl.dispose();
    _thickCtrl.dispose();
    _diaCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving) return;
    final storeCtrl = context.read<StoreController>();
    final settings = context.read<SettingsController>();
    final label = _labelCtrl.text.trim();
    if (label.isEmpty) {
      setState(() => _errorText = settings.strings.sizeLabelField);
      return;
    }

    setState(() {
      _saving = true;
      _errorText = null;
    });

    try {
      final minAlert = double.tryParse(_minCtrl.text.trim()) ?? 0.0;
      final rate = double.tryParse(_rateCtrl.text.trim()) ?? 0.0;
      if (minAlert < 0 || rate < 0) {
        setState(() {
          _saving = false;
          _errorText = 'Min stock alert and rate cannot be negative.';
        });
        return;
      }

      if (_isEditing) {
        final v = widget.existingVariant!;
        final updated = await storeCtrl.updateVariantMetadata(
          v.copyWith(
            binId: settings.enableLocationsHierarchy ? _binId : v.binId,
            label: label,
            length: double.tryParse(_lenCtrl.text.trim()),
            clearLength: _lenCtrl.text.trim().isEmpty,
            width: double.tryParse(_widCtrl.text.trim()),
            clearWidth: _widCtrl.text.trim().isEmpty,
            thickness: double.tryParse(_thickCtrl.text.trim()),
            clearThickness: _thickCtrl.text.trim().isEmpty,
            diameter: double.tryParse(_diaCtrl.text.trim()),
            clearDiameter: _diaCtrl.text.trim().isEmpty,
            dimensionUnit: _dimUnit,
            unit: _unit,
            customUnitLabel: _customUnitCtrl.text.trim(),
            minStockAlert: minAlert,
            unitRate: rate,
            barcodeOrQr: _barcodeCtrl.text.trim(),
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
        binId: settings.enableLocationsHierarchy ? _binId : '',
        label: label,
        length: double.tryParse(_lenCtrl.text.trim()),
        width: double.tryParse(_widCtrl.text.trim()),
        thickness: double.tryParse(_thickCtrl.text.trim()),
        diameter: double.tryParse(_diaCtrl.text.trim()),
        dimensionUnit: _dimUnit,
        initialQty: qty,
        unit: _unit,
        customUnitLabel: _customUnitCtrl.text.trim(),
        minStockAlert: minAlert,
        unitRate: rate,
        barcodeOrQr: _barcodeCtrl.text.trim(),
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

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsController>();
    final storeCtrl = context.watch<StoreController>();
    final strings = settings.strings;
    final tokens = context.tokens;
    final bins = storeCtrl.binsForStore(widget.item.storeId);
    if (_binId.isNotEmpty && !bins.any((b) => b.binId == _binId)) {
      _binId = '';
    }

    return Padding(
      padding: EdgeInsets.only(
        left: 16,
        right: 16,
        bottom: MediaQuery.viewInsetsOf(context).bottom + 18,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Text(
              _isEditing ? strings.editVariantTitle : strings.addVariantTitle,
              style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w900),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _labelCtrl,
              autofocus: !_isEditing,
              decoration: InputDecoration(labelText: strings.sizeLabelField),
            ),
            if (settings.enableLocationsHierarchy &&
                bins.isNotEmpty) ...<Widget>[
              const SizedBox(height: 10),
              DropdownButtonFormField<String>(
                initialValue: _binId,
                decoration: InputDecoration(labelText: strings.binLabel),
                items: <DropdownMenuItem<String>>[
                  DropdownMenuItem<String>(
                    value: '',
                    child: Text(strings.unassignedBin),
                  ),
                  for (final b in bins)
                    DropdownMenuItem<String>(
                      value: b.binId,
                      child: Text('${b.binCode} • ${b.shelfLabel}'),
                    ),
                ],
                onChanged: (v) => setState(() => _binId = v ?? ''),
              ),
            ],
            const SizedBox(height: 10),
            Row(
              children: <Widget>[
                if (!_isEditing) ...<Widget>[
                  Expanded(
                    child: TextField(
                      controller: _qtyCtrl,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      decoration: InputDecoration(
                        labelText: strings.openingQtyLabel,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                ],
                Expanded(
                  child: DropdownButtonFormField<StockUnit>(
                    initialValue: _unit,
                    decoration: InputDecoration(
                      labelText: strings.defaultUnitLabel,
                    ),
                    items: <DropdownMenuItem<StockUnit>>[
                      for (final u in StockUnit.values)
                        DropdownMenuItem<StockUnit>(
                          value: u,
                          child: Text(strings.unitLabel(u)),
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
              TextField(
                controller: _customUnitCtrl,
                decoration: InputDecoration(labelText: strings.customUnitField),
              ),
            ],
            if (settings.enableReorderChecklist ||
                settings.enablePricingValuation) ...<Widget>[
              const SizedBox(height: 10),
              Row(
                children: <Widget>[
                  if (settings.enableReorderChecklist)
                    Expanded(
                      child: TextField(
                        controller: _minCtrl,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        decoration: InputDecoration(
                          labelText: strings.minAlertLabel,
                        ),
                      ),
                    ),
                  if (settings.enableReorderChecklist &&
                      settings.enablePricingValuation)
                    const SizedBox(width: 10),
                  if (settings.enablePricingValuation)
                    Expanded(
                      child: TextField(
                        controller: _rateCtrl,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        decoration: InputDecoration(
                          labelText:
                              '${strings.ratePerUnitLabel} (${settings.currencySymbol})',
                        ),
                      ),
                    ),
                ],
              ),
            ],
            const SizedBox(height: 10),
            Text(
              strings.dimensionsHeader,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: tokens.muted,
              ),
            ),
            const SizedBox(height: 6),
            Row(
              children: <Widget>[
                Expanded(
                  child: TextField(
                    controller: _lenCtrl,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: InputDecoration(
                      labelText: strings.lengthLabel,
                      isDense: true,
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: TextField(
                    controller: _widCtrl,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: InputDecoration(
                      labelText: strings.widthLabel,
                      isDense: true,
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: TextField(
                    controller: _thickCtrl,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: InputDecoration(
                      labelText: strings.thicknessLabel,
                      isDense: true,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: <Widget>[
                Expanded(
                  child: TextField(
                    controller: _diaCtrl,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: InputDecoration(
                      labelText: strings.diameterLabel,
                      isDense: true,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: DropdownButtonFormField<DimensionUnit>(
                    initialValue: _dimUnit,
                    decoration: const InputDecoration(isDense: true),
                    items: <DropdownMenuItem<DimensionUnit>>[
                      for (final du in DimensionUnit.values)
                        DropdownMenuItem<DimensionUnit>(
                          value: du,
                          child: Text(du.name),
                        ),
                    ],
                    onChanged: (v) {
                      if (v != null) setState(() => _dimUnit = v);
                    },
                  ),
                ),
              ],
            ),
            if (settings.enableQrScanner) ...<Widget>[
              const SizedBox(height: 10),
              TextField(
                controller: _barcodeCtrl,
                decoration: InputDecoration(
                  labelText: strings.barcodeOverrideLabel,
                  isDense: true,
                ),
              ),
            ],
            if (_errorText != null) ...<Widget>[
              const SizedBox(height: 10),
              Text(
                _errorText!,
                style: TextStyle(
                  color: tokens.outOfStock,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
            const SizedBox(height: 14),
            FilledButton.icon(
              onPressed: _saving ? null : _save,
              icon: const Icon(LucideIcons.check, size: 18),
              label: Text(strings.save),
            ),
          ],
        ),
      ),
    );
  }
}
