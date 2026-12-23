import '../../features/khata_reorder/data/party_entry.dart';
import '../../features/khata_reorder/data/party_profile.dart';
import '../../features/stock/data/material_item.dart';
import '../../features/stock/data/size_variant.dart';
import '../../features/stock/data/stock_movement.dart';

/// Exception thrown when a stock movement violates inventory or validation rules.
class MovementValidationException implements Exception {
  final String message;

  /// Creates a [MovementValidationException] with a descriptive [message].
  const MovementValidationException(this.message);

  @override
  String toString() => 'MovementValidationException: $message';
}

/// Atomic result of applying a stock movement via [StockCalculator].
class MovementOutcome {
  final SizeVariant updatedSourceVariant;
  final SizeVariant? destinationVariant;
  final MaterialItem? createdDestinationItem;
  final List<StockMovement> movements;
  final PartyEntry? linkedPartyEntry;
  final bool queuedAutoReorder;
  final SizeVariant? createdOffcutVariant;

  /// Creates a [MovementOutcome] holding updated variants, movements, and optional party entry.
  const MovementOutcome({
    required this.updatedSourceVariant,
    this.destinationVariant,
    this.createdDestinationItem,
    required this.movements,
    this.linkedPartyEntry,
    this.queuedAutoReorder = false,
    this.createdOffcutVariant,
  });

  /// Returns a copy of this outcome with the given fields replaced.
  MovementOutcome copyWith({
    SizeVariant? updatedSourceVariant,
    SizeVariant? destinationVariant,
    MaterialItem? createdDestinationItem,
    List<StockMovement>? movements,
    PartyEntry? linkedPartyEntry,
    bool? queuedAutoReorder,
    SizeVariant? createdOffcutVariant,
  }) {
    return MovementOutcome(
      updatedSourceVariant: updatedSourceVariant ?? this.updatedSourceVariant,
      destinationVariant: destinationVariant ?? this.destinationVariant,
      createdDestinationItem:
          createdDestinationItem ?? this.createdDestinationItem,
      movements: movements ?? this.movements,
      linkedPartyEntry: linkedPartyEntry ?? this.linkedPartyEntry,
      queuedAutoReorder: queuedAutoReorder ?? this.queuedAutoReorder,
      createdOffcutVariant: createdOffcutVariant ?? this.createdOffcutVariant,
    );
  }
}

/// Pure-Dart domain calculator for stock openings, issues, returns, transfers, and adjustments.
abstract final class StockCalculator {
  static const double _qtyEpsilon = 1e-9;

  /// Prepares a new [SizeVariant] and emits an `opening` [StockMovement] when `quantity > 0`.
  ///
  /// Throws [MovementValidationException] if `variant.quantity` is negative or non-finite.
  static ({SizeVariant variant, StockMovement? openingMovement})
  createOpeningVariant({
    required SizeVariant variant,
    String referenceNo = '',
    String note = '',
    List<String> photoPaths = const <String>[],
    required String dateKey,
    required int nowMs,
    required String Function() idGen,
  }) {
    if (!variant.quantity.isFinite || variant.quantity < 0) {
      throw const MovementValidationException(
        'Opening quantity cannot be negative.',
      );
    }

    final prepared = variant.copyWith(
      createdAtMs: variant.createdAtMs == 0 ? nowMs : variant.createdAtMs,
      updatedAtMs: nowMs,
    );

    if (prepared.quantity <= _qtyEpsilon) {
      return (variant: prepared.copyWith(quantity: 0.0), openingMovement: null);
    }

    final opening = StockMovement(
      movementId: idGen(),
      storeId: prepared.storeId,
      itemId: prepared.itemId,
      variantId: prepared.variantId,
      type: MovementType.opening,
      quantity: prepared.quantity,
      signedDelta: prepared.quantity,
      balanceBefore: 0.0,
      balanceAfter: prepared.quantity,
      toBinId: prepared.binId,
      referenceNo: referenceNo,
      ratePerUnit: prepared.unitRate,
      totalAmount: prepared.quantity * prepared.unitRate,
      note: note,
      photoPaths: List<String>.unmodifiable(photoPaths),
      dateKey: dateKey,
      createdAtMs: nowMs,
      updatedAtMs: nowMs,
    );

    return (variant: prepared, openingMovement: opening);
  }

