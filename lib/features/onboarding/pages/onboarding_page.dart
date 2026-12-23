import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:smart_organizer/app/theme/app_tokens.dart';
import 'package:smart_organizer/core/i18n/app_strings.dart';
import 'package:smart_organizer/core/motion/express_motion.dart';
import 'package:smart_organizer/core/widgets/express_card.dart';
import 'package:smart_organizer/features/onboarding/widgets/onboarding_chrome.dart';
import 'package:smart_organizer/features/onboarding/widgets/onboarding_steps.dart';
import 'package:smart_organizer/features/reports_settings/state/settings_controller.dart';
import 'package:smart_organizer/features/stock/data/material_category.dart';
import 'package:smart_organizer/features/stock/data/stock_unit.dart';
import 'package:smart_organizer/features/stock/state/store_controller.dart';

/// Full 4-step swipeable onboarding supporting Create Company / Create Shop and multi-location raw material stores.
class OnboardingPage extends StatefulWidget {
  const OnboardingPage({super.key});

  @override
  State<OnboardingPage> createState() => _OnboardingPageState();
}

class _OnboardingPageState extends State<OnboardingPage> {
  static const int _lastPage = 3;

  final PageController _pageController = PageController();
  final TextEditingController _businessNameCtrl = TextEditingController();
  final TextEditingController _ownerNameCtrl = TextEditingController();
  final TextEditingController _placeNameCtrl = TextEditingController();
  final TextEditingController _placeCodeCtrl = TextEditingController();

  int _page = 0;
  bool _saving = false;
  BusinessType _businessType = BusinessType.company;
  late List<StoreDraft> _places;
  late Set<String> _selectedCategoryIds;
  StockUnit _defaultUnit = StockUnit.pcs;
  bool _enableLocations = true;
  bool _enableSizes = true;
  bool _enablePricing = true;

  @override
  void initState() {
    super.initState();
    _places = _defaultPlacesFor(_businessType);
    _selectedCategoryIds = MaterialCategory.builtInPresets()
        .map((c) => c.categoryId)
        .toSet();
  }

  @override
  void dispose() {
    _pageController.dispose();
    _businessNameCtrl.dispose();
    _ownerNameCtrl.dispose();
    _placeNameCtrl.dispose();
    _placeCodeCtrl.dispose();
    super.dispose();
  }

  List<StoreDraft> _defaultPlacesFor(BusinessType type) {
    return switch (type) {
      BusinessType.company => const <StoreDraft>[
        StoreDraft(
          name: 'Main Raw Material Godown',
          code: 'MAIN',
          addressNote: 'Primary Store',
        ),
        StoreDraft(
          name: 'Production Floor Store',
          code: 'PROD',
          addressNote: 'Shop Floor Bay',
        ),
      ],
      BusinessType.shop => const <StoreDraft>[
        StoreDraft(
          name: 'Shop Counter & Racks',
          code: 'SHOP',
          addressNote: 'Front Counter',
        ),
        StoreDraft(
          name: 'Back Godown',
          code: 'GDN',
          addressNote: 'Bulk Storage',
        ),
      ],
    };
  }

  List<StoreDraft> _presetSuggestionsFor(BusinessType type, bool hindi) {
    return switch (type) {
      BusinessType.company => <StoreDraft>[
        StoreDraft(
          name: hindi ? 'कटिंग / फैब्रिकेशन बे' : 'Cutting / Fabrication Bay',
          code: 'CUT',
        ),
        StoreDraft(
          name: hindi ? 'तैयार माल गोदाम' : 'Finished Goods Store',
          code: 'FIN',
        ),
        StoreDraft(
          name: hindi ? 'स्क्रैप व बचा टुकड़ा यार्ड' : 'Scrap & Offcut Yard',
          code: 'SCRP',
        ),
        StoreDraft(
          name: hindi ? 'वेल्डिंग / असेंबली सेक्शन' : 'Welding & Assembly Bay',
          code: 'WELD',
        ),
        StoreDraft(
          name: hindi ? 'टूल रूम व स्पेयर' : 'Tool Room & Spares',
          code: 'TOOL',
        ),
      ],
      BusinessType.shop => <StoreDraft>[
        StoreDraft(
          name: hindi ? 'ऊपरी / बेसमेंट स्टोर' : 'Upper / Basement Store',
          code: 'UPR',
        ),
        StoreDraft(
          name: hindi ? 'डिस्प्ले रैक एरिया' : 'Display Rack Area',
          code: 'DISP',
        ),
        StoreDraft(
          name: hindi ? 'बल्क रिजर्व गोदाम' : 'Bulk Reserve Godown',
          code: 'BLK',
        ),
      ],
    };
  }

