part of 'stock_movement_sheet.dart';

class _MovementTypeSelector extends StatelessWidget {
  const _MovementTypeSelector({
    required this.modes,
    required this.selected,
    required this.strings,
    required this.onSelected,
  });

  final List<MovementType> modes;
  final MovementType selected;
  final AppStrings strings;
  final ValueChanged<MovementType> onSelected;

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    scrollDirection: Axis.horizontal,
    child: Row(
      children: [
        for (final mode in modes)
          Padding(
            padding: const EdgeInsets.only(right: 6),
            child: ChoiceChip(
              selected: selected == mode,
              label: Text(strings.movementTypeLabel(mode)),
              onSelected: (_) => onSelected(mode),
            ),
          ),
      ],
    ),
  );
}

class _MovementPickersAndQty extends StatelessWidget {
  const _MovementPickersAndQty({
    required this.strings,
    required this.items,
    required this.selectedItemId,
    required this.variants,
    required this.selectedVariantId,
    required this.variantLabelOf,
    required this.onItemChanged,
    required this.onVariantChanged,
    required this.qtyCtrl,
    required this.activeType,
    required this.unitStr,
    required this.maxReturnHintQty,
    required this.presets,
    required this.onQtyEdited,
    required this.onPresetTap,
    required this.previewBefore,
    required this.previewAfter,
  });

  final AppStrings strings;
  final List<MaterialItem> items;
  final String? selectedItemId;
  final List<SizeVariant> variants;
  final String? selectedVariantId;
  final String Function(SizeVariant) variantLabelOf;
  final ValueChanged<String> onItemChanged;
  final ValueChanged<String> onVariantChanged;
  final TextEditingController qtyCtrl;
  final MovementType activeType;
  final String unitStr;
  final double? maxReturnHintQty;
  final List<double> presets;
  final VoidCallback onQtyEdited;
  final ValueChanged<double> onPresetTap;
  final double? previewBefore;
  final double? previewAfter;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: <Widget>[
      DropdownButtonFormField<String>(
        initialValue: items.any((i) => i.itemId == selectedItemId)
            ? selectedItemId
            : items.first.itemId,
        isExpanded: true,
        decoration: InputDecoration(labelText: strings.selectItemLabel),
        items: [
          for (final it in items)
            DropdownMenuItem(
              value: it.itemId,
              child: Text(it.name, overflow: TextOverflow.ellipsis),
            ),
        ],
        onChanged: (v) {
          if (v != null) onItemChanged(v);
        },
      ),
      if (variants.isNotEmpty) ...<Widget>[
        const SizedBox(height: 10),
        DropdownButtonFormField<String>(
          key: ValueKey<String>('mv_var_${selectedItemId ?? ''}'),
          initialValue: variants.any((v) => v.variantId == selectedVariantId)
              ? selectedVariantId
              : variants.first.variantId,
          isExpanded: true,
          decoration: InputDecoration(labelText: strings.selectVariantLabel),
          items: [
            for (final v in variants)
              DropdownMenuItem(
                value: v.variantId,
                child: Text(variantLabelOf(v), overflow: TextOverflow.ellipsis),
              ),
          ],
          onChanged: (v) {
            if (v != null) onVariantChanged(v);
          },
        ),
      ],
      const SizedBox(height: 10),
      TextField(
        controller: qtyCtrl,
        onChanged: (_) => onQtyEdited(),
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        decoration: InputDecoration(
          labelText: activeType == MovementType.adjustment
              ? strings.targetQtyLabel
              : strings.quantityLabel,
          suffixText: unitStr,
          helperText:
              (activeType == MovementType.returnIn &&
                  maxReturnHintQty != null &&
                  maxReturnHintQty! > 0)
              ? '${strings.pendingWithPartyPrefix} ${AppFormatters.formatQty(maxReturnHintQty!, unitStr)}'
              : null,
        ),
      ),
      const SizedBox(height: 8),
      Wrap(
        spacing: 6,
        runSpacing: 6,
        children: [
          for (final p in presets)
            ActionChip(
              label: Text('+${AppFormatters.formatNumber(p)}'),
              onPressed: () => onPresetTap(p),
            ),
        ],
      ),
      if (previewBefore != null && previewAfter != null) ...<Widget>[
        const SizedBox(height: 8),
        _BalancePreviewPill(
          label: strings.balancePreview,
          before: previewBefore!,
          after: previewAfter!,
          unitLabel: unitStr,
        ),
      ],
    ],
  );
}

class _BalancePreviewPill extends StatelessWidget {
  const _BalancePreviewPill({
    required this.label,
    required this.before,
    required this.after,
    required this.unitLabel,
  });

  final String label;
  final double before;
  final double after;
  final String unitLabel;

