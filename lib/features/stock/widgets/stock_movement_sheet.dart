import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';
import 'package:smart_organizer/app/theme/app_tokens.dart';
import 'package:smart_organizer/core/calc/stock_calculator.dart';
import 'package:smart_organizer/core/i18n/app_strings.dart';
import 'package:smart_organizer/core/utils/formatters.dart';
import 'package:smart_organizer/core/widgets/express_card.dart';
import 'package:smart_organizer/core/widgets/express_expandable_section.dart';
import 'package:smart_organizer/core/widgets/express_sheet_scaffold.dart';
import 'package:smart_organizer/core/widgets/photo_viewer_page.dart';
import 'package:smart_organizer/features/khata_reorder/data/party_profile.dart';
import 'package:smart_organizer/features/khata_reorder/state/khata_reorder_controller.dart';
import 'package:smart_organizer/features/locations_sync/widgets/location_bin_picker.dart';
import 'package:smart_organizer/features/reports_settings/state/settings_controller.dart';
import 'package:smart_organizer/features/stock/data/material_item.dart';
import 'package:smart_organizer/features/stock/data/size_variant.dart';
import 'package:smart_organizer/features/stock/data/stock_movement.dart';
import 'package:smart_organizer/features/stock/data/stock_unit.dart';
import 'package:smart_organizer/features/stock/state/store_controller.dart';
import 'package:smart_organizer/services/photo_proof_service.dart';

part 'stock_movement_offcut.dart';
part 'stock_movement_sections.dart';

/// Docked modal sheet to record Stock IN, OUT, Return, Transfer, Adjustment, or Leftover Offcut.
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
  }) => showModalBottomSheet<MovementOutcome>(
    context: context,
    isScrollControlled: true,
    showDragHandle: false,
    builder: (_) => StockMovementSheet(
      initialType: initialType,
      item: item,
      variant: variant,
      preselectedParty: preselectedParty,
      preselectedToBinId: preselectedToBinId,
      maxReturnHintQty: maxReturnHintQty,
    ),
  );

  @override
  State<StockMovementSheet> createState() => _StockMovementSheetState();
}

class _StockMovementSheetState extends State<StockMovementSheet> {
  final _qtyCtrl = TextEditingController(text: '1');
  final _rateCtrl = TextEditingController();
  final _refCtrl = TextEditingController();
  final _noteCtrl = TextEditingController();
  final _offcutLenCtrl = TextEditingController();
  final _offcutWidCtrl = TextEditingController();
  final _offcutThickCtrl = TextEditingController();
  final _offcutQtyCtrl = TextEditingController(text: '1');

  late MovementType _type;
  String? _selectedItemId;
  String? _selectedVariantId;
  String? _targetStoreId;
  String _targetBinId = '';
  String? _selectedPartyId;
  bool _saveLeftoverOffcut = false;
  String? _offcutStoreId;
  String _offcutBinId = '';
  late DimensionUnit _offcutDimUnit;
  final _photos = <String>[];
  bool _busyPhoto = false;
  bool _saving = false;
  String? _errorText;

