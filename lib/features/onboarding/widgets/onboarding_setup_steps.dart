part of 'onboarding_steps.dart';

/// Step 3: Multi-location raw material godown/shop place configuration with quick presets.
class OnboardingMultiLocationsStep extends StatelessWidget {
  const OnboardingMultiLocationsStep({
    super.key,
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

/// Step 4: Initial material categories, default stock unit, and quick ON/OFF toggles.
class OnboardingCategoriesUnitsStep extends StatelessWidget {
  const OnboardingCategoriesUnitsStep({
    super.key,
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
    const commonUnits = <StockUnit>[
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
              _QuickToggleCard(
                accent: accent,
                title: strings.toggleLocationsShort,
                value: enableLocations,
                onChanged: onToggleLocations,
              ),
              _QuickToggleCard(
                accent: accent,
                title: strings.toggleSizesShort,
                value: enableSizes,
                onChanged: onToggleSizes,
              ),
              _QuickToggleCard(
                accent: accent,
                title: strings.togglePricingShort,
                value: enablePricing,
                onChanged: onTogglePricing,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _QuickToggleCard extends StatelessWidget {
  const _QuickToggleCard({
    required this.accent,
    required this.title,
    required this.value,
    required this.onChanged,
  });

  final Color accent;
  final String title;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return ExpressCard(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
      child: SwitchListTile(
        contentPadding: EdgeInsets.zero,
        value: value,
        activeThumbColor: accent,
        title: Text(
          title,
          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
        ),
        onChanged: onChanged,
      ),
    );
  }
}
