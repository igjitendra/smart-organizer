import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:smart_organizer/app/theme/app_palette.dart';
import 'package:smart_organizer/app/theme/app_tokens.dart';
import 'package:smart_organizer/core/motion/express_motion.dart';
import 'package:smart_organizer/core/widgets/express_card.dart';
import 'package:smart_organizer/features/reports_settings/state/settings_controller.dart';

/// Quick 1-tap Workshop vs General Store preset switcher card inside [SettingsPage].
class SettingsQuickPresetsCard extends StatelessWidget {
  const SettingsQuickPresetsCard({super.key, required this.settings});

  final SettingsController settings;

  @override
  Widget build(BuildContext context) {
    final strings = settings.strings;
    return ExpressCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            strings.hindi ? 'त्वरित शॉप प्रीसेट' : 'Quick Shop Presets',
            style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 8),
          Row(
            children: <Widget>[
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => settings.applyShopPreset(workshopMode: true),
                  icon: const Icon(LucideIcons.factory, size: 15),
                  label: Text(
                    strings.workshopPresetBtn,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () =>
                      settings.applyShopPreset(workshopMode: false),
                  icon: const Icon(LucideIcons.store, size: 15),
                  label: Text(
                    strings.generalPresetBtn,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Language, theme mode, and accent color selector card inside [SettingsPage].
class SettingsAppearanceCard extends StatelessWidget {
  const SettingsAppearanceCard({super.key, required this.settings});

  final SettingsController settings;

  @override
  Widget build(BuildContext context) {
    final strings = settings.strings;
    final scheme = context.colors;
    return ExpressCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            strings.languageLabel,
            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 8),
          SegmentedButton<String>(
            showSelectedIcon: false,
            segments: const <ButtonSegment<String>>[
              ButtonSegment<String>(value: 'hi', label: Text('हिंदी')),
              ButtonSegment<String>(value: 'en', label: Text('English')),
            ],
            selected: <String>{settings.languageCode},
            onSelectionChanged: (v) => settings.setLanguage(v.first),
          ),
          const SizedBox(height: 14),
          Text(
            strings.themeLabel,
            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 8),
          SegmentedButton<int>(
            showSelectedIcon: false,
            segments: <ButtonSegment<int>>[
              ButtonSegment<int>(value: 0, label: Text(strings.themeSystem)),
              ButtonSegment<int>(value: 1, label: Text(strings.themeLight)),
              ButtonSegment<int>(value: 2, label: Text(strings.themeDark)),
            ],
            selected: <int>{settings.themeModeIndex},
            onSelectionChanged: (v) => settings.setThemeModeIndex(v.first),
          ),
          const SizedBox(height: 14),
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  strings.accentColorLabel,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  for (final color in AppPalette.accentOptions)
                    GestureDetector(
                      onTap: () {
                        HapticFeedback.selectionClick();
                        settings.setAccentColor(color);
                      },
                      child: AnimatedScale(
                        scale:
                            settings.accentColor.toARGB32() == color.toARGB32()
                            ? 1.15
                            : 1.0,
                        duration: Express.fast,
                        child: Container(
                          width: 28,
                          height: 28,
                          margin: const EdgeInsets.only(left: 8),
                          decoration: BoxDecoration(
                            color: color,
                            shape: BoxShape.circle,
                            border: Border.all(
                              color:
                                  settings.accentColor.toARGB32() ==
                                      color.toARGB32()
                                  ? scheme.onSurface
                                  : Colors.transparent,
                              width: 2.5,
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }
}
