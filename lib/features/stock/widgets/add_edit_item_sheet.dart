import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';
import 'package:smart_organizer/app/theme/app_tokens.dart';
import 'package:smart_organizer/core/widgets/express_card.dart';
import 'package:smart_organizer/core/widgets/photo_viewer_page.dart';
import 'package:smart_organizer/features/reports_settings/state/settings_controller.dart';
import 'package:smart_organizer/features/stock/data/material_item.dart';
import 'package:smart_organizer/features/stock/data/size_variant.dart';
import 'package:smart_organizer/features/stock/data/stock_unit.dart';
import 'package:smart_organizer/features/stock/data/storage_bin.dart';
import 'package:smart_organizer/features/stock/state/store_controller.dart';
import 'package:smart_organizer/services/photo_proof_service.dart';

/// Bottom sheet to create a new [MaterialItem] (with initial [SizeVariant]) or edit an existing item.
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
  }) {
    return showModalBottomSheet<MaterialItem>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => AddEditItemSheet(
        existingItem: existingItem,
        initialStoreId: initialStoreId,
        initialBinId: initialBinId,
      ),
    );
  }

  @override
  State<AddEditItemSheet> createState() => _AddEditItemSheetState();
}

class _AddEditItemSheetState extends State<AddEditItemSheet> {
  final TextEditingController _nameCtrl = TextEditingController();
  final TextEditingController _skuCtrl = TextEditingController();
  final TextEditingController _brandCtrl = TextEditingController();
  final TextEditingController _descCtrl = TextEditingController();
  final TextEditingController _variantLabelCtrl = TextEditingController();
  final TextEditingController _qtyCtrl = TextEditingController(text: '0');
  final TextEditingController _minCtrl = TextEditingController(text: '0');
  final TextEditingController _rateCtrl = TextEditingController(text: '0');
  final TextEditingController _customUnitCtrl = TextEditingController();
  final TextEditingController _barcodeCtrl = TextEditingController();
  final TextEditingController _lenCtrl = TextEditingController();
  final TextEditingController _widCtrl = TextEditingController();
  final TextEditingController _thickCtrl = TextEditingController();
  final TextEditingController _diaCtrl = TextEditingController();

