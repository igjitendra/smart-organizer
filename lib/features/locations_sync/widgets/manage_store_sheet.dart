import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';
import 'package:smart_organizer/app/theme/app_tokens.dart';
import 'package:smart_organizer/core/widgets/express_card.dart';
import 'package:smart_organizer/features/reports_settings/state/settings_controller.dart';
import 'package:smart_organizer/features/stock/data/godown_store.dart';
import 'package:smart_organizer/features/stock/state/store_controller.dart';

/// Bottom sheet to create, rename, archive, or switch between Company/Shop Raw Material Stores.
class ManageStoreSheet extends StatefulWidget {
  const ManageStoreSheet({super.key});

  static Future<void> show(BuildContext context) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => const ManageStoreSheet(),
    );
  }

  /// Opens the direct edit dialog for a specific [GodownStore].
  static Future<void> showEditStore(
    BuildContext context,
    GodownStore store,
  ) async {
    final result = await showDialog<({String name, String code, String note})>(
      context: context,
      builder: (_) => _RenameStoreDialog(store: store),
    );
    if (result != null && context.mounted && result.name.isNotEmpty) {
      await context.read<StoreController>().saveStore(
        store.copyWith(
          name: result.name,
          code: result.code,
          addressNote: result.note,
        ),
      );
    }
  }

  @override
  State<ManageStoreSheet> createState() => _ManageStoreSheetState();
}

class _ManageStoreSheetState extends State<ManageStoreSheet> {
  final TextEditingController _nameCtrl = TextEditingController();
  final TextEditingController _codeCtrl = TextEditingController();
  final TextEditingController _noteCtrl = TextEditingController();
  bool _saving = false;
  bool _showArchived = false;

  @override
  void dispose() {
    _nameCtrl.dispose();
    _codeCtrl.dispose();
    _noteCtrl.dispose();
    super.dispose();
  }

