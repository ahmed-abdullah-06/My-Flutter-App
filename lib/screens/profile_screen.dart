import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../debug/demo_data_seeder.dart';
import '../models/user_model.dart';
import '../routes/app_routes.dart';
import '../services/app_lock_service.dart';
import '../services/appointment_service.dart';
import '../services/backup_service.dart';
import '../services/notification_service.dart';
import '../services/profile_service.dart';
import '../services/profile_session.dart';
import '../services/refill_service.dart';
import '../widgets/app_header.dart';
import '../widgets/profile_form_dialog.dart';
import 'profile_setup_screen.dart';
import 'splash_screen.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _LockState {
  const _LockState({
    required this.pinSet,
    required this.biometricEnabled,
    required this.canUseBiometrics,
  });

  final bool pinSet;
  final bool biometricEnabled;
  final bool canUseBiometrics;
}

class _ProfileScreenState extends State<ProfileScreen> {
  final _profileService = ProfileService();
  final _lockService = AppLockService.instance;
  final _backupService = BackupService.instance;
  bool _working = false;
  late Future<UserProfile?> _profile;
  late Future<({bool notifications, bool exactAlarms})> _permission;
  late Future<_LockState> _lockState;

  @override
  void initState() {
    super.initState();
    ProfileSession.instance.addListener(_onProfileChanged);
    _reload();
  }

  @override
  void dispose() {
    ProfileSession.instance.removeListener(_onProfileChanged);
    super.dispose();
  }

  void _onProfileChanged() {
    if (mounted) setState(_reload);
  }

  void _reload() {
    _profile = _profileService.getProfile();
    _permission = NotificationService.instance.permissionStatus();
    _lockState = _loadLockState();
  }

  Future<_LockState> _loadLockState() async {
    final pinSet = await _lockService.isPinSet();
    final biometricEnabled = pinSet
        ? await _lockService.isBiometricEnabled()
        : false;
    final canUseBiometrics = pinSet
        ? await _lockService.canUseBiometrics()
        : false;
    return _LockState(
      pinSet: pinSet,
      biometricEnabled: biometricEnabled,
      canUseBiometrics: canUseBiometrics,
    );
  }

  Future<void> _editProfile() async {
    final profile = await _profile;
    if (!mounted) return;
    final updated = await showProfileFormDialog(
      context,
      title: 'Edit profile',
      profile: profile,
    );
    if (updated == null) return;
    try {
      await _profileService.saveProfile(updated);
      await ProfileSession.instance.load();
      if (mounted) {
        setState(_reload);
        _showMessage('Profile saved.');
      }
    } catch (error) {
      if (mounted) _showMessage('Could not save profile: $error');
    }
  }

  void _openProfiles() {
    Navigator.pushNamed(context, AppRoutes.profileManager);
  }