  void _onBusinessTypeChanged(BusinessType next) {
    if (_businessType == next) return;
    setState(() {
      _businessType = next;
      _places = _defaultPlacesFor(next);
    });
  }

  void _addCustomPlace() {
    final name = _placeNameCtrl.text.trim();
    if (name.isEmpty) return;
    final code = _placeCodeCtrl.text.trim().toUpperCase();
    final duplicate = _places.any(
      (p) => p.name.trim().toLowerCase() == name.toLowerCase(),
    );
    if (duplicate) {
      _placeNameCtrl.clear();
      _placeCodeCtrl.clear();
      return;
    }
    setState(() {
      _places = <StoreDraft>[..._places, StoreDraft(name: name, code: code)];
      _placeNameCtrl.clear();
      _placeCodeCtrl.clear();
    });
  }

  void _togglePresetPlace(StoreDraft preset) {
    final existingIdx = _places.indexWhere(
      (p) =>
          p.code.toUpperCase() == preset.code.toUpperCase() ||
          p.name.toLowerCase() == preset.name.toLowerCase(),
    );
    setState(() {
      if (existingIdx >= 0) {
        if (_places.length > 1) {
          final updated = List<StoreDraft>.from(_places)..removeAt(existingIdx);
          _places = updated;
        }
      } else {
        _places = <StoreDraft>[..._places, preset];
      }
    });
  }

  void _removePlaceAt(int index, AppStrings strings) {
    if (_places.length <= 1) {
      AppToast.show(context, strings.atLeastOnePlaceError, isError: true);
      return;
    }
    setState(() {
      final updated = List<StoreDraft>.from(_places)..removeAt(index);
      _places = updated;
    });
  }

  void _goTo(int page) {
    HapticFeedback.lightImpact();
    _pageController.animateToPage(
      page.clamp(0, _lastPage),
      duration: Express.normal,
      curve: Express.settle,
    );
  }

  Future<void> _finish({bool skip = false}) async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      final settings = context.read<SettingsController>();
      final storeCtrl = context.read<StoreController>();

      final drafts = skip
          ? const <StoreDraft>[StoreDraft(name: 'Main Store', code: 'MAIN')]
          : (_places.isNotEmpty
                ? _places
                : const <StoreDraft>[
                    StoreDraft(name: 'Main Store', code: 'MAIN'),
                  ]);

      var existingStores = storeCtrl.activeStores;
      if (existingStores.isEmpty) {
        existingStores = await storeCtrl.createMultipleStores(drafts);
      }

      if (!skip) {
        for (final preset in MaterialCategory.builtInPresets()) {
          if (!_selectedCategoryIds.contains(preset.categoryId)) {
            await storeCtrl.deleteCategory(preset.categoryId);
          }
        }
      }

      final activeId = existingStores.length > 1
          ? SettingsController.allLocationsId
          : existingStores.first.storeId;

      final defaultBusinessName = _businessType == BusinessType.company
          ? (settings.isHindi ? 'मेरी कंपनी' : 'My Company')
          : (settings.isHindi ? 'मेरी दुकान' : 'My Shop');

