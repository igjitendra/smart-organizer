import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';
import 'package:smart_organizer/app/theme/app_tokens.dart';
import 'package:smart_organizer/core/widgets/express_card.dart';
import 'package:smart_organizer/core/widgets/express_sheet_scaffold.dart';
import 'package:smart_organizer/features/reports_settings/state/settings_controller.dart';

/// Read-only Lebar-style guide explaining the Store -> Rack -> Bin hierarchy,
/// daily Stock IN/OUT workflow, and live module & `.zip` backup controls.
class SetupGuideSheet extends StatelessWidget {
  const SetupGuideSheet({super.key});

  /// Opens [SetupGuideSheet] cleanly without double drag handles.
  static Future<void> show(BuildContext context) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: false,
      builder: (_) => const SetupGuideSheet(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final strings = context.watch<SettingsController>().strings;
    final tokens = context.tokens;
    final scheme = context.colors;

    final hierarchyFlow = strings.hindi
        ? 'कंपनी / दुकान -> गोदाम -> रैक -> शेल्फ / बिन -> साइज'
        : 'Company / Shop -> Godown -> Rack -> Shelf/Bin -> Size';
    final dailyFlow = strings.hindi
        ? '+ नया सामान -> स्टॉक IN/OUT -> पार्टी खाता -> ऑटो रीऑर्डर'
        : '+ New Item -> Stock IN/OUT -> Party Khata -> Auto Reorder';

    return ExpressSheetScaffold(
      title: strings.setupGuideTitle,
      subtitle: strings.viewSetupGuideSubtitle,
      primaryLabel: strings.setupGuideGotItBtn,
      primaryIcon: LucideIcons.check,
      onPrimaryPressed: () => Navigator.of(context).pop(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          _GuideSectionCard(
            icon: LucideIcons.warehouse,
            tint: scheme.primary,
            title: strings.setupGuideHierarchyTitle,
            description: strings.setupGuideHierarchyDesc,
            flowText: hierarchyFlow,
          ),
          const SizedBox(height: 10),
          _GuideSectionCard(
            icon: LucideIcons.arrowLeftRight,
            tint: tokens.inStock,
            title: strings.setupGuideFlowTitle,
            description: strings.setupGuideFlowDesc,
            flowText: dailyFlow,
          ),
          const SizedBox(height: 10),
          _GuideSectionCard(
            icon: LucideIcons.slidersHorizontal,
            tint: tokens.proof,
            title: strings.setupGuideControlsTitle,
            description: strings.setupGuideControlsDesc,
            flowText: strings.hindi
                ? 'लाइव टॉगल • वर्कशॉप प्रीसेट • पूरा .zip बैकअप'
                : 'Live Toggles • Workshop Presets • Full .zip Backup',
          ),
        ],
      ),
    );
  }
}

class _GuideSectionCard extends StatelessWidget {
  const _GuideSectionCard({
    required this.icon,
    required this.tint,
    required this.title,
    required this.description,
    required this.flowText,
  });

  final IconData icon;
  final Color tint;
  final String title;
  final String description;
  final String flowText;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final scheme = context.colors;

    return ExpressCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: tint.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, size: 18, color: tint),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w900,
                    color: scheme.onSurface,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: BoxDecoration(
              color: tint.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: tint.withValues(alpha: 0.24)),
            ),
            child: Text(
              flowText,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w800,
                color: tint,
              ),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            description,
            style: TextStyle(fontSize: 12.5, height: 1.4, color: tokens.muted),
          ),
        ],
      ),
    );
  }
}
