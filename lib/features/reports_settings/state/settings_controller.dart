import 'package:flutter/material.dart';
import 'package:smart_organizer/app/theme/app_palette.dart';
import 'package:smart_organizer/core/database/local_store.dart';
import 'package:smart_organizer/core/i18n/app_strings.dart';
import 'package:smart_organizer/core/utils/map_read.dart';
import 'package:smart_organizer/features/stock/data/stock_unit.dart';

/// Workspace classification selected during onboarding or in Settings.
enum BusinessType {
  company,
  shop;

  /// Parses a [BusinessType] safely from a stored string or enum value.
  static BusinessType fromName(
    Object? raw, {
    BusinessType fallback = BusinessType.shop,
  }) => MapRead.enumByName(BusinessType.values, raw, fallback);
}

/// Persistent app-wide preferences, feature toggles, business profile, and active scope.
class SettingsController extends ChangeNotifier {
  /// Sentinel `activeStoreId` representing the unified view across all active stores.
  static const String allLocationsId = '__ALL__';

  /// Default quick-tap quantity preset chips used inside movement sheets.
  static const List<double> defaultQuickQtyPresets = <double>[1, 5, 10, 25];

  String _languageCode = 'en';
  ThemeMode _themeMode = ThemeMode.system;
  Color _accentColor = AppPalette.emerald;
  String _activeStoreId = allLocationsId;
  String _userName = '';
  BusinessType _businessType = BusinessType.shop;
  String _companyName = '';
  bool _appLockEnabled = false;
  bool _onboardingDone = false;
  String _currencySymbol = '\u20B9';
  StockUnit _defaultUnit = StockUnit.pcs;
  String _defaultCustomUnitLabel = '';
  DimensionUnit _defaultDimensionUnit = DimensionUnit.inch;
  double _defaultMinStockAlert = 0.0;
  List<double> _quickQtyPresets = defaultQuickQtyPresets;
  List<String> _deletedCategoryIds = const <String>[];

  // Modular feature ON/OFF toggles controllable from SettingsPage.
  bool _enableLocationsHierarchy = true;
  bool _enableSizeVariants = true;
  bool _enablePhotoProofs = true;
  bool _enablePartyKhata = true;
  bool _enableReorderChecklist = true;
  bool _enableQrScanner = true;
  bool _enableLanSync = true;
  bool _enablePdfReports = true;
  bool _enablePricingValuation = true;
  bool _enableOffcutTracking = true;
  bool _enableDimensionFitSearch = true;
  bool _enableDrawingRefField = true;
  bool _requirePartyOnOut = false;
  bool _autoAddLowStockReorder = false;
  bool _compactView = false;

  String get languageCode => _languageCode;
  bool get isHindi => _languageCode == 'hi';
  AppStrings get strings => AppStrings(isHindi);
  ThemeMode get themeMode => _themeMode;
  int get themeModeIndex => switch (_themeMode) {
    ThemeMode.system => 0,
    ThemeMode.light => 1,
    ThemeMode.dark => 2,
  };
  Color get accentColor => _accentColor;
  int get accentColorValue => _accentColor.toARGB32();
  String get activeStoreId => _activeStoreId;
  bool get isAllLocationsSelected =>
      _activeStoreId.isEmpty || _activeStoreId == allLocationsId;
  String get userName => _userName;
  BusinessType get businessType => _businessType;
  String get companyName => _companyName;
  bool get appLockEnabled => _appLockEnabled;
  bool get onboardingDone => _onboardingDone;
  String get currencySymbol => _currencySymbol;
  StockUnit get defaultUnit => _defaultUnit;
  String get defaultCustomUnitLabel => _defaultCustomUnitLabel;
  DimensionUnit get defaultDimensionUnit => _defaultDimensionUnit;
  double get defaultMinStockAlert => _defaultMinStockAlert;
  List<double> get quickQtyPresets =>
      List<double>.unmodifiable(_quickQtyPresets);
  List<String> get deletedCategoryIds =>
      List<String>.unmodifiable(_deletedCategoryIds);

