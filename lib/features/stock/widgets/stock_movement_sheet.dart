import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';
import 'package:smart_organizer/app/theme/app_tokens.dart';
import 'package:smart_organizer/core/calc/stock_calculator.dart';
import 'package:smart_organizer/core/utils/formatters.dart';
import 'package:smart_organizer/core/widgets/express_card.dart';
import 'package:smart_organizer/core/widgets/photo_viewer_page.dart';
import 'package:smart_organizer/features/khata_reorder/data/party_profile.dart';
import 'package:smart_organizer/features/khata_reorder/state/khata_reorder_controller.dart';
import 'package:smart_organizer/features/reports_settings/state/settings_controller.dart';
import 'package:smart_organizer/features/stock/data/material_item.dart';
import 'package:smart_organizer/features/stock/data/size_variant.dart';
import 'package:smart_organizer/features/stock/data/stock_movement.dart';
import 'package:smart_organizer/features/stock/data/storage_bin.dart';
import 'package:smart_organizer/features/stock/state/store_controller.dart';
import 'package:smart_organizer/services/photo_proof_service.dart';

/// Quick modal sheet to record Stock IN, OUT, Return, Partial/Cross-Godown Transfer, or Physical Adjustment.
class StockMovementSheet extends StatefulWidget {
  const StockMovementSheet({
    super.key,
    this.initialType = MovementType.inPurchase,
    this.item,
    this.variant,
    this.preselectedParty,
    this.preselectedToBinId,
    this.maxReturnHintQty,
  });

  final MovementType initialType;
  final MaterialItem? item;
  final SizeVariant? variant;
  final PartyProfile? preselectedParty;
  final String? preselectedToBinId;
  final double? maxReturnHintQty;

  static Future<MovementOutcome?> show(
    BuildContext context, {
    MovementType initialType = MovementType.inPurchase,
    MaterialItem? item,
    SizeVariant? variant,
    PartyProfile? preselectedParty,
    String? preselectedToBinId,
    double? maxReturnHintQty,
  }) {
    return showModalBottomSheet<MovementOutcome>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => StockMovementSheet(
        initialType: initialType,
        item: item,
        variant: variant,
        preselectedParty: preselectedParty,
        preselectedToBinId: preselectedToBinId,
        maxReturnHintQty: maxReturnHintQty,
      ),
    );
  }

  @override
  State<StockMovementSheet> createState() => _StockMovementSheetState();
}

class _StockMovementSheetState extends State<StockMovementSheet> {
  final TextEditingController _qtyCtrl = TextEditingController(text: '1');
  final TextEditingController _rateCtrl = TextEditingController();
  final TextEditingController _refCtrl = TextEditingController();
  final TextEditingController _noteCtrl = TextEditingController();

  late MovementType _type;
  String? _selectedItemId;
  String? _selectedVariantId;
  String? _targetStoreId;
  String _targetBinId = '';
  String? _selectedPartyId;
  final List<String> _photos = <String>[];
  bool _busyPhoto = false;
  bool _saving = false;
  String? _errorText;

  @override
  void initState() {
    super.initState();
    final settings = context.read<SettingsController>();
    final storeCtrl = context.read<StoreController>();

    _type = widget.initialType;
    final scopedItems = storeCtrl.itemsForScope(
      storeCtrl.resolveActiveScopeId(settings.activeStoreId),
    );
    final chosenItem =
        widget.item ?? (scopedItems.isNotEmpty ? scopedItems.first : null);
    _selectedItemId = chosenItem?.itemId;

    if (widget.variant != null) {
      _selectedVariantId = widget.variant!.variantId;
      _selectedItemId = widget.variant!.itemId;
      if (widget.variant!.unitRate > 0) {
        _rateCtrl.text = widget.variant!.unitRate.toString();
      }
      if (_type == MovementType.adjustment) {
        _qtyCtrl.text = widget.variant!.quantity.toString();
      }
    } else if (_selectedItemId != null) {
      final variants = storeCtrl.variantsForItem(_selectedItemId!);
      if (variants.isNotEmpty) {
        _selectedVariantId = variants.first.variantId;
        if (variants.first.unitRate > 0) {
          _rateCtrl.text = variants.first.unitRate.toString();
        }
      }
    }

    if (_type == MovementType.returnIn &&
        widget.maxReturnHintQty != null &&
        widget.maxReturnHintQty! > 0) {
      _qtyCtrl.text = AppFormatters.formatNumber(widget.maxReturnHintQty!);
    }

    _selectedPartyId = widget.preselectedParty?.partyId;
    if (widget.preselectedToBinId != null) {
      _targetBinId = widget.preselectedToBinId!;
    }

    final srcVariant = _selectedVariantId == null
        ? null
        : storeCtrl.variantById(_selectedVariantId!);
    _targetStoreId = srcVariant?.storeId;
    if (_type == MovementType.transferOut && srcVariant != null) {
      final bins = storeCtrl.binsForStore(srcVariant.storeId);
      final altBin = bins.where((b) => b.binId != srcVariant.binId);
      if (altBin.isNotEmpty) {
        _targetBinId = altBin.first.binId;
      }
    }
  }

