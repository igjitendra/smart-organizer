import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';
import 'package:smart_organizer/app/floating_nav_bar.dart';
import 'package:smart_organizer/core/motion/express_motion.dart';
import 'package:smart_organizer/features/khata_reorder/pages/tools_organizer_page.dart';
import 'package:smart_organizer/features/locations_sync/pages/locations_sync_page.dart';
import 'package:smart_organizer/features/locations_sync/widgets/store_qr_scanner_sheet.dart';
import 'package:smart_organizer/features/reports_settings/pages/reports_settings_page.dart';
import 'package:smart_organizer/features/reports_settings/pages/settings_page.dart';
import 'package:smart_organizer/features/reports_settings/state/settings_controller.dart';
import 'package:smart_organizer/features/stock/pages/stock_home_page.dart';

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
    final strings = context.watch<SettingsController>().strings;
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
                      StockHomePage(
                        onScanQr: () => StoreQrScannerSheet.show(context),
                        onOpenSettings: () => SettingsPage.open(context),
                      ),
                      LocationsSyncPage(
                        onOpenSettings: () => SettingsPage.open(context),
                      ),
                      ToolsOrganizerPage(
                        tabNotifier: _toolsSubTabNotifier,
                        onOpenSettings: () => SettingsPage.open(context),
                      ),
                      const ReportsSettingsPage(),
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
