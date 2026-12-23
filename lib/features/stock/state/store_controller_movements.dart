part of 'store_controller.dart';

/// Atomic stock movement, transfer, return, and offcut operations for [StoreController].
extension StoreControllerMovements on StoreController {
  /// Atomically applies a [MovementInput], updates variant(s)/items/movements/khata, and persists all changes.
  Future<MovementOutcome> recordMovement(MovementInput input) async {
    final sourceItem = itemById(input.itemId);
    final sourceVariant = variantById(input.variantId);
    if (sourceItem == null ||
        sourceVariant == null ||
        sourceItem.storeId != input.storeId ||
        sourceVariant.storeId != input.storeId) {
      throw const MovementValidationException(
        'Item or variant does not exist in the specified store.',
      );
    }
    if (sourceVariant.itemId != sourceItem.itemId) {
      throw const MovementValidationException(
        'Variant does not belong to the selected item.',
      );
    }

    final rawTargetBinId = input.targetBinId;
    if ((input.type == MovementType.returnIn ||
            input.type == MovementType.transferOut) &&
        rawTargetBinId != null &&
        rawTargetBinId.isNotEmpty &&
        rawTargetBinId.trim().isEmpty) {
      throw MovementValidationException(
        input.type == MovementType.returnIn
            ? 'Return destination bin cannot be whitespace.'
            : 'Destination bin is required for transfer.',
      );
    }

    final trimmedTargetStoreId = input.targetStoreId?.trim();
    final trimmedTargetBinId = rawTargetBinId?.trim();
    final offcutDraft = input.type == MovementType.outIssue
        ? input.leftoverOffcut
        : null;
    final offcutTarget = offcutDraft == null
        ? null
        : _validateOffcutDraft(offcutDraft, input.storeId);

    final now = input.timestamp ?? DateTime.now();
    final nowMs = now.millisecondsSinceEpoch;
    final dateKey = AppDateUtils.dayKey(now);

    final MovementOutcome outcome;
    if (input.type == MovementType.returnIn && trimmedTargetBinId != null) {
      outcome = _applyReturnToTargetBin(
        sourceItem: sourceItem,
        sourceVariant: sourceVariant,
        input: input,
        targetBinId: trimmedTargetBinId,
        dateKey: dateKey,
        nowMs: nowMs,
      );
    } else {
      final target = _resolveTransferTarget(
        type: input.type,
        sourceStoreId: input.storeId,
        targetStoreId: trimmedTargetStoreId,
        targetBinId: trimmedTargetBinId,
      );
      outcome = StockCalculator.applyMovement(
        sourceItem: sourceItem,
        sourceVariant: sourceVariant,
        type: input.type,
        quantity: input.quantity,
        adjustmentTargetQty: input.adjustmentTargetQty,
        targetStoreId: trimmedTargetStoreId,
        targetBinId: trimmedTargetBinId,
        targetStoreItems: target.items,
        targetStoreVariants: target.variants,
        party: input.party,
        ratePerUnit: input.ratePerUnit,
        referenceNo: input.referenceNo.trim(),
        note: input.note.trim(),
        photoPaths: input.photoPaths,
        dateKey: dateKey,
        nowMs: nowMs,
        idGen: StoreController._uuid.v4,
      );
    }

    if (outcome.createdDestinationItem != null) {
      await LocalStore.writeItem(outcome.createdDestinationItem!);
      _items.add(outcome.createdDestinationItem!);
    }

    await LocalStore.writeVariant(outcome.updatedSourceVariant);
    StoreController._upsertById(
      _variants,
      outcome.updatedSourceVariant,
      (v) => v.variantId,
    );

    if (outcome.destinationVariant != null &&
        outcome.destinationVariant!.variantId !=
            outcome.updatedSourceVariant.variantId) {
      await LocalStore.writeVariant(outcome.destinationVariant!);
      StoreController._upsertById(
        _variants,
        outcome.destinationVariant!,
        (v) => v.variantId,
      );
    }

    for (final movement in outcome.movements) {
      await LocalStore.writeMovement(movement);
      _movements.add(movement);
    }

    if (input.party != null && outcome.linkedPartyEntry != null) {
      if (_khataController != null) {
        await _khataController.ingestLinkedMovement(
          outcome.movements.first,
          sourceItem,
          sourceVariant,
          linkedEntry: outcome.linkedPartyEntry,
        );
      } else {
        await LocalStore.writePartyEntry(outcome.linkedPartyEntry!);
      }
    }

    SizeVariant? createdOffcutVariant;
    if (offcutDraft != null && offcutTarget != null) {
      createdOffcutVariant = await _createAndPersistOffcut(
        sourceItem: sourceItem,
        sourceVariant: sourceVariant,
        offcut: offcutDraft,
        destStoreId: offcutTarget.storeId,
        destBinId: offcutTarget.binId,
        referenceNo: input.referenceNo.trim(),
        now: now,
      );
    }

    var queuedAutoReorder = false;
    final settings = _settingsController;
    final khata = _khataController;
    final updatedSource = outcome.updatedSourceVariant;
    if (settings != null &&
        khata != null &&
        settings.enableReorderChecklist &&
        settings.autoAddLowStockReorder &&
        updatedSource.isLowStock) {
      final alreadyQueued = khata
          .reorderItemsForStore(updatedSource.storeId, isDone: false)
          .any((r) => r.variantId == updatedSource.variantId);
      if (!alreadyQueued) {
        final deficit = (updatedSource.minStockAlert - updatedSource.quantity)
            .clamp(1.0, 1000000.0);
        await khata.saveReorderItem(
          storeId: updatedSource.storeId,
          itemId: sourceItem.itemId,
          variantId: updatedSource.variantId,
          title: sourceItem.name,
          sizeLabel: updatedSource.label,
          neededQty: deficit,
          unit: updatedSource.unitDisplayLabel,
          estimatedCost: deficit * updatedSource.unitRate,
          isAutoLowStock: true,
        );
        queuedAutoReorder = true;
      }
    }

    final finalOutcome = outcome.copyWith(
      queuedAutoReorder: queuedAutoReorder,
      createdOffcutVariant: createdOffcutVariant,
    );
    _notify();
    return finalOutcome;
  }

