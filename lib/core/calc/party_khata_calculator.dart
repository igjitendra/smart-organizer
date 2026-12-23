import '../../features/khata_reorder/data/party_entry.dart';
import '../../features/khata_reorder/data/party_profile.dart';

/// Aggregated unreturned material balance for one item/size/unit row in a party's Khata.
class PartyMaterialBalance {
  final String? itemId;
  final String? variantId;
  final String itemName;
  final String sizeLabel;
  final String unit;
  final double issuedQty;
  final double returnedQty;
  final double pendingQty;

  /// Creates an immutable [PartyMaterialBalance] summary row.
  const PartyMaterialBalance({
    this.itemId,
    this.variantId,
    required this.itemName,
    required this.sizeLabel,
    required this.unit,
    required this.issuedQty,
    required this.returnedQty,
    required this.pendingQty,
  });
}

/// Complete material and cash rupee balance summary for a [PartyProfile].
class PartyBalanceSummary {
  final PartyProfile party;
  final double netRupees;
  final List<PartyMaterialBalance> unreturnedMaterials;
  final int totalIssuedCount;
  final int totalReturnedCount;

  /// Creates an immutable [PartyBalanceSummary].
  const PartyBalanceSummary({
    required this.party,
    required this.netRupees,
    required this.unreturnedMaterials,
    required this.totalIssuedCount,
    required this.totalReturnedCount,
  });
}

class _MaterialAccumulator {
  final String? itemId;
  final String? variantId;
  final String itemName;
  final String sizeLabel;
  final String unit;
  double issuedQty = 0.0;
  double returnedQty = 0.0;

  _MaterialAccumulator({
    required this.itemId,
    required this.variantId,
    required this.itemName,
    required this.sizeLabel,
    required this.unit,
  });
}

/// Pure-Dart calculator for Party Khata unreturned material quantities and net rupee balances.
abstract final class PartyKhataCalculator {
  static const double _qtyEpsilon = 0.0001;

  /// Summarizes [entries] belonging to [party] into unreturned material rows and unified [netRupees].
  ///
  /// Positive `netRupees` means the party owes the store; negative means the store owes the party.
  static PartyBalanceSummary summarizeParty({
    required PartyProfile party,
    required List<PartyEntry> entries,
  }) {
    var netRupees = 0.0;
    var totalIssuedCount = 0;
    var totalReturnedCount = 0;
    final groups = <String, _MaterialAccumulator>{};

    for (final entry in entries) {
      if (entry.partyId != party.partyId) {
        continue;
      }

      switch (entry.entryType) {
        case PartyEntryType.materialIssued:
          totalIssuedCount++;
          netRupees += entry.amount;
          _accumulate(groups, entry, issued: entry.quantity);
        case PartyEntryType.materialReturned:
          totalReturnedCount++;
          netRupees -= entry.amount;
          _accumulate(groups, entry, returned: entry.quantity);
        case PartyEntryType.purchaseIn:
          netRupees -= entry.amount;
        case PartyEntryType.cashPaid:
          netRupees += entry.amount;
        case PartyEntryType.cashReceived:
          netRupees -= entry.amount;
      }
    }

    final unreturned = <PartyMaterialBalance>[];
    for (final acc in groups.values) {
      final pending = acc.issuedQty - acc.returnedQty;
      if (pending > _qtyEpsilon) {
        unreturned.add(
          PartyMaterialBalance(
            itemId: acc.itemId,
            variantId: acc.variantId,
            itemName: acc.itemName,
            sizeLabel: acc.sizeLabel,
            unit: acc.unit,
            issuedQty: acc.issuedQty,
            returnedQty: acc.returnedQty,
            pendingQty: pending,
          ),
        );
      }
    }

    final normalizedRupees = netRupees.abs() < 1e-9 ? 0.0 : netRupees;

    return PartyBalanceSummary(
      party: party,
      netRupees: normalizedRupees,
      unreturnedMaterials: List<PartyMaterialBalance>.unmodifiable(unreturned),
      totalIssuedCount: totalIssuedCount,
      totalReturnedCount: totalReturnedCount,
    );
  }

  static void _accumulate(
    Map<String, _MaterialAccumulator> groups,
    PartyEntry entry, {
    double issued = 0.0,
    double returned = 0.0,
  }) {
    final itemKey = (entry.itemId != null && entry.itemId!.isNotEmpty)
        ? entry.itemId!
        : entry.itemSummary.trim().toLowerCase();
    final variantKey = (entry.variantId != null && entry.variantId!.isNotEmpty)
        ? entry.variantId!
        : entry.sizeLabelSnapshot.trim().toLowerCase();
    final unitKey = entry.unit.trim().toLowerCase();
    final groupKey = '$itemKey|$variantKey|$unitKey';

    final acc = groups.putIfAbsent(
      groupKey,
      () => _MaterialAccumulator(
        itemId: entry.itemId,
        variantId: entry.variantId,
        itemName: entry.itemSummary,
        sizeLabel: entry.sizeLabelSnapshot,
        unit: entry.unit,
      ),
    );
    acc.issuedQty += issued;
    acc.returnedQty += returned;
  }
}
