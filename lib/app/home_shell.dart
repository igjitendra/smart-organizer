import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';
import 'package:smart_organizer/app/floating_nav_bar.dart';
import 'package:smart_organizer/app/theme/app_tokens.dart';
import 'package:smart_organizer/core/motion/express_motion.dart';
import 'package:smart_organizer/core/widgets/express_card.dart';
import 'package:smart_organizer/features/reports_settings/state/settings_controller.dart';
import 'package:smart_organizer/features/stock/state/store_controller.dart';

/// Main 4-tab application shell hosting the spring-animated [FloatingNavBar].
class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell>
    with SingleTickerProviderStateMixin {
  int _index = 0;
  final ValueNotifier<bool> _compact = ValueNotifier<bool>(false);
  final ValueNotifier<int> _toolsSubTabNotifier = ValueNotifier<int>(0);
  late final AnimationController _swap;

  @override
  void initState() {
    super.initState();
    _swap = AnimationController(vsync: this, duration: Express.quick, value: 1);
  }

  @override
  void dispose() {
    _compact.dispose();
    _toolsSubTabNotifier.dispose();
    _swap.dispose();
    super.dispose();
  }

  void _selectTab(int next) {
    if (next == _index) return;
    setState(() => _index = next);
    _compact.value = false;
    if (!MediaQuery.disableAnimationsOf(context)) {
      _swap.forward(from: 0);
    }
  }

  bool _onScroll(ScrollUpdateNotification note) {
    if (note.metrics.axis != Axis.vertical) return false;
    final delta = note.scrollDelta ?? 0;
    if (note.metrics.pixels <= note.metrics.minScrollExtent + 10) {
      _compact.value = false;
    } else if (note.dragDetails != null) {
      if (delta > 5) {
        _compact.value = true;
      } else if (delta < -5) {
        _compact.value = false;
      }
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsController>();
    final strings = settings.strings;
    final bottomPadding = MediaQuery.viewPaddingOf(context).bottom;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        if (_index != 0) {
          _selectTab(0);
        } else {
          SystemNavigator.pop();
        }
      },
      child: Scaffold(
        resizeToAvoidBottomInset: false,
        body: SafeArea(
          bottom: false,
          child: Stack(
            children: <Widget>[
              NotificationListener<ScrollUpdateNotification>(
                onNotification: _onScroll,
                child: AnimatedBuilder(
                  animation: _swap,
                  builder: (context, child) {
                    final t = Express.settle.transform(_swap.value);
                    return Opacity(
                      opacity: (0.4 + 0.6 * t).clamp(0.0, 1.0),
                      child: Transform.scale(
                        scale: 0.985 + 0.015 * t,
                        child: child,
                      ),
                    );
                  },
                  child: IndexedStack(
                    index: _index,
                    children: <Widget>[
                      _TabPlaceholder(
                        title: strings.tabStock,
                        subtitle: settings.companyName.isNotEmpty
                            ? settings.companyName
                            : strings.appTitle,
                        icon: LucideIcons.boxes,
                      ),
                      _TabPlaceholder(
                        title: strings.tabLocations,
                        subtitle: strings.locationsSubtitle,
                        icon: LucideIcons.warehouse,
                      ),
                      _TabPlaceholder(
                        title: strings.tabKhata,
                        subtitle: strings.khataSubtitle,
                        icon: LucideIcons.walletCards,
                      ),
                      _TabPlaceholder(
                        title: strings.tabReports,
                        subtitle: strings.reportsSubtitle,
                        icon: LucideIcons.chartColumn,
                      ),
                    ],
                  ),
                ),
              ),
              Positioned(
                left: 0,
                right: 0,
                bottom: bottomPadding + 14,
                child: Center(
                  child: FloatingNavBar(
                    selectedIndex: _index,
                    onSelect: _selectTab,
                    compact: _compact,
                    items: <FloatingNavItem>[
                      FloatingNavItem(
                        icon: LucideIcons.boxes,
                        label: strings.tabStock,
                      ),
                      FloatingNavItem(
                        icon: LucideIcons.warehouse,
                        label: strings.tabLocations,
                      ),
                      FloatingNavItem(
                        icon: LucideIcons.walletCards,
                        label: strings.tabKhata,
                      ),
                      FloatingNavItem(
                        icon: LucideIcons.chartColumn,
                        label: strings.tabReports,
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TabPlaceholder extends StatelessWidget {
  const _TabPlaceholder({
    required this.title,
    required this.subtitle,
    required this.icon,
  });

  final String title;
  final String subtitle;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final storeCtrl = context.watch<StoreController>();
    final tokens = context.tokens;
    final scheme = context.colors;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 110),
      children: <Widget>[
        ExpressCard(
          child: Row(
            children: <Widget>[
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  color: scheme.primary.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(icon, color: scheme.primary),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      title,
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    Text(
                      subtitle,
                      style: TextStyle(fontSize: 12.5, color: tokens.muted),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        for (final s in storeCtrl.activeStores)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: ExpressCard(
              child: Text(
                '${s.name} (${s.code})',
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
          ),
      ],
    );
  }
}
