import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';
import 'package:smart_organizer/core/widgets/express_card.dart';
import 'package:smart_organizer/features/reports_settings/state/settings_controller.dart';
import 'package:smart_organizer/features/stock/data/material_category.dart';
import 'package:smart_organizer/features/stock/state/store_controller.dart';

/// Modal bottom sheet for adding, deleting, and restoring built-in material categories.
class ManageCategoriesSheet extends StatefulWidget {
  const ManageCategoriesSheet({super.key});

  @override
  State<ManageCategoriesSheet> createState() => _ManageCategoriesSheetState();
}

class _ManageCategoriesSheetState extends State<ManageCategoriesSheet> {
  final TextEditingController _enCtrl = TextEditingController();
  final TextEditingController _hiCtrl = TextEditingController();

  @override
  void dispose() {
    _enCtrl.dispose();
    _hiCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final strings = context.watch<SettingsController>().strings;
    final sc = context.watch<StoreController>();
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
              strings.manageCategoriesTitle,
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900),
            ),
            const SizedBox(height: 10),
            Row(
              children: <Widget>[
                Expanded(
                  child: TextField(
                    controller: _enCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Name (English)',
                      isDense: true,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: TextField(
                    controller: _hiCtrl,
                    decoration: const InputDecoration(
                      labelText: 'नाम (Hindi)',
                      isDense: true,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: <Widget>[
                Expanded(
                  child: FilledButton.icon(
                    onPressed: () async {
                      final en = _enCtrl.text.trim();
                      if (en.isEmpty) return;
                      await sc.saveCategory(
                        nameEn: en,
                        nameHi: _hiCtrl.text.trim(),
                        sortOrder: sc.categories.length + 1,
                      );
                      _enCtrl.clear();
                      _hiCtrl.clear();
                    },
                    icon: const Icon(LucideIcons.plus, size: 16),
                    label: Text(strings.add),
                  ),
                ),
                const SizedBox(width: 8),
                OutlinedButton(
                  onPressed: () async {
                    for (final preset in MaterialCategory.builtInPresets()) {
                      if (sc.categoryById(preset.categoryId) == null) {
                        await sc.saveCategory(
                          categoryId: preset.categoryId,
                          nameEn: preset.nameEn,
                          nameHi: preset.nameHi,
                          iconKey: preset.iconKey,
                          colorHex: preset.colorHex,
                          isBuiltIn: true,
                          sortOrder: preset.sortOrder,
                        );
                      }
                    }
                  },
                  child: Text(strings.restoreDefaultCats),
                ),
              ],
            ),
            const SizedBox(height: 12),
            ExpressGroup(
              children: <Widget>[
                for (final cat in sc.categories)
                  ExpressGroupTile(
                    icon: LucideIcons.tag,
                    title: strings.categoryName(cat),
                    subtitle: cat.nameEn,
                    trailing: IconButton(
                      onPressed: sc.categories.length <= 1
                          ? null
                          : () => sc.deleteCategory(cat.categoryId),
                      icon: const Icon(LucideIcons.trash2, size: 17),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
