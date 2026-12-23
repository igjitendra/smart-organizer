part of 'store_controller.dart';

/// Material item and size-variant CRUD mutations for [StoreController].
extension StoreControllerItems on StoreController {
  /// Creates a new [MaterialItem] paired with its initial [SizeVariant] and opening movement.
  Future<SavedItemWithVariant> saveNewItemWithVariant({
    required String storeId,
    required String name,
    String skuOrCode = '',
    String categoryId = 'general',
    String brandOrGrade = '',
    String description = '',
    List<String> tags = const <String>[],
    List<String> itemPhotoPaths = const <String>[],
    String binId = '',
    required String variantLabel,
    double? length,
    double? width,
    double? thickness,
    double? diameter,
    DimensionUnit dimensionUnit = DimensionUnit.inch,
    double initialQty = 0.0,
    StockUnit unit = StockUnit.pcs,
    String customUnitLabel = '',
    double minStockAlert = 0.0,
    double unitRate = 0.0,
    String barcodeOrQr = '',
    List<String> variantPhotoPaths = const <String>[],
    MaterialStage stage = MaterialStage.fullRaw,
    String drawingRef = '',
    String referenceNo = '',
    String note = '',
  }) async {
    final cleanName = name.trim();
    final cleanVariantLabel = variantLabel.trim();
    if (cleanName.isEmpty) {
      throw ArgumentError('Item name cannot be empty.');
    }
    if (cleanVariantLabel.isEmpty) {
      throw ArgumentError('Variant label cannot be empty.');
    }
    if (storeById(storeId) == null) {
      throw ArgumentError('Store not found: $storeId');
    }

    final cleanBinId = _validateBinInStore(binId, storeId);
    final now = DateTime.now();
    final nowMs = now.millisecondsSinceEpoch;

    final item = MaterialItem(
      itemId: StoreController._uuid.v4(),
      storeId: storeId,
      name: cleanName,
      skuOrCode: skuOrCode.trim(),
      categoryId: categoryId.trim().isEmpty ? 'general' : categoryId.trim(),
      brandOrGrade: brandOrGrade.trim(),
      description: description.trim(),
      tags: List<String>.unmodifiable(
        tags.map((t) => t.trim()).where((t) => t.isNotEmpty),
      ),
      photoPaths: List<String>.unmodifiable(
        itemPhotoPaths.where((p) => p.trim().isNotEmpty),
      ),
      createdAtMs: nowMs,
      updatedAtMs: nowMs,
    );

    final openingResult = _prepareOpeningVariant(
      itemId: item.itemId,
      storeId: storeId,
      binId: cleanBinId,
      label: cleanVariantLabel,
      length: length,
      width: width,
      thickness: thickness,
      diameter: diameter,
      dimensionUnit: dimensionUnit,
      initialQty: initialQty,
      unit: unit,
      customUnitLabel: customUnitLabel,
      minStockAlert: minStockAlert,
      unitRate: unitRate,
      barcodeOrQr: barcodeOrQr,
      photoPaths: variantPhotoPaths,
      stage: stage,
      drawingRef: drawingRef,
      referenceNo: referenceNo,
      note: note,
      now: now,
    );

    await LocalStore.writeItem(item);
    await _persistOpeningVariant(openingResult);
    _items.add(item);
    _notify();

    return SavedItemWithVariant(
      item: item,
      variant: openingResult.variant,
      openingMovement: openingResult.openingMovement,
    );
  }

  /// Updates an existing [MaterialItem]'s metadata.
  Future<MaterialItem> saveItem(MaterialItem item) async {
    final cleanName = item.name.trim();
    if (cleanName.isEmpty) {
      throw ArgumentError('Item name cannot be empty.');
    }
    final updated = item.copyWith(
      name: cleanName,
      skuOrCode: item.skuOrCode.trim(),
      brandOrGrade: item.brandOrGrade.trim(),
      description: item.description.trim(),
      updatedAtMs: DateTime.now().millisecondsSinceEpoch,
    );
    await LocalStore.writeItem(updated);
    StoreController._upsertById(_items, updated, (i) => i.itemId);
    _notify();
    return updated;
  }