  bool get enableLocationsHierarchy => _enableLocationsHierarchy;
  bool get enableSizeVariants => _enableSizeVariants;
  bool get enablePhotoProofs => _enablePhotoProofs;
  bool get enablePartyKhata => _enablePartyKhata;
  bool get enableReorderChecklist => _enableReorderChecklist;
  bool get enableQrScanner => _enableQrScanner;
  bool get enableLanSync => _enableLanSync;
  bool get enablePdfReports => _enablePdfReports;
  bool get enablePricingValuation => _enablePricingValuation;
  bool get enableOffcutTracking => _enableOffcutTracking;
  bool get enableDimensionFitSearch => _enableDimensionFitSearch;
  bool get enableDrawingRefField => _enableDrawingRefField;
  bool get requirePartyOnOut => _requirePartyOnOut;
  bool get autoAddLowStockReorder => _autoAddLowStockReorder;
  bool get compactView => _compactView;

  /// Loads persisted settings defensively from [LocalStore.settingsBox].
  void load() {
    final map = LocalStore.readSettingsMap();

    final rawLang = MapRead.str(map, 'languageCode', 'en').trim().toLowerCase();
    _languageCode = rawLang == 'hi' ? 'hi' : 'en';

    _themeMode = MapRead.enumByName(
      ThemeMode.values,
      map['themeMode'],
      ThemeMode.system,
    );

    final rawColor = MapRead.integer(
      map,
      'accentColorValue',
      AppPalette.emerald.toARGB32(),
    );
    _accentColor = rawColor == 0 ? AppPalette.emerald : Color(rawColor);

    final rawStoreId = MapRead.str(map, 'activeStoreId').trim();
    _activeStoreId = rawStoreId.isEmpty ? allLocationsId : rawStoreId;

    _userName = MapRead.str(map, 'userName');
    _businessType = BusinessType.fromName(map['businessType']);
    _companyName = MapRead.str(map, 'companyName');
    _appLockEnabled = MapRead.flag(map, 'appLockEnabled');
    _onboardingDone = MapRead.flag(map, 'onboardingDone');

    final rawCurrency = MapRead.str(map, 'currencySymbol', '\u20B9').trim();
    _currencySymbol = rawCurrency.isEmpty ? '\u20B9' : rawCurrency;

    _defaultUnit = StockUnit.fromName(map['defaultUnit']);
    _defaultCustomUnitLabel = MapRead.str(map, 'defaultCustomUnitLabel');
    _defaultDimensionUnit = DimensionUnit.fromName(map['defaultDimensionUnit']);
    _defaultMinStockAlert = MapRead.dbl(
      map,
      'defaultMinStockAlert',
    ).clamp(0.0, 1000000.0);
    _quickQtyPresets = _parsePresets(map['quickQtyPresets']);
    _deletedCategoryIds = MapRead.strList(map, 'deletedCategoryIds');

    _enableLocationsHierarchy = MapRead.flag(
      map,
      'enableLocationsHierarchy',
      true,
    );
    _enableSizeVariants = MapRead.flag(map, 'enableSizeVariants', true);
    _enablePhotoProofs = MapRead.flag(map, 'enablePhotoProofs', true);
    _enablePartyKhata = MapRead.flag(map, 'enablePartyKhata', true);
    _enableReorderChecklist = MapRead.flag(map, 'enableReorderChecklist', true);
    _enableQrScanner = MapRead.flag(map, 'enableQrScanner', true);
    _enableLanSync = MapRead.flag(map, 'enableLanSync', true);
    _enablePdfReports = MapRead.flag(map, 'enablePdfReports', true);
    _enablePricingValuation = MapRead.flag(map, 'enablePricingValuation', true);
    _enableOffcutTracking = MapRead.flag(map, 'enableOffcutTracking', true);
    _enableDimensionFitSearch = MapRead.flag(
      map,
      'enableDimensionFitSearch',
      true,
    );
    _enableDrawingRefField = MapRead.flag(map, 'enableDrawingRefField', true);
    _requirePartyOnOut = MapRead.flag(map, 'requirePartyOnOut', false);
    _autoAddLowStockReorder = MapRead.flag(
      map,
      'autoAddLowStockReorder',
      false,
    );
    _compactView = MapRead.flag(map, 'compactView', false);

    notifyListeners();
  }

  /// Switches the live UI language (`'en'` or `'hi'`).
  Future<void> setLanguage(String languageCode) async {
    final normalized = languageCode.trim().toLowerCase() == 'hi' ? 'hi' : 'en';
    _languageCode = normalized;
    await LocalStore.writeSetting('languageCode', normalized);
    notifyListeners();
  }