  ({List<MaterialItem> items, List<SizeVariant> variants})
  _resolveTransferTarget({
    required MovementType type,
    required String sourceStoreId,
    required String? targetStoreId,
    required String? targetBinId,
  }) {
    if (type != MovementType.transferOut) {
      return const (items: <MaterialItem>[], variants: <SizeVariant>[]);
    }
    final destStoreId = targetStoreId == null || targetStoreId.isEmpty
        ? sourceStoreId
        : targetStoreId;
    if (storeById(destStoreId) == null) {
      throw MovementValidationException(
        'Destination store $destStoreId not found.',
      );
    }
    if (targetBinId != null && targetBinId.isNotEmpty) {
      final destBin = binById(targetBinId);
      if (destBin == null || destBin.storeId != destStoreId) {
        throw MovementValidationException(
          'Destination bin $targetBinId not found in destination store.',
        );
      }
    }
    return (
      items: _items
          .where((i) => i.storeId == destStoreId)
          .toList(growable: false),
      variants: _variants
          .where((v) => v.storeId == destStoreId)
          .toList(growable: false),
    );
  }

  ({String storeId, String binId}) _validateOffcutDraft(
    OffcutDraft offcut,
    String sourceStoreId,
  ) {
    if (!offcut.quantity.isFinite || offcut.quantity <= 0) {
      throw const MovementValidationException(
        'Offcut quantity must be greater than zero.',
      );
    }
    if (offcut.destinationBinId.isNotEmpty &&
        offcut.destinationBinId.trim().isEmpty) {
      throw const MovementValidationException(
        'Offcut destination bin cannot be whitespace.',
      );
    }
    final destStoreId = offcut.destinationStoreId.trim().isEmpty
        ? sourceStoreId
        : offcut.destinationStoreId.trim();
    if (storeById(destStoreId) == null) {
      throw MovementValidationException(
        'Offcut destination store $destStoreId not found.',
      );
    }
    final destBinId = offcut.destinationBinId.trim();
    if (destBinId.isNotEmpty) {
      final bin = binById(destBinId);
      if (bin == null || bin.storeId != destStoreId) {
        throw MovementValidationException(
          'Offcut destination bin $destBinId not found in store $destStoreId.',
        );
      }
    }
    return (storeId: destStoreId, binId: destBinId);
  }