  @override
  void initState() {
    super.initState();
    final settings = context.read<SettingsController>();
    final storeCtrl = context.read<StoreController>();
    final stores = storeCtrl.activeStores;
    _type =
        (!settings.enableLocationsHierarchy &&
            stores.length <= 1 &&
            widget.initialType == MovementType.transferOut)
        ? MovementType.outIssue
        : widget.initialType;
    final scoped = storeCtrl.itemsForScope(
      storeCtrl.resolveActiveScopeId(settings.activeStoreId),
    );
    _selectedItemId =
        (widget.item ?? (scoped.isNotEmpty ? scoped.first : null))?.itemId;
    if (widget.variant != null) {
      _selectedVariantId = widget.variant!.variantId;
      _selectedItemId = widget.variant!.itemId;
    } else if (_selectedItemId != null) {
      final vs = storeCtrl.variantsForItem(_selectedItemId!);
      if (vs.isNotEmpty) {
        _selectedVariantId = vs.first.variantId;
      }
    }
    final src = _selectedVariantId == null
        ? null
        : storeCtrl.variantById(_selectedVariantId!);
    _rateCtrl.text = _fmtNum(src?.unitRate);
    if (_type == MovementType.adjustment && src != null) {
      _qtyCtrl.text = _fmtNum(src.quantity, allowZero: true);
    }
    if (_type == MovementType.returnIn &&
        widget.maxReturnHintQty != null &&
        widget.maxReturnHintQty! > 0) {
      _qtyCtrl.text = AppFormatters.formatNumber(widget.maxReturnHintQty!);
    }
    _selectedPartyId = widget.preselectedParty?.partyId;
    _targetBinId = _type == MovementType.returnIn
        ? (widget.preselectedToBinId ?? src?.binId ?? '')
        : (widget.preselectedToBinId ?? '');
    _targetStoreId = _defaultDestStoreId(_type, src, settings, storeCtrl);
    if (_type == MovementType.transferOut &&
        settings.enableLocationsHierarchy &&
        src != null &&
        _targetBinId.isEmpty) {
      final alt = storeCtrl
          .binsForStore(src.storeId)
          .where((b) => b.binId != src.binId);
      if (alt.isNotEmpty) _targetBinId = alt.first.binId;
    }
    _offcutStoreId = src?.storeId;
    _offcutDimUnit = src?.dimensionUnit ?? settings.defaultDimensionUnit;
    _offcutThickCtrl.text = _fmtNum(src?.thickness);
  }