  Future<void> _addStore() async {
    if (_saving) return;
    final name = _nameCtrl.text.trim();
    if (name.isEmpty) return;

    setState(() => _saving = true);
    try {
      final storeCtrl = context.read<StoreController>();
      final settings = context.read<SettingsController>();
      final created = await storeCtrl.createStore(
        name: name,
        code: _codeCtrl.text.trim(),
        addressNote: _noteCtrl.text.trim(),
      );
      if (settings.activeStoreId.isEmpty) {
        await settings.setActiveStoreId(created.storeId);
      }
      _nameCtrl.clear();
      _codeCtrl.clear();
      _noteCtrl.clear();
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _renameStore(GodownStore store) =>
      ManageStoreSheet.showEditStore(context, store);

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsController>();
    final storeCtrl = context.watch<StoreController>();
    final strings = settings.strings;
    final tokens = context.tokens;
    final scheme = context.colors;

    final activeStores = storeCtrl.activeStores;
    final archivedStores = storeCtrl.archivedStores;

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
              strings.storeOrGodown,
              style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w900),
            ),
            const SizedBox(height: 12),
            ExpressCard(
              padding: const EdgeInsets.all(12),
              color: scheme.surfaceContainerHigh,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      Expanded(
                        flex: 3,
                        child: TextField(
                          controller: _nameCtrl,
                          textCapitalization: TextCapitalization.words,
                          decoration: InputDecoration(
                            labelText: strings.placeNameLabel,
                            isDense: true,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        flex: 2,
                        child: TextField(
                          controller: _codeCtrl,
                          textCapitalization: TextCapitalization.characters,
                          maxLength: 8,
                          decoration: InputDecoration(
                            labelText: strings.placeCodeLabel,
                            counterText: '',
                            isDense: true,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _noteCtrl,
                    decoration: InputDecoration(
                      labelText: strings.noteLabel,
                      isDense: true,
                    ),
                  ),
                  const SizedBox(height: 10),
                  FilledButton.icon(
                    onPressed: _saving ? null : _addStore,
                    icon: const Icon(LucideIcons.plus, size: 17),
                    label: Text(strings.addPlaceButton),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            ExpressGroup(
              children: <Widget>[
                ExpressGroupTile(
                  icon: LucideIcons.layers,
                  title: strings.allLocationsLabel,
                  subtitle: '${activeStores.length}',
                  trailing: settings.isAllLocationsSelected
                      ? Icon(LucideIcons.check, size: 18, color: scheme.primary)
                      : null,
                  onTap: () {
                    settings.setActiveStoreId(
                      SettingsController.allLocationsId,
                    );
                    Navigator.of(context).pop();
                  },
                ),
                for (final store in activeStores)
                  ExpressGroupTile(
                    icon: LucideIcons.warehouse,
                    title: '${store.name} (${store.code})',
                    subtitle: store.addressNote.isNotEmpty
                        ? store.addressNote
                        : '${storeCtrl.itemsForScope(store.storeId).length} ${strings.statItems}',
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        if (settings.activeStoreId == store.storeId)
                          Padding(
                            padding: const EdgeInsets.only(right: 4),
                            child: Icon(
                              LucideIcons.check,
                              size: 17,
                              color: scheme.primary,
                            ),
                          ),
                        IconButton(
                          visualDensity: VisualDensity.compact,
                          onPressed: () => _renameStore(store),
                          icon: const Icon(LucideIcons.pencil, size: 17),
                        ),
                        if (activeStores.length > 1)
                          IconButton(
                            visualDensity: VisualDensity.compact,
                            onPressed: () async {
                              await storeCtrl.setStoreArchived(
                                store.storeId,
                                true,
                              );
                              if (settings.activeStoreId == store.storeId) {
                                await settings.setActiveStoreId(
                                  SettingsController.allLocationsId,
                                );
                              }
                            },
                            icon: Icon(
                              LucideIcons.archive,
                              size: 17,
                              color: tokens.muted,
                            ),
                          ),
                      ],
                    ),
                    onTap: () {
                      settings.setActiveStoreId(store.storeId);
                      Navigator.of(context).pop();
                    },
                  ),
              ],
            ),
            if (archivedStores.isNotEmpty) ...<Widget>[
              const SizedBox(height: 10),
              TextButton.icon(
                onPressed: () => setState(() => _showArchived = !_showArchived),
                icon: Icon(
                  _showArchived
                      ? LucideIcons.chevronUp
                      : LucideIcons.chevronDown,
                  size: 16,
                ),
                label: Text(
                  '${strings.archiveLabel} (${archivedStores.length})',
                ),
              ),
              if (_showArchived)
                ExpressGroup(
                  children: <Widget>[
                    for (final s in archivedStores)
                      ExpressGroupTile(
                        icon: LucideIcons.archiveRestore,
                        tint: tokens.muted,
                        title: '${s.name} (${s.code})',
                        trailing: TextButton(
                          onPressed: () =>
                              storeCtrl.setStoreArchived(s.storeId, false),
                          child: Text(strings.restoreLabel),
                        ),
                      ),
                  ],
                ),
            ],
          ],
        ),
      ),
    );
  }
}

class _RenameStoreDialog extends StatefulWidget {
  const _RenameStoreDialog({required this.store});

  final GodownStore store;

  @override
  State<_RenameStoreDialog> createState() => _RenameStoreDialogState();
}

class _RenameStoreDialogState extends State<_RenameStoreDialog> {
  late final TextEditingController _nameCtrl;
  late final TextEditingController _codeCtrl;
  late final TextEditingController _noteCtrl;

  @override
  void initState() {
    super.initState();
    _nameCtrl = TextEditingController(text: widget.store.name);
    _codeCtrl = TextEditingController(text: widget.store.code);
    _noteCtrl = TextEditingController(text: widget.store.addressNote);
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _codeCtrl.dispose();
    _noteCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final strings = context.read<SettingsController>().strings;
    return AlertDialog(
      title: Text(strings.edit),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          TextField(
            controller: _nameCtrl,
            decoration: InputDecoration(labelText: strings.placeNameLabel),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _codeCtrl,
            maxLength: 8,
            decoration: InputDecoration(
              labelText: strings.placeCodeLabel,
              counterText: '',
            ),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _noteCtrl,
            decoration: InputDecoration(labelText: strings.noteLabel),
          ),
        ],
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(strings.cancel),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop((
            name: _nameCtrl.text.trim(),
            code: _codeCtrl.text.trim(),
            note: _noteCtrl.text.trim(),
          )),
          child: Text(strings.save),
        ),
      ],
    );
  }
}