  /// Adds a new [SizeVariant] to an existing [MaterialItem], emitting an `opening` movement if `initialQty > 0`.
  Future<({SizeVariant variant, StockMovement? openingMovement})>
  addVariantToItem({
    required String itemId,
    String binId = '',
    required String label,
    double? length,
    double? width,
    double? thickness,
    double? diameter,
    DimensionUnit dimensionUnit = DimensionUnit.inch,
    double initialQty = 0.0,
    StockUnit unit = StockUnit.pcs,
    String customUnitLabel = '',
    double minStockAlert = 0.0,
    double unitRate = 0.0,
    String barcodeOrQr = '',
    List<String> photoPaths = const <String>[],
    MaterialStage stage = MaterialStage.fullRaw,
    String drawingRef = '',
    String referenceNo = '',
    String note = '',
  }) async {
    final item = itemById(itemId);
    if (item == null) {
      throw ArgumentError('Item not found: $itemId');
    }
    final cleanLabel = label.trim();
    if (cleanLabel.isEmpty) {
      throw ArgumentError('Variant label cannot be empty.');
    }
    final cleanBinId = _validateBinInStore(binId, item.storeId);

    final result = _prepareOpeningVariant(
      itemId: item.itemId,
      storeId: item.storeId,
      binId: cleanBinId,
      label: cleanLabel,
      length: length,
      width: width,
      thickness: thickness,
      diameter: diameter,
      dimensionUnit: dimensionUnit,
      initialQty: initialQty,
      unit: unit,
      customUnitLabel: customUnitLabel,
      minStockAlert: minStockAlert,
      unitRate: unitRate,
      barcodeOrQr: barcodeOrQr,
      photoPaths: photoPaths,
      stage: stage,
      drawingRef: drawingRef,
      referenceNo: referenceNo,
      note: note,
      now: DateTime.now(),
    );

    await _persistOpeningVariant(result);
    _notify();
    return result;
  }

  /// Updates non-quantity metadata of an existing [SizeVariant] without bypassing [StockMovement].
  Future<SizeVariant> updateVariantMetadata(SizeVariant variant) async {
    final existing = variantById(variant.variantId);
    if (existing == null) {
      throw ArgumentError('Variant not found: ${variant.variantId}');
    }
    final cleanLabel = variant.label.trim();
    if (cleanLabel.isEmpty) {
      throw ArgumentError('Variant label cannot be empty.');
    }
    final updated = variant.copyWith(
      label: cleanLabel,
      quantity: existing.quantity,
      updatedAtMs: DateTime.now().millisecondsSinceEpoch,
    );
    await LocalStore.writeVariant(updated);
    StoreController._upsertById(_variants, updated, (v) => v.variantId);
    _notify();
    return updated;
  }

