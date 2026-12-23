import '../../../core/utils/map_read.dart';

/// Material category supporting bilingual labels, icon keys, and custom additions.
class MaterialCategory {
  final String categoryId;
  final String nameEn;
  final String nameHi;
  final String iconKey;
  final String colorHex;
  final bool isBuiltIn;
  final int sortOrder;
  final int updatedAtMs;

  /// Creates an immutable [MaterialCategory] record.
  const MaterialCategory({
    required this.categoryId,
    required this.nameEn,
    this.nameHi = '',
    this.iconKey = 'boxes',
    this.colorHex = '#16A34A',
    this.isBuiltIn = false,
    this.sortOrder = 0,
    this.updatedAtMs = 0,
  });

  /// Returns the localized category name for [hindi].
  String displayName({bool hindi = false}) =>
      hindi && nameHi.trim().isNotEmpty ? nameHi : nameEn;

  /// Returns the 9 built-in universal material category presets.
  static List<MaterialCategory> builtInPresets() => const <MaterialCategory>[
    MaterialCategory(
      categoryId: 'pipes',
      nameEn: 'Pipes & Plumbing',
      nameHi: 'पाइप और प्लंबिंग',
      iconKey: 'pipe',
      colorHex: '#0EA5E9',
      isBuiltIn: true,
      sortOrder: 0,
    ),
    MaterialCategory(
      categoryId: 'hardware',
      nameEn: 'Hardware & Fasteners',
      nameHi: 'हार्डवेयर और फास्टनर',
      iconKey: 'wrench',
      colorHex: '#F59E0B',
      isBuiltIn: true,
      sortOrder: 1,
    ),
    MaterialCategory(
      categoryId: 'wood_sheets',
      nameEn: 'Sheets / Ply & Wood',
      nameHi: 'शीट / प्लाई और लकड़ी',
      iconKey: 'layers',
      colorHex: '#A16207',
      isBuiltIn: true,
      sortOrder: 2,
    ),
    MaterialCategory(
      categoryId: 'steel_metal',
      nameEn: 'Steel / Metal & Rods',
      nameHi: 'स्टील / लोहा और सरिया',
      iconKey: 'anvil',
      colorHex: '#64748B',
      isBuiltIn: true,
      sortOrder: 3,
    ),
    MaterialCategory(
      categoryId: 'electrical',
      nameEn: 'Electrical & Cable',
      nameHi: 'इलेक्ट्रिकल और केबल',
      iconKey: 'zap',
      colorHex: '#EAB308',
      isBuiltIn: true,
      sortOrder: 4,
    ),
    MaterialCategory(
      categoryId: 'fabric_rolls',
      nameEn: 'Cloth / Fabric & Rolls',
      nameHi: 'कपड़ा / रोल और फैब्रिक',
      iconKey: 'scissors',
      colorHex: '#EC4899',
      isBuiltIn: true,
      sortOrder: 5,
    ),
    MaterialCategory(
      categoryId: 'packaging',
      nameEn: 'Packaging & Consumables',
      nameHi: 'पैकेजिंग और कंज्यूमेबल्स',
      iconKey: 'package',
      colorHex: '#8B5CF6',
      isBuiltIn: true,
      sortOrder: 6,
    ),
    MaterialCategory(
      categoryId: 'tools',
      nameEn: 'Tools & Machinery',
      nameHi: 'औज़ार और मशीनरी',
      iconKey: 'hammer',
      colorHex: '#EF4444',
      isBuiltIn: true,
      sortOrder: 7,
    ),
    MaterialCategory(
      categoryId: 'general',
      nameEn: 'General / Other',
      nameHi: 'सामान्य / अन्य',
      iconKey: 'boxes',
      colorHex: '#16A34A',
      isBuiltIn: true,
      sortOrder: 8,
    ),
  ];

  /// Returns a copy of this category with the given fields replaced.
  MaterialCategory copyWith({
    String? categoryId,
    String? nameEn,
    String? nameHi,
    String? iconKey,
    String? colorHex,
    bool? isBuiltIn,
    int? sortOrder,
    int? updatedAtMs,
  }) {
    return MaterialCategory(
      categoryId: categoryId ?? this.categoryId,
      nameEn: nameEn ?? this.nameEn,
      nameHi: nameHi ?? this.nameHi,
      iconKey: iconKey ?? this.iconKey,
      colorHex: colorHex ?? this.colorHex,
      isBuiltIn: isBuiltIn ?? this.isBuiltIn,
      sortOrder: sortOrder ?? this.sortOrder,
      updatedAtMs: updatedAtMs ?? this.updatedAtMs,
    );
  }

  /// Serializes this category to a Hive/JSON-compatible map.
  Map<String, dynamic> toMap() => <String, dynamic>{
    'categoryId': categoryId,
    'nameEn': nameEn,
    'nameHi': nameHi,
    'iconKey': iconKey,
    'colorHex': colorHex,
    'isBuiltIn': isBuiltIn,
    'sortOrder': sortOrder,
    'updatedAtMs': updatedAtMs,
  };

  /// Reconstructs a [MaterialCategory] defensively from a persisted map.
  static MaterialCategory fromMap(Map<dynamic, dynamic> map) {
    return MaterialCategory(
      categoryId: MapRead.str(map, 'categoryId'),
      nameEn: MapRead.str(map, 'nameEn'),
      nameHi: MapRead.str(map, 'nameHi'),
      iconKey: MapRead.str(map, 'iconKey', 'boxes'),
      colorHex: MapRead.str(map, 'colorHex', '#16A34A'),
      isBuiltIn: MapRead.flag(map, 'isBuiltIn'),
      sortOrder: MapRead.integer(map, 'sortOrder'),
      updatedAtMs: MapRead.integer(map, 'updatedAtMs'),
    );
  }
}
