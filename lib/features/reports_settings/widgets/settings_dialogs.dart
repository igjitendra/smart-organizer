import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:smart_organizer/app/theme/app_tokens.dart';
import 'package:smart_organizer/core/utils/formatters.dart';
import 'package:smart_organizer/core/widgets/express_card.dart';
import 'package:smart_organizer/features/reports_settings/state/settings_controller.dart';
import 'package:smart_organizer/features/stock/data/stock_unit.dart';

export 'package:smart_organizer/features/reports_settings/widgets/manage_categories_sheet.dart';

/// Muted uppercase/bold section header for [SettingsPage] groups.
class SettingsSectionHeader extends StatelessWidget {
  const SettingsSectionHeader({
    super.key,
    required this.icon,
    required this.text,
  });

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    return Row(
      children: <Widget>[
        Icon(icon, size: 15, color: tokens.muted),
        const SizedBox(width: 6),
        Text(
          text,
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w800,
            color: tokens.muted,
          ),
        ),
      ],
    );
  }
}

/// Reusable ON/OFF switch row styled as an [ExpressCard] inside Settings groups.
class SettingsFeatureToggleTile extends StatelessWidget {
  const SettingsFeatureToggleTile({
    super.key,
    required this.icon,
    required this.tint,
    required this.title,
    this.subtitle,
    required this.value,
    required this.onChanged,
  });

  final IconData icon;
  final Color tint;
  final String title;
  final String? subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    return ExpressCard(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
      child: SwitchListTile(
        contentPadding: EdgeInsets.zero,
        secondary: Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: tint.withValues(alpha: 0.14),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(icon, size: 19, color: tint),
        ),
        title: Text(
          title,
          style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800),
        ),
        subtitle: subtitle == null
            ? null
            : Text(
                subtitle!,
                style: TextStyle(fontSize: 12, color: tokens.muted),
              ),
        value: value,
        onChanged: onChanged,
      ),
    );
  }
}

/// Dialog for editing the business type (Company vs Shop), name, and owner/manager.
class BusinessProfileDialog extends StatefulWidget {
  const BusinessProfileDialog({
    super.key,
    required this.initialType,
    required this.initialName,
    required this.initialOwner,
  });

  final BusinessType initialType;
  final String initialName;
  final String initialOwner;

  @override
  State<BusinessProfileDialog> createState() => _BusinessProfileDialogState();
}

class _BusinessProfileDialogState extends State<BusinessProfileDialog> {
  late final TextEditingController _nameCtrl;
  late final TextEditingController _ownerCtrl;
  late BusinessType _type;

  @override
  void initState() {
    super.initState();
    _type = widget.initialType;
    _nameCtrl = TextEditingController(text: widget.initialName);
    _ownerCtrl = TextEditingController(text: widget.initialOwner);
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _ownerCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final strings = context.read<SettingsController>().strings;
    return AlertDialog(
      title: Text(strings.settingsBusinessSection),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          SegmentedButton<BusinessType>(
            showSelectedIcon: false,
            segments: <ButtonSegment<BusinessType>>[
              ButtonSegment<BusinessType>(
                value: BusinessType.company,
                label: Text(strings.createCompanyLabel),
              ),
              ButtonSegment<BusinessType>(
                value: BusinessType.shop,
                label: Text(strings.createShopLabel),
              ),
            ],
            selected: <BusinessType>{_type},
            onSelectionChanged: (v) => setState(() => _type = v.first),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _nameCtrl,
            decoration: InputDecoration(labelText: strings.businessNameLabel),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _ownerCtrl,
            decoration: InputDecoration(labelText: strings.ownerManagerLabel),
          ),
        ],
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(strings.cancel),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context)
              .pop((type: _type, name: _nameCtrl.text, owner: _ownerCtrl.text)),
          child: Text(strings.save),
        ),
      ],
    );
  }
}

/// Dialog for choosing or typing a display currency symbol.
class CurrencyDialog extends StatefulWidget {
  const CurrencyDialog({super.key, required this.initialSymbol});

  final String initialSymbol;

  @override
  State<CurrencyDialog> createState() => _CurrencyDialogState();
}

