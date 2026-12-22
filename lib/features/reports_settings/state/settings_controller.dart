import 'package:flutter/material.dart';
import 'package:smart_organizer/app/theme/app_palette.dart';
import 'package:smart_organizer/core/database/local_store.dart';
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

/// Persistent app-wide preferences, business profile, and active location scope.
class SettingsController extends ChangeNotifier {
  /// Sentinel `activeStoreId` representing the unified view across all active stores.
  static const String allLocationsId = '__ALL__';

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
  List<String> _deletedCategoryIds = const <String>[];

  String get languageCode => _languageCode;
  bool get isHindi => _languageCode == 'hi';
  ThemeMode get themeMode => _themeMode;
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
  List<String> get deletedCategoryIds =>
      List<String>.unmodifiable(_deletedCategoryIds);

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
    _deletedCategoryIds = MapRead.strList(map, 'deletedCategoryIds');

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

  /// Updates the default stock measurement unit used when creating variants.
  Future<void> setDefaultUnit(StockUnit unit) async {
    _defaultUnit = unit;
    await LocalStore.writeSetting('defaultUnit', unit.name);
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

    await LocalStore.writeSettingsMap(updates);
    notifyListeners();
  }
}