  Future<void> _requestNotifications() async {
    setState(() => _working = true);
    try {
      final granted = await NotificationService.instance.ensurePermissions();
      if (mounted) {
        _showMessage(
          granted ? 'Notification permission enabled.' : 'Notification permission is off. Open Android Settings to enable reminders.',
        );
        _reload();
      }
    } catch (error) {
      if (mounted) {
        _showMessage('Could not request notification permission: $error');
      }
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }

  Future<void> _openNotificationSettings() async {
    try {
      await NotificationService.instance.openNotificationSettings();
    } catch (error) {
      if (mounted) {
        _showMessage('Could not open notification settings: $error');
      }
    }
  }

  Future<void> _scheduleTest() async {
    try {
      await NotificationService.instance.scheduleTestNotification();
      if (mounted) {
        _showMessage(
          'Test notification scheduled for about one minute from now.',
        );
      }
    } catch (error) {
      if (mounted) _showMessage('Could not schedule test notification: $error');
    }
  }

  Future<void> _clearData() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Clear all local data?'),
        content: const Text(
          'This permanently deletes your profile, medicines, reminders and '
          'dose history from this device. It cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete everything'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    setState(() => _working = true);
    try {
      await NotificationService.instance.cancelAllReminders();
      await _profileService.clearAllData();
      ProfileSession.instance.reset();
      if (mounted) {
        await Navigator.of(context).pushReplacement(
          MaterialPageRoute<void>(builder: (_) => const ProfileSetupScreen()),
        );
      }
    } catch (error) {
      if (mounted) _showMessage('Could not clear local data: $error');
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }

  Future<void> _exportBackup() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Export backup?'),
        content: const Text(
          'A copy of your local MedTime Plus database will be saved to a file '
          'you choose. The backup contains your local health records, so keep it '
          'in a safe place.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Export'),
          ),
        ],
      ),
    );
    if (confirmed != true) {
      return;
    }
    setState(() => _working = true);
    try {
      final path = await _backupService.exportToDeviceStorage();
      if (!mounted) return;
      if (path == null) {
        _showMessage('Backup export cancelled.');
      } else {
        _showMessage('Backup saved.');
      }
    } catch (error) {
      if (mounted) _showMessage('Could not export backup: $error');
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }

  Future<void> _restoreBackup() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Restore backup?'),
        content: const Text(
          'This will replace the current local data on this device with the '
          'selected backup file. Your current profiles, medicines, reminders, '
          'records and app lock settings will be replaced. This cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Choose backup'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    setState(() => _working = true);
    try {
      final path = await _backupService.restoreFromPickedFile();
      if (!mounted || path == null) {
        if (mounted) setState(() => _working = false);
        return;
      }
      if (defaultTargetPlatform == TargetPlatform.android) {
        await NotificationService.instance.cancelAllReminders();
        await NotificationService.instance.rescheduleAllReminders();
        await RefillService.instance.rescheduleAll();
        await AppointmentService.instance.rescheduleAll();
      }
      ProfileSession.instance.reset();
      if (!mounted) return;
      // Restart from splash so the restored DB, profile and lock state are loaded.
      await Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute<void>(builder: (_) => const SplashScreen()),
        (_) => false,
      );
    } catch (error) {
      if (mounted) _showMessage('Could not restore backup: $error');
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }

  Future<void> _loadDemoData() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Load demo data?'),
        content: const Text(
          'This adds demo profiles, medicines, dose history, vitals, symptoms, '
          'doctors and appointments for manual testing. It does not change your '
          'existing profiles unless you tap Clear demo data later. Debug builds only.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Load demo data'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    setState(() => _working = true);
    try {
      await DemoDataSeeder().load();
      if (mounted) {
        setState(_reload);
        _showMessage('Demo data loaded (Ahmed is now active).');
      }
    } catch (error) {
      if (mounted) _showMessage('Could not load demo data: $error');
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }

  Future<void> _clearDemoData() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Clear demo data?'),
        content: const Text(
          'This removes the demo profiles (Ahmed, Abdullah Khan, Empty Test) and '
          'their data. Your other profiles are not removed. Debug builds only.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Clear demo data'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    setState(() => _working = true);
    try {
      await DemoDataSeeder().clear();
      if (mounted) {
        setState(_reload);
        _showMessage('Demo data cleared.');
      }
    } catch (error) {
      if (mounted) _showMessage('Could not clear demo data: $error');
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }

  Future<void> _setOrChangePin({_LockState? state}) async {
    final hasPin = state?.pinSet ?? false;
    final currentController = TextEditingController();
    final pinController = TextEditingController();
    final confirmController = TextEditingController();
    String? error;
    final result = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: Text(hasPin ? 'Change PIN' : 'Set app PIN'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (hasPin)
                  TextField(
                    controller: currentController,
                    obscureText: true,
                    keyboardType: TextInputType.number,
                    maxLength: 8,
                    decoration: const InputDecoration(labelText: 'Current PIN'),
                  ),
                TextField(
                  controller: pinController,
                  obscureText: true,
                  keyboardType: TextInputType.number,
                  maxLength: 8,
                  decoration: const InputDecoration(
                    labelText: 'New PIN (4-8 digits)',
                  ),
                ),
                TextField(
                  controller: confirmController,
                  obscureText: true,
                  keyboardType: TextInputType.number,
                  maxLength: 8,
                  decoration: const InputDecoration(
                    labelText: 'Confirm new PIN',
                  ),
                ),
                if (error != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    error!,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                      fontSize: 12,
                    ),
                  ),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () async {
                final pin = pinController.text.trim();
                final confirm = confirmController.text.trim();
                if (pin.length < 4 ||
                    pin.length > 8 ||
                    int.tryParse(pin) == null) {
                  setDialogState(() => error = 'Enter a 4 to 8 digit PIN.');
                  return;
                }
                if (pin != confirm) {
                  setDialogState(() => error = 'PINs do not match.');
                  return;
                }
                if (hasPin) {
                  final ok = await _lockService.verifyPin(
                    currentController.text.trim(),
                  );
                  if (!ok) {
                    setDialogState(() => error = 'Current PIN is incorrect.');
                    return;
                  }
                }
                await _lockService.setPin(pin);
                if (context.mounted) Navigator.pop(context, true);
              },
              child: const Text('Save PIN'),
            ),
          ],
        ),
      ),
    );
    currentController.dispose();
    pinController.dispose();
    confirmController.dispose();
    if (result == true && mounted) {
      setState(_reload);
      _showMessage(hasPin ? 'PIN changed.' : 'App PIN set.');
    }
  }

  Future<void> _removePin() async {
    final pinController = TextEditingController();
    String? error;
    final result = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('Remove app lock?'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'Enter your current PIN to remove the app lock. Anyone with '
                'access to this device will be able to open the app.',
              ),
              const SizedBox(height: 12),
              TextField(
                controller: pinController,
                obscureText: true,
                keyboardType: TextInputType.number,
                maxLength: 8,
                decoration: const InputDecoration(labelText: 'Current PIN'),
              ),
              if (error != null)
                Text(
                  error!,
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.error,
                    fontSize: 12,
                  ),
                ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: Colors.red),
              onPressed: () async {
                final ok = await _lockService.verifyPin(
                  pinController.text.trim(),
                );
                if (!ok) {
                  setDialogState(() => error = 'Current PIN is incorrect.');
                  return;
                }
                await _lockService.clearPin();
                if (context.mounted) Navigator.pop(context, true);
              },
              child: const Text('Remove lock'),
            ),
          ],
        ),
      ),
    );
    pinController.dispose();
    if (result == true && mounted) {
      setState(_reload);
      _showMessage('App lock removed.');
    }
  }

  Future<void> _toggleBiometric(bool enabled) async {
    await _lockService.setBiometricEnabled(enabled);
    if (mounted) {
      setState(_reload);
      _showMessage(
        enabled ? 'Biometric unlock enabled.' : 'Biometric unlock disabled.',
      );
    }
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  void _showInformation(String title, String message) {
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: const AppHeader(),
      body: FutureBuilder<UserProfile?>(
        future: _profile,
        builder: (context, snapshot) {
          final profile = snapshot.data;
          final name = profile?.name ?? 'Local user';
          final details = [
            if (profile?.relation != null &&
                profile!.relation!.trim().isNotEmpty)
              profile.relation!.trim(),
            if (profile?.email != null) profile!.email!,
            if (profile?.age != null) 'Age ${profile!.age}',
          ].join(' • ');
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
            children: [
              Text(
                'Profile & Settings',
                style: Theme.of(context).textTheme.headlineSmall
                    ?.copyWith(fontWeight: FontWeight.w900),
              ),
              const SizedBox(height: 4),
              const Text(
                'Manage your details, reminders, and app preferences.',
                style: TextStyle(color: Color(0xFF667085)),
              ),
              const SizedBox(height: 16),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    children: [
                      Container(
                        width: 72,
                        height: 72,
                        decoration: BoxDecoration(
                          color: const Color(0xFFEAF1FF),
                          borderRadius: BorderRadius.circular(36),
                        ),
                        child: const Icon(
                          Icons.person,
                          color: Color(0xFF2459A9),
                          size: 34,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        name,
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 18,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        details.isEmpty
                            ? 'Active profile stored on this device'
                            : details,
                        style: const TextStyle(
                          color: Color(0xFF667085),
                          fontSize: 12,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: _editProfile,
                              icon: const Icon(Icons.edit_outlined, size: 17),
                              label: const Text('Edit profile'),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: _openProfiles,
                              icon: const Icon(Icons.people_outline, size: 17),
                              label: const Text('Profiles'),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 18),
              const Text(
                'PREFERENCES',
                style: TextStyle(
                  color: Color(0xFF667085),
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1,
                ),
              ),
              const SizedBox(height: 8),
              Card(
                child: Column(
                  children: [
                    FutureBuilder<({bool notifications, bool exactAlarms})>(
                      future: _permission,
                      builder: (context, permissionSnapshot) {
                        final status = permissionSnapshot.data;
                        final subtitle = status == null
                            ? 'Checking permission status...'
                            : status.notifications
                            ? (status.exactAlarms
                                  ? 'Enabled • exact timing allowed'
                                  : 'Enabled • approximate timing')
                            : 'Off • reminders will not be shown';
                        return ListTile(
                          leading: Container(
                            width: 38,
                            height: 38,
                            decoration: BoxDecoration(
                              color: const Color(0xFFEAF1FF),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: const Icon(
                              Icons.notifications_outlined,
                              color: Color(0xFF2459A9),
                            ),
                          ),
                          title: const Text('Notifications'),
                          subtitle: Text(subtitle),
                          trailing: _working
                              ? const SizedBox(
                                  width: 24,
                                  height: 24,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : (status != null && !status.notifications)
                              ? const Icon(Icons.settings)
                              : const Icon(Icons.chevron_right),
                          onTap: _working
                              ? null
                              : (status != null && !status.notifications)
                              ? _openNotificationSettings
                              : _requestNotifications,
                        );
                      },
                    ),
                    const Divider(height: 1),
                    ListTile(
                      leading: const Icon(
                        Icons.dark_mode_outlined,
                        color: Color(0xFF2459A9),
                      ),
                      title: const Text('Dark appearance'),
                      subtitle: const Text('System theme is used'),
                      onTap: () => _showInformation(
                        'Dark appearance',
                        'Dark appearance is not enabled yet. The app currently '
                            'follows its light health-organizer theme.',
                      ),
                    ),
                    const Divider(height: 1),
                    ListTile(
                      leading: const Icon(
                        Icons.alarm_add_outlined,
                        color: Color(0xFF2459A9),
                      ),
                      title: const Text('Test notification'),
                      subtitle: const Text(
                        'Show a reminder in about one minute',
                      ),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: _scheduleTest,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              const Text(
                'APP & PRIVACY',
                style: TextStyle(
                  color: Color(0xFF667085),
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1,
                ),
              ),
              const SizedBox(height: 8),
              Card(
                child: Column(
                  children: [
                    FutureBuilder<_LockState>(
                      future: _lockState,
                      builder: (context, lockSnapshot) {
                        final state = lockSnapshot.data;
                        final pinSet = state?.pinSet ?? false;
                        return Column(
                          children: [
                            ListTile(
                              leading: const Icon(
                                Icons.lock_outline,
                                color: Color(0xFF19A477),
                              ),
                              title: const Text('App lock PIN'),
                              subtitle: Text(
                                pinSet
                                    ? 'PIN is set. The app asks for it on start.'
                                    : 'Protect the app with a PIN on startup.',
                              ),
                              trailing: const Icon(Icons.chevron_right),
                              onTap: _working
                                  ? null
                                  : () => _setOrChangePin(state: state),
                            ),
                            if (pinSet) ...[
                              const Divider(height: 1),
                              SwitchListTile(
                                secondary: const Icon(
                                  Icons.fingerprint_rounded,
                                  color: Color(0xFF19A477),
                                ),
                                title: const Text('Biometric unlock'),
                                subtitle: Text(
                                  (state?.canUseBiometrics ?? false)
                                      ? 'Allow device fingerprint or face unlock.'
                                      : 'No device biometric available on this device.',
                                ),
                                value: state?.biometricEnabled ?? false,
                                onChanged:
                                    _working ||
                                        !(state?.canUseBiometrics ?? false)
                                    ? null
                                    : _toggleBiometric,
                              ),
                              const Divider(height: 1),
                              ListTile(
                                leading: const Icon(
                                  Icons.lock_open_outlined,
                                  color: Color(0xFFDC5555),
                                ),
                                title: const Text('Remove app lock'),
                                subtitle: const Text(
                                  'Turn off the startup PIN',
                                ),
                                trailing: const Icon(Icons.chevron_right),
                                onTap: _working ? null : _removePin,
                              ),
                            ],
                          ],
                        );
                      },
                    ),
                    const Divider(height: 1),
                    ListTile(
                      leading: const Icon(
                        Icons.backup_outlined,
                        color: Color(0xFF2459A9),
                      ),
                      title: const Text('Export backup'),
                      subtitle: const Text(
                        'Save a copy of your local database',
                      ),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: _working ? null : _exportBackup,
                    ),
                    const Divider(height: 1),
                    ListTile(
                      leading: const Icon(
                        Icons.restore_outlined,
                        color: Color(0xFF2459A9),
                      ),
                      title: const Text('Restore backup'),
                      subtitle: const Text(
                        'Replace local data from a backup file',
                      ),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: _working ? null : _restoreBackup,
                    ),
                    const Divider(height: 1),
                    ListTile(
                      leading: const Icon(
                        Icons.folder_shared_outlined,
                        color: Color(0xFF19A477),
                      ),
                      title: const Text('Local data'),
                      subtitle: const Text(
                        'Your data is stored only on this device',
                      ),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => _showInformation(
                        'Local data',
                        'Your medicines, reminders, and dose history are stored '
                            'only in this device database. Backups are files you control. '
                            'The data is not encrypted by the app.',
                      ),
                    ),
                    const Divider(height: 1),
                    ListTile(
                      leading: const Icon(
                        Icons.info_outline,
                        color: Color(0xFF2459A9),
                      ),
                      title: const Text('About MedTime Plus'),
                      subtitle: const Text(
                        'Version 1.0.0 • Local reminder organizer',
                      ),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => _showInformation(
                        'About MedTime Plus',
                        'MedTime Plus helps you organize medicine schedules and '
                            'track dose history offline. It is not a medical app.',
                      ),
                    ),
                    const Divider(height: 1),
                    ListTile(
                      leading: const Icon(
                        Icons.delete_forever_outlined,
                        color: Color(0xFFDC5555),
                      ),
                      title: const Text('Clear local data'),
                      subtitle: const Text(
                        'Delete profile, medicines and history',
                      ),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: _working ? null : _clearData,
                    ),
                  ],
                ),
              ),
              if (kDebugMode) ...[
                const SizedBox(height: 18),
                const Text(
                  'DEBUG TOOLS',
                  style: TextStyle(
                    color: Color(0xFF667085),
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1,
                  ),
                ),
                const SizedBox(height: 8),
                Card(
                  child: Column(
                    children: [
                      ListTile(
                        leading: const Icon(
                          Icons.science_outlined,
                          color: Color(0xFF2459A9),
                        ),
                        title: const Text('Load demo data'),
                        subtitle: const Text(
                          'Add sample profiles, medicines, history and vitals',
                        ),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: _working ? null : _loadDemoData,
                      ),
                      const Divider(height: 1),
                      ListTile(
                        leading: const Icon(
                          Icons.cleaning_services_outlined,
                          color: Color(0xFFDC5555),
                        ),
                        title: const Text('Clear demo data'),
                        subtitle: const Text(
                          'Remove demo profiles only (keeps your real data)',
                        ),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: _working ? null : _clearDemoData,
                      ),
                    ],
                  ),
                ),
              ],
            ],
          );
        },
      ),
    );
  }
}