      await settings.completeOnboarding(
        languageCode: settings.languageCode,
        businessType: skip ? BusinessType.shop : _businessType,
        businessName: skip
            ? ''
            : (_businessNameCtrl.text.trim().isEmpty
                  ? defaultBusinessName
                  : _businessNameCtrl.text.trim()),
        userName: skip ? '' : _ownerNameCtrl.text.trim(),
        activeStoreId: activeId,
        defaultUnit: skip ? StockUnit.pcs : _defaultUnit,
        enableLocationsHierarchy: skip ? true : _enableLocations,
        enableSizeVariants: skip ? true : _enableSizes,
        enablePricingValuation: skip ? true : _enablePricing,
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsController>();
    final strings = settings.strings;
    final accent = context.colors.primary;
    final tokens = context.tokens;

    return Scaffold(
      body: Stack(
        children: <Widget>[
          Positioned.fill(
            child: OnboardingAmbientGlow(accent: accent, step: _page),
          ),
          SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 560),
                child: Column(
                  children: <Widget>[
                    OnboardingTopProgressBar(
                      page: _page,
                      last: _lastPage,
                      accent: accent,
                      languageCode: settings.languageCode,
                      skipLabel: strings.skip,
                      onToggleLang: () =>
                          settings.setLanguage(settings.isHindi ? 'en' : 'hi'),
                      onSkip: () => _finish(skip: true),
                    ),
                    Expanded(
                      child: PageView(
                        controller: _pageController,
                        physics: const BouncingScrollPhysics(),
                        onPageChanged: (p) => setState(() => _page = p),
                        children: <Widget>[
                          OnboardingWelcomeStep(
                            strings: strings,
                            accent: accent,
                            tokens: tokens,
                            languageCode: settings.languageCode,
                            onSelectLang: settings.setLanguage,
                          ),
                          OnboardingBusinessTypeStep(
                            strings: strings,
                            accent: accent,
                            tokens: tokens,
                            businessType: _businessType,
                            businessNameCtrl: _businessNameCtrl,
                            ownerNameCtrl: _ownerNameCtrl,
                            onSelectType: _onBusinessTypeChanged,
                          ),
                          OnboardingMultiLocationsStep(
                            strings: strings,
                            accent: accent,
                            tokens: tokens,
                            businessType: _businessType,
                            places: _places,
                            presets: _presetSuggestionsFor(
                              _businessType,
                              strings.hindi,
                            ),
                            placeNameCtrl: _placeNameCtrl,
                            placeCodeCtrl: _placeCodeCtrl,
                            onAddCustom: _addCustomPlace,
                            onTogglePreset: _togglePresetPlace,
                            onRemoveAt: (idx) => _removePlaceAt(idx, strings),
                          ),
                          OnboardingCategoriesUnitsStep(
                            strings: strings,
                            accent: accent,
                            tokens: tokens,
                            selectedCategoryIds: _selectedCategoryIds,
                            defaultUnit: _defaultUnit,
                            enableLocations: _enableLocations,
                            enableSizes: _enableSizes,
                            enablePricing: _enablePricing,
                            onToggleCategory: (id) {
                              setState(() {
                                if (_selectedCategoryIds.contains(id)) {
                                  if (_selectedCategoryIds.length > 1) {
                                    _selectedCategoryIds.remove(id);
                                  }
                                } else {
                                  _selectedCategoryIds.add(id);
                                }
                              });
                            },
                            onSelectUnit: (u) =>
                                setState(() => _defaultUnit = u),
                            onToggleLocations: (v) =>
                                setState(() => _enableLocations = v),
                            onToggleSizes: (v) =>
                                setState(() => _enableSizes = v),
                            onTogglePricing: (v) =>
                                setState(() => _enablePricing = v),
                          ),
                        ],
                      ),
                    ),
                    OnboardingBottomNav(
                      page: _page,
                      lastPage: _lastPage,
                      saving: _saving,
                      accent: accent,
                      tokens: tokens,
                      ctaLabel: _page == _lastPage
                          ? strings.startOrganizing
                          : strings.next,
                      onBack: () => _goTo(_page - 1),
                      onNext: () =>
                          _page == _lastPage ? _finish() : _goTo(_page + 1),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
