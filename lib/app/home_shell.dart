import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';
import 'package:smart_organizer/app/floating_nav_bar.dart';
import 'package:smart_organizer/core/i18n/app_strings.dart';
import 'package:smart_organizer/core/motion/express_motion.dart';
import 'package:smart_organizer/features/khata_reorder/pages/tools_organizer_page.dart';
import 'package:smart_organizer/features/locations_sync/pages/locations_sync_page.dart';
import 'package:smart_organizer/features/locations_sync/widgets/store_qr_scanner_sheet.dart';
import 'package:smart_organizer/features/reports_settings/pages/reports_settings_page.dart';
import 'package:smart_organizer/features/reports_settings/pages/settings_page.dart';
import 'package:smart_organizer/features/reports_settings/state/settings_controller.dart';
import 'package:smart_organizer/features/stock/pages/stock_home_page.dart';

/// Computes the ordered list of visible shell tab keys from live [SettingsController] flags.
@visibleForTesting
List<String> buildVisibleShellTabKeys(SettingsController settings) {
  return <String>[
    'stock',
    if (settings.enableLocationsHierarchy ||
        settings.enableQrScanner ||
        settings.enableLanSync)
      'locations',
    if (settings.enablePartyKhata || settings.enableReorderChecklist) 'khata',
    if (settings.enablePdfReports) 'reports',
  ];
}

class _ShellTabSpec {
  const _ShellTabSpec({
    required this.key,
    required this.icon,
    required this.label,
    required this.page,
  });

  final String key;
  final IconData icon;
  final String label;
  final Widget page;
}

/// Main dynamic-tab application shell hosting the spring-animated [FloatingNavBar].
class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell>
    with SingleTickerProviderStateMixin {
  String _activeKey = 'stock';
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

  void _openSettings() => SettingsPage.open(context);

  List<_ShellTabSpec> _visibleTabs(
    SettingsController settings,
    AppStrings strings,
  ) {
    final keys = buildVisibleShellTabKeys(settings);
    return <_ShellTabSpec>[
      for (final key in keys)
        switch (key) {
          'stock' => _ShellTabSpec(
            key: 'stock',
            icon: LucideIcons.warehouse,
            label: strings.tabStock,
            page: StockHomePage(
              onScanQr: () => StoreQrScannerSheet.show(context),
              onOpenSettings: _openSettings,
            ),
          ),
          'locations' => _ShellTabSpec(
            key: 'locations',
            icon: LucideIcons.mapPin,
            label: settings.enableLocationsHierarchy
                ? strings.tabLocations
                : strings.storesAndSyncTab,
            page: LocationsSyncPage(onOpenSettings: _openSettings),
          ),
          'khata' => _ShellTabSpec(
            key: 'khata',
            icon: LucideIcons.users,
            label: strings.tabKhata,
            page: ToolsOrganizerPage(
              tabNotifier: _toolsSubTabNotifier,
              onOpenSettings: _openSettings,
            ),
          ),
          'reports' => _ShellTabSpec(
            key: 'reports',
            icon: LucideIcons.chartPie,
            label: strings.tabReports,
            page: const ReportsSettingsPage(),
          ),
          _ => throw StateError('Unknown shell tab key: $key'),
        },
    ];
  }

  void _selectTabByKey(String nextKey) {
    if (nextKey == _activeKey) return;
    setState(() => _activeKey = nextKey);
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
    final tabs = _visibleTabs(settings, strings);
    final resolvedIndex = tabs.indexWhere((t) => t.key == _activeKey);
    final safeIndex = resolvedIndex >= 0 ? resolvedIndex : 0;

    if (resolvedIndex < 0 && _activeKey != 'stock') {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _activeKey != 'stock') {
          setState(() => _activeKey = 'stock');
        }
      });
    }

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        if (safeIndex != 0) {
          _selectTabByKey(tabs.first.key);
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
                    index: safeIndex,
                    children: <Widget>[
                      for (final tab in tabs)
                        KeyedSubtree(
                          key: ValueKey<String>(tab.key),
                          child: tab.page,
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
                    selectedIndex: safeIndex,
                    onSelect: (index) {
                      if (index >= 0 && index < tabs.length) {
                        _selectTabByKey(tabs[index].key);
                      }
                    },
                    compact: _compact,
                    items: <FloatingNavItem>[
                      for (final tab in tabs)
                        FloatingNavItem(icon: tab.icon, label: tab.label),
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
