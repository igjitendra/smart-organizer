part of 'location_bin_picker.dart';

class _QuickCreateDialog extends StatefulWidget {
  const _QuickCreateDialog({
    required this.storeId,
    required this.isBin,
    this.racks = const <StorageRack>[],
    this.initialRackId = '',
  });

  final String storeId;
  final bool isBin;
  final List<StorageRack> racks;
  final String initialRackId;

  @override
  State<_QuickCreateDialog> createState() => _QuickCreateDialogState();
}

class _QuickCreateDialogState extends State<_QuickCreateDialog> {
  final TextEditingController _primaryCtrl = TextEditingController();
  final TextEditingController _secondaryCtrl = TextEditingController();
  final TextEditingController _codeCtrl = TextEditingController();
  late String _selectedRackId;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _selectedRackId = widget.racks.any((r) => r.rackId == widget.initialRackId)
        ? widget.initialRackId
        : (widget.racks.isNotEmpty ? widget.racks.first.rackId : '');
  }

  @override
  void dispose() {
    _primaryCtrl.dispose();
    _secondaryCtrl.dispose();
    _codeCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit(AppStrings strings) async {
    if (_saving) return;
    final primary = _primaryCtrl.text.trim();
    final secondary = _secondaryCtrl.text.trim();
    if ((!widget.isBin || widget.racks.isEmpty) && primary.isEmpty) {
      setState(() => _error = '${strings.rackLabel} *');
      return;
    }
    if (widget.isBin && secondary.isEmpty) {
      setState(() => _error = '${strings.binLabel} *');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final ctrl = context.read<StoreController>();
      if (!widget.isBin) {
        final rack = await ctrl.saveRack(
          storeId: widget.storeId,
          name: primary,
          code: _codeCtrl.text.trim(),
          zoneLabel: secondary,
        );
        if (mounted) {
          Navigator.of(context).pop((rackId: rack.rackId, binId: ''));
        }
        return;
      }
      var targetRackId = _selectedRackId;
      if (widget.racks.isEmpty) {
        final rack = await ctrl.saveRack(
          storeId: widget.storeId,
          name: primary,
        );
        targetRackId = rack.rackId;
      }
      final bin = await ctrl.saveBin(
        storeId: widget.storeId,
        rackId: targetRackId,
        shelfLabel: secondary,
        binCode: _codeCtrl.text.trim(),
      );
      if (mounted) {
        Navigator.of(context).pop((rackId: bin.rackId, binId: bin.binId));
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = e.toString();
        });
      }
    }
  }

  Widget _field(
    TextEditingController c,
    String label, {
    bool autofocus = false,
    TextCapitalization cap = TextCapitalization.none,
  }) => TextField(
    controller: c,
    autofocus: autofocus,
    textCapitalization: cap,
    decoration: InputDecoration(labelText: label),
  );

  @override
  Widget build(BuildContext context) {
    final strings = context.watch<SettingsController>().strings;
    final tokens = context.tokens;
    final showRackInput = !widget.isBin || widget.racks.isEmpty;

    return AlertDialog(
      title: Text(widget.isBin ? strings.addBinBtn : strings.addRackBtn),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            if (showRackInput) ...<Widget>[
              _field(
                _primaryCtrl,
                '${strings.rackLabel} *',
                autofocus: true,
                cap: TextCapitalization.words,
              ),
              const SizedBox(height: 10),
            ] else ...<Widget>[
              DropdownButtonFormField<String>(
                key: ValueKey<String>('dlg-rack-$_selectedRackId'),
                initialValue: _selectedRackId,
                isExpanded: true,
                decoration: InputDecoration(labelText: strings.rackLabel),
                items: [
                  for (final r in widget.racks)
                    _LocationBinPickerState._ddItem(
                      r.rackId,
                      _LocationBinPickerState._fmtRack(r),
                    ),
                ],
                onChanged: (v) {
                  if (v != null) setState(() => _selectedRackId = v);
                },
              ),
              const SizedBox(height: 10),
            ],
            if (widget.isBin) ...<Widget>[
              _field(
                _secondaryCtrl,
                '${strings.binLabel} *',
                autofocus: widget.racks.isNotEmpty,
              ),
              const SizedBox(height: 10),
              _field(
                _codeCtrl,
                strings.binCodeExampleLabel,
                cap: TextCapitalization.characters,
              ),
            ] else
              Row(
                children: <Widget>[
                  Expanded(
                    child: _field(
                      _codeCtrl,
                      strings.placeCodeLabel,
                      cap: TextCapitalization.characters,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _field(_secondaryCtrl, strings.zoneFloorLabel),
                  ),
                ],
              ),
            if (_error != null) ...<Widget>[
              const SizedBox(height: 8),
              Text(
                _error!,
                style: TextStyle(color: tokens.outOfStock, fontSize: 12.5),
              ),
            ],
          ],
        ),
      ),
      actions: <Widget>[
        TextButton(
          onPressed: _saving ? null : () => Navigator.of(context).pop(),
          child: Text(strings.cancel),
        ),
        FilledButton(
          onPressed: _saving ? null : () => _submit(strings),
          child: Text(strings.save),
        ),
      ],
    );
  }
}