  @override
  void dispose() {
    _qtyCtrl.dispose();
    _rateCtrl.dispose();
    _refCtrl.dispose();
    _noteCtrl.dispose();
    super.dispose();
  }

  void _onItemChanged(String itemId, StoreController storeCtrl) {
    final variants = storeCtrl.variantsForItem(itemId);
    final firstVar = variants.isNotEmpty ? variants.first : null;
    setState(() {
      _selectedItemId = itemId;
      _selectedVariantId = firstVar?.variantId;
      _targetStoreId = firstVar?.storeId;
      _errorText = null;
      if (firstVar != null && firstVar.unitRate > 0) {
        _rateCtrl.text = firstVar.unitRate.toString();
      }
      if (_type == MovementType.adjustment && firstVar != null) {
        _qtyCtrl.text = firstVar.quantity.toString();
      }
    });
  }

  void _onVariantChanged(String variantId, StoreController storeCtrl) {
    final v = storeCtrl.variantById(variantId);
    setState(() {
      _selectedVariantId = variantId;
      _targetStoreId = v?.storeId;
      _errorText = null;
      if (v != null && v.unitRate > 0) {
        _rateCtrl.text = v.unitRate.toString();
      }
      if (_type == MovementType.adjustment && v != null) {
        _qtyCtrl.text = v.quantity.toString();
      }
    });
  }

  void _applyPresetAdd(double delta) {
    final current = double.tryParse(_qtyCtrl.text.trim()) ?? 0.0;
    final next = current + delta;
    _qtyCtrl.text = (next - next.roundToDouble()).abs() < 0.001
        ? next.round().toString()
        : next.toStringAsFixed(2);
    setState(() => _errorText = null);
  }

  Future<void> _addPhoto(ImageSource source) async {
    if (_busyPhoto) return;
    setState(() => _busyPhoto = true);
    try {
      final item = _selectedItemId == null
          ? null
          : context.read<StoreController>().itemById(_selectedItemId!);
      final path = await PhotoProofService.captureAndStamp(
        source: source,
        folderName: 'movements',
        tag: item?.name ?? _type.name,
      );
      if (path != null && mounted) {
        setState(() => _photos.add(path));
      }
    } finally {
      if (mounted) setState(() => _busyPhoto = false);
    }
  }

  double? _previewBalance(SizeVariant? v) {
    if (v == null) return null;
    final entered = double.tryParse(_qtyCtrl.text.trim());
    if (entered == null || !entered.isFinite) return null;
    return switch (_type) {
      MovementType.inPurchase || MovementType.returnIn => v.quantity + entered,
      MovementType.outIssue || MovementType.transferOut => v.quantity - entered,
      MovementType.adjustment => entered,
      MovementType.opening || MovementType.transferIn => v.quantity,
    };
  }