  /// Updates light, dark, or system theme mode.
  Future<void> setThemeMode(ThemeMode mode) async {
    _themeMode = mode;
    await LocalStore.writeSetting('themeMode', mode.name);
    notifyListeners();
  }

  /// Updates theme mode using a segmented index (`0: system`, `1: light`, `2: dark`).
  Future<void> setThemeModeIndex(int index) async {
    final mode = switch (index) {
      1 => ThemeMode.light,
      2 => ThemeMode.dark,
      _ => ThemeMode.system,
    };
    await setThemeMode(mode);
  }

  /// Updates the active accent color from [AppPalette.accentOptions].
  Future<void> setAccentColor(Color color) async {
    _accentColor = color;
    await LocalStore.writeSetting('accentColorValue', color.toARGB32());
    notifyListeners();
  }

  /// Sets the active location scope (`allLocationsId` or a specific `storeId`).
  Future<void> setActiveStoreId(String storeId) async {
    final trimmed = storeId.trim();
    _activeStoreId = trimmed.isEmpty ? allLocationsId : trimmed;
    await LocalStore.writeSetting('activeStoreId', _activeStoreId);
    notifyListeners();
  }

  /// Updates the workspace business profile ([BusinessType], business name, and optional user name).
  Future<void> setBusinessProfile({
    required BusinessType businessType,
    required String businessName,
    String? userName,
  }) async {
    _businessType = businessType;
    _companyName = businessName.trim();
    final updates = <String, dynamic>{
      'businessType': businessType.name,
      'companyName': _companyName,
    };
    if (userName != null) {
      _userName = userName.trim();
      updates['userName'] = _userName;
    }
    await LocalStore.writeSettingsMap(updates);
    notifyListeners();
  }

  /// Enables or disables biometric/PIN app lock protection.
  Future<void> setAppLock(bool enabled) async {
    _appLockEnabled = enabled;
    await LocalStore.writeSetting('appLockEnabled', enabled);
    notifyListeners();
  }

  /// Updates the default stock measurement unit and optional custom label.
  Future<void> setDefaultUnit(StockUnit unit, {String? customLabel}) async {
    _defaultUnit = unit;
    final updates = <String, dynamic>{'defaultUnit': unit.name};
    if (customLabel != null) {
      _defaultCustomUnitLabel = customLabel.trim();
      updates['defaultCustomUnitLabel'] = _defaultCustomUnitLabel;
    }
    await LocalStore.writeSettingsMap(updates);
    notifyListeners();
  }

  /// Updates the default physical dimension unit (`inch`, `ft`, `mm`, `cm`, `m`).
  Future<void> setDefaultDimensionUnit(DimensionUnit unit) async {
    _defaultDimensionUnit = unit;
    await LocalStore.writeSetting('defaultDimensionUnit', unit.name);
    notifyListeners();
  }

  /// Sets the default low-stock alert threshold pre-filled on new items/variants.
  Future<void> setDefaultMinStockAlert(double value) async {
    final safe = (!value.isFinite || value < 0) ? 0.0 : value;
    _defaultMinStockAlert = safe;
    await LocalStore.writeSetting('defaultMinStockAlert', safe);
    notifyListeners();
  }

  /// Sets the display currency symbol used in the UI (`₹`, `Rs.`, `$`, etc.).
  Future<void> setCurrencySymbol(String symbol) async {
    final trimmed = symbol.trim();
    _currencySymbol = trimmed.isEmpty ? '\u20B9' : trimmed;
    await LocalStore.writeSetting('currencySymbol', _currencySymbol);
    notifyListeners();
  }

  /// Updates the customizable quick-tap movement quantity presets.
  Future<void> setQuickQtyPresets(List<double> presets) async {
    final valid =
        presets
            .where((p) => p.isFinite && p > 0)
            .toSet()
            .toList(growable: false)
          ..sort();
    _quickQtyPresets = valid.isEmpty ? defaultQuickQtyPresets : valid;
    await LocalStore.writeSetting('quickQtyPresets', _quickQtyPresets);
    notifyListeners();
  }