  /// Applies [type] against [sourceVariant] and returns an atomic [MovementOutcome].
  ///
  /// Validates positive quantities, prevents negative stock on `outIssue`/`transferOut`,
  /// handles same-store whole moves vs partial/merged splits, cross-godown item matching
  /// or cloning, `adjustment` target counts, and linked [PartyEntry] generation.
  static MovementOutcome applyMovement({
    required MaterialItem sourceItem,
    required SizeVariant sourceVariant,
    required MovementType type,
    required double quantity,
    double? adjustmentTargetQty,
    String? targetStoreId,
    String? targetBinId,
    List<MaterialItem> targetStoreItems = const <MaterialItem>[],
    List<SizeVariant> targetStoreVariants = const <SizeVariant>[],
    PartyProfile? party,
    double ratePerUnit = 0,
    String referenceNo = '',
    String note = '',
    List<String> photoPaths = const <String>[],
    required String dateKey,
    required int nowMs,
    required String Function() idGen,
  }) {
    if (!ratePerUnit.isFinite || ratePerUnit < 0) {
      throw const MovementValidationException(
        'Rate per unit cannot be negative.',
      );
    }

    switch (type) {
      case MovementType.opening:
        throw const MovementValidationException(
          'Opening stock must be created via createOpeningVariant.',
        );
      case MovementType.transferIn:
        throw const MovementValidationException(
          'Transfer IN movements are generated via transferOut.',
        );
      case MovementType.adjustment:
        return _applyAdjustment(
          sourceItem: sourceItem,
          sourceVariant: sourceVariant,
          adjustmentTargetQty: adjustmentTargetQty,
          ratePerUnit: ratePerUnit,
          referenceNo: referenceNo,
          note: note,
          photoPaths: photoPaths,
          dateKey: dateKey,
          nowMs: nowMs,
          idGen: idGen,
        );
      case MovementType.inPurchase:
      case MovementType.returnIn:
      case MovementType.outIssue:
      case MovementType.transferOut:
        if (!quantity.isFinite || quantity <= 0) {
          throw const MovementValidationException(
            'Movement quantity must be greater than zero.',
          );
        }
    }

    if (type == MovementType.transferOut) {
      return _applyTransfer(
        sourceItem: sourceItem,
        sourceVariant: sourceVariant,
        quantity: quantity,
        targetStoreId: targetStoreId,
        targetBinId: targetBinId,
        targetStoreItems: targetStoreItems,
        targetStoreVariants: targetStoreVariants,
        ratePerUnit: ratePerUnit,
        referenceNo: referenceNo,
        note: note,
        photoPaths: photoPaths,
        dateKey: dateKey,
        nowMs: nowMs,
        idGen: idGen,
      );
    }

    final isOutgoing = type == MovementType.outIssue;
    if (isOutgoing && quantity > sourceVariant.quantity + _qtyEpsilon) {
      throw MovementValidationException(
        'Insufficient stock: available ${sourceVariant.quantity}, requested $quantity.',
      );
    }

    final balanceBefore = sourceVariant.quantity;
    final rawAfter = isOutgoing
        ? balanceBefore - quantity
        : balanceBefore + quantity;
    final balanceAfter = rawAfter < _qtyEpsilon ? 0.0 : rawAfter;
    final signedDelta = isOutgoing ? -quantity : quantity;

    final updatedSource = sourceVariant.copyWith(
      quantity: balanceAfter,
      updatedAtMs: nowMs,
    );

    final movement = StockMovement(
      movementId: idGen(),
      storeId: sourceVariant.storeId,
      itemId: sourceItem.itemId,
      variantId: sourceVariant.variantId,
      type: type,
      quantity: quantity,
      signedDelta: signedDelta,
      balanceBefore: balanceBefore,
      balanceAfter: balanceAfter,
      fromBinId: isOutgoing ? sourceVariant.binId : '',
      toBinId: isOutgoing ? '' : sourceVariant.binId,
      partyId: party?.partyId,
      partyNameSnapshot: party?.name ?? '',
      referenceNo: referenceNo,
      ratePerUnit: ratePerUnit,
      totalAmount: quantity * ratePerUnit,
      note: note,
      photoPaths: List<String>.unmodifiable(photoPaths),
      dateKey: dateKey,
      createdAtMs: nowMs,
      updatedAtMs: nowMs,
    );

    final linkedEntry = party == null
        ? null
        : _buildLinkedPartyEntry(
            type: type,
            party: party,
            sourceItem: sourceItem,
            sourceVariant: sourceVariant,
            movementId: movement.movementId,
            quantity: quantity,
            amount: quantity * ratePerUnit,
            dateKey: dateKey,
            note: note,
            nowMs: nowMs,
            idGen: idGen,
          );

    return MovementOutcome(
      updatedSourceVariant: updatedSource,
      movements: List<StockMovement>.unmodifiable(<StockMovement>[movement]),
      linkedPartyEntry: linkedEntry,
    );
  }

