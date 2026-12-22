import 'package:flutter/material.dart';
import 'package:local_auth/local_auth.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';
import 'package:smart_organizer/app/theme/app_tokens.dart';
import 'package:smart_organizer/core/widgets/express_card.dart';
import 'package:smart_organizer/features/reports_settings/state/settings_controller.dart';

/// App-level biometric / device-credential lock wrapper matching Lebar Book UX.
class AppLockGate extends StatefulWidget {
  const AppLockGate({super.key, required this.child});

  static final ValueNotifier<bool> isLockedNotifier = ValueNotifier<bool>(
    false,
  );

  final Widget child;

  @override
  State<AppLockGate> createState() => _AppLockGateState();
}

class _AppLockGateState extends State<AppLockGate> with WidgetsBindingObserver {
  final LocalAuthentication _auth = LocalAuthentication();
  bool _unlocked = true;
  bool _prompting = false;
  DateTime? _pausedAt;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) => _initLockState());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  void _initLockState() {
    final enabled = context.read<SettingsController>().appLockEnabled;
    if (!enabled) {
      _setUnlocked(true);
      return;
    }
    _setUnlocked(false);
    _authenticate();
  }

  void _setUnlocked(bool value) {
    AppLockGate.isLockedNotifier.value = !value;
    if (_unlocked != value && mounted) {
      setState(() => _unlocked = value);
    } else {
      _unlocked = value;
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final enabled = context.read<SettingsController>().appLockEnabled;
    if (!enabled) return;

    if (state == AppLifecycleState.paused) {
      _pausedAt = DateTime.now();
    } else if (state == AppLifecycleState.resumed && !_prompting) {
      final elapsed = _pausedAt == null
          ? const Duration(seconds: 60)
          : DateTime.now().difference(_pausedAt!);
      if (elapsed.inSeconds >= 10) {
        _setUnlocked(false);
        _authenticate();
      }
    }
  }

  Future<void> _authenticate() async {
    if (_prompting || !mounted) return;
    final settings = context.read<SettingsController>();
    if (!settings.appLockEnabled) {
      _setUnlocked(true);
      return;
    }

    _prompting = true;
    try {
      final supported = await _auth.isDeviceSupported();
      final canCheck = await _auth.canCheckBiometrics;
      if (!supported && !canCheck) {
        _setUnlocked(true);
        return;
      }

      final ok = await _auth.authenticate(
        localizedReason: settings.isHindi
            ? 'स्मार्ट ऑर्गनाइज़र खोलने के लिए अनलॉक करें'
            : 'Unlock Smart Organizer to access your store',
        options: const AuthenticationOptions(
          biometricOnly: false,
          stickyAuth: true,
        ),
      );
      if (ok) {
        _setUnlocked(true);
      }
    } catch (_) {
      // Allow manual retry button if OS dialog is dismissed or unavailable.
    } finally {
      _prompting = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsController>();
    if (!settings.appLockEnabled || _unlocked) {
      return widget.child;
    }

    final scheme = context.colors;
    final tokens = context.tokens;
    final hindi = settings.isHindi;

    return Stack(
      children: [
        widget.child,
        Positioned.fill(
          child: Material(
            color: scheme.surface,
            child: SafeArea(
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: ExpressCard(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 64,
                          height: 64,
                          decoration: BoxDecoration(
                            color: scheme.primary.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Icon(
                            LucideIcons.lock,
                            size: 30,
                            color: scheme.primary,
                          ),
                        ),
                        const SizedBox(height: 16),
                        Text(
                          settings.strings.appTitle,
                          style: const TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          hindi
                              ? 'स्टोर डेटा सुरक्षित है — आगे बढ़ने के लिए अनलॉक करें'
                              : 'Store ledger is locked — verify to continue',
                          textAlign: TextAlign.center,
                          style: TextStyle(fontSize: 13, color: tokens.muted),
                        ),
                        const SizedBox(height: 18),
                        FilledButton.icon(
                          onPressed: _authenticate,
                          icon: const Icon(LucideIcons.fingerprint, size: 18),
                          label: Text(hindi ? 'अनलॉक करें' : 'Unlock'),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