  /// Sets a modular feature toggle by key and persists immediately.
  Future<void> setFeatureFlag(String key, bool value) async {
    switch (key) {
      case 'enableLocationsHierarchy':
        _enableLocationsHierarchy = value;
      case 'enableSizeVariants':
        _enableSizeVariants = value;
      case 'enablePhotoProofs':
        _enablePhotoProofs = value;
      case 'enablePartyKhata':
        _enablePartyKhata = value;
      case 'enableReorderChecklist':
        _enableReorderChecklist = value;
      case 'enableQrScanner':
        _enableQrScanner = value;
      case 'enableLanSync':
        _enableLanSync = value;
      case 'enablePdfReports':
        _enablePdfReports = value;
      case 'enablePricingValuation':
        _enablePricingValuation = value;
      case 'enableOffcutTracking':
        _enableOffcutTracking = value;
      case 'enableDimensionFitSearch':
        _enableDimensionFitSearch = value;
      case 'enableDrawingRefField':
        _enableDrawingRefField = value;
      case 'requirePartyOnOut':
        _requirePartyOnOut = value;
      case 'autoAddLowStockReorder':
        _autoAddLowStockReorder = value;
      case 'compactView':
        _compactView = value;
      default:
        return;
    }
    await LocalStore.writeSetting(key, value);
    notifyListeners();
  }

  /// Resets all modular feature toggles and system behavior defaults without deleting inventory data.
  Future<void> resetFeatureDefaults() async {
    _enableLocationsHierarchy = true;
    _enableSizeVariants = true;
    _enablePhotoProofs = true;
    _enablePartyKhata = true;
    _enableReorderChecklist = true;
    _enableQrScanner = true;
    _enableLanSync = true;
    _enablePdfReports = true;
    _enablePricingValuation = true;
    _enableOffcutTracking = true;
    _enableDimensionFitSearch = true;
    _enableDrawingRefField = true;
    _requirePartyOnOut = false;
    _autoAddLowStockReorder = false;
    _compactView = false;
    _defaultDimensionUnit = DimensionUnit.inch;
    _defaultMinStockAlert = 0.0;
    _quickQtyPresets = defaultQuickQtyPresets;

    await LocalStore.writeSettingsMap(<String, dynamic>{
      'enableLocationsHierarchy': true,
      'enableSizeVariants': true,
      'enablePhotoProofs': true,
      'enablePartyKhata': true,
      'enableReorderChecklist': true,
      'enableQrScanner': true,
      'enableLanSync': true,
      'enablePdfReports': true,
      'enablePricingValuation': true,
      'enableOffcutTracking': true,
      'enableDimensionFitSearch': true,
      'enableDrawingRefField': true,
      'requirePartyOnOut': false,
      'autoAddLowStockReorder': false,
      'compactView': false,
      'defaultDimensionUnit': DimensionUnit.inch.name,
      'defaultMinStockAlert': 0.0,
      'quickQtyPresets': defaultQuickQtyPresets,
    });
    notifyListeners();
  }

  /// Applies either the fabrication workshop preset or a simplified general-store preset.
  Future<void> applyShopPreset({required bool workshopMode}) async {
    final Map<String, dynamic> updates;
    if (workshopMode) {
      _defaultDimensionUnit = DimensionUnit.mm;
      _enableLocationsHierarchy = true;
      _enableSizeVariants = true;
      _enablePhotoProofs = true;
      _enableOffcutTracking = true;
      _enableDimensionFitSearch = true;
      _enableDrawingRefField = true;
      updates = <String, dynamic>{
        'defaultDimensionUnit': DimensionUnit.mm.name,
        'enableLocationsHierarchy': true,
        'enableSizeVariants': true,
        'enablePhotoProofs': true,
        'enableOffcutTracking': true,
        'enableDimensionFitSearch': true,
        'enableDrawingRefField': true,
      };
    } else {
      _enableOffcutTracking = false;
      _enableDimensionFitSearch = false;
      _enableDrawingRefField = false;
      _enableLocationsHierarchy = true;
      _enablePartyKhata = true;
      _enableReorderChecklist = true;
      _enableQrScanner = true;
      updates = <String, dynamic>{
        'enableOffcutTracking': false,
        'enableDimensionFitSearch': false,
        'enableDrawingRefField': false,
        'enableLocationsHierarchy': true,
        'enablePartyKhata': true,
        'enableReorderChecklist': true,
        'enableQrScanner': true,
      };
    }
    await LocalStore.writeSettingsMap(updates);
    notifyListeners();
  }

