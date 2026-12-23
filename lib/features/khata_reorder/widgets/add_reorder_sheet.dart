import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';
import 'package:smart_organizer/app/theme/app_tokens.dart';
import 'package:smart_organizer/features/khata_reorder/data/reorder_item.dart';
import 'package:smart_organizer/features/khata_reorder/state/khata_reorder_controller.dart';
import 'package:smart_organizer/features/reports_settings/state/settings_controller.dart';
import 'package:smart_organizer/features/stock/state/store_controller.dart';

/// Bottom sheet to create or edit a manual [ReorderItem] in the buy list.
class AddReorderSheet extends StatefulWidget {
  const AddReorderSheet({super.key, this.existing});

  final ReorderItem? existing;

  static Future<ReorderItem?> show(
    BuildContext context, {
    ReorderItem? existing,
  }) {
    return showModalBottomSheet<ReorderItem>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => AddReorderSheet(existing: existing),
    );
  }

  @override
  State<AddReorderSheet> createState() => _AddReorderSheetState();
}

class _AddReorderSheetState extends State<AddReorderSheet> {
  final TextEditingController _titleCtrl = TextEditingController();
  final TextEditingController _sizeCtrl = TextEditingController();
  final TextEditingController _qtyCtrl = TextEditingController(text: '1');
  final TextEditingController _unitCtrl = TextEditingController(text: 'pcs');
  final TextEditingController _costCtrl = TextEditingController(text: '0');
  final TextEditingController _supplierCtrl = TextEditingController();

  late String _storeId;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final settings = context.read<SettingsController>();
    final stores = context.read<StoreController>().activeStores;
    final r = widget.existing;
    if (r != null) {
      _storeId = r.storeId;
      _titleCtrl.text = r.title;
      _sizeCtrl.text = r.sizeLabel;
      _qtyCtrl.text = r.neededQty.toString();
      _unitCtrl.text = r.unit;
      _costCtrl.text = r.estimatedCost.toString();
      _supplierCtrl.text = r.preferredSupplier;
    } else {
      _storeId = settings.isAllLocationsSelected
          ? (stores.isNotEmpty ? stores.first.storeId : '')
          : settings.activeStoreId;
      _unitCtrl.text = settings.defaultUnit.displayLabel(
        settings.defaultCustomUnitLabel,
      );
    }
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _sizeCtrl.dispose();
    _qtyCtrl.dispose();
    _unitCtrl.dispose();
    _costCtrl.dispose();
    _supplierCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving) return;
    final title = _titleCtrl.text.trim();
    if (title.isEmpty) {
      setState(() => _error = 'Item title is required.');
      return;
    }
    if (_storeId.isEmpty) {
      setState(() => _error = 'Create a store location first.');
      return;
    }

    final qty = double.tryParse(_qtyCtrl.text.trim()) ?? 1.0;
    final cost = double.tryParse(_costCtrl.text.trim()) ?? 0.0;
    if (qty < 0 || cost < 0) {
      setState(() => _error = 'Quantity and cost cannot be negative.');
      return;
    }

    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final saved = await context
          .read<KhataReorderController>()
          .saveReorderItem(
            reorderId: widget.existing?.reorderId,
            storeId: _storeId,
            title: title,
            sizeLabel: _sizeCtrl.text.trim(),
            neededQty: qty,
            unit: _unitCtrl.text.trim(),
            estimatedCost: cost,
            preferredSupplier: _supplierCtrl.text.trim(),
            isDone: widget.existing?.isDone ?? false,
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
    final strings = settings.strings;
    final tokens = context.tokens;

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
              strings.addToBuyListBtn,
              style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w900),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _titleCtrl,
              autofocus: widget.existing == null,
              textCapitalization: TextCapitalization.words,
              decoration: InputDecoration(labelText: strings.itemNameLabel),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _sizeCtrl,
              decoration: InputDecoration(labelText: strings.sizeLabelField),
            ),
            const SizedBox(height: 10),
            Row(
              children: <Widget>[
                Expanded(
                  child: TextField(
                    controller: _qtyCtrl,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: InputDecoration(
                      labelText: strings.quantityLabel,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: TextField(
                    controller: _unitCtrl,
                    decoration: InputDecoration(
                      labelText: strings.defaultUnitLabel,
                    ),
                  ),
                ),
              ],
            ),
            if (settings.enablePricingValuation) ...<Widget>[
              const SizedBox(height: 10),
              TextField(
                controller: _costCtrl,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: InputDecoration(
                  labelText:
                      '${strings.estimatedCostLabel} (${settings.currencySymbol})',
                ),
              ),
            ],
            const SizedBox(height: 10),
            TextField(
              controller: _supplierCtrl,
              decoration: InputDecoration(
                labelText: strings.preferredSupplierLabel,
              ),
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
