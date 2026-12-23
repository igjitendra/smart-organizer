import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:smart_organizer/app/theme/app_tokens.dart';
import 'package:smart_organizer/core/motion/express_motion.dart';
import 'package:smart_organizer/core/widgets/express_card.dart';

/// Subtle radial accent glow behind onboarding pages that shifts smoothly with [step].
class OnboardingAmbientGlow extends StatelessWidget {
  const OnboardingAmbientGlow({
    super.key,
    required this.accent,
    required this.step,
  });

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

/// Top onboarding step indicator dots paired with live Hindi/English toggle and Skip CTA.
class OnboardingTopProgressBar extends StatelessWidget {
  const OnboardingTopProgressBar({
    super.key,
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

/// Selectable tactile choice card used for language and business type selection.
class OnboardingChoiceCard extends StatelessWidget {
  const OnboardingChoiceCard({
    super.key,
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

/// Bottom Back + primary Next / Start Organizing bar shared across onboarding pages.
class OnboardingBottomNav extends StatelessWidget {
  const OnboardingBottomNav({
    super.key,
    required this.page,
    required this.lastPage,
    required this.saving,
    required this.accent,
    required this.tokens,
    required this.ctaLabel,
    required this.onBack,
    required this.onNext,
  });

  final int page;
  final int lastPage;
  final bool saving;
  final Color accent;
  final AppTokens tokens;
  final String ctaLabel;
  final VoidCallback onBack;
  final VoidCallback onNext;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(22, 8, 22, 20),
      child: Row(
        children: <Widget>[
          AnimatedSize(
            duration: Express.quick,
            curve: Express.settle,
            child: page == 0
                ? const SizedBox.shrink()
                : Padding(
                    padding: const EdgeInsets.only(right: 12),
                    child: ExpressSquish(
                      haptic: true,
                      onTap: onBack,
                      child: Container(
                        width: 54,
                        height: 54,
                        decoration: BoxDecoration(
                          color: context.colors.surfaceContainerHigh,
                          shape: BoxShape.circle,
                          border: Border.all(color: tokens.cardBorder),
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
              onTap: saving ? null : onNext,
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
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  child: saving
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
                                ctaLabel,
                                style: TextStyle(
                                  fontSize: 15.5,
                                  fontWeight: FontWeight.w800,
                                  color: context.colors.onPrimary,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Icon(
                                page == lastPage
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
    );
  }
}
