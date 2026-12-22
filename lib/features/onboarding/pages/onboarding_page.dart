import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';
import 'package:smart_organizer/app/theme/app_tokens.dart';
import 'package:smart_organizer/core/i18n/app_strings.dart';
import 'package:smart_organizer/core/motion/express_motion.dart';
import 'package:smart_organizer/core/widgets/express_card.dart';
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
            child: _AmbientGlow(accent: accent, step: _page),
          ),
          SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 560),
                child: Column(
                  children: <Widget>[
                    _TopProgressBar(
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
                          _WelcomeLanguageStep(
                            strings: strings,
                            accent: accent,
                            tokens: tokens,
                            languageCode: settings.languageCode,
                            onSelectLang: settings.setLanguage,
                          ),
                          _BusinessTypeStep(
                            strings: strings,
                            accent: accent,
                            tokens: tokens,
                            businessType: _businessType,
                            businessNameCtrl: _businessNameCtrl,
                            ownerNameCtrl: _ownerNameCtrl,
                            onSelectType: _onBusinessTypeChanged,
                          ),
                          _MultiLocationsStep(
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
                          _CategoriesUnitsReadyStep(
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
                    Padding(
                      padding: const EdgeInsets.fromLTRB(22, 8, 22, 20),
                      child: Row(
                        children: <Widget>[
                          AnimatedSize(
                            duration: Express.quick,
                            curve: Express.settle,
                            child: _page == 0
                                ? const SizedBox.shrink()
                                : Padding(
                                    padding: const EdgeInsets.only(right: 12),
                                    child: ExpressSquish(
                                      haptic: true,
                                      onTap: () => _goTo(_page - 1),
                                      child: Container(
                                        width: 54,
                                        height: 54,
                                        decoration: BoxDecoration(
                                          color: context
                                              .colors
                                              .surfaceContainerHigh,
                                          shape: BoxShape.circle,
                                          border: Border.all(
                                            color: tokens.cardBorder,
                                          ),
                                        ),
                                        child: Icon(
                                          LucideIcons.arrowLeft,
                                          size: 20,
                                          color: context.colors.onSurface,
                                        ),
                                      ),
                                    ),
                                  ),
                          ),
                          Expanded(
                            child: ExpressSquish(
                              haptic: true,
                              onTap: _saving
                                  ? null
                                  : () => _page == _lastPage
                                        ? _finish()
                                        : _goTo(_page + 1),
                              child: Container(
                                height: 54,
                                alignment: Alignment.center,
                                decoration: BoxDecoration(
                                  color: accent,
                                  borderRadius: BorderRadius.circular(18),
                                  boxShadow: <BoxShadow>[
                                    BoxShadow(
                                      color: accent.withValues(alpha: 0.28),
                                      blurRadius: 18,
                                      offset: const Offset(0, 6),
                                    ),
                                  ],
                                ),
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                  ),
                                  child: _saving
                                      ? SizedBox(
                                          width: 22,
                                          height: 22,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2.5,
                                            color: context.colors.onPrimary,
                                          ),
                                        )
                                      : FittedBox(
                                          fit: BoxFit.scaleDown,
                                          child: Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: <Widget>[
                                              Text(
                                                _page == _lastPage
                                                    ? strings.startOrganizing
                                                    : strings.next,
                                                style: TextStyle(
                                                  fontSize: 15.5,
                                                  fontWeight: FontWeight.w800,
                                                  color:
                                                      context.colors.onPrimary,
                                                ),
                                              ),
                                              const SizedBox(width: 8),
                                              Icon(
                                                _page == _lastPage
                                                    ? LucideIcons.check
                                                    : LucideIcons.arrowRight,
                                                size: 18,
                                                color: context.colors.onPrimary,
                                              ),
                                            ],
                                          ),
                                        ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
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

class _AmbientGlow extends StatelessWidget {
  const _AmbientGlow({required this.accent, required this.step});

  final Color accent;
  final int step;

  @override
  Widget build(BuildContext context) {
    final shift = (step - 1.5) * 0.28;
    return IgnorePointer(
      child: AnimatedContainer(
        duration: Express.normal,
        curve: Express.settle,
        decoration: BoxDecoration(
          gradient: RadialGradient(
            center: Alignment(shift.clamp(-0.6, 0.6), -0.75),
            radius: 1.05,
            colors: <Color>[
              accent.withValues(alpha: 0.16),
              accent.withValues(alpha: 0.03),
              Colors.transparent,
            ],
          ),
        ),
      ),
    );
  }
}

class _TopProgressBar extends StatelessWidget {
  const _TopProgressBar({
    required this.page,
    required this.last,
    required this.accent,
    required this.languageCode,
    required this.skipLabel,
    required this.onToggleLang,
    required this.onSkip,
  });

  final int page;
  final int last;
  final Color accent;
  final String languageCode;
  final String skipLabel;
  final VoidCallback onToggleLang;
  final VoidCallback onSkip;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 12, 16, 8),
      child: Row(
        children: <Widget>[
          for (var i = 0; i <= last; i++)
            AnimatedContainer(
              duration: Express.quick,
              curve: Express.settle,
              margin: const EdgeInsets.only(right: 6),
              height: 6,
              width: i == page ? 28 : 10,
              decoration: BoxDecoration(
                color: i <= page
                    ? accent
                    : tokens.muted.withValues(alpha: 0.25),
                borderRadius: BorderRadius.circular(4),
              ),
            ),
          const Spacer(),
          TextButton(
            onPressed: onToggleLang,
            child: Text(languageCode == 'hi' ? 'EN' : 'हिंदी'),
          ),
          TextButton(onPressed: onSkip, child: Text(skipLabel)),
        ],
      ),
    );
  }
}

class _WelcomeLanguageStep extends StatelessWidget {
  const _WelcomeLanguageStep({
    required this.strings,
    required this.accent,
    required this.tokens,
    required this.languageCode,
    required this.onSelectLang,
  });

  final AppStrings strings;
  final Color accent;
  final AppTokens tokens;
  final String languageCode;
  final ValueChanged<String> onSelectLang;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(22, 16, 22, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: tokens.inStock.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: tokens.inStock.withValues(alpha: 0.35)),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Icon(LucideIcons.shieldCheck, size: 15, color: tokens.inStock),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    strings.onboardingBadge,
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w800,
                      color: tokens.inStock,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(
              color: accent.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Icon(LucideIcons.boxes, size: 32, color: accent),
          ),
          const SizedBox(height: 18),
          Text(
            strings.onboardingLangTitle,
            style: const TextStyle(
              fontSize: 28,
              fontWeight: FontWeight.w900,
              letterSpacing: -0.6,
              height: 1.15,
            ),
          ),
          const SizedBox(height: 10),
          Text(
            strings.onboardingLangDesc,
            style: TextStyle(
              fontSize: 14.5,
              height: 1.45,
              color: tokens.muted,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 22),
          Row(
            children: <Widget>[
              Expanded(
                child: _SelectChoiceCard(
                  title: 'हिंदी (Hindi)',
                  subtitle: 'हिन्दी में आसान उपयोग',
                  icon: LucideIcons.languages,
                  selected: languageCode == 'hi',
                  accent: accent,
                  onTap: () => onSelectLang('hi'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _SelectChoiceCard(
                  title: 'English',
                  subtitle: 'Clean English interface',
                  icon: LucideIcons.globe,
                  selected: languageCode == 'en',
                  accent: accent,
                  onTap: () => onSelectLang('en'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          ExpressCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Icon(LucideIcons.mapPin, size: 17, color: accent),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        strings.hindi
                            ? 'गोदाम -> रैक -> शेल्फ -> साइज (इंच/पीस)'
                            : 'Godown -> Rack -> Shelf -> Size (Inch/Pcs)',
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 13.5,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                MiniStatRow(
                  children: <Widget>[
                    MiniStatTile(
                      icon: LucideIcons.packageCheck,
                      value: '1/2" x 20ft',
                      label: strings.hindi ? 'सटीक साइज' : 'Size Track',
                      tint: tokens.inStock,
                    ),
                    MiniStatTile(
                      icon: LucideIcons.qrCode,
                      value: 'RA-S2-B4',
                      label: strings.hindi ? 'QR कोड' : 'QR Bins',
                      tint: tokens.proof,
                    ),
                    MiniStatTile(
                      icon: LucideIcons.handCoins,
                      value: 'Qty + \u20B9',
                      label: strings.hindi ? 'पार्टी खाता' : 'Khata',
                      tint: tokens.lowStock,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _BusinessTypeStep extends StatelessWidget {
  const _BusinessTypeStep({
    required this.strings,
    required this.accent,
    required this.tokens,
    required this.businessType,
    required this.businessNameCtrl,
    required this.ownerNameCtrl,
    required this.onSelectType,
  });

  final AppStrings strings;
  final Color accent;
  final AppTokens tokens;
  final BusinessType businessType;
  final TextEditingController businessNameCtrl;
  final TextEditingController ownerNameCtrl;
  final ValueChanged<BusinessType> onSelectType;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(22, 14, 22, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            strings.onboardingTypeTitle,
            style: const TextStyle(
              fontSize: 25,
              fontWeight: FontWeight.w900,
              letterSpacing: -0.5,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            strings.onboardingTypeDesc,
            style: TextStyle(fontSize: 13.5, color: tokens.muted, height: 1.4),
          ),
          const SizedBox(height: 18),
          Row(
            children: <Widget>[
              Expanded(
                child: _SelectChoiceCard(
                  title: strings.createCompanyLabel,
                  subtitle: strings.createCompanyDesc,
                  icon: LucideIcons.factory,
                  selected: businessType == BusinessType.company,
                  accent: accent,
                  onTap: () => onSelectType(BusinessType.company),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _SelectChoiceCard(
                  title: strings.createShopLabel,
                  subtitle: strings.createShopDesc,
                  icon: LucideIcons.store,
                  selected: businessType == BusinessType.shop,
                  accent: accent,
                  onTap: () => onSelectType(BusinessType.shop),
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          TextField(
            controller: businessNameCtrl,
            textCapitalization: TextCapitalization.words,
            decoration: InputDecoration(
              labelText: strings.businessNameLabel,
              hintText: businessType == BusinessType.company
                  ? strings.businessNameHintCompany
                  : strings.businessNameHintShop,
              prefixIcon: Icon(
                businessType == BusinessType.company
                    ? LucideIcons.building2
                    : LucideIcons.store,
                size: 18,
              ),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: ownerNameCtrl,
            textCapitalization: TextCapitalization.words,
            decoration: InputDecoration(
              labelText: strings.ownerManagerLabel,
              hintText: strings.ownerManagerHint,
              prefixIcon: const Icon(LucideIcons.user, size: 18),
            ),
          ),
        ],
      ),
    );
  }
}

class _MultiLocationsStep extends StatelessWidget {
  const _MultiLocationsStep({
    required this.strings,
    required this.accent,
    required this.tokens,
    required this.businessType,
    required this.places,
    required this.presets,
    required this.placeNameCtrl,
    required this.placeCodeCtrl,
    required this.onAddCustom,
    required this.onTogglePreset,
    required this.onRemoveAt,
  });

  final AppStrings strings;
  final Color accent;
  final AppTokens tokens;
  final BusinessType businessType;
  final List<StoreDraft> places;
  final List<StoreDraft> presets;
  final TextEditingController placeNameCtrl;
  final TextEditingController placeCodeCtrl;
  final VoidCallback onAddCustom;
  final ValueChanged<StoreDraft> onTogglePreset;
  final ValueChanged<int> onRemoveAt;

  @override
  Widget build(BuildContext context) {
    final scheme = context.colors;

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(22, 14, 22, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            strings.onboardingPlacesTitle,
            style: const TextStyle(
              fontSize: 25,
              fontWeight: FontWeight.w900,
              letterSpacing: -0.5,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            businessType == BusinessType.company
                ? strings.onboardingPlacesDescCompany
                : strings.onboardingPlacesDescShop,
            style: TextStyle(fontSize: 13.5, color: tokens.muted, height: 1.4),
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: <Widget>[
              for (final preset in presets)
                FilterChip(
                  selected: places.any(
                    (p) =>
                        p.code.toUpperCase() == preset.code.toUpperCase() ||
                        p.name.toLowerCase() == preset.name.toLowerCase(),
                  ),
                  label: Text('${preset.name} (${preset.code})'),
                  onSelected: (_) => onTogglePreset(preset),
                ),
            ],
          ),
          const SizedBox(height: 14),
          ExpressCard(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Expanded(
                      flex: 3,
                      child: TextField(
                        controller: placeNameCtrl,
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
                        controller: placeCodeCtrl,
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
                const SizedBox(height: 10),
                OutlinedButton.icon(
                  onPressed: onAddCustom,
                  icon: const Icon(LucideIcons.plus, size: 17),
                  label: Text(strings.addPlaceButton),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Text(
            '${strings.addedPlacesHeader} (${places.length})',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w800,
              color: tokens.muted,
            ),
          ),
          const SizedBox(height: 8),
          ExpressGroup(
            children: <Widget>[
              for (var i = 0; i < places.length; i++)
                ExpressCard(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 11,
                  ),
                  child: Row(
                    children: <Widget>[
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 9,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: accent.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(9),
                        ),
                        child: Text(
                          places[i].code.isEmpty
                              ? 'ST${i + 1}'
                              : places[i].code,
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w900,
                            color: accent,
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          places[i].name,
                          style: TextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w800,
                            color: scheme.onSurface,
                          ),
                        ),
                      ),
                      IconButton(
                        onPressed: () => onRemoveAt(i),
                        icon: Icon(
                          LucideIcons.x,
                          size: 18,
                          color: tokens.muted,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _CategoriesUnitsReadyStep extends StatelessWidget {
  const _CategoriesUnitsReadyStep({
    required this.strings,
    required this.accent,
    required this.tokens,
    required this.selectedCategoryIds,
    required this.defaultUnit,
    required this.enableLocations,
    required this.enableSizes,
    required this.enablePricing,
    required this.onToggleCategory,
    required this.onSelectUnit,
    required this.onToggleLocations,
    required this.onToggleSizes,
    required this.onTogglePricing,
  });

  final AppStrings strings;
  final Color accent;
  final AppTokens tokens;
  final Set<String> selectedCategoryIds;
  final StockUnit defaultUnit;
  final bool enableLocations;
  final bool enableSizes;
  final bool enablePricing;
  final ValueChanged<String> onToggleCategory;
  final ValueChanged<StockUnit> onSelectUnit;
  final ValueChanged<bool> onToggleLocations;
  final ValueChanged<bool> onToggleSizes;
  final ValueChanged<bool> onTogglePricing;

  @override
  Widget build(BuildContext context) {
    final presets = MaterialCategory.builtInPresets();
    final commonUnits = <StockUnit>[
      StockUnit.pcs,
      StockUnit.inch,
      StockUnit.ft,
      StockUnit.mm,
      StockUnit.kg,
      StockUnit.liter,
      StockUnit.roll,
      StockUnit.box,
      StockUnit.sheet,
    ];

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(22, 14, 22, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            strings.onboardingReadyTitle,
            style: const TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.w900,
              letterSpacing: -0.5,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            strings.onboardingReadyDesc,
            style: TextStyle(fontSize: 13.5, color: tokens.muted, height: 1.4),
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: <Widget>[
              for (final cat in presets)
                FilterChip(
                  selected: selectedCategoryIds.contains(cat.categoryId),
                  label: Text(strings.categoryName(cat)),
                  onSelected: (_) => onToggleCategory(cat.categoryId),
                ),
            ],
          ),
          const SizedBox(height: 16),
          Text(
            strings.defaultUnitLabel,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w800,
              color: tokens.muted,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: <Widget>[
              for (final u in commonUnits)
                ChoiceChip(
                  selected: defaultUnit == u,
                  label: Text(strings.unitLabel(u)),
                  onSelected: (_) => onSelectUnit(u),
                ),
            ],
          ),
          const SizedBox(height: 16),
          ExpressGroup(
            children: <Widget>[
              ExpressCard(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 4,
                ),
                child: SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  value: enableLocations,
                  activeThumbColor: accent,
                  title: Text(
                    strings.toggleLocationsShort,
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 14,
                    ),
                  ),
                  onChanged: onToggleLocations,
                ),
              ),
              ExpressCard(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 4,
                ),
                child: SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  value: enableSizes,
                  activeThumbColor: accent,
                  title: Text(
                    strings.toggleSizesShort,
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 14,
                    ),
                  ),
                  onChanged: onToggleSizes,
                ),
              ),
              ExpressCard(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 4,
                ),
                child: SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  value: enablePricing,
                  activeThumbColor: accent,
                  title: Text(
                    strings.togglePricingShort,
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 14,
                    ),
                  ),
                  onChanged: onTogglePricing,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _SelectChoiceCard extends StatelessWidget {
  const _SelectChoiceCard({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.selected,
    required this.accent,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final bool selected;
  final Color accent;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final scheme = context.colors;

    return ExpressCard(
      onTap: onTap,
      haptic: true,
      padding: const EdgeInsets.all(14),
      color: selected
          ? accent.withValues(alpha: 0.12)
          : scheme.surfaceContainer,
      borderColor: selected ? accent : tokens.cardBorder,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: (selected ? accent : tokens.muted).withValues(
                    alpha: 0.16,
                  ),
                  borderRadius: BorderRadius.circular(11),
                ),
                child: Icon(
                  icon,
                  size: 19,
                  color: selected ? accent : tokens.muted,
                ),
              ),
              const Spacer(),
              if (selected)
                Icon(LucideIcons.circleCheckBig, size: 18, color: accent),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            title,
            style: TextStyle(
              fontSize: 14.5,
              fontWeight: FontWeight.w900,
              color: scheme.onSurface,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            subtitle,
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 11.5, color: tokens.muted, height: 1.3),
          ),
        ],
      ),
    );
  }
}
