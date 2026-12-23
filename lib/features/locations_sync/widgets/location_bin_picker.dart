import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';
import 'package:smart_organizer/app/theme/app_tokens.dart';
import 'package:smart_organizer/core/i18n/app_strings.dart';
import 'package:smart_organizer/features/reports_settings/state/settings_controller.dart';
import 'package:smart_organizer/features/stock/data/godown_store.dart';
import 'package:smart_organizer/features/stock/data/storage_bin.dart';
import 'package:smart_organizer/features/stock/data/storage_rack.dart';
import 'package:smart_organizer/features/stock/state/store_controller.dart';

part 'location_bin_create_dialog.dart';

/// Selected cascading location tuple emitted by [LocationBinPicker].
@immutable
class LocationSelection {
  const LocationSelection({
    required this.storeId,
    required this.rackId,
    required this.binId,
  });

  final String storeId;
  final String rackId;
  final String binId;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is LocationSelection &&
          other.storeId == storeId &&
          other.rackId == rackId &&
          other.binId == binId;

  @override
  int get hashCode => Object.hash(storeId, rackId, binId);
}

/// Cascading `Store -> Rack -> Bin` selector with inline `+ Rack` and `+ Bin` dialogs.
class LocationBinPicker extends StatefulWidget {
  const LocationBinPicker({
    super.key,
    this.initialStoreId,
    this.initialBinId = '',
    this.allowStoreSelection = true,
    this.storeLabel,
    this.rackLabel,
    this.binLabel,
    this.allowUnassignedBin = true,
    required this.onChanged,
  });

  final String? initialStoreId;
  final String initialBinId;
  final bool allowStoreSelection;
  final String? storeLabel;
  final String? rackLabel;
  final String? binLabel;
  final bool allowUnassignedBin;
  final ValueChanged<LocationSelection> onChanged;

  @override
  State<LocationBinPicker> createState() => _LocationBinPickerState();
}

class _LocationBinPickerState extends State<LocationBinPicker> {
  String _storeId = '';
  String _rackId = '';
  String _binId = '';

  @override
  void initState() {
    super.initState();
    _resolveInitialSelection();
  }