  /// Records a globally deleted category ID for future sync & seed suppression.
  Future<void> addDeletedCategoryId(String categoryId) async {
    await mergeDeletedCategoryIds(<String>[categoryId]);
  }

  /// Replaces globally deleted category IDs cleanly in [settingsBox].
  Future<void> setDeletedCategoryIds(Iterable<String> ids) async {
    final normalized = <String>{
      ...ids.map((e) => e.trim()).where((e) => e.isNotEmpty),
    }.toList()..sort();
    _deletedCategoryIds = List<String>.unmodifiable(normalized);
    await LocalStore.writeDeletedCategoryIds(_deletedCategoryIds);
    notifyListeners();
  }

  /// Merges globally deleted category IDs cleanly into [settingsBox].
  Future<void> mergeDeletedCategoryIds(Iterable<String> ids) async {
    await setDeletedCategoryIds(<String>[..._deletedCategoryIds, ...ids]);
  }

  /// Removes [categoryId] from global `deletedCategoryIds` when restored/re-saved.
  Future<void> removeDeletedCategoryId(String categoryId) async {
    if (!_deletedCategoryIds.contains(categoryId)) return;
    await setDeletedCategoryIds(
      _deletedCategoryIds.where((id) => id != categoryId),
    );
  }

  /// Completes onboarding, optionally persisting profile, language, default unit, and active store.
  Future<void> completeOnboarding({
    BusinessType? businessType,
    String? businessName,
    String? userName,
    String? activeStoreId,
    String? languageCode,
    StockUnit? defaultUnit,
    String? defaultCustomUnitLabel,
    bool? enableLocationsHierarchy,
    bool? enableSizeVariants,
    bool? enablePricingValuation,
  }) async {
    final updates = <String, dynamic>{'onboardingDone': true};
    _onboardingDone = true;

    if (businessType != null) {
      _businessType = businessType;
      updates['businessType'] = businessType.name;
    }
    if (businessName != null) {
      _companyName = businessName.trim();
      updates['companyName'] = _companyName;
    }
    if (userName != null) {
      _userName = userName.trim();
      updates['userName'] = _userName;
    }
    if (activeStoreId != null) {
      final trimmed = activeStoreId.trim();
      _activeStoreId = trimmed.isEmpty ? allLocationsId : trimmed;
      updates['activeStoreId'] = _activeStoreId;
    }
    if (languageCode != null) {
      final normalized = languageCode.trim().toLowerCase() == 'hi'
          ? 'hi'
          : 'en';
      _languageCode = normalized;
      updates['languageCode'] = normalized;
    }
    if (defaultUnit != null) {
      _defaultUnit = defaultUnit;
      updates['defaultUnit'] = defaultUnit.name;
    }
    if (defaultCustomUnitLabel != null) {
      _defaultCustomUnitLabel = defaultCustomUnitLabel.trim();
      updates['defaultCustomUnitLabel'] = _defaultCustomUnitLabel;
    }
    if (enableLocationsHierarchy != null) {
      _enableLocationsHierarchy = enableLocationsHierarchy;
      updates['enableLocationsHierarchy'] = enableLocationsHierarchy;
    }
    if (enableSizeVariants != null) {
      _enableSizeVariants = enableSizeVariants;
      updates['enableSizeVariants'] = enableSizeVariants;
    }
    if (enablePricingValuation != null) {
      _enablePricingValuation = enablePricingValuation;
      updates['enablePricingValuation'] = enablePricingValuation;
    }

    await LocalStore.writeSettingsMap(updates);
    notifyListeners();
  }

  static List<double> _parsePresets(Object? raw) {
    if (raw is! Iterable) return defaultQuickQtyPresets;
    final parsed = <double>[];
    for (final item in raw) {
      if (item is num) {
        final v = item.toDouble();
        if (v.isFinite && v > 0 && !parsed.contains(v)) {
          parsed.add(v);
        }
      }
    }
    if (parsed.isEmpty) return defaultQuickQtyPresets;
    parsed.sort();
    return List<double>.unmodifiable(parsed);
  }
}