  @override
  Widget build(BuildContext context) {
    final scheme = context.colors;
    final tokens = context.tokens;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: <Widget>[
          Flexible(
            child: Text(
              label,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: tokens.muted,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              '${AppFormatters.formatNumber(before)} -> ${AppFormatters.formatNumber(after)} $unitLabel',
              textAlign: TextAlign.end,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w900,
                color: after < 0 ? tokens.outOfStock : scheme.primary,
                fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _OptionalDetailsSection extends StatelessWidget {
  const _OptionalDetailsSection({
    required this.settings,
    required this.partyField,
    required this.rateCtrl,
    required this.refCtrl,
    required this.noteCtrl,
    required this.photos,
    required this.busyPhoto,
    required this.onCapturePhoto,
    required this.onRemovePhoto,
  });

  final SettingsController settings;
  final Widget? partyField;
  final TextEditingController rateCtrl;
  final TextEditingController refCtrl;
  final TextEditingController noteCtrl;
  final List<String> photos;
  final bool busyPhoto;
  final ValueChanged<ImageSource> onCapturePhoto;
  final ValueChanged<int> onRemovePhoto;

  @override
  Widget build(BuildContext context) {
    final s = settings.strings;
    final refLabel = settings.enableDrawingRefField
        ? (s.hindi
              ? 'बिल / ड्राइंग / चालान नंबर'
              : 'Bill / Drawing / Challan No.')
        : s.challanRefLabel;
    final refInput = TextField(
      controller: refCtrl,
      decoration: InputDecoration(labelText: refLabel, isDense: true),
    );
    return ExpressExpandableSection(
      title: s.optionalDetailsLabel,
      icon: LucideIcons.receiptText,
      initiallyExpanded: false,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          if (partyField != null) ...<Widget>[
            partyField!,
            const SizedBox(height: 10),
          ],
          if (settings.enablePricingValuation)
            Row(
              children: <Widget>[
                Expanded(
                  child: TextField(
                    controller: rateCtrl,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: InputDecoration(
                      labelText:
                          '${s.ratePerUnitLabel} (${settings.currencySymbol})',
                      isDense: true,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(child: refInput),
              ],
            )
          else
            refInput,
          const SizedBox(height: 10),
          TextField(
            controller: noteCtrl,
            decoration: InputDecoration(labelText: s.noteLabel, isDense: true),
          ),
          if (settings.enablePhotoProofs) ...<Widget>[
            const SizedBox(height: 10),
            _MovementPhotoStrip(
              strings: s,
              photos: photos,
              busy: busyPhoto,
              onCapture: onCapturePhoto,
              onRemove: onRemovePhoto,
            ),
          ],
        ],
      ),
    );
  }
}

class _MovementPhotoStrip extends StatelessWidget {
  const _MovementPhotoStrip({
    required this.strings,
    required this.photos,
    required this.busy,
    required this.onCapture,
    required this.onRemove,
  });

  final AppStrings strings;
  final List<String> photos;
  final bool busy;
  final ValueChanged<ImageSource> onCapture;
  final ValueChanged<int> onRemove;

  @override
  Widget build(BuildContext context) {
    final scheme = context.colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 6,
          runSpacing: 4,
          children: <Widget>[
            Text(
              strings.photoProofsLabel,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w800,
                color: context.tokens.muted,
              ),
            ),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                TextButton.icon(
                  onPressed: busy ? null : () => onCapture(ImageSource.camera),
                  icon: const Icon(LucideIcons.camera, size: 16),
                  label: Text(strings.takePhoto),
                ),
                TextButton.icon(
                  onPressed: busy ? null : () => onCapture(ImageSource.gallery),
                  icon: const Icon(LucideIcons.image, size: 16),
                  label: Text(strings.pickGallery),
                ),
              ],
            ),
          ],
        ),
        if (photos.isNotEmpty)
          SizedBox(
            height: 64,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: photos.length,
              separatorBuilder: (_, _) => const SizedBox(width: 8),
              itemBuilder: (ctx, idx) => GestureDetector(
                onTap: () => Navigator.of(ctx).push(
                  MaterialPageRoute<void>(
                    builder: (_) => PhotoViewerPage(
                      filePath: photos[idx],
                      title: strings.photoProofsLabel,
                      onDelete: () => onRemove(idx),
                    ),
                  ),
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: Image.file(
                    File(photos[idx]),
                    width: 64,
                    height: 64,
                    fit: BoxFit.cover,
                    errorBuilder: (_, _, _) => Container(
                      width: 64,
                      height: 64,
                      color: scheme.surfaceContainerHigh,
                      child: const Icon(LucideIcons.imageOff, size: 20),
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

Widget _movementPartyDropdown({
  required AppStrings s,
  required List<PartyProfile> parties,
  required String scopeKey,
  required String? selectedPartyId,
  required ValueChanged<String?> onChanged,
}) => DropdownButtonFormField<String?>(
  key: ValueKey<String>('mv_party_$scopeKey'),
  initialValue: parties.any((p) => p.partyId == selectedPartyId)
      ? selectedPartyId
      : null,
  isExpanded: true,
  decoration: InputDecoration(labelText: s.partyOptionalLabel),
  items: [
    DropdownMenuItem<String?>(value: null, child: Text(s.none)),
    for (final p in parties)
      DropdownMenuItem<String?>(
        value: p.partyId,
        child: Text(
          '${p.name} (${s.partyRoleLabel(p.role)})',
          overflow: TextOverflow.ellipsis,
        ),
      ),
  ],
  onChanged: onChanged,
);

void _showPostPopToast(
  ScaffoldMessengerState? messenger,
  String message,
  double viewInsetsBottom,
) {
  if (messenger == null) return;
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text(
          message,
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
        behavior: SnackBarBehavior.floating,
        margin: EdgeInsets.fromLTRB(16, 0, 16, viewInsetsBottom > 0 ? 16 : 84),
        duration: const Duration(seconds: 3),
      ),
    );
}
