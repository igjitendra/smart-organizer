import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';
import 'package:smart_organizer/app/theme/app_tokens.dart';
import 'package:smart_organizer/core/i18n/app_strings.dart';
import 'package:smart_organizer/core/utils/formatters.dart';
import 'package:smart_organizer/core/widgets/express_expandable_section.dart';
import 'package:smart_organizer/core/widgets/express_sheet_scaffold.dart';
import 'package:smart_organizer/core/widgets/photo_viewer_page.dart';
import 'package:smart_organizer/features/locations_sync/widgets/location_bin_picker.dart';
import 'package:smart_organizer/features/reports_settings/state/settings_controller.dart';
import 'package:smart_organizer/features/stock/data/material_item.dart';
import 'package:smart_organizer/features/stock/data/size_variant.dart';
import 'package:smart_organizer/features/stock/data/stock_unit.dart';
import 'package:smart_organizer/features/stock/state/store_controller.dart';
import 'package:smart_organizer/services/photo_proof_service.dart';

part 'add_edit_item_sections.dart';

/// Docked bottom sheet to create a [MaterialItem] (with initial [SizeVariant]) or edit metadata.
class AddEditItemSheet extends StatefulWidget {
  const AddEditItemSheet({
    super.key,
    this.existingItem,
    this.initialStoreId,
    this.initialBinId,
  });

  final MaterialItem? existingItem;
  final String? initialStoreId;
  final String? initialBinId;

  static Future<MaterialItem?> show(
    BuildContext context, {
    MaterialItem? existingItem,
    String? initialStoreId,
    String? initialBinId,
  }) => showModalBottomSheet<MaterialItem>(
    context: context,
    isScrollControlled: true,
    showDragHandle: false,
    builder: (_) => AddEditItemSheet(
      existingItem: existingItem,
      initialStoreId: initialStoreId,
      initialBinId: initialBinId,
    ),
  );

  @override
  State<AddEditItemSheet> createState() => _AddEditItemSheetState();
}

class _AddEditItemSheetState extends State<AddEditItemSheet> {
  final _nameCtrl = TextEditingController();
  final _skuCtrl = TextEditingController();
  final _brandCtrl = TextEditingController();
  final _descCtrl = TextEditingController();
  final _variantLabelCtrl = TextEditingController();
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

  late String _storeId;
  late String _categoryId;
  String _binId = '';
  late StockUnit _unit;
  late DimensionUnit _dimUnit;
  MaterialStage _stage = MaterialStage.fullRaw;
  late List<String> _photos;
  bool _saving = false;
  bool _busyPhoto = false;
  String? _errorText;

  bool get _isEditing => widget.existingItem != null;

  @override
  void initState() {
    super.initState();
    final settings = context.read<SettingsController>();
    final storeCtrl = context.read<StoreController>();
    final stores = storeCtrl.activeStores;
    final existing = widget.existingItem;
    if (existing != null) {
      _storeId = existing.storeId;
      _categoryId = existing.categoryId;
      _nameCtrl.text = existing.name;
      _skuCtrl.text = existing.skuOrCode;
      _brandCtrl.text = existing.brandOrGrade;
      _descCtrl.text = existing.description;
      _photos = List<String>.from(existing.photoPaths);
    } else {
      final preferred =
          widget.initialStoreId ??
          (settings.isAllLocationsSelected
              ? (stores.isNotEmpty ? stores.first.storeId : '')
              : settings.activeStoreId);
      _storeId = storeCtrl.storeById(preferred) != null
          ? preferred
          : (stores.isNotEmpty ? stores.first.storeId : '');
      _categoryId = storeCtrl.categories.isNotEmpty
          ? storeCtrl.categories.first.categoryId
          : 'general';
      _binId = widget.initialBinId ?? '';
      _photos = <String>[];
    }
    _unit = settings.defaultUnit;
    _customUnitCtrl.text = settings.defaultCustomUnitLabel;
    _dimUnit = settings.defaultDimensionUnit;
    if (settings.defaultMinStockAlert > 0) {
      _minCtrl.text = settings.defaultMinStockAlert.toStringAsFixed(0);
    }
  }

