import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';
import 'package:smart_organizer/app/theme/app_tokens.dart';
import 'package:smart_organizer/features/reports_settings/state/settings_controller.dart';
import 'package:smart_organizer/features/stock/data/storage_bin.dart';
import 'package:smart_organizer/features/stock/data/storage_rack.dart';
import 'package:smart_organizer/features/stock/state/store_controller.dart';
import 'package:smart_organizer/services/photo_proof_service.dart';

/// Bottom sheet to create or edit a [StorageRack] inside a store.
class ManageRackSheet extends StatefulWidget {
  const ManageRackSheet({super.key, required this.storeId, this.existingRack});

  final String storeId;
  final StorageRack? existingRack;

  static Future<StorageRack?> show(
    BuildContext context, {
    required String storeId,
    StorageRack? existingRack,
  }) {
    return showModalBottomSheet<StorageRack>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) =>
          ManageRackSheet(storeId: storeId, existingRack: existingRack),
    );
  }

  @override
  State<ManageRackSheet> createState() => _ManageRackSheetState();
}

class _ManageRackSheetState extends State<ManageRackSheet> {
  final TextEditingController _nameCtrl = TextEditingController();
  final TextEditingController _codeCtrl = TextEditingController();
  final TextEditingController _zoneCtrl = TextEditingController();
  late List<String> _photos;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final r = widget.existingRack;
    _nameCtrl.text = r?.name ?? '';
    _codeCtrl.text = r?.code ?? '';
    _zoneCtrl.text = r?.zoneLabel ?? '';
    _photos = List<String>.from(r?.photoPaths ?? const <String>[]);
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _codeCtrl.dispose();
    _zoneCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving) return;
    final name = _nameCtrl.text.trim();
    if (name.isEmpty) {
      setState(() => _error = 'Rack name is required.');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final rack = await context.read<StoreController>().saveRack(
        rackId: widget.existingRack?.rackId,
        storeId: widget.storeId,
        name: name,
        code: _codeCtrl.text.trim(),
        zoneLabel: _zoneCtrl.text.trim(),
        photoPaths: _photos,
      );
      if (mounted) Navigator.of(context).pop(rack);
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
              widget.existingRack == null
                  ? strings.addRackBtn
                  : '${strings.edit} ${strings.rackLabel}',
              style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w900),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _nameCtrl,
              autofocus: widget.existingRack == null,
              textCapitalization: TextCapitalization.words,
              decoration: InputDecoration(
                labelText: '${strings.rackLabel} (e.g. Rack A)',
              ),
            ),
            const SizedBox(height: 10),
            Row(
              children: <Widget>[
                Expanded(
                  child: TextField(
                    controller: _codeCtrl,
                    textCapitalization: TextCapitalization.characters,
                    decoration: InputDecoration(
                      labelText: '${strings.placeCodeLabel} (RA)',
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: TextField(
                    controller: _zoneCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Zone / Floor',
                    ),
                  ),
                ),
              ],
            ),
            if (settings.enablePhotoProofs) ...<Widget>[
              const SizedBox(height: 10),
              Row(
                children: <Widget>[
                  Text(
                    '${strings.photoProofsLabel} (${_photos.length})',
                    style: TextStyle(fontSize: 12.5, color: tokens.muted),
                  ),
                  const Spacer(),
                  TextButton.icon(
                    onPressed: () async {
                      final p = await PhotoProofService.captureAndStamp(
                        source: ImageSource.camera,
                        folderName: 'racks',
                        tag: _codeCtrl.text.trim().isNotEmpty
                            ? _codeCtrl.text.trim()
                            : _nameCtrl.text.trim(),
                      );
                      if (p != null && mounted) {
                        setState(() => _photos.add(p));
                      }
                    },
                    icon: const Icon(LucideIcons.camera, size: 16),
                    label: Text(strings.takePhoto),
                  ),
                ],
              ),
            ],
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

/// Bottom sheet to create or edit a [StorageBin] (Shelf/Box) inside a [StorageRack].
class ManageBinSheet extends StatefulWidget {
  const ManageBinSheet({
    super.key,
    required this.storeId,
    required this.rackId,
    this.existingBin,
  });

  final String storeId;
  final String rackId;
  final StorageBin? existingBin;

  static Future<StorageBin?> show(
    BuildContext context, {
    required String storeId,
    required String rackId,
    StorageBin? existingBin,
  }) {
    return showModalBottomSheet<StorageBin>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => ManageBinSheet(
        storeId: storeId,
        rackId: rackId,
        existingBin: existingBin,
      ),
    );
  }

  @override
  State<ManageBinSheet> createState() => _ManageBinSheetState();
}

class _ManageBinSheetState extends State<ManageBinSheet> {
  final TextEditingController _shelfCtrl = TextEditingController();
  final TextEditingController _codeCtrl = TextEditingController();
  final TextEditingController _capCtrl = TextEditingController();
  late List<String> _photos;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final b = widget.existingBin;
    _shelfCtrl.text = b?.shelfLabel ?? '';
    _codeCtrl.text = b?.binCode ?? '';
    _capCtrl.text = b?.capacityNote ?? '';
    _photos = List<String>.from(b?.photoPaths ?? const <String>[]);
  }

  @override
  void dispose() {
    _shelfCtrl.dispose();
    _codeCtrl.dispose();
    _capCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving) return;
    final shelf = _shelfCtrl.text.trim();
    if (shelf.isEmpty && _codeCtrl.text.trim().isEmpty) {
      setState(() => _error = 'Shelf label or Bin code is required.');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final bin = await context.read<StoreController>().saveBin(
        binId: widget.existingBin?.binId,
        storeId: widget.storeId,
        rackId: widget.rackId,
        shelfLabel: shelf.isEmpty ? _codeCtrl.text.trim() : shelf,
        binCode: _codeCtrl.text.trim(),
        capacityNote: _capCtrl.text.trim(),
        photoPaths: _photos,
      );
      if (mounted) Navigator.of(context).pop(bin);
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
              widget.existingBin == null
                  ? strings.addBinBtn
                  : '${strings.edit} ${strings.binLabel}',
              style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w900),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _shelfCtrl,
              autofocus: widget.existingBin == null,
              decoration: InputDecoration(
                labelText: '${strings.binLabel} (e.g. Shelf 2 / Box 4)',
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _codeCtrl,
              textCapitalization: TextCapitalization.characters,
              decoration: const InputDecoration(
                labelText: 'Bin Code (e.g. RA-S2-B4)',
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _capCtrl,
              decoration: const InputDecoration(
                labelText: 'Capacity / Weight Note (optional)',
              ),
            ),
            if (settings.enablePhotoProofs) ...<Widget>[
              const SizedBox(height: 10),
              Row(
                children: <Widget>[
                  Text(
                    '${strings.photoProofsLabel} (${_photos.length})',
                    style: TextStyle(fontSize: 12.5, color: tokens.muted),
                  ),
                  const Spacer(),
                  TextButton.icon(
                    onPressed: () async {
                      final p = await PhotoProofService.captureAndStamp(
                        source: ImageSource.camera,
                        folderName: 'bins',
                        tag: _codeCtrl.text.trim().isNotEmpty
                            ? _codeCtrl.text.trim()
                            : _shelfCtrl.text.trim(),
                      );
                      if (p != null && mounted) {
                        setState(() => _photos.add(p));
                      }
                    },
                    icon: const Icon(LucideIcons.camera, size: 16),
                    label: Text(strings.takePhoto),
                  ),
                ],
              ),
            ],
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
