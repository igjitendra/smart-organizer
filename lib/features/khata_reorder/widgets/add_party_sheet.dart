import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';
import 'package:smart_organizer/app/theme/app_tokens.dart';
import 'package:smart_organizer/features/khata_reorder/data/party_profile.dart';
import 'package:smart_organizer/features/khata_reorder/state/khata_reorder_controller.dart';
import 'package:smart_organizer/features/reports_settings/state/settings_controller.dart';
import 'package:smart_organizer/features/stock/state/store_controller.dart';

/// Bottom sheet to create or edit a [PartyProfile] (Worker, Contractor, Supplier, or Customer).
class AddPartySheet extends StatefulWidget {
  const AddPartySheet({super.key, this.existingParty});

  final PartyProfile? existingParty;

  static Future<PartyProfile?> show(
    BuildContext context, {
    PartyProfile? existingParty,
  }) {
    return showModalBottomSheet<PartyProfile>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => AddPartySheet(existingParty: existingParty),
    );
  }

  @override
  State<AddPartySheet> createState() => _AddPartySheetState();
}

class _AddPartySheetState extends State<AddPartySheet> {
  final TextEditingController _nameCtrl = TextEditingController();
  final TextEditingController _phoneCtrl = TextEditingController();
  final TextEditingController _siteCtrl = TextEditingController();
  final TextEditingController _noteCtrl = TextEditingController();

  late PartyRole _role;
  late String _storeId;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final settings = context.read<SettingsController>();
    final storeCtrl = context.read<StoreController>();
    final stores = storeCtrl.activeStores;
    final p = widget.existingParty;
    if (p != null) {
      _nameCtrl.text = p.name;
      _phoneCtrl.text = p.phone;
      _siteCtrl.text = p.siteOrDept;
      _noteCtrl.text = p.note;
      _role = p.role;
      _storeId = p.storeId;
    } else {
      _role = PartyRole.worker;
      _storeId = settings.isAllLocationsSelected
          ? (stores.isNotEmpty ? stores.first.storeId : '')
          : settings.activeStoreId;
    }
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _phoneCtrl.dispose();
    _siteCtrl.dispose();
    _noteCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving) return;
    final name = _nameCtrl.text.trim();
    if (name.isEmpty) {
      setState(() => _error = 'Party name is required.');
      return;
    }
    if (_storeId.isEmpty) {
      setState(() => _error = 'Create a store location first.');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final saved = await context.read<KhataReorderController>().saveParty(
        partyId: widget.existingParty?.partyId,
        storeId: _storeId,
        name: name,
        phone: _phoneCtrl.text.trim(),
        role: _role,
        siteOrDept: _siteCtrl.text.trim(),
        note: _noteCtrl.text.trim(),
      );
      if (mounted) Navigator.of(context).pop(saved);
    } catch (e) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = e.toString();
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsController>();
    final storeCtrl = context.watch<StoreController>();
    final strings = settings.strings;
    final tokens = context.tokens;
    final stores = storeCtrl.activeStores;

    return Padding(
      padding: EdgeInsets.only(
        left: 16,
        right: 16,
        bottom: MediaQuery.viewInsetsOf(context).bottom + 20,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Text(
              widget.existingParty == null ? strings.addPartyBtn : strings.edit,
              style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w900),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: <Widget>[
                for (final role in PartyRole.values)
                  ChoiceChip(
                    selected: _role == role,
                    label: Text(strings.partyRoleLabel(role)),
                    onSelected: (_) => setState(() => _role = role),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            if (widget.existingParty == null && stores.length > 1) ...<Widget>[
              DropdownButtonFormField<String>(
                initialValue: stores.any((s) => s.storeId == _storeId)
                    ? _storeId
                    : stores.first.storeId,
                decoration: InputDecoration(labelText: strings.storeOrGodown),
                items: <DropdownMenuItem<String>>[
                  for (final s in stores)
                    DropdownMenuItem<String>(
                      value: s.storeId,
                      child: Text('${s.name} (${s.code})'),
                    ),
                ],
                onChanged: (v) {
                  if (v != null) setState(() => _storeId = v);
                },
              ),
              const SizedBox(height: 10),
            ],
            TextField(
              controller: _nameCtrl,
              autofocus: widget.existingParty == null,
              textCapitalization: TextCapitalization.words,
              decoration: InputDecoration(labelText: strings.nameRequiredLabel),
            ),
            const SizedBox(height: 10),
            Row(
              children: <Widget>[
                Expanded(
                  child: TextField(
                    controller: _phoneCtrl,
                    keyboardType: TextInputType.phone,
                    decoration: InputDecoration(
                      labelText: strings.phoneOptionalLabel,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: TextField(
                    controller: _siteCtrl,
                    decoration: InputDecoration(
                      labelText: strings.siteDeptLabel,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _noteCtrl,
              decoration: InputDecoration(labelText: strings.noteLabel),
            ),
            if (_error != null) ...<Widget>[
              const SizedBox(height: 8),
              Text(
                _error!,
                style: TextStyle(color: tokens.outOfStock, fontSize: 12.5),
              ),
            ],
            const SizedBox(height: 14),
            FilledButton.icon(
              onPressed: _saving ? null : _save,
              icon: const Icon(LucideIcons.check, size: 18),
              label: Text(strings.save),
            ),
          ],
        ),
      ),
    );
  }
}
