import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:smart_organizer/app/theme/app_tokens.dart';
import 'package:smart_organizer/core/i18n/app_strings.dart';
import 'package:smart_organizer/core/widgets/express_card.dart';
import 'package:smart_organizer/features/onboarding/widgets/onboarding_chrome.dart';
import 'package:smart_organizer/features/reports_settings/state/settings_controller.dart';
import 'package:smart_organizer/features/stock/data/material_category.dart';
import 'package:smart_organizer/features/stock/data/stock_unit.dart';
import 'package:smart_organizer/features/stock/state/store_controller.dart';

part 'onboarding_setup_steps.dart';

/// Step 1: Welcome badge, bilingual language picker, and core inventory workflow preview.
class OnboardingWelcomeStep extends StatelessWidget {
  const OnboardingWelcomeStep({
    super.key,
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
                child: OnboardingChoiceCard(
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
                child: OnboardingChoiceCard(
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

/// Step 2: Create Company vs Create Shop selection with business and owner/manager fields.
class OnboardingBusinessTypeStep extends StatelessWidget {
  const OnboardingBusinessTypeStep({
    super.key,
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
                child: OnboardingChoiceCard(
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
                child: OnboardingChoiceCard(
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