  Future<SizeVariant> _createAndPersistOffcut({
    required MaterialItem sourceItem,
    required SizeVariant sourceVariant,
    required OffcutDraft offcut,
    required String destStoreId,
    required String destBinId,
    required String referenceNo,
    required DateTime now,
  }) async {
    final nowMs = now.millisecondsSinceEpoch;
    final String destItemId;
    if (destStoreId == sourceItem.storeId) {
      destItemId = sourceItem.itemId;
    } else {
      final matched = _findMatchingItemInStore(sourceItem, destStoreId);
      if (matched != null) {
        destItemId = matched.itemId;
      } else {
        final cloned = sourceItem.copyWith(
          itemId: StoreController._uuid.v4(),
          storeId: destStoreId,
          createdAtMs: nowMs,
          updatedAtMs: nowMs,
        );
        await LocalStore.writeItem(cloned);
        _items.add(cloned);
        destItemId = cloned.itemId;
      }
    }

    final formattedDims = AppFormatters.formatDimensions(
      length: offcut.length,
      width: offcut.width,
      thickness: offcut.thickness,
      dimUnit: offcut.dimensionUnit.name,
    );
    final rawLabel = offcut.label.trim();
    final offcutLabel = rawLabel.isNotEmpty
        ? rawLabel
        : (formattedDims.isNotEmpty
              ? '$formattedDims Offcut'
              : '${sourceVariant.label} Offcut');
    final drawingRef = referenceNo.isNotEmpty
        ? referenceNo
        : sourceVariant.drawingRef;

    final draft = SizeVariant(
      variantId: StoreController._uuid.v4(),
      itemId: destItemId,
      storeId: destStoreId,
      binId: destBinId,
      label: offcutLabel,
      length: offcut.length,
      width: offcut.width,
      thickness: offcut.thickness,
      dimensionUnit: offcut.dimensionUnit,
      quantity: offcut.quantity,
      unit: offcut.unit,
      customUnitLabel: offcut.customUnitLabel.trim(),
      photoPaths: List<String>.unmodifiable(
        offcut.photoPaths.where((p) => p.trim().isNotEmpty),
      ),
      stage: MaterialStage.offcut,
      drawingRef: drawingRef,
      sourceVariantId: sourceVariant.variantId,
      createdAtMs: nowMs,
      updatedAtMs: nowMs,
    );
    final opening = StockCalculator.createOpeningVariant(
      variant: draft,
      referenceNo: referenceNo,
      note: offcut.note.trim(),
      photoPaths: draft.photoPaths,
      dateKey: AppDateUtils.dayKey(now),
      nowMs: nowMs,
      idGen: StoreController._uuid.v4,
    );
    await _persistOpeningVariant(opening);
    return opening.variant;
  }

  MaterialItem? _findMatchingItemInStore(
    MaterialItem sourceItem,
    String targetStoreId,
  ) {
    final trimmedSku = sourceItem.skuOrCode.trim().toLowerCase();
    if (trimmedSku.isNotEmpty) {
      for (final candidate in _items) {
        if (candidate.storeId == targetStoreId &&
            candidate.skuOrCode.trim().toLowerCase() == trimmedSku) {
          return candidate;
        }
      }
      return null;
    }
    final normName = sourceItem.name.trim().toLowerCase().replaceAll(
      RegExp(r'\s+'),
      ' ',
    );
    final normBrand = sourceItem.brandOrGrade.trim().toLowerCase().replaceAll(
      RegExp(r'\s+'),
      ' ',
    );
    for (final candidate in _items) {
      if (candidate.storeId == targetStoreId &&
          candidate.name.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ') ==
              normName &&
          candidate.brandOrGrade.trim().toLowerCase().replaceAll(
                RegExp(r'\s+'),
                ' ',
              ) ==
              normBrand) {
        return candidate;
      }
    }
    return null;
  }

