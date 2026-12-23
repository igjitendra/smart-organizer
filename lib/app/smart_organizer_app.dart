import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:provider/provider.dart';
import 'package:smart_organizer/app/app_lock_gate.dart';
import 'package:smart_organizer/app/home_shell.dart';
import 'package:smart_organizer/app/theme/app_theme.dart';
import 'package:smart_organizer/features/onboarding/pages/onboarding_page.dart';
import 'package:smart_organizer/features/reports_settings/state/settings_controller.dart';

/// Root [MaterialApp] configuring light/dark themes, Hindi/English locales, app lock, and onboarding gate.
class SmartOrganizerApp extends StatelessWidget {
  static final GlobalKey<NavigatorState> navigatorKey =
      GlobalKey<NavigatorState>();

  const SmartOrganizerApp({super.key});

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsController>();

    return MaterialApp(
      navigatorKey: SmartOrganizerApp.navigatorKey,
      title: 'Smart Organizer',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(settings.accentColor),
      darkTheme: AppTheme.dark(settings.accentColor),
      themeMode: settings.themeMode,
      locale: Locale(settings.languageCode),
      supportedLocales: const <Locale>[Locale('hi'), Locale('en')],
      localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      builder: (context, child) =>
          AppLockGate(child: child ?? const SizedBox.shrink()),
      home: settings.onboardingDone
          ? const HomeShell()
          : const OnboardingPage(),
    );
  }
}