  @override
  void dispose() {
    for (final c in <TextEditingController>[
      _nameCtrl,
      _skuCtrl,
      _brandCtrl,
      _descCtrl,
      _variantLabelCtrl,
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

  Future<void> _addPhoto(ImageSource source) async {
    if (_busyPhoto) return;
    setState(() => _busyPhoto = true);
    try {
      final path = await PhotoProofService.captureAndStamp(
        source: source,
        folderName: 'items',
        tag: _nameCtrl.text.trim().isEmpty ? 'Item' : _nameCtrl.text.trim(),
      );
      if (path != null && mounted) setState(() => _photos.add(path));
    } finally {
      if (mounted) setState(() => _busyPhoto = false);
    }
  }

  Future<void> _save() async {
    if (_saving) return;
    final storeCtrl = context.read<StoreController>();
    final settings = context.read<SettingsController>();
    final name = _nameCtrl.text.trim();
    if (name.isEmpty) {
      setState(() => _errorText = settings.strings.itemNameLabel);
      return;
    }

    setState(() {
      _saving = true;
      _errorText = null;
    });
    try {
      if (_isEditing) {
        final updated = await storeCtrl.saveItem(
          widget.existingItem!.copyWith(
            name: name,
            skuOrCode: _skuCtrl.text.trim(),
            categoryId: _categoryId,
            brandOrGrade: _brandCtrl.text.trim(),
            description: _descCtrl.text.trim(),
            photoPaths: settings.enablePhotoProofs
                ? _photos
                : widget.existingItem!.photoPaths,
          ),
        );
        if (mounted) Navigator.of(context).pop(updated);
        return;
      }

      if (_storeId.isEmpty) {
        setState(() {
          _saving = false;
          _errorText = 'Please create a store/godown first.';
        });
        return;
      }
      final qty = double.tryParse(_qtyCtrl.text.trim()) ?? 0.0;
      final minAlert = settings.enableReorderChecklist
          ? (double.tryParse(_minCtrl.text.trim()) ?? 0.0)
          : 0.0;
      final rate = settings.enablePricingValuation
          ? (double.tryParse(_rateCtrl.text.trim()) ?? 0.0)
          : 0.0;
      if (qty < 0 || minAlert < 0 || rate < 0) {
        setState(() {
          _saving = false;
          _errorText = 'Quantity, min alert, and rate cannot be negative.';
        });
        return;
      }

      final szOn = settings.enableSizeVariants;
      final len = szOn ? double.tryParse(_lenCtrl.text.trim()) : null;
      final wid = szOn ? double.tryParse(_widCtrl.text.trim()) : null;
      final thick = szOn ? double.tryParse(_thickCtrl.text.trim()) : null;
      final dia = szOn ? double.tryParse(_diaCtrl.text.trim()) : null;
      final autoDims = szOn
          ? AppFormatters.formatDimensions(
              length: len,
              width: wid,
              thickness: thick,
              diameter: dia,
              dimUnit: _dimUnit.name,
            )
          : '';
      final rawLabel = _variantLabelCtrl.text.trim();
      final label = rawLabel.isNotEmpty
          ? rawLabel
          : (autoDims.isNotEmpty ? autoDims : 'Standard');
      final validBinId =
          (settings.enableLocationsHierarchy &&
              _binId.isNotEmpty &&
              storeCtrl.binById(_binId)?.storeId == _storeId)
          ? _binId
          : '';

      final stage = settings.enableOffcutTracking
          ? _stage
          : MaterialStage.fullRaw;
      final drg = settings.enableDrawingRefField
          ? _drawingRefCtrl.text.trim()
          : '';

      final saved = await storeCtrl.saveNewItemWithVariant(
        storeId: _storeId,
        name: name,
        skuOrCode: _skuCtrl.text.trim(),
        categoryId: _categoryId,
        brandOrGrade: _brandCtrl.text.trim(),
        description: _descCtrl.text.trim(),
        itemPhotoPaths: settings.enablePhotoProofs ? _photos : const <String>[],
        binId: validBinId,
        variantLabel: label,
        length: len,
        width: wid,
        thickness: thick,
        diameter: dia,
        dimensionUnit: _dimUnit,
        initialQty: qty,
        unit: _unit,
        customUnitLabel: _customUnitCtrl.text.trim(),
        minStockAlert: minAlert,
        unitRate: rate,
        barcodeOrQr: settings.enableQrScanner ? _barcodeCtrl.text.trim() : '',
        stage: stage,
        drawingRef: drg,
      );
      if (mounted) Navigator.of(context).pop(saved.item);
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
    bool dense = true,
    bool autoFocus = false,
    TextCapitalization cap = TextCapitalization.none,
    String? hint,
  }) => TextField(
    controller: c,
    autofocus: autoFocus,
    textCapitalization: cap,
    keyboardType: num
        ? const TextInputType.numberWithOptions(decimal: true)
        : null,
    decoration: InputDecoration(
      labelText: label,
      hintText: hint,
      isDense: dense,
    ),
  );

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsController>();
    final storeCtrl = context.watch<StoreController>();
    final s = settings.strings;
    final tokens = context.tokens;
    final stores = storeCtrl.activeStores;
    final curStore = storeCtrl.storeById(_storeId);
    final cats = storeCtrl.categories;
    final catId = cats.any((c) => c.categoryId == _categoryId)
        ? _categoryId
        : (cats.isNotEmpty ? cats.first.categoryId : null);

    return ExpressSheetScaffold(
      title: _isEditing ? s.editItemTitle : s.addItemTitle,
      primaryLabel: s.save,
      primaryBusy: _saving,
      errorText: _errorText,
      onPrimaryPressed: _save,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          if (!_isEditing &&
              stores.isNotEmpty &&
              (stores.length > 1 ||
                  settings.enableLocationsHierarchy)) ...<Widget>[
            LocationBinPicker(
              allowStoreSelection: stores.length > 1,
              initialStoreId: _storeId,
              initialBinId: _binId,
              onChanged: (sel) => setState(() {
                _storeId = sel.storeId;
                _binId = sel.binId;
                _errorText = null;
              }),
            ),
            const SizedBox(height: 10),
          ] else if (_isEditing && curStore != null) ...<Widget>[
            _AddItemStoreBadge(
              label: curStore.code.trim().isNotEmpty
                  ? '${curStore.name} (${curStore.code.trim()})'
                  : curStore.name,
            ),
            const SizedBox(height: 10),
          ],
          _txt(
            _nameCtrl,
            s.itemNameLabel,
            dense: false,
            autoFocus: !_isEditing,
            cap: TextCapitalization.words,
          ),
          const SizedBox(height: 10),
          DropdownButtonFormField<String>(
            key: ValueKey<String>('add_item_cat_${cats.length}'),
            initialValue: catId,
            isExpanded: true,
            decoration: InputDecoration(labelText: s.filterCategory),
            items: [
              for (final cat in cats)
                DropdownMenuItem(
                  value: cat.categoryId,
                  child: Text(
                    s.categoryName(cat),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
            ],
            onChanged: (v) {
              if (v != null) setState(() => _categoryId = v);
            },
          ),
          if (!_isEditing) ...<Widget>[
            if (settings.enableSizeVariants) ...<Widget>[
              const SizedBox(height: 10),
              Row(
                children: <Widget>[
                  Expanded(child: _txt(_lenCtrl, s.lengthLabel, num: true)),
                  const SizedBox(width: 6),
                  Expanded(child: _txt(_widCtrl, s.widthLabel, num: true)),
                  const SizedBox(width: 6),
                  Expanded(
                    child: _txt(_thickCtrl, s.thicknessLabel, num: true),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: <Widget>[
                  Expanded(
                    child: _txt(
                      _variantLabelCtrl,
                      s.sizeLabelField,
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
            ],
            const SizedBox(height: 10),
            Row(
              children: <Widget>[
                Expanded(child: _txt(_qtyCtrl, s.openingQtyLabel, num: true)),
                const SizedBox(width: 10),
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
            if (settings.enableOffcutTracking) ...<Widget>[
              const SizedBox(height: 10),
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
            ],
            if (settings.enableDrawingRefField) ...<Widget>[
              const SizedBox(height: 10),
              _txt(_drawingRefCtrl, s.drawingRefLabel),
            ],
          ],
          const SizedBox(height: 12),
          _AddItemMoreSpecsSection(
            settings: settings,
            isEditing: _isEditing,
            nameText: _nameCtrl.text.trim(),
            skuCtrl: _skuCtrl,
            brandCtrl: _brandCtrl,
            descCtrl: _descCtrl,
            diaCtrl: _diaCtrl,
            minCtrl: _minCtrl,
            rateCtrl: _rateCtrl,
            barcodeCtrl: _barcodeCtrl,
            photos: _photos,
            busyPhoto: _busyPhoto,
            onAddPhoto: _addPhoto,
            onRemovePhoto: (idx) => setState(() => _photos.removeAt(idx)),
          ),
        ],
      ),
    );
  }
}