  MovementOutcome _applyReturnToTargetBin({
    required MaterialItem sourceItem,
    required SizeVariant sourceVariant,
    required MovementInput input,
    required String targetBinId,
    required String dateKey,
    required int nowMs,
  }) {
    final destBinId = targetBinId;
    if (destBinId.isNotEmpty) {
      final destBin = binById(destBinId);
      if (destBin == null || destBin.storeId != input.storeId) {
        throw MovementValidationException(
          'Return bin $destBinId not found in store ${input.storeId}.',
        );
      }
    }

    if (destBinId == sourceVariant.binId) {
      return StockCalculator.applyMovement(
        sourceItem: sourceItem,
        sourceVariant: sourceVariant,
        type: MovementType.returnIn,
        quantity: input.quantity,
        party: input.party,
        ratePerUnit: input.ratePerUnit,
        referenceNo: input.referenceNo.trim(),
        note: input.note.trim(),
        photoPaths: input.photoPaths,
        dateKey: dateKey,
        nowMs: nowMs,
        idGen: StoreController._uuid.v4,
      );
    }

    final existingDest = _findMatchingVariant(
      storeId: input.storeId,
      itemId: sourceItem.itemId,
      binId: destBinId,
      specSignature: sourceVariant.specSignature,
      excludeVariantId: sourceVariant.variantId,
    );
    final destTarget =
        existingDest ??
        SizeVariant(
          variantId: StoreController._uuid.v4(),
          itemId: sourceItem.itemId,
          storeId: input.storeId,
          binId: destBinId,
          label: sourceVariant.label,
          length: sourceVariant.length,
          width: sourceVariant.width,
          thickness: sourceVariant.thickness,
          diameter: sourceVariant.diameter,
          dimensionUnit: sourceVariant.dimensionUnit,
          quantity: 0.0,
          unit: sourceVariant.unit,
          customUnitLabel: sourceVariant.customUnitLabel,
          minStockAlert: 0.0,
          unitRate: sourceVariant.unitRate,
          barcodeOrQr: sourceVariant.barcodeOrQr,
          photoPaths: List<String>.unmodifiable(sourceVariant.photoPaths),
          stage: sourceVariant.stage,
          drawingRef: sourceVariant.drawingRef,
          sourceVariantId: sourceVariant.sourceVariantId,
          createdAtMs: nowMs,
          updatedAtMs: nowMs,
        );

    final rawOutcome = StockCalculator.applyMovement(
      sourceItem: sourceItem,
      sourceVariant: destTarget,
      type: MovementType.returnIn,
      quantity: input.quantity,
      party: input.party,
      ratePerUnit: input.ratePerUnit,
      referenceNo: input.referenceNo.trim(),
      note: input.note.trim(),
      photoPaths: input.photoPaths,
      dateKey: dateKey,
      nowMs: nowMs,
      idGen: StoreController._uuid.v4,
    );

    // Keep linked PartyEntry anchored to the originally issued sourceVariant.variantId
    // so PartyKhataCalculator reduces the pending quantity on that material row.
    final patchedEntry = rawOutcome.linkedPartyEntry?.copyWith(
      variantId: sourceVariant.variantId,
    );

    return MovementOutcome(
      updatedSourceVariant: rawOutcome.updatedSourceVariant,
      destinationVariant: rawOutcome.destinationVariant,
      createdDestinationItem: rawOutcome.createdDestinationItem,
      movements: rawOutcome.movements,
      linkedPartyEntry: patchedEntry,
    );
  }
}