class _CurrencyDialogState extends State<CurrencyDialog> {
  late final TextEditingController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = TextEditingController(text: widget.initialSymbol);
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final strings = context.read<SettingsController>().strings;
    return AlertDialog(
      title: Text(strings.currencyLabel),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Wrap(
            spacing: 8,
            children: <Widget>[
              for (final sym in const <String>['\u20B9', 'Rs.', r'$', '€', '£'])
                ActionChip(label: Text(sym), onPressed: () => _ctrl.text = sym),
            ],
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _ctrl,
            decoration: InputDecoration(labelText: strings.currencyLabel),
          ),
        ],
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(strings.cancel),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(_ctrl.text),
          child: Text(strings.save),
        ),
      ],
    );
  }
}

/// Dialog for configuring default stock/dimension units, min stock alerts, and quick presets.
class DefaultsDialog extends StatefulWidget {
  const DefaultsDialog({
    super.key,
    required this.initialUnit,
    required this.initialDimUnit,
    required this.initialCustomLabel,
    required this.initialMinAlert,
    required this.initialPresets,
  });

  final StockUnit initialUnit;
  final DimensionUnit initialDimUnit;
  final String initialCustomLabel;
  final double initialMinAlert;
  final List<double> initialPresets;

  @override
  State<DefaultsDialog> createState() => _DefaultsDialogState();
}

class _DefaultsDialogState extends State<DefaultsDialog> {
  late StockUnit _unit;
  late DimensionUnit _dimUnit;
  late final TextEditingController _customCtrl;
  late final TextEditingController _minCtrl;
  late final TextEditingController _presetsCtrl;

  @override
  void initState() {
    super.initState();
    _unit = widget.initialUnit;
    _dimUnit = widget.initialDimUnit;
    _customCtrl = TextEditingController(text: widget.initialCustomLabel);
    _minCtrl = TextEditingController(
      text: widget.initialMinAlert > 0
          ? widget.initialMinAlert.toString()
          : '0',
    );
    _presetsCtrl = TextEditingController(
      text: widget.initialPresets
          .map((p) => AppFormatters.formatNumber(p))
          .join(', '),
    );
  }

  @override
  void dispose() {
    _customCtrl.dispose();
    _minCtrl.dispose();
    _presetsCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final strings = context.read<SettingsController>().strings;
    return AlertDialog(
      title: Text(strings.settingsCategoriesSection),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            DropdownButtonFormField<StockUnit>(
              initialValue: _unit,
              decoration: InputDecoration(labelText: strings.defaultUnitLabel),
              items: <DropdownMenuItem<StockUnit>>[
                for (final u in StockUnit.values)
                  DropdownMenuItem<StockUnit>(
                    value: u,
                    child: Text(strings.unitLabel(u)),
                  ),
              ],
              onChanged: (v) {
                if (v != null) setState(() => _unit = v);
              },
            ),
            if (_unit == StockUnit.custom) ...<Widget>[
              const SizedBox(height: 8),
              TextField(
                controller: _customCtrl,
                decoration: InputDecoration(labelText: strings.customUnitField),
              ),
            ],
            const SizedBox(height: 8),
            DropdownButtonFormField<DimensionUnit>(
              initialValue: _dimUnit,
              decoration: InputDecoration(
                labelText: strings.defaultDimUnitLabel,
              ),
              items: <DropdownMenuItem<DimensionUnit>>[
                for (final d in DimensionUnit.values)
                  DropdownMenuItem<DimensionUnit>(
                    value: d,
                    child: Text(d.name),
                  ),
              ],
              onChanged: (v) {
                if (v != null) setState(() => _dimUnit = v);
              },
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _minCtrl,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: InputDecoration(labelText: strings.minAlertLabel),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _presetsCtrl,
              decoration: InputDecoration(labelText: strings.quickPresetsLabel),
            ),
          ],
        ),
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(strings.cancel),
        ),
        FilledButton(
          onPressed: () {
            final minVal = double.tryParse(_minCtrl.text.trim()) ?? 0.0;
            final presets = _presetsCtrl.text
                .split(',')
                .map((s) => double.tryParse(s.trim()))
                .whereType<double>()
                .toList();
            Navigator.of(context).pop((
              unit: _unit,
              dimUnit: _dimUnit,
              customLabel: _customCtrl.text,
              minAlert: minVal,
              presets: presets,
            ));
          },
          child: Text(strings.save),
        ),
      ],
    );
  }
}
