part of 'stock_movement_sheet.dart';

String _fmtNum(double? v, {bool allowZero = false}) {
  if (v == null || !v.isFinite || v < 0) return '';
  if (v == 0) return allowZero ? '0' : '';
  return v == v.roundToDouble() ? v.round().toString() : v.toString();
}

String? _defaultDestStoreId(
  MovementType type,
  SizeVariant? src,
  SettingsController settings,
  StoreController storeCtrl,
) {
  if (src == null) return null;
  final stores = storeCtrl.activeStores;
  if (type == MovementType.transferOut &&
      !settings.enableLocationsHierarchy &&
      stores.length > 1) {
    for (final s in stores) {
      if (s.storeId != src.storeId) return s.storeId;
    }
  }
  return src.storeId;
}

double? _previewBalanceQty(MovementType type, SizeVariant? v, String text) {
  final entered = double.tryParse(text.trim());
  if (v == null || entered == null || !entered.isFinite) return null;
  return switch (type) {
    MovementType.inPurchase || MovementType.returnIn => v.quantity + entered,
    MovementType.outIssue || MovementType.transferOut => v.quantity - entered,
    MovementType.adjustment => entered,
    MovementType.opening || MovementType.transferIn => v.quantity,
  };
}

String _formatVariantOption(
  SizeVariant v,
  StoreController storeCtrl,
  SettingsController settings,
) {
  final s = settings.strings;
  final binCode = (settings.enableLocationsHierarchy && v.binId.isNotEmpty)
      ? (storeCtrl.binById(v.binId)?.binCode.trim() ?? '')
      : '';
  return <String>[
    v.label,
    AppFormatters.formatQty(v.quantity, s.unitLabel(v.unit, v.customUnitLabel)),
    if (settings.enableOffcutTracking && v.stage != MaterialStage.fullRaw)
      s.stageLabel(v.stage),
    if (binCode.isNotEmpty) binCode,
  ].join(' • ');
}

class _OffcutToggleSection extends StatelessWidget {
  const _OffcutToggleSection({
    required this.enabled,
    required this.strings,
    required this.lenCtrl,
    required this.widCtrl,
    required this.thickCtrl,
    required this.qtyCtrl,
    required this.unitLabel,
    required this.dimUnit,
    required this.allowStoreSelection,
    required this.initialStoreId,
    required this.initialBinId,
    required this.onToggle,
    required this.onDimUnitChanged,
    required this.onLocationChanged,
  });

  final bool enabled;
  final AppStrings strings;
  final TextEditingController lenCtrl;
  final TextEditingController widCtrl;
  final TextEditingController thickCtrl;
  final TextEditingController qtyCtrl;
  final String unitLabel;
  final DimensionUnit dimUnit;
  final bool allowStoreSelection;
  final String initialStoreId;
  final String initialBinId;
  final ValueChanged<bool> onToggle;
  final ValueChanged<DimensionUnit> onDimUnitChanged;
  final ValueChanged<LocationSelection> onLocationChanged;

