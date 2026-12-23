part of 'add_edit_item_sheet.dart';

class _AddItemStoreBadge extends StatelessWidget {
  const _AddItemStoreBadge({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final scheme = context.colors;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: context.tokens.cardBorder),
      ),
      child: Row(
        children: <Widget>[
          Icon(LucideIcons.warehouse, size: 16, color: scheme.primary),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              label,
              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }
}

class _AddItemPhotosStrip extends StatelessWidget {
  const _AddItemPhotosStrip({
    required this.strings,
    required this.title,
    required this.photos,
    required this.busy,
    required this.onCapture,
    required this.onRemove,
  });

  final AppStrings strings;
  final String title;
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
            height: 68,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: photos.length,
              separatorBuilder: (_, _) => const SizedBox(width: 8),
              itemBuilder: (ctx, idx) => GestureDetector(
                onTap: () => Navigator.of(ctx).push(
                  MaterialPageRoute<void>(
                    builder: (_) => PhotoViewerPage(
                      filePath: photos[idx],
                      title: title,
                      onDelete: () => onRemove(idx),
                    ),
                  ),
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: Image.file(
                    File(photos[idx]),
                    width: 68,
                    height: 68,
                    fit: BoxFit.cover,
                    errorBuilder: (_, _, _) => Container(
                      width: 68,
                      height: 68,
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

class _AddItemMoreSpecsSection extends StatelessWidget {
  const _AddItemMoreSpecsSection({
    required this.settings,
    required this.isEditing,
    required this.nameText,
    required this.skuCtrl,
    required this.brandCtrl,
    required this.descCtrl,
    required this.diaCtrl,
    required this.minCtrl,
    required this.rateCtrl,
    required this.barcodeCtrl,
    required this.photos,
    required this.busyPhoto,
    required this.onAddPhoto,
    required this.onRemovePhoto,
  });

  final SettingsController settings;
  final bool isEditing;
  final String nameText;
  final TextEditingController skuCtrl;
  final TextEditingController brandCtrl;
  final TextEditingController descCtrl;
  final TextEditingController diaCtrl;
  final TextEditingController minCtrl;
  final TextEditingController rateCtrl;
  final TextEditingController barcodeCtrl;
  final List<String> photos;
  final bool busyPhoto;
  final ValueChanged<ImageSource> onAddPhoto;
  final ValueChanged<int> onRemovePhoto;

  Widget _txt(
    TextEditingController c,
    String label, {
    bool num = false,
    int maxLines = 1,
  }) => TextField(
    controller: c,
    maxLines: maxLines,
    keyboardType: num
        ? const TextInputType.numberWithOptions(decimal: true)
        : null,
    decoration: InputDecoration(labelText: label, isDense: true),
  );

  @override
  Widget build(BuildContext context) {
    final s = settings.strings;
    return ExpressExpandableSection(
      title: s.moreSpecsLabel,
      icon: LucideIcons.slidersHorizontal,
      initiallyExpanded: false,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(child: _txt(skuCtrl, s.skuLabel)),
              const SizedBox(width: 10),
              Expanded(child: _txt(brandCtrl, s.brandGradeLabel)),
            ],
          ),
          const SizedBox(height: 10),
          _txt(descCtrl, s.itemNotesLabel, maxLines: 2),
          if (!isEditing) ...<Widget>[
            if (settings.enableSizeVariants) ...<Widget>[
              const SizedBox(height: 10),
              _txt(diaCtrl, s.diameterLabel, num: true),
            ],
            if (settings.enableReorderChecklist ||
                settings.enablePricingValuation) ...<Widget>[
              const SizedBox(height: 10),
              Row(
                children: <Widget>[
                  if (settings.enableReorderChecklist)
                    Expanded(child: _txt(minCtrl, s.minAlertLabel, num: true)),
                  if (settings.enableReorderChecklist &&
                      settings.enablePricingValuation)
                    const SizedBox(width: 10),
                  if (settings.enablePricingValuation)
                    Expanded(
                      child: _txt(
                        rateCtrl,
                        '${s.ratePerUnitLabel} (${settings.currencySymbol})',
                        num: true,
                      ),
                    ),
                ],
              ),
            ],
            if (settings.enableQrScanner) ...<Widget>[
              const SizedBox(height: 10),
              _txt(barcodeCtrl, s.barcodeOverrideLabel),
            ],
          ],
          if (settings.enablePhotoProofs) ...<Widget>[
            const SizedBox(height: 10),
            _AddItemPhotosStrip(
              strings: s,
              title: nameText,
              photos: photos,
              busy: busyPhoto,
              onCapture: onAddPhoto,
              onRemove: onRemovePhoto,
            ),
          ],
        ],
      ),
    );
  }
}