  @override
  void dispose() {
    for (final c in <TextEditingController>[
      _qtyCtrl,
      _rateCtrl,
      _refCtrl,
      _noteCtrl,
      _offcutLenCtrl,
      _offcutWidCtrl,
      _offcutThickCtrl,
      _offcutQtyCtrl,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  void _syncOffcutDefaults(SizeVariant? v) {
    _offcutStoreId = v?.storeId;
    _offcutBinId = '';
    if (v != null) {
      _offcutDimUnit = v.dimensionUnit;
      _offcutThickCtrl.text = _fmtNum(v.thickness);
    }
  }

  void _selectVariant(
    String? itemId,
    SizeVariant? v,
    StoreController storeCtrl,
    SettingsController settings,
  ) => setState(() {
    _selectedItemId = itemId;
    _selectedVariantId = v?.variantId;
    _targetStoreId = _defaultDestStoreId(_type, v, settings, storeCtrl);
    _targetBinId = _type == MovementType.returnIn ? (v?.binId ?? '') : '';
    _errorText = null;
    _rateCtrl.text = _fmtNum(v?.unitRate);
    if (_type == MovementType.adjustment && v != null) {
      _qtyCtrl.text = _fmtNum(v.quantity, allowZero: true);
    }
    _syncOffcutDefaults(v);
  });

  void _applyPreset(double delta) {
    final next = (double.tryParse(_qtyCtrl.text.trim()) ?? 0.0) + delta;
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
      if (path != null && mounted) setState(() => _photos.add(path));
    } finally {
      if (mounted) setState(() => _busyPhoto = false);
    }
  }

  Future<void> _save() async {
    if (_saving) return;
    final storeCtrl = context.read<StoreController>();
    final khataCtrl = context.read<KhataReorderController>();
    final settings = context.read<SettingsController>();
    final s = settings.strings;
    final messenger = ScaffoldMessenger.maybeOf(context);
    final viewInsetsBottom = MediaQuery.viewInsetsOf(context).bottom;

    final built = _buildMovementInput(
      storeCtrl: storeCtrl,
      khataCtrl: khataCtrl,
      settings: settings,
      rawType: _type,
      itemId: _selectedItemId,
      variantId: _selectedVariantId,
      qtyText: _qtyCtrl.text,
      rateText: _rateCtrl.text,
      refText: _refCtrl.text,
      noteText: _noteCtrl.text,
      partyId: _selectedPartyId,
      targetStoreId: _targetStoreId,
      targetBinId: _targetBinId,
      photos: _photos,
      offcutEnabled: _saveLeftoverOffcut,
      offcutStoreId: _offcutStoreId,
      offcutBinId: _offcutBinId,
      offcutQtyText: _offcutQtyCtrl.text,
      offcutLenText: _offcutLenCtrl.text,
      offcutWidText: _offcutWidCtrl.text,
      offcutThickText: _offcutThickCtrl.text,
      offcutDimUnit: _offcutDimUnit,
    );
    if (built.error != null || built.input == null) {
      setState(() => _errorText = built.error);
      return;
    }

    setState(() {
      _saving = true;
      _errorText = null;
    });
    try {
      final outcome = await storeCtrl.recordMovement(built.input!);
      final toasts = <String>[
        if (outcome.createdOffcutVariant != null) s.leftoverOffcutSavedMsg,
        if (outcome.queuedAutoReorder) s.autoReorderAddedMsg,
      ];
      if (mounted) Navigator.of(context).pop(outcome);
      if (toasts.isNotEmpty) {
        _showPostPopToast(messenger, toasts.join(' • '), viewInsetsBottom);
      }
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
    final s = settings.strings;
    final tokens = context.tokens;
    final scopeId = storeCtrl.resolveActiveScopeId(settings.activeStoreId);
    final items = storeCtrl.itemsForScope(scopeId);
    final item = _selectedItemId != null
        ? storeCtrl.itemById(_selectedItemId!)
        : null;
    final variants = item != null
        ? storeCtrl.variantsForItem(item.itemId)
        : const <SizeVariant>[];
    final variant = _selectedVariantId != null
        ? storeCtrl.variantById(_selectedVariantId!)
        : null;
    final stores = storeCtrl.activeStores;
    final showTransfer = settings.enableLocationsHierarchy || stores.length > 1;
    final activeType = (_type == MovementType.transferOut && !showTransfer)
        ? MovementType.outIssue
        : _type;
    final modes = <MovementType>[
      MovementType.inPurchase,
      MovementType.outIssue,
      MovementType.returnIn,
      if (showTransfer) MovementType.transferOut,
      MovementType.adjustment,
    ];
    final parties = settings.enablePartyKhata
        ? khataCtrl.partiesForStore(variant?.storeId ?? scopeId)
        : const <PartyProfile>[];
    final showParty =
        settings.enablePartyKhata &&
        (activeType == MovementType.inPurchase ||
            activeType == MovementType.outIssue ||
            activeType == MovementType.returnIn) &&
        parties.isNotEmpty;
    final promoteParty =
        showParty &&
        (activeType == MovementType.outIssue ||
            activeType == MovementType.returnIn) &&
        (settings.requirePartyOnOut || widget.preselectedParty != null);
    final (preview, unitStr) = (
      _previewBalanceQty(activeType, variant, _qtyCtrl.text),
      variant == null ? '' : s.unitLabel(variant.unit, variant.customUnitLabel),
    );

    return ExpressSheetScaffold(
      title: s.recordMovementTitle,
      primaryLabel: s.save,
      primaryBusy: _saving,
      errorText: _errorText,
      onPrimaryPressed: items.isEmpty ? null : _save,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          _MovementTypeSelector(
            modes: modes,
            selected: activeType,
            strings: s,
            onSelected: (m) => setState(() {
              _type = m;
              _errorText = null;
              if (m == MovementType.transferOut) {
                _targetStoreId = _defaultDestStoreId(
                  m,
                  variant,
                  settings,
                  storeCtrl,
                );
              } else if (m == MovementType.returnIn) {
                _targetBinId =
                    widget.preselectedToBinId ?? variant?.binId ?? '';
              } else if (m == MovementType.adjustment && variant != null) {
                _qtyCtrl.text = _fmtNum(variant.quantity, allowZero: true);
              }
            }),
          ),
          const SizedBox(height: 10),
          if (items.isEmpty)
            ExpressCard(
              child: Text(
                s.emptyStockDesc,
                style: TextStyle(color: tokens.muted),
              ),
            )
          else ...<Widget>[
            _MovementPickersAndQty(
              strings: s,
              items: items,
              selectedItemId: _selectedItemId,
              variants: variants,
              selectedVariantId: _selectedVariantId,
              variantLabelOf: (v) =>
                  _formatVariantOption(v, storeCtrl, settings),
              onItemChanged: (v) {
                final vs = storeCtrl.variantsForItem(v);
                _selectVariant(
                  v,
                  vs.isNotEmpty ? vs.first : null,
                  storeCtrl,
                  settings,
                );
              },
              onVariantChanged: (v) => _selectVariant(
                _selectedItemId,
                storeCtrl.variantById(v),
                storeCtrl,
                settings,
              ),
              qtyCtrl: _qtyCtrl,
              activeType: activeType,
              unitStr: unitStr,
              maxReturnHintQty: widget.maxReturnHintQty,
              presets: settings.quickQtyPresets,
              onQtyEdited: () => setState(() => _errorText = null),
              onPresetTap: _applyPreset,
              previewBefore: variant?.quantity,
              previewAfter: preview,
            ),
            if (activeType == MovementType.transferOut ||
                (activeType == MovementType.returnIn &&
                    settings.enableLocationsHierarchy &&
                    variant != null)) ...<Widget>[
              const SizedBox(height: 10),
              LocationBinPicker(
                allowStoreSelection:
                    activeType == MovementType.transferOut && stores.length > 1,
                storeLabel: activeType == MovementType.transferOut
                    ? s.destStoreLabel
                    : null,
                binLabel: s.destBinLabel,
                initialStoreId: activeType == MovementType.transferOut
                    ? (_targetStoreId ?? variant?.storeId ?? '')
                    : variant!.storeId,
                initialBinId: _targetBinId,
                onChanged: (sel) => setState(() {
                  if (activeType == MovementType.transferOut) {
                    _targetStoreId = sel.storeId;
                  }
                  _targetBinId = sel.binId;
                  _errorText = null;
                }),
              ),
            ],
            if (promoteParty) ...<Widget>[
              const SizedBox(height: 10),
              _movementPartyDropdown(
                s: s,
                parties: parties,
                scopeKey: variant?.storeId ?? scopeId,
                selectedPartyId: _selectedPartyId,
                onChanged: (v) => setState(() {
                  _selectedPartyId = v;
                  _errorText = null;
                }),
              ),
            ],
            if (activeType == MovementType.outIssue &&
                settings.enableOffcutTracking &&
                variant != null) ...<Widget>[
              const SizedBox(height: 10),
              _OffcutToggleSection(
                enabled: _saveLeftoverOffcut,
                strings: s,
                lenCtrl: _offcutLenCtrl,
                widCtrl: _offcutWidCtrl,
                thickCtrl: _offcutThickCtrl,
                qtyCtrl: _offcutQtyCtrl,
                unitLabel: unitStr,
                dimUnit: _offcutDimUnit,
                allowStoreSelection: stores.length > 1,
                initialStoreId: _offcutStoreId ?? variant.storeId,
                initialBinId: _offcutBinId,
                onToggle: (val) => setState(() {
                  _saveLeftoverOffcut = val;
                  if (val && _offcutStoreId == null) {
                    _syncOffcutDefaults(variant);
                  }
                  _errorText = null;
                }),
                onDimUnitChanged: (du) => setState(() => _offcutDimUnit = du),
                onLocationChanged: (sel) => setState(() {
                  _offcutStoreId = sel.storeId;
                  _offcutBinId = sel.binId;
                  _errorText = null;
                }),
              ),
            ],
            const SizedBox(height: 12),
            _OptionalDetailsSection(
              settings: settings,
              partyField: (showParty && !promoteParty)
                  ? _movementPartyDropdown(
                      s: s,
                      parties: parties,
                      scopeKey: variant?.storeId ?? scopeId,
                      selectedPartyId: _selectedPartyId,
                      onChanged: (v) => setState(() {
                        _selectedPartyId = v;
                        _errorText = null;
                      }),
                    )
                  : null,
              rateCtrl: _rateCtrl,
              refCtrl: _refCtrl,
              noteCtrl: _noteCtrl,
              photos: _photos,
              busyPhoto: _busyPhoto,
              onCapturePhoto: _addPhoto,
              onRemovePhoto: (idx) => setState(() => _photos.removeAt(idx)),
            ),
          ],
        ],
      ),
    );
  }
}