  Future<void> _save() async {
    if (_saving) return;
    final storeCtrl = context.read<StoreController>();
    final khataCtrl = context.read<KhataReorderController>();
    final settings = context.read<SettingsController>();

    final item = _selectedItemId == null
        ? null
        : storeCtrl.itemById(_selectedItemId!);
    final variant = _selectedVariantId == null
        ? null
        : storeCtrl.variantById(_selectedVariantId!);
    if (item == null || variant == null) {
      setState(() => _errorText = settings.strings.selectVariantLabel);
      return;
    }

    final qty = double.tryParse(_qtyCtrl.text.trim());
    if (qty == null || !qty.isFinite) {
      setState(() => _errorText = settings.strings.quantityLabel);
      return;
    }

    final PartyProfile? party =
        (_selectedPartyId != null && settings.enablePartyKhata)
        ? khataCtrl.partyById(_selectedPartyId!)
        : null;
    if (settings.enablePartyKhata &&
        settings.requirePartyOnOut &&
        _type == MovementType.outIssue &&
        party == null) {
      setState(() => _errorText = settings.strings.partyRequiredHint);
      return;
    }

    final rate = settings.enablePricingValuation
        ? (double.tryParse(_rateCtrl.text.trim()) ?? 0.0)
        : 0.0;

    setState(() {
      _saving = true;
      _errorText = null;
    });

    try {
      final outcome = await storeCtrl.recordMovement(
        MovementInput(
          storeId: variant.storeId,
          itemId: item.itemId,
          variantId: variant.variantId,
          type: _type,
          quantity: _type == MovementType.adjustment ? 0.0 : qty,
          adjustmentTargetQty: _type == MovementType.adjustment ? qty : null,
          targetStoreId: _type == MovementType.transferOut
              ? (_targetStoreId ?? variant.storeId)
              : null,
          targetBinId: _type == MovementType.transferOut
              ? (settings.enableLocationsHierarchy ? _targetBinId : '')
              : (_type == MovementType.returnIn
                    ? (settings.enableLocationsHierarchy
                          ? (_targetBinId.isNotEmpty
                                ? _targetBinId
                                : variant.binId)
                          : '')
                    : null),
          party: party,
          ratePerUnit: rate < 0 ? 0.0 : rate,
          referenceNo: _refCtrl.text.trim(),
          note: _noteCtrl.text.trim(),
          photoPaths: settings.enablePhotoProofs ? _photos : const <String>[],
        ),
      );

      // Optional auto-reorder queue rule from Settings.
      if (settings.enableReorderChecklist &&
          settings.autoAddLowStockReorder &&
          outcome.updatedSourceVariant.isLowStock) {
        final v = outcome.updatedSourceVariant;
        final alreadyQueued = khataCtrl
            .reorderItemsForStore(v.storeId, isDone: false)
            .any((r) => r.variantId == v.variantId);
        if (!alreadyQueued) {
          final deficit = (v.minStockAlert - v.quantity).clamp(1.0, 1000000.0);
          await khataCtrl.saveReorderItem(
            storeId: v.storeId,
            itemId: item.itemId,
            variantId: v.variantId,
            title: item.name,
            sizeLabel: v.label,
            neededQty: deficit,
            unit: v.unitDisplayLabel,
            estimatedCost: deficit * v.unitRate,
            isAutoLowStock: true,
          );
        }
      }

      if (mounted) Navigator.of(context).pop(outcome);
    } on MovementValidationException catch (e) {
      if (mounted) {
        setState(() {
          _saving = false;
          _errorText = e.message;
        });
      }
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
    final khataCtrl = context.watch<KhataReorderController>();
    final strings = settings.strings;
    final tokens = context.tokens;
    final scheme = context.colors;

    final scopeId = storeCtrl.resolveActiveScopeId(settings.activeStoreId);
    final scopedItems = storeCtrl.itemsForScope(scopeId);
    final selectedItem = _selectedItemId != null
        ? storeCtrl.itemById(_selectedItemId!)
        : null;
    final itemVariants = selectedItem != null
        ? storeCtrl.variantsForItem(selectedItem.itemId)
        : const <SizeVariant>[];
    final selectedVariant = _selectedVariantId != null
        ? storeCtrl.variantById(_selectedVariantId!)
        : null;

    final stores = storeCtrl.activeStores;
    final showTransferMode =
        settings.enableLocationsHierarchy || stores.length > 1;
    final destStoreId = _targetStoreId ?? selectedVariant?.storeId ?? '';
    final List<StorageBin> destBins = destStoreId.isEmpty
        ? const <StorageBin>[]
        : storeCtrl.binsForStore(destStoreId);
    if (_targetBinId.isNotEmpty &&
        !destBins.any((b) => b.binId == _targetBinId)) {
      _targetBinId = '';
    }

    final parties = settings.enablePartyKhata
        ? khataCtrl.partiesForStore(selectedVariant?.storeId ?? scopeId)
        : const <PartyProfile>[];
    final preview = _previewBalance(selectedVariant);
    final unitStr = selectedVariant == null
        ? ''
        : strings.unitLabel(
            selectedVariant.unit,
            selectedVariant.customUnitLabel,
          );

    final modes = <MovementType>[
      MovementType.inPurchase,
      MovementType.outIssue,
      MovementType.returnIn,
      if (showTransferMode) MovementType.transferOut,
      MovementType.adjustment,
    ];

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
              strings.recordMovementTitle,
              style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w900),
            ),
            const SizedBox(height: 10),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: <Widget>[
                  for (final m in modes)
                    Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: ChoiceChip(
                        selected: _type == m,
                        label: Text(strings.movementTypeLabel(m)),
                        onSelected: (_) {
                          setState(() {
                            _type = m;
                            _errorText = null;
                            if (m == MovementType.adjustment &&
                                selectedVariant != null) {
                              _qtyCtrl.text = selectedVariant.quantity
                                  .toString();
                            }
                          });
                        },
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            if (scopedItems.isEmpty)
              ExpressCard(
                child: Text(
                  strings.emptyStockDesc,
                  style: TextStyle(color: tokens.muted),
                ),
              )
            else ...<Widget>[
              DropdownButtonFormField<String>(
                initialValue:
                    scopedItems.any((i) => i.itemId == _selectedItemId)
                    ? _selectedItemId
                    : scopedItems.first.itemId,
                decoration: InputDecoration(labelText: strings.selectItemLabel),
                items: <DropdownMenuItem<String>>[
                  for (final it in scopedItems)
                    DropdownMenuItem<String>(
                      value: it.itemId,
                      child: Text(it.name),
                    ),
                ],
                onChanged: (v) {
                  if (v != null) _onItemChanged(v, storeCtrl);
                },
              ),
              if (itemVariants.isNotEmpty) ...<Widget>[
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  key: ValueKey<String>('mv_var_${_selectedItemId ?? ''}'),
                  initialValue:
                      itemVariants.any((v) => v.variantId == _selectedVariantId)
                      ? _selectedVariantId
                      : itemVariants.first.variantId,
                  decoration: InputDecoration(
                    labelText: strings.selectVariantLabel,
                  ),
                  items: <DropdownMenuItem<String>>[
                    for (final v in itemVariants)
                      DropdownMenuItem<String>(
                        value: v.variantId,
                        child: Text(
                          '${v.label} • ${AppFormatters.formatQty(v.quantity, strings.unitLabel(v.unit, v.customUnitLabel))}',
                        ),
                      ),
                  ],
                  onChanged: (v) {
                    if (v != null) _onVariantChanged(v, storeCtrl);
                  },
                ),
              ],
              const SizedBox(height: 10),
              TextField(
                controller: _qtyCtrl,
                onChanged: (_) => setState(() => _errorText = null),
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: InputDecoration(
                  labelText: _type == MovementType.adjustment
                      ? strings.targetQtyLabel
                      : strings.quantityLabel,
                  suffixText: unitStr,
                  helperText:
                      (_type == MovementType.returnIn &&
                          widget.maxReturnHintQty != null &&
                          widget.maxReturnHintQty! > 0)
                      ? '${strings.pendingWithPartyPrefix} ${AppFormatters.formatQty(widget.maxReturnHintQty!, unitStr)}'
                      : null,
                ),
              ),
              if (_type == MovementType.returnIn &&
                  widget.maxReturnHintQty != null &&
                  (double.tryParse(_qtyCtrl.text.trim()) ?? 0) >
                      widget.maxReturnHintQty! + 0.0001) ...<Widget>[
                const SizedBox(height: 6),
                Text(
                  '${strings.pendingWithPartyPrefix} ${AppFormatters.formatQty(widget.maxReturnHintQty!, unitStr)}',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: tokens.lowStock,
                  ),
                ),
              ],
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: <Widget>[
                  for (final p in settings.quickQtyPresets)
                    ActionChip(
                      label: Text('+${AppFormatters.formatNumber(p)}'),
                      onPressed: () => _applyPresetAdd(p),
                    ),
                ],
              ),
              if (selectedVariant != null && preview != null) ...<Widget>[
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 9,
                  ),
                  decoration: BoxDecoration(
                    color: scheme.surfaceContainerHigh,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    children: <Widget>[
                      Text(
                        strings.balancePreview,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: tokens.muted,
                        ),
                      ),
                      const Spacer(),
                      Text(
                        '${AppFormatters.formatNumber(selectedVariant.quantity)} -> ${AppFormatters.formatNumber(preview)} $unitStr',
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w900,
                          color: preview < 0
                              ? tokens.outOfStock
                              : scheme.primary,
                          fontFeatures: const <FontFeature>[
                            FontFeature.tabularFigures(),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              if (_type == MovementType.transferOut) ...<Widget>[
                const SizedBox(height: 10),
                if (stores.length > 1)
                  DropdownButtonFormField<String>(
                    key: ValueKey<String>(
                      'mv_dst_store_${_selectedVariantId ?? ''}',
                    ),
                    initialValue: stores.any((s) => s.storeId == destStoreId)
                        ? destStoreId
                        : stores.first.storeId,
                    decoration: InputDecoration(
                      labelText: strings.destStoreLabel,
                    ),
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
                          _targetStoreId = v;
                          _targetBinId = '';
                        });
                      }
                    },
                  ),
                if (settings.enableLocationsHierarchy &&
                    destBins.isNotEmpty) ...<Widget>[
                  const SizedBox(height: 10),
                  DropdownButtonFormField<String>(
                    key: ValueKey<String>('mv_tbin_$destStoreId'),
                    initialValue: _targetBinId,
                    decoration: InputDecoration(
                      labelText: strings.destBinLabel,
                    ),
                    items: <DropdownMenuItem<String>>[
                      DropdownMenuItem<String>(
                        value: '',
                        child: Text(strings.unassignedBin),
                      ),
                      for (final b in destBins)
                        DropdownMenuItem<String>(
                          value: b.binId,
                          child: Text('${b.binCode} • ${b.shelfLabel}'),
                        ),
                    ],
                    onChanged: (v) => setState(() => _targetBinId = v ?? ''),
                  ),
                ],
              ],
              if (_type == MovementType.returnIn &&
                  settings.enableLocationsHierarchy &&
                  destBins.isNotEmpty) ...<Widget>[
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  key: ValueKey<String>('mv_rbin_$destStoreId'),
                  initialValue: _targetBinId,
                  decoration: InputDecoration(labelText: strings.destBinLabel),
                  items: <DropdownMenuItem<String>>[
                    DropdownMenuItem<String>(
                      value: '',
                      child: Text(strings.unassignedBin),
                    ),
                    for (final b in destBins)
                      DropdownMenuItem<String>(
                        value: b.binId,
                        child: Text('${b.binCode} • ${b.shelfLabel}'),
                      ),
                  ],
                  onChanged: (v) => setState(() => _targetBinId = v ?? ''),
                ),
              ],
              if (settings.enablePartyKhata &&
                  (_type == MovementType.inPurchase ||
                      _type == MovementType.outIssue ||
                      _type == MovementType.returnIn) &&
                  parties.isNotEmpty) ...<Widget>[
                const SizedBox(height: 10),
                DropdownButtonFormField<String?>(
                  key: ValueKey<String>(
                    'mv_party_${selectedVariant?.storeId ?? scopeId}',
                  ),
                  initialValue:
                      parties.any((p) => p.partyId == _selectedPartyId)
                      ? _selectedPartyId
                      : null,
                  decoration: InputDecoration(
                    labelText: strings.partyOptionalLabel,
                  ),
                  items: <DropdownMenuItem<String?>>[
                    DropdownMenuItem<String?>(
                      value: null,
                      child: Text(strings.none),
                    ),
                    for (final p in parties)
                      DropdownMenuItem<String?>(
                        value: p.partyId,
                        child: Text(
                          '${p.name} (${strings.partyRoleLabel(p.role)})',
                        ),
                      ),
                  ],
                  onChanged: (v) => setState(() => _selectedPartyId = v),
                ),
              ],
              if (settings.enablePricingValuation) ...<Widget>[
                const SizedBox(height: 10),
                Row(
                  children: <Widget>[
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
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextField(
                        controller: _refCtrl,
                        decoration: InputDecoration(
                          labelText: strings.challanRefLabel,
                        ),
                      ),
                    ),
                  ],
                ),
              ] else ...<Widget>[
                const SizedBox(height: 10),
                TextField(
                  controller: _refCtrl,
                  decoration: InputDecoration(
                    labelText: strings.challanRefLabel,
                  ),
                ),
              ],
              const SizedBox(height: 10),
              TextField(
                controller: _noteCtrl,
                decoration: InputDecoration(labelText: strings.noteLabel),
              ),
              if (settings.enablePhotoProofs) ...<Widget>[
                const SizedBox(height: 10),
                Row(
                  children: <Widget>[
                    Text(
                      strings.photoProofsLabel,
                      style: TextStyle(
                        fontSize: 12.5,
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
                    height: 64,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: _photos.length,
                      separatorBuilder: (_, _) => const SizedBox(width: 8),
                      itemBuilder: (context, idx) => GestureDetector(
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => PhotoViewerPage(
                              filePath: _photos[idx],
                              title: strings.photoProofsLabel,
                              onDelete: () =>
                                  setState(() => _photos.removeAt(idx)),
                            ),
                          ),
                        ),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(10),
                          child: Image.file(
                            File(_photos[idx]),
                            width: 64,
                            height: 64,
                            fit: BoxFit.cover,
                          ),
                        ),
                      ),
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
          ],
        ),
      ),
    );
  }
}