  /// Cascade-deletes [itemId], its variants, its movements, and linked reorder items,
  /// appending tombstones to [GodownStore] while strictly preserving all [PartyEntry] history.
  Future<void> deleteItem(String itemId) async {
    final item = itemById(itemId);
    if (item == null) return;

    final variantIds = _variants
        .where((v) => v.itemId == itemId)
        .map((v) => v.variantId)
        .toList(growable: false);
    final movementIds = _movements
        .where((m) => m.itemId == itemId)
        .map((m) => m.movementId)
        .toList(growable: false);

    final List<String> deletedReorderIds;
    if (_khataController != null) {
      deletedReorderIds = await _khataController.deleteReorderItemsForItem(
        itemId: itemId,
        variantIds: variantIds,
      );
    } else {
      final variantSet = variantIds.toSet();
      final matched = LocalStore.readReorderItems()
          .where(
            (r) =>
                r.itemId == itemId ||
                (r.variantId != null && variantSet.contains(r.variantId)),
          )
          .map((r) => r.reorderId)
          .toList(growable: false);
      for (final reorderId in matched) {
        await LocalStore.deleteReorderItem(reorderId);
      }
      deletedReorderIds = matched;
    }

    await LocalStore.deleteItem(itemId);
    for (final vId in variantIds) {
      await LocalStore.deleteVariant(vId);
    }
    for (final mId in movementIds) {
      await LocalStore.deleteMovement(mId);
    }

    _items.removeWhere((i) => i.itemId == itemId);
    _variants.removeWhere((v) => v.itemId == itemId);
    _movements.removeWhere((m) => m.itemId == itemId);

    final store = storeById(item.storeId);
    if (store != null) {
      final updatedStore = store.copyWith(
        updatedAtMs: DateTime.now().millisecondsSinceEpoch,
        deletedItemIds: StoreController._mergeUnique(store.deletedItemIds, [
          itemId,
        ]),
        deletedVariantIds: StoreController._mergeUnique(
          store.deletedVariantIds,
          variantIds,
        ),
        deletedReorderIds: StoreController._mergeUnique(
          store.deletedReorderIds,
          deletedReorderIds,
        ),
      );
      await LocalStore.writeStore(updatedStore);
      StoreController._upsertById(_stores, updatedStore, (s) => s.storeId);
    }

    _schedulePhotoCleanup();
    _notify();
  }

  String _validateBinInStore(String rawBinId, String storeId) {
    final cleanBinId = rawBinId.trim();
    if (cleanBinId.isNotEmpty) {
      final bin = binById(cleanBinId);
      if (bin == null || bin.storeId != storeId) {
        throw ArgumentError('Bin $cleanBinId not found in store $storeId.');
      }
    }
    return cleanBinId;
  }

  ({SizeVariant variant, StockMovement? openingMovement})
  _prepareOpeningVariant({
    required String itemId,
    required String storeId,
    required String binId,
    required String label,
    required double? length,
    required double? width,
    required double? thickness,
    required double? diameter,
    required DimensionUnit dimensionUnit,
    required double initialQty,
    required StockUnit unit,
    required String customUnitLabel,
    required double minStockAlert,
    required double unitRate,
    required String barcodeOrQr,
    required List<String> photoPaths,
    required MaterialStage stage,
    required String drawingRef,
    required String referenceNo,
    required String note,
    required DateTime now,
  }) {
    final nowMs = now.millisecondsSinceEpoch;
    final draft = SizeVariant(
      variantId: StoreController._uuid.v4(),
      itemId: itemId,
      storeId: storeId,
      binId: binId,
      label: label,
      length: length,
      width: width,
      thickness: thickness,
      diameter: diameter,
      dimensionUnit: dimensionUnit,
      quantity: initialQty,
      unit: unit,
      customUnitLabel: customUnitLabel.trim(),
      minStockAlert: minStockAlert,
      unitRate: unitRate,
      barcodeOrQr: barcodeOrQr.trim(),
      photoPaths: List<String>.unmodifiable(
        photoPaths.where((p) => p.trim().isNotEmpty),
      ),
      stage: stage,
      drawingRef: drawingRef.trim(),
      createdAtMs: nowMs,
      updatedAtMs: nowMs,
    );

    return StockCalculator.createOpeningVariant(
      variant: draft,
      referenceNo: referenceNo.trim(),
      note: note.trim(),
      photoPaths: draft.photoPaths,
      dateKey: AppDateUtils.dayKey(now),
      nowMs: nowMs,
      idGen: StoreController._uuid.v4,
    );
  }

  Future<void> _persistOpeningVariant(
    ({SizeVariant variant, StockMovement? openingMovement}) result,
  ) async {
    await LocalStore.writeVariant(result.variant);
    if (result.openingMovement != null) {
      await LocalStore.writeMovement(result.openingMovement!);
    }
    _variants.add(result.variant);
    if (result.openingMovement != null) {
      _movements.add(result.openingMovement!);
    }
  }
}