  static MovementOutcome _applyAdjustment({
    required MaterialItem sourceItem,
    required SizeVariant sourceVariant,
    required double? adjustmentTargetQty,
    required double ratePerUnit,
    required String referenceNo,
    required String note,
    required List<String> photoPaths,
    required String dateKey,
    required int nowMs,
    required String Function() idGen,
  }) {
    if (adjustmentTargetQty == null) {
      throw const MovementValidationException(
        'Target quantity is required for stock adjustment.',
      );
    }
    if (!adjustmentTargetQty.isFinite || adjustmentTargetQty < 0) {
      throw const MovementValidationException(
        'Adjusted quantity cannot be negative.',
      );
    }

    final balanceBefore = sourceVariant.quantity;
    final balanceAfter = adjustmentTargetQty < _qtyEpsilon
        ? 0.0
        : adjustmentTargetQty;
    final signedDelta = balanceAfter - balanceBefore;
    final normalizedDelta = signedDelta.abs() < _qtyEpsilon ? 0.0 : signedDelta;

    final updatedSource = sourceVariant.copyWith(
      quantity: balanceAfter,
      updatedAtMs: nowMs,
    );

    final movement = StockMovement(
      movementId: idGen(),
      storeId: sourceVariant.storeId,
      itemId: sourceItem.itemId,
      variantId: sourceVariant.variantId,
      type: MovementType.adjustment,
      quantity: normalizedDelta.abs(),
      signedDelta: normalizedDelta,
      balanceBefore: balanceBefore,
      balanceAfter: balanceAfter,
      fromBinId: sourceVariant.binId,
      toBinId: sourceVariant.binId,
      referenceNo: referenceNo,
      ratePerUnit: ratePerUnit,
      totalAmount: normalizedDelta.abs() * ratePerUnit,
      note: note,
      photoPaths: List<String>.unmodifiable(photoPaths),
      dateKey: dateKey,
      createdAtMs: nowMs,
      updatedAtMs: nowMs,
    );

    return MovementOutcome(
      updatedSourceVariant: updatedSource,
      movements: List<StockMovement>.unmodifiable(<StockMovement>[movement]),
    );
  }