  @override
  void didUpdateWidget(covariant LocationBinPicker oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.initialStoreId != oldWidget.initialStoreId ||
        widget.initialBinId != oldWidget.initialBinId) {
      _resolveInitialSelection();
      return;
    }
    if (widget.allowUnassignedBin != oldWidget.allowUnassignedBin &&
        !widget.allowUnassignedBin &&
        _binId.isEmpty &&
        _storeId.isNotEmpty) {
      final bins = _candidateBins(context.read<StoreController>(), _rackId);
      if (bins.isNotEmpty) _binId = bins.first.binId;
    }
  }

  List<StorageBin> _candidateBins(StoreController ctrl, String rackId) =>
      rackId.isNotEmpty
      ? ctrl.binsForRack(rackId)
      : ctrl.binsForStore(_storeId);

  void _resolveInitialSelection() {
    final ctrl = context.read<StoreController>();
    final stores = ctrl.activeStores;
    final reqStore = widget.initialStoreId?.trim() ?? '';
    final reqBinId = widget.initialBinId.trim();
    final binHint = reqBinId.isEmpty ? null : ctrl.binById(reqBinId);

    if (reqStore.isNotEmpty && stores.any((s) => s.storeId == reqStore)) {
      _storeId = reqStore;
    } else if (binHint != null &&
        stores.any((s) => s.storeId == binHint.storeId)) {
      _storeId = binHint.storeId;
    } else {
      _storeId = stores.isNotEmpty ? stores.first.storeId : '';
    }

    final racks = _storeId.isEmpty
        ? const <StorageRack>[]
        : ctrl.racksForStore(_storeId);
    if (binHint != null && binHint.storeId == _storeId) {
      _binId = binHint.binId;
      _rackId = racks.any((r) => r.rackId == binHint.rackId)
          ? binHint.rackId
          : '';
      return;
    }
    _rackId = racks.isNotEmpty ? racks.first.rackId : '';
    final bins = _storeId.isEmpty
        ? const <StorageBin>[]
        : _candidateBins(ctrl, _rackId);
    if (!widget.allowUnassignedBin && bins.isEmpty && _storeId.isNotEmpty) {
      final storeBins = ctrl.binsForStore(_storeId);
      if (storeBins.isNotEmpty) {
        _binId = storeBins.first.binId;
        if (racks.any((r) => r.rackId == storeBins.first.rackId)) {
          _rackId = storeBins.first.rackId;
        }
        return;
      }
    }
    _binId = (!widget.allowUnassignedBin && bins.isNotEmpty)
        ? bins.first.binId
        : '';
  }

  void _emit(bool hierarchy) => widget.onChanged(
    LocationSelection(
      storeId: _storeId,
      rackId: hierarchy ? _rackId : '',
      binId: hierarchy ? _binId : '',
    ),
  );

  void _onStoreChanged(
    String? nextStoreId,
    bool hierarchy,
    StoreController ctrl,
  ) {
    if (nextStoreId == null || nextStoreId == _storeId) return;
    var nextRackId = '';
    var nextBinId = '';
    if (hierarchy && !widget.allowUnassignedBin) {
      final storeBins = ctrl.binsForStore(nextStoreId);
      if (storeBins.isNotEmpty) {
        nextBinId = storeBins.first.binId;
        final racks = ctrl.racksForStore(nextStoreId);
        if (racks.any((r) => r.rackId == storeBins.first.rackId)) {
          nextRackId = storeBins.first.rackId;
        }
      }
    }
    setState(() {
      _storeId = nextStoreId;
      _rackId = nextRackId;
      _binId = nextBinId;
    });
    _emit(hierarchy);
  }

  void _onRackChanged(String? nextRackId, StoreController ctrl) {
    final normalized = nextRackId ?? '';
    if (normalized == _rackId) return;
    final bins = _candidateBins(ctrl, normalized);
    var nextBinId = _binId;
    if (!bins.any((b) => b.binId == nextBinId)) {
      nextBinId = (!widget.allowUnassignedBin && bins.isNotEmpty)
          ? bins.first.binId
          : '';
    }
    setState(() {
      _rackId = normalized;
      _binId = nextBinId;
    });
    _emit(true);
  }

  void _onBinChanged(
    String? nextBinId,
    StoreController ctrl,
    List<StorageRack> racks,
  ) {
    final normalized = nextBinId ?? '';
    var nextRackId = _rackId;
    if (normalized.isNotEmpty) {
      final bin = ctrl.binById(normalized);
      if (bin != null && racks.any((r) => r.rackId == bin.rackId)) {
        nextRackId = bin.rackId;
      }
    }
    setState(() {
      _rackId = nextRackId;
      _binId = normalized;
    });
    _emit(true);
  }

  Future<void> _openCreateDialog(
    BuildContext ctx,
    String storeId, {
    required bool isBin,
    List<StorageRack> racks = const <StorageRack>[],
    String initialRackId = '',
  }) async {
    final res = await showDialog<({String rackId, String binId})>(
      context: ctx,
      builder: (_) => _QuickCreateDialog(
        storeId: storeId,
        isBin: isBin,
        racks: racks,
        initialRackId: initialRackId,
      ),
    );
    if (res == null || !mounted) return;
    setState(() {
      _storeId = storeId;
      _rackId = res.rackId;
      _binId = res.binId;
    });
    _emit(true);
  }

  static String _fmtStore(GodownStore s) =>
      s.code.trim().isNotEmpty ? '${s.name} (${s.code.trim()})' : s.name;
  static String _fmtRack(StorageRack r) =>
      r.code.trim().isNotEmpty ? '${r.name} (${r.code.trim()})' : r.name;
  static String _fmtBin(StorageBin b) => b.binCode.trim().isNotEmpty
      ? '${b.binCode.trim()} • ${b.shelfLabel}'
      : b.shelfLabel;
  static DropdownMenuItem<String> _ddItem(String v, String label) =>
      DropdownMenuItem<String>(
        value: v,
        child: Text(label, overflow: TextOverflow.ellipsis),
      );

  Widget _ddField({
    required String keyId,
    required String? value,
    required String label,
    required List<DropdownMenuItem<String>> items,
    ValueChanged<String?>? onChanged,
    String? hint,
  }) => DropdownButtonFormField<String>(
    key: ValueKey<String>(keyId),
    initialValue: value,
    isExpanded: true,
    hint: hint == null ? null : Text(hint, overflow: TextOverflow.ellipsis),
    decoration: InputDecoration(labelText: label),
    items: items,
    onChanged: onChanged,
  );

  Widget _inlineRow(Widget dropdown, String btnLabel, VoidCallback onTap) =>
      Row(
        children: <Widget>[
          Expanded(child: dropdown),
          const SizedBox(width: 8),
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
            ),
            onPressed: onTap,
            icon: const Icon(LucideIcons.plus, size: 15),
            label: Text(btnLabel),
          ),
        ],
      );

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsController>();
    final ctrl = context.watch<StoreController>();
    final strings = settings.strings;
    final stores = ctrl.activeStores;
    final storeId = stores.any((s) => s.storeId == _storeId)
        ? _storeId
        : (stores.isNotEmpty ? stores.first.storeId : '');
    final racks = storeId.isEmpty
        ? const <StorageRack>[]
        : ctrl.racksForStore(storeId);
    final String? rackId = racks.isEmpty
        ? null
        : (racks.any((r) => r.rackId == _rackId) ? _rackId : '');
    final bins = storeId.isEmpty
        ? const <StorageBin>[]
        : (rackId != null && rackId.isNotEmpty
              ? ctrl.binsForRack(rackId)
              : ctrl.binsForStore(storeId));
    final String? binId = bins.any((b) => b.binId == _binId)
        ? _binId
        : (widget.allowUnassignedBin
              ? ''
              : (bins.isNotEmpty ? bins.first.binId : null));

    final showStore = widget.allowStoreSelection && stores.isNotEmpty;
    final showHierarchy =
        settings.enableLocationsHierarchy && storeId.isNotEmpty;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        if (showStore) ...<Widget>[
          _ddField(
            keyId: 'store-$storeId',
            value: storeId,
            label: widget.storeLabel ?? strings.storeOrGodown,
            items: [for (final s in stores) _ddItem(s.storeId, _fmtStore(s))],
            onChanged: (v) =>
                _onStoreChanged(v, settings.enableLocationsHierarchy, ctrl),
          ),
          if (showHierarchy) const SizedBox(height: 10),
        ],
        if (showHierarchy) ...<Widget>[
          _inlineRow(
            _ddField(
              keyId: 'rack-$storeId-${rackId ?? ''}',
              value: rackId,
              label: widget.rackLabel ?? strings.rackLabel,
              hint: strings.none,
              items: racks.isEmpty
                  ? const <DropdownMenuItem<String>>[]
                  : [
                      _ddItem('', strings.all),
                      for (final r in racks) _ddItem(r.rackId, _fmtRack(r)),
                    ],
              onChanged: racks.isEmpty ? null : (v) => _onRackChanged(v, ctrl),
            ),
            strings.createRackInlineBtn,
            () => _openCreateDialog(context, storeId, isBin: false),
          ),
          const SizedBox(height: 10),
          _inlineRow(
            _ddField(
              keyId: 'bin-$storeId-${rackId ?? ''}-${binId ?? ''}',
              value: binId,
              label: widget.binLabel ?? strings.binLabel,
              hint: strings.none,
              items: [
                if (widget.allowUnassignedBin)
                  _ddItem('', strings.unassignedBin),
                for (final b in bins) _ddItem(b.binId, _fmtBin(b)),
              ],
              onChanged: (!widget.allowUnassignedBin && bins.isEmpty)
                  ? null
                  : (v) => _onBinChanged(v, ctrl, racks),
            ),
            strings.createBinInlineBtn,
            () => _openCreateDialog(
              context,
              storeId,
              isBin: true,
              racks: racks,
              initialRackId: rackId ?? '',
            ),
          ),
        ],
      ],
    );
  }
}