  late String _storeId;
  late String _categoryId;
  String _binId = '';
  late StockUnit _unit;
  late DimensionUnit _dimUnit;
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
    final activeStores = storeCtrl.activeStores;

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
              ? (activeStores.isNotEmpty ? activeStores.first.storeId : '')
              : settings.activeStoreId);
      _storeId = storeCtrl.storeById(preferred) != null
          ? preferred
          : (activeStores.isNotEmpty ? activeStores.first.storeId : '');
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
    if (!settings.enableSizeVariants) {
      _variantLabelCtrl.text = 'Standard';
    }
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _skuCtrl.dispose();
    _brandCtrl.dispose();
    _descCtrl.dispose();
    _variantLabelCtrl.dispose();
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

  Future<void> _addPhoto(ImageSource source) async {
    if (_busyPhoto) return;
    setState(() => _busyPhoto = true);
    try {
      final path = await PhotoProofService.captureAndStamp(
        source: source,
        folderName: 'items',
        tag: _nameCtrl.text.trim().isEmpty ? 'Item' : _nameCtrl.text.trim(),
      );
      if (path != null && mounted) {
        setState(() => _photos.add(path));
      }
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
            photoPaths: _photos,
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
      final minAlert = double.tryParse(_minCtrl.text.trim()) ?? 0.0;
      final rate = double.tryParse(_rateCtrl.text.trim()) ?? 0.0;
      if (qty < 0 || minAlert < 0 || rate < 0) {
        setState(() {
          _saving = false;
          _errorText = 'Quantity, min alert, and rate cannot be negative.';
        });
        return;
      }

      final label = _variantLabelCtrl.text.trim().isEmpty
          ? 'Standard'
          : _variantLabelCtrl.text.trim();

      final saved = await storeCtrl.saveNewItemWithVariant(
        storeId: _storeId,
        name: name,
        skuOrCode: _skuCtrl.text.trim(),
        categoryId: _categoryId,
        brandOrGrade: _brandCtrl.text.trim(),
        description: _descCtrl.text.trim(),
        itemPhotoPaths: _photos,
        binId: settings.enableLocationsHierarchy ? _binId : '',
        variantLabel: label,
        length: settings.enableSizeVariants
            ? double.tryParse(_lenCtrl.text.trim())
            : null,
        width: settings.enableSizeVariants
            ? double.tryParse(_widCtrl.text.trim())
            : null,
        thickness: settings.enableSizeVariants
            ? double.tryParse(_thickCtrl.text.trim())
            : null,
        diameter: settings.enableSizeVariants
            ? double.tryParse(_diaCtrl.text.trim())
            : null,
        dimensionUnit: _dimUnit,
        initialQty: qty,
        unit: _unit,
        customUnitLabel: _customUnitCtrl.text.trim(),
        minStockAlert: settings.enableReorderChecklist ? minAlert : 0.0,
        unitRate: settings.enablePricingValuation ? rate : 0.0,
        barcodeOrQr: settings.enableQrScanner ? _barcodeCtrl.text.trim() : '',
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

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsController>();
    final storeCtrl = context.watch<StoreController>();
    final strings = settings.strings;
    final tokens = context.tokens;
    final scheme = context.colors;

    final stores = storeCtrl.activeStores;
    final List<StorageBin> bins = _storeId.isEmpty
        ? const <StorageBin>[]
        : storeCtrl.binsForStore(_storeId);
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
              _isEditing ? strings.editItemTitle : strings.addItemTitle,
              style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w900),
            ),
            const SizedBox(height: 12),
            if (!_isEditing && stores.length > 1) ...<Widget>[
              DropdownButtonFormField<String>(
                initialValue: stores.any((s) => s.storeId == _storeId)
                    ? _storeId
                    : stores.first.storeId,
                decoration: InputDecoration(labelText: strings.storeOrGodown),
                items: <DropdownMenuItem<String>>[
                  for (final s in stores)
                    DropdownMenuItem<String>(
                      value: s.storeId,
                      child: Text('${s.name} (${s.code})'),
                    ),
                ],
                onChanged: (v) {
                  if (v != null) {
                    setState(() {
                      _storeId = v;
                      _binId = '';
                    });
                  }
                },
              ),
              const SizedBox(height: 10),
            ],
            TextField(
              controller: _nameCtrl,
              textCapitalization: TextCapitalization.words,
              autofocus: !_isEditing,
              decoration: InputDecoration(labelText: strings.itemNameLabel),
            ),
            const SizedBox(height: 10),
            DropdownButtonFormField<String>(
              initialValue:
                  storeCtrl.categories.any((c) => c.categoryId == _categoryId)
                  ? _categoryId
                  : (storeCtrl.categories.isNotEmpty
                        ? storeCtrl.categories.first.categoryId
                        : null),
              decoration: InputDecoration(labelText: strings.filterCategory),
              items: <DropdownMenuItem<String>>[
                for (final cat in storeCtrl.categories)
                  DropdownMenuItem<String>(
                    value: cat.categoryId,
                    child: Text(strings.categoryName(cat)),
                  ),
              ],
              onChanged: (v) {
                if (v != null) setState(() => _categoryId = v);
              },
            ),
            const SizedBox(height: 10),
            Row(
              children: <Widget>[
                Expanded(
                  child: TextField(
                    controller: _skuCtrl,
                    decoration: InputDecoration(labelText: strings.skuLabel),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: TextField(
                    controller: _brandCtrl,
                    decoration: InputDecoration(
                      labelText: strings.brandGradeLabel,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _descCtrl,
              maxLines: 2,
              decoration: InputDecoration(labelText: strings.itemNotesLabel),
            ),
            if (!_isEditing) ...<Widget>[
              const SizedBox(height: 14),
              ExpressCard(
                padding: const EdgeInsets.all(12),
                color: scheme.surfaceContainerHigh,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    if (settings.enableSizeVariants) ...<Widget>[
                      TextField(
                        controller: _variantLabelCtrl,
                        decoration: InputDecoration(
                          labelText: strings.sizeLabelField,
                        ),
                      ),
                      const SizedBox(height: 10),
                    ],
                    if (settings.enableLocationsHierarchy &&
                        bins.isNotEmpty) ...<Widget>[
                      DropdownButtonFormField<String>(
                        key: ValueKey<String>('add_item_bin_$_storeId'),
                        initialValue: _binId,
                        decoration: InputDecoration(
                          labelText: strings.binLabel,
                        ),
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
                      const SizedBox(height: 10),
                    ],
                    Row(
                      children: <Widget>[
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
                        decoration: InputDecoration(
                          labelText: strings.customUnitField,
                        ),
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
                                keyboardType:
                                    const TextInputType.numberWithOptions(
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
                                keyboardType:
                                    const TextInputType.numberWithOptions(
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
                    if (settings.enableSizeVariants) ...<Widget>[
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
                              keyboardType:
                                  const TextInputType.numberWithOptions(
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
                              keyboardType:
                                  const TextInputType.numberWithOptions(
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
                              keyboardType:
                                  const TextInputType.numberWithOptions(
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
                              keyboardType:
                                  const TextInputType.numberWithOptions(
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
                    ],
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
                  ],
                ),
              ),
            ],
            if (settings.enablePhotoProofs) ...<Widget>[
              const SizedBox(height: 12),
              Row(
                children: <Widget>[
                  Text(
                    strings.photoProofsLabel,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                      color: tokens.muted,
                    ),
                  ),
                  const Spacer(),
                  TextButton.icon(
                    onPressed: _busyPhoto
                        ? null
                        : () => _addPhoto(ImageSource.camera),
                    icon: const Icon(LucideIcons.camera, size: 16),
                    label: Text(strings.takePhoto),
                  ),
                  TextButton.icon(
                    onPressed: _busyPhoto
                        ? null
                        : () => _addPhoto(ImageSource.gallery),
                    icon: const Icon(LucideIcons.image, size: 16),
                    label: Text(strings.pickGallery),
                  ),
                ],
              ),
              if (_photos.isNotEmpty)
                SizedBox(
                  height: 70,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: _photos.length,
                    separatorBuilder: (_, _) => const SizedBox(width: 8),
                    itemBuilder: (context, idx) {
                      final path = _photos[idx];
                      return GestureDetector(
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => PhotoViewerPage(
                              filePath: path,
                              title: _nameCtrl.text.trim(),
                              onDelete: () =>
                                  setState(() => _photos.removeAt(idx)),
                            ),
                          ),
                        ),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(12),
                          child: Image.file(
                            File(path),
                            width: 70,
                            height: 70,
                            fit: BoxFit.cover,
                            errorBuilder: (_, _, _) => Container(
                              width: 70,
                              height: 70,
                              color: scheme.surfaceContainerHigh,
                              child: const Icon(LucideIcons.imageOff, size: 22),
                            ),
                          ),
                        ),
                      );
                    },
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
