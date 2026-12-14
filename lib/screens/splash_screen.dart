import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../database/database_helper.dart';
import '../services/app_lock_service.dart';
import '../services/appointment_service.dart';
import '../services/notification_service.dart';
import '../services/profile_service.dart';
import '../services/profile_session.dart';
import '../services/refill_service.dart';
import '../utils/app_colors.dart';
import '../main.dart';
import 'lock_screen.dart';
import 'profile_setup_screen.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _StartupResult {
  const _StartupResult({
    required this.needsProfileSetup,
    required this.locked,
    required this.canUseBiometrics,
    required this.biometricEnabled,
  });

  final bool needsProfileSetup;
  final bool locked;
  final bool canUseBiometrics;
  final bool biometricEnabled;
}

class _SplashScreenState extends State<SplashScreen> {
  late Future<_StartupResult> _startup;

  @override
  void initState() {
    super.initState();
    _startup = _initialize();
  }

  void _retry() => setState(() => _startup = _initialize());

  Future<_StartupResult> _initialize() async {
    // 1. Open the SQLite database and create tables on a clean install.
    await DatabaseHelper.instance.database;

    // 2. Initialise notifications and rebuild schedules. This also repairs
    //    alarms after a reboot, an edit, or a device timezone change.
    if (defaultTargetPlatform == TargetPlatform.android) {
      await NotificationService.instance.initialize();
      await NotificationService.instance.rescheduleAllReminders();
      await RefillService.instance.rescheduleAll();
      // rescheduleAllReminders() cancels every app notification, so the
      // appointment reminders are rebuilt last.
      await AppointmentService.instance.rescheduleAll();
    }

    // 3. Decide whether this is the first launch and load the active profile.
    final hasProfiles = await ProfileService.instance.hasProfiles();
    if (hasProfiles) await ProfileSession.instance.load();

    final lockService = AppLockService.instance;
    final locked = await lockService.isPinSet();
    final canUseBiometrics = locked
        ? await lockService.canUseBiometrics()
        : false;
    final biometricEnabled = locked
        ? await lockService.isBiometricEnabled()
        : false;

    // Keep the branded splash visible briefly so it does not just flash.
    await Future<void>.delayed(const Duration(milliseconds: 700));
    return _StartupResult(
      needsProfileSetup: !hasProfiles,
      locked: locked,
      canUseBiometrics: canUseBiometrics,
      biometricEnabled: biometricEnabled,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: FutureBuilder<_StartupResult>(
        future: _startup,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return _StartupError(onRetry: _retry, error: snapshot.error);
          }
          if (snapshot.connectionState != ConnectionState.done) {
            return const _SplashContent(showProgress: true);
          }
          // Navigate after the frame is painted; using context during build
          // for navigation is not safe.
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (!mounted) return;
            final result = snapshot.data;
            final needsSetup = result?.needsProfileSetup ?? true;
            final destination = needsSetup
                ? const ProfileSetupScreen()
                : (result?.locked ?? false)
                ? LockScreen(
                    canUseBiometrics: result?.canUseBiometrics ?? false,
                    biometricEnabled: result?.biometricEnabled ?? false,
                    onUnlocked: () {
                      Navigator.of(context).pushReplacement(
                        MaterialPageRoute<void>(
                          builder: (_) => const AppShell(),
                        ),
                      );
                    },
                  )
                : const AppShell();
            Navigator.of(context).pushReplacement(
              MaterialPageRoute<void>(builder: (_) => destination),
            );
          });
          return const _SplashContent(showProgress: false);
        },
      ),
    );
  }
}

class _SplashContent extends StatelessWidget {
  const _SplashContent({required this.showProgress});

  final bool showProgress;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 88,
              height: 88,
              decoration: BoxDecoration(
                color: AppColors.primary,
                borderRadius: BorderRadius.circular(26),
                boxShadow: [
                  BoxShadow(
                    color: AppColors.primary.withValues(alpha: 0.22),
                    blurRadius: 24,
                    offset: const Offset(0, 10),
                  ),
                ],
              ),
              child: const Icon(
                Icons.favorite_outline,
                color: Colors.white,
                size: 46,
              ),
            ),
            const SizedBox(height: 24),
            Text(
              'MedTime Plus',
              style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                color: AppColors.text,
                fontWeight: FontWeight.w900,
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'Your Health. Your Schedule. Your Reminder.',
              textAlign: TextAlign.center,
              style: TextStyle(color: AppColors.muted, fontSize: 14),
            ),
            if (showProgress) ...[
              const SizedBox(height: 32),
              const SizedBox(
                width: 28,
                height: 28,
                child: CircularProgressIndicator(strokeWidth: 3),
              ),
              const SizedBox(height: 14),
              const Text(
                'Preparing your reminders...',
                style: TextStyle(color: AppColors.muted, fontSize: 12),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _StartupError extends StatelessWidget {
  const _StartupError({required this.onRetry, this.error});

  final VoidCallback onRetry;
  final Object? error;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.error_outline, color: AppColors.error, size: 48),
            const SizedBox(height: 16),
            Text(
              'MedTime Plus could not start',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleLarge
                  ?.copyWith(fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 8),
            Text(
              error?.toString() ??
                  'Your local data could not be opened. Please try again.',
              textAlign: TextAlign.center,
              style: const TextStyle(color: AppColors.muted),
            ),
            const SizedBox(height: 20),
            FilledButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh),
              label: const Text('Try again'),
            ),
          ],
        ),
      ),
    );
  }
}