  static MovementOutcome _applyTransfer({
    required MaterialItem sourceItem,
    required SizeVariant sourceVariant,
    required double quantity,
    required String? targetStoreId,
    required String? targetBinId,
    required List<MaterialItem> targetStoreItems,
    required List<SizeVariant> targetStoreVariants,
    required double ratePerUnit,
    required String referenceNo,
    required String note,
    required List<String> photoPaths,
    required String dateKey,
    required int nowMs,
    required String Function() idGen,
  }) {
    if (quantity > sourceVariant.quantity + _qtyEpsilon) {
      throw MovementValidationException(
        'Insufficient stock for transfer: available ${sourceVariant.quantity}, requested $quantity.',
      );
    }
    // Spec Section 6: '' is the explicit valid "Unassigned" bin sentinel; reject null or whitespace-only.
    if (targetBinId == null ||
        (targetBinId.isNotEmpty && targetBinId.trim().isEmpty)) {
      throw const MovementValidationException(
        'Destination bin is required for transfer.',
      );
    }

    final destStoreId = (targetStoreId == null || targetStoreId.trim().isEmpty)
        ? sourceVariant.storeId
        : targetStoreId.trim();
    final destBinId = targetBinId.trim();
    final isSameStore = destStoreId == sourceVariant.storeId;

    if (isSameStore && destBinId == sourceVariant.binId) {
      throw const MovementValidationException(
        'Source and destination bin cannot be the same.',
      );
    }

    final transferGroupId = idGen();
    final frozenPhotos = List<String>.unmodifiable(photoPaths);

    if (isSameStore) {
      final existingMatch = _findMatchingVariant(
        variants: targetStoreVariants,
        storeId: destStoreId,
        itemId: sourceItem.itemId,
        binId: destBinId,
        specSignature: sourceVariant.specSignature,
        excludeVariantId: sourceVariant.variantId,
      );
      final isWholeMove =
          (sourceVariant.quantity - quantity).abs() <= _qtyEpsilon;

      if (isWholeMove && existingMatch == null) {
        final movedVariant = sourceVariant.copyWith(
          binId: destBinId,
          updatedAtMs: nowMs,
        );
        final outMovement = StockMovement(
          movementId: idGen(),
          storeId: sourceVariant.storeId,
          itemId: sourceItem.itemId,
          variantId: sourceVariant.variantId,
          type: MovementType.transferOut,
          quantity: quantity,
          signedDelta: -quantity,
          balanceBefore: sourceVariant.quantity,
          balanceAfter: 0.0,
          fromBinId: sourceVariant.binId,
          toBinId: destBinId,
          toVariantId: movedVariant.variantId,
          transferGroupId: transferGroupId,
          referenceNo: referenceNo,
          ratePerUnit: ratePerUnit,
          totalAmount: quantity * ratePerUnit,
          note: note,
          photoPaths: frozenPhotos,
          dateKey: dateKey,
          createdAtMs: nowMs,
          updatedAtMs: nowMs,
        );
        final inMovement = StockMovement(
          movementId: idGen(),
          storeId: destStoreId,
          itemId: sourceItem.itemId,
          variantId: movedVariant.variantId,
          type: MovementType.transferIn,
          quantity: quantity,
          signedDelta: quantity,
          balanceBefore: 0.0,
          balanceAfter: movedVariant.quantity,
          fromBinId: sourceVariant.binId,
          toBinId: destBinId,
          transferGroupId: transferGroupId,
          referenceNo: referenceNo,
          ratePerUnit: ratePerUnit,
          totalAmount: quantity * ratePerUnit,
          note: note,
          photoPaths: frozenPhotos,
          dateKey: dateKey,
          createdAtMs: nowMs,
          updatedAtMs: nowMs,
        );
        return MovementOutcome(
          updatedSourceVariant: movedVariant,
          destinationVariant: movedVariant,
          movements: List<StockMovement>.unmodifiable(<StockMovement>[
            outMovement,
            inMovement,
          ]),
        );
      }

      return _splitOrMergeTransfer(
        sourceItem: sourceItem,
        sourceVariant: sourceVariant,
        destItem: sourceItem,
        createdDestItem: null,
        existingDestVariant: existingMatch,
        destStoreId: destStoreId,
        destBinId: destBinId,
        isCrossStore: false,
        quantity: quantity,
        transferGroupId: transferGroupId,
        ratePerUnit: ratePerUnit,
        referenceNo: referenceNo,
        note: note,
        photoPaths: frozenPhotos,
        dateKey: dateKey,
        nowMs: nowMs,
        idGen: idGen,
      );
    }

    // Cross-godown transfer: match existing item or clone into destination store.
    final matchedDestItem = _findMatchingDestinationItem(
      sourceItem: sourceItem,
      targetStoreId: destStoreId,
      targetStoreItems: targetStoreItems,
    );
    final createdDestItem = matchedDestItem == null
        ? sourceItem.copyWith(
            itemId: idGen(),
            storeId: destStoreId,
            createdAtMs: nowMs,
            updatedAtMs: nowMs,
          )
        : null;
    final destItem = matchedDestItem ?? createdDestItem!;

    final existingDestVar = matchedDestItem == null
        ? null
        : _findMatchingVariant(
            variants: targetStoreVariants,
            storeId: destStoreId,
            itemId: destItem.itemId,
            binId: destBinId,
            specSignature: sourceVariant.specSignature,
          );

    return _splitOrMergeTransfer(
      sourceItem: sourceItem,
      sourceVariant: sourceVariant,
      destItem: destItem,
      createdDestItem: createdDestItem,
      existingDestVariant: existingDestVar,
      destStoreId: destStoreId,
      destBinId: destBinId,
      isCrossStore: true,
      quantity: quantity,
      transferGroupId: transferGroupId,
      ratePerUnit: ratePerUnit,
      referenceNo: referenceNo,
      note: note,
      photoPaths: frozenPhotos,
      dateKey: dateKey,
      nowMs: nowMs,
      idGen: idGen,
    );
  }

