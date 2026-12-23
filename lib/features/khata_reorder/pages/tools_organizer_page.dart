import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';
import 'package:smart_organizer/app/theme/app_tokens.dart';
import 'package:smart_organizer/core/motion/express_motion.dart';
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
    if (!showKhata && !showReorder) {
      return const SizedBox.shrink();
    }

    final bothEnabled = showKhata && showReorder;
    final headerTitle = bothEnabled
        ? strings.tabKhata
        : (showKhata ? strings.khataTabLabel : strings.reorderTabLabel);
    final headerSubtitle = bothEnabled
        ? strings.khataSubtitle
        : (showKhata ? strings.featPartyKhataDesc : strings.featReorderDesc);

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
                          headerTitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 24,
                            fontWeight: FontWeight.w900,
                            letterSpacing: -0.5,
                          ),
                        ),
                        Text(
                          headerSubtitle,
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
              if (bothEnabled) ...<Widget>[
                _SegmentedSubTabBar(
                  selectedIndex: effectiveTab,
                  khataLabel: strings.khataTabLabel,
                  reorderLabel: strings.reorderTabLabel,
                  onSelected: (next) {
                    HapticFeedback.selectionClick();
                    _notifier.value = next;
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
          ),
        );
      },
    );
  }
}

class _SegmentedSubTabBar extends StatelessWidget {
  const _SegmentedSubTabBar({
    required this.selectedIndex,
    required this.khataLabel,
    required this.reorderLabel,
    required this.onSelected,
  });

  final int selectedIndex;
  final String khataLabel;
  final String reorderLabel;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) {
    return SegmentedButton<int>(
      showSelectedIcon: false,
      segments: <ButtonSegment<int>>[
        ButtonSegment<int>(
          value: 0,
          icon: const Icon(LucideIcons.handCoins, size: 16),
          label: Text(khataLabel),
        ),
        ButtonSegment<int>(
          value: 1,
          icon: const Icon(LucideIcons.listChecks, size: 16),
          label: Text(reorderLabel),
        ),
      ],
      selected: <int>{selectedIndex},
      onSelectionChanged: (values) => onSelected(values.first),
    );
  }
}