  Widget _num(TextEditingController c, String label, {String? suffix}) =>
      TextField(
        controller: c,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        decoration: InputDecoration(
          labelText: label,
          suffixText: suffix,
          isDense: true,
        ),
      );

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Material(
          color: context.colors.surfaceContainerLow,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: BorderSide(color: tokens.cardBorder),
          ),
          clipBehavior: Clip.antiAlias,
          child: SwitchListTile(
            value: enabled,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 12,
              vertical: 2,
            ),
            title: Text(
              strings.saveLeftoverOffcutLabel,
              style: const TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w800,
              ),
            ),
            onChanged: onToggle,
          ),
        ),
        if (enabled) ...<Widget>[
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: context.colors.surfaceContainerHigh,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: tokens.lowStock.withValues(alpha: 0.45),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Icon(LucideIcons.layers, size: 16, color: tokens.lowStock),
                    const SizedBox(width: 6),
                    Text(
                      strings.hindi
                          ? 'बचे पीस का माप व जगह'
                          : 'Leftover Size & Bin',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w800,
                        color: tokens.lowStock,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: <Widget>[
                    Expanded(child: _num(lenCtrl, strings.lengthLabel)),
                    const SizedBox(width: 6),
                    Expanded(child: _num(widCtrl, strings.widthLabel)),
                    const SizedBox(width: 6),
                    Expanded(child: _num(thickCtrl, strings.thicknessLabel)),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: <Widget>[
                    Expanded(
                      child: _num(
                        qtyCtrl,
                        strings.hindi ? 'बची मात्रा' : 'Leftover Qty',
                        suffix: unitLabel,
                      ),
                    ),
                    const SizedBox(width: 8),
                    SizedBox(
                      width: 96,
                      child: DropdownButtonFormField<DimensionUnit>(
                        initialValue: dimUnit,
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
                          if (v != null) onDimUnitChanged(v);
                        },
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                LocationBinPicker(
                  allowStoreSelection: allowStoreSelection,
                  storeLabel: strings.destStoreLabel,
                  binLabel: strings.destBinLabel,
                  initialStoreId: initialStoreId,
                  initialBinId: initialBinId,
                  onChanged: onLocationChanged,
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

String _validBinInStore(
  StoreController storeCtrl,
  SettingsController settings,
  String storeId,
  String rawBinId,
) =>
    (settings.enableLocationsHierarchy &&
        rawBinId.isNotEmpty &&
        storeCtrl.binById(rawBinId)?.storeId == storeId)
    ? rawBinId
    : '';

({OffcutDraft? draft, String? error}) _buildOffcutDraft({
  required bool enabled,
  required MovementType type,
  required SettingsController settings,
  required StoreController storeCtrl,
  required SizeVariant variant,
  required String? storeId,
  required String binId,
  required String qtyText,
  required String lenText,
  required String widText,
  required String thickText,
  required DimensionUnit dimUnit,
}) {
  if (!enabled ||
      type != MovementType.outIssue ||
      !settings.enableOffcutTracking) {
    return (draft: null, error: null);
  }
  final qty = double.tryParse(qtyText.trim());
  if (qty == null || !qty.isFinite || qty <= 0) {
    return (
      draft: null,
      error: settings.strings.hindi
          ? 'बची मात्रा 0 से अधिक होनी चाहिए'
          : 'Leftover quantity must be greater than zero.',
    );
  }
  final destStore = storeId ?? variant.storeId;
  return (
    draft: OffcutDraft(
      destinationStoreId: destStore,
      destinationBinId: _validBinInStore(storeCtrl, settings, destStore, binId),
      length: double.tryParse(lenText.trim()),
      width: double.tryParse(widText.trim()),
      thickness: double.tryParse(thickText.trim()),
      dimensionUnit: dimUnit,
      quantity: qty,
      unit: variant.unit,
      customUnitLabel: variant.customUnitLabel,
    ),
    error: null,
  );
}

({MovementInput? input, String? error}) _buildMovementInput({
  required StoreController storeCtrl,
  required KhataReorderController khataCtrl,
  required SettingsController settings,
  required MovementType rawType,
  required String? itemId,
  required String? variantId,
  required String qtyText,
  required String rateText,
  required String refText,
  required String noteText,
  required String? partyId,
  required String? targetStoreId,
  required String targetBinId,
  required List<String> photos,
  required bool offcutEnabled,
  required String? offcutStoreId,
  required String offcutBinId,
  required String offcutQtyText,
  required String offcutLenText,
  required String offcutWidText,
  required String offcutThickText,
  required DimensionUnit offcutDimUnit,
}) {
  final s = settings.strings;
  final item = itemId == null ? null : storeCtrl.itemById(itemId);
  final variant = variantId == null ? null : storeCtrl.variantById(variantId);
  if (item == null || variant == null) {
    return (input: null, error: s.selectVariantLabel);
  }
  final qty = double.tryParse(qtyText.trim());
  if (qty == null || !qty.isFinite) {
    return (input: null, error: s.quantityLabel);
  }
  final type =
      (rawType == MovementType.transferOut &&
          !settings.enableLocationsHierarchy &&
          storeCtrl.activeStores.length <= 1)
      ? MovementType.outIssue
      : rawType;
  final party = (partyId != null && settings.enablePartyKhata)
      ? khataCtrl.partyById(partyId)
      : null;
  if (settings.enablePartyKhata &&
      settings.requirePartyOnOut &&
      type == MovementType.outIssue &&
      party == null) {
    return (input: null, error: s.partyRequiredHint);
  }
  final offcut = _buildOffcutDraft(
    enabled: offcutEnabled,
    type: type,
    settings: settings,
    storeCtrl: storeCtrl,
    variant: variant,
    storeId: offcutStoreId,
    binId: offcutBinId,
    qtyText: offcutQtyText,
    lenText: offcutLenText,
    widText: offcutWidText,
    thickText: offcutThickText,
    dimUnit: offcutDimUnit,
  );
  if (offcut.error != null) return (input: null, error: offcut.error);
  final rate = settings.enablePricingValuation
      ? (double.tryParse(rateText.trim()) ?? 0.0)
      : 0.0;
  final destStore = targetStoreId ?? variant.storeId;
  final binStore = type == MovementType.transferOut
      ? destStore
      : variant.storeId;
  final targetBin = _validBinInStore(
    storeCtrl,
    settings,
    binStore,
    targetBinId.trim(),
  );
  return (
    input: MovementInput(
      storeId: variant.storeId,
      itemId: item.itemId,
      variantId: variant.variantId,
      type: type,
      quantity: type == MovementType.adjustment ? 0.0 : qty,
      adjustmentTargetQty: type == MovementType.adjustment ? qty : null,
      targetStoreId: type == MovementType.transferOut ? destStore : null,
      targetBinId:
          (type == MovementType.transferOut || type == MovementType.returnIn)
          ? targetBin
          : null,
      party: party,
      ratePerUnit: rate < 0 ? 0.0 : rate,
      referenceNo: refText.trim(),
      note: noteText.trim(),
      photoPaths: settings.enablePhotoProofs ? photos : const <String>[],
      leftoverOffcut: offcut.draft,
    ),
    error: null,
  );
}