  static MovementOutcome _splitOrMergeTransfer({
    required MaterialItem sourceItem,
    required SizeVariant sourceVariant,
    required MaterialItem destItem,
    required MaterialItem? createdDestItem,
    required SizeVariant? existingDestVariant,
    required String destStoreId,
    required String destBinId,
    required bool isCrossStore,
    required double quantity,
    required String transferGroupId,
    required double ratePerUnit,
    required String referenceNo,
    required String note,
    required List<String> photoPaths,
    required String dateKey,
    required int nowMs,
    required String Function() idGen,
  }) {
    final rawRemaining = sourceVariant.quantity - quantity;
    final remaining = rawRemaining < _qtyEpsilon ? 0.0 : rawRemaining;
    final updatedSource = sourceVariant.copyWith(
      quantity: remaining,
      updatedAtMs: nowMs,
    );

    final double destBefore;
    final SizeVariant destVariant;
    if (existingDestVariant != null) {
      destBefore = existingDestVariant.quantity;
      destVariant = existingDestVariant.copyWith(
        quantity: destBefore + quantity,
        updatedAtMs: nowMs,
      );
    } else {
      destBefore = 0.0;
      destVariant = SizeVariant(
        variantId: idGen(),
        itemId: destItem.itemId,
        storeId: destStoreId,
        binId: destBinId,
        label: sourceVariant.label,
        length: sourceVariant.length,
        width: sourceVariant.width,
        thickness: sourceVariant.thickness,
        diameter: sourceVariant.diameter,
        dimensionUnit: sourceVariant.dimensionUnit,
        quantity: quantity,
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
    }

    final outMovement = StockMovement(
      movementId: idGen(),
      storeId: sourceVariant.storeId,
      itemId: sourceItem.itemId,
      variantId: sourceVariant.variantId,
      type: MovementType.transferOut,
      quantity: quantity,
      signedDelta: -quantity,
      balanceBefore: sourceVariant.quantity,
      balanceAfter: remaining,
      fromBinId: sourceVariant.binId,
      toBinId: destBinId,
      toStoreId: isCrossStore ? destStoreId : null,
      toVariantId: destVariant.variantId,
      transferGroupId: transferGroupId,
      referenceNo: referenceNo,
      ratePerUnit: ratePerUnit,
      totalAmount: quantity * ratePerUnit,
      note: note,
      photoPaths: photoPaths,
      dateKey: dateKey,
      createdAtMs: nowMs,
      updatedAtMs: nowMs,
    );

    final inMovement = StockMovement(
      movementId: idGen(),
      storeId: destStoreId,
      itemId: destItem.itemId,
      variantId: destVariant.variantId,
      type: MovementType.transferIn,
      quantity: quantity,
      signedDelta: quantity,
      balanceBefore: destBefore,
      balanceAfter: destVariant.quantity,
      fromBinId: sourceVariant.binId,
      toBinId: destBinId,
      transferGroupId: transferGroupId,
      referenceNo: referenceNo,
      ratePerUnit: ratePerUnit,
      totalAmount: quantity * ratePerUnit,
      note: note,
      photoPaths: photoPaths,
      dateKey: dateKey,
      createdAtMs: nowMs,
      updatedAtMs: nowMs,
    );

    return MovementOutcome(
      updatedSourceVariant: updatedSource,
      destinationVariant: destVariant,
      createdDestinationItem: createdDestItem,
      movements: List<StockMovement>.unmodifiable(<StockMovement>[
        outMovement,
        inMovement,
      ]),
    );
  }

  static SizeVariant? _findMatchingVariant({
    required List<SizeVariant> variants,
    required String storeId,
    required String itemId,
    required String binId,
    required String specSignature,
    String? excludeVariantId,
  }) {
    for (final v in variants) {
      if (excludeVariantId != null && v.variantId == excludeVariantId) {
        continue;
      }
      if (v.storeId == storeId &&
          v.itemId == itemId &&
          v.binId == binId &&
          v.specSignature == specSignature) {
        return v;
      }
    }
    return null;
  }

  static MaterialItem? _findMatchingDestinationItem({
    required MaterialItem sourceItem,
    required String targetStoreId,
    required List<MaterialItem> targetStoreItems,
  }) {
    final trimmedSku = sourceItem.skuOrCode.trim().toLowerCase();
    if (trimmedSku.isNotEmpty) {
      for (final candidate in targetStoreItems) {
        if (candidate.storeId == targetStoreId &&
            candidate.skuOrCode.trim().toLowerCase() == trimmedSku) {
          return candidate;
        }
      }
      return null;
    }

    final normName = _normalizeText(sourceItem.name);
    final normBrand = _normalizeText(sourceItem.brandOrGrade);
    for (final candidate in targetStoreItems) {
      if (candidate.storeId == targetStoreId &&
          _normalizeText(candidate.name) == normName &&
          _normalizeText(candidate.brandOrGrade) == normBrand) {
        return candidate;
      }
    }
    return null;
  }

  static String _normalizeText(String value) =>
      value.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');

  static PartyEntry _buildLinkedPartyEntry({
    required MovementType type,
    required PartyProfile party,
    required MaterialItem sourceItem,
    required SizeVariant sourceVariant,
    required String movementId,
    required double quantity,
    required double amount,
    required String dateKey,
    required String note,
    required int nowMs,
    required String Function() idGen,
  }) {
    final entryType = switch (type) {
      MovementType.outIssue => PartyEntryType.materialIssued,
      MovementType.returnIn => PartyEntryType.materialReturned,
      MovementType.inPurchase => PartyEntryType.purchaseIn,
      _ => PartyEntryType.materialIssued,
    };

    return PartyEntry(
      entryId: idGen(),
      storeId: sourceVariant.storeId,
      partyId: party.partyId,
      movementId: movementId,
      itemId: sourceItem.itemId,
      variantId: sourceVariant.variantId,
      entryType: entryType,
      itemSummary: sourceItem.name,
      sizeLabelSnapshot: sourceVariant.label,
      quantity: quantity,
      unit: sourceVariant.unitDisplayLabel,
      amount: amount,
      dateKey: dateKey,
      note: note,
      createdAtMs: nowMs,
      updatedAtMs: nowMs,
    );
  }
}
