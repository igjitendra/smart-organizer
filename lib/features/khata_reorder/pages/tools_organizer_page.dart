import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';
import 'package:smart_organizer/app/theme/app_tokens.dart';
import 'package:smart_organizer/core/motion/express_motion.dart';
import 'package:smart_organizer/core/widgets/express_card.dart';
import 'package:smart_organizer/features/khata_reorder/widgets/party_khata_view.dart';
import 'package:smart_organizer/features/khata_reorder/widgets/reorder_view.dart';
import 'package:smart_organizer/features/reports_settings/state/settings_controller.dart';

/// Tab 2: Party Khata & Reorder Checklist switcher respecting Settings ON/OFF feature toggles.
class ToolsOrganizerPage extends StatefulWidget {
  const ToolsOrganizerPage({super.key, this.tabNotifier, this.onOpenSettings});

  final ValueNotifier<int>? tabNotifier;
  final VoidCallback? onOpenSettings;

  @override
  State<ToolsOrganizerPage> createState() => _ToolsOrganizerPageState();
}

class _ToolsOrganizerPageState extends State<ToolsOrganizerPage> {
  late final ValueNotifier<int> _fallbackNotifier = ValueNotifier<int>(0);

  ValueNotifier<int> get _notifier => widget.tabNotifier ?? _fallbackNotifier;

  @override
  void dispose() {
    _fallbackNotifier.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsController>();
    final strings = settings.strings;
    final tokens = context.tokens;
    final scheme = context.colors;

    final showKhata = settings.enablePartyKhata;
    final showReorder = settings.enableReorderChecklist;

    return ValueListenableBuilder<int>(
      valueListenable: _notifier,
      builder: (context, activeSubTab, _) {
        final effectiveTab = (!showKhata && showReorder)
            ? 1
            : (showKhata && !showReorder)
            ? 0
            : activeSubTab.clamp(0, 1);

        return SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 110),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: <Widget>[
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          strings.tabKhata,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 24,
                            fontWeight: FontWeight.w900,
                            letterSpacing: -0.5,
                          ),
                        ),
                        Text(
                          strings.khataSubtitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: tokens.muted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (widget.onOpenSettings != null) ...<Widget>[
                    const SizedBox(width: 8),
                    ExpressSquish(
                      haptic: true,
                      onTap: widget.onOpenSettings,
                      child: Container(
                        width: 42,
                        height: 42,
                        decoration: BoxDecoration(
                          color: scheme.surfaceContainer,
                          borderRadius: BorderRadius.circular(13),
                          border: Border.all(color: tokens.cardBorder),
                        ),
                        child: Icon(
                          LucideIcons.settings,
                          size: 20,
                          color: scheme.onSurface,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 12),
              if (!showKhata && !showReorder)
                ExpressCard(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    children: <Widget>[
                      Icon(
                        LucideIcons.slidersHorizontal,
                        size: 34,
                        color: tokens.muted,
                      ),
                      const SizedBox(height: 10),
                      Text(
                        '${strings.featPartyKhata} & ${strings.featReorder}',
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Both modules are turned OFF in Settings.',
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 12.5, color: tokens.muted),
                      ),
                      if (widget.onOpenSettings != null) ...<Widget>[
                        const SizedBox(height: 12),
                        OutlinedButton.icon(
                          onPressed: widget.onOpenSettings,
                          icon: const Icon(LucideIcons.settings, size: 16),
                          label: Text(strings.openSettings),
                        ),
                      ],
                    ],
                  ),
                )
              else ...<Widget>[
                if (showKhata && showReorder) ...<Widget>[
                  SegmentedButton<int>(
                    showSelectedIcon: false,
                    segments: <ButtonSegment<int>>[
                      ButtonSegment<int>(
                        value: 0,
                        icon: const Icon(LucideIcons.handCoins, size: 16),
                        label: Text(strings.khataTabLabel),
                      ),
                      ButtonSegment<int>(
                        value: 1,
                        icon: const Icon(LucideIcons.listChecks, size: 16),
                        label: Text(strings.reorderTabLabel),
                      ),
                    ],
                    selected: <int>{effectiveTab},
                    onSelectionChanged: (values) {
                      HapticFeedback.selectionClick();
                      _notifier.value = values.first;
                    },
                  ),
                  const SizedBox(height: 14),
                ],
                AnimatedSwitcher(
                  duration: Express.fast,
                  switchInCurve: Express.settle,
                  switchOutCurve: Express.settle,
                  child: effectiveTab == 0
                      ? const KeyedSubtree(
                          key: ValueKey<String>('tools_party_khata'),
                          child: PartyKhataView(),
                        )
                      : const KeyedSubtree(
                          key: ValueKey<String>('tools_reorder_list'),
                          child: ReorderView(),
                        ),
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}
