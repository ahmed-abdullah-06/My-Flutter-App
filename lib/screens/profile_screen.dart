import 'package:flutter/material.dart';

import '../models/user_model.dart';
import '../services/notification_service.dart';
import '../services/profile_service.dart';
import '../widgets/app_header.dart';
import 'profile_setup_screen.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final _profileService = ProfileService();
  bool _working = false;
  late Future<UserProfile?> _profile;
  late Future<({bool notifications, bool exactAlarms})> _permission;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  void _reload() {
    _profile = _profileService.getProfile();
    _permission = NotificationService.instance.permissionStatus();
  }

  Future<void> _editProfile() async {
    final profile = await _profile;
    if (!mounted) return;
    final nameController = TextEditingController(text: profile?.name ?? '');
    final emailController = TextEditingController(text: profile?.email ?? '');
    final ageController = TextEditingController(
      text: profile?.age?.toString() ?? '',
    );
    final formKey = GlobalKey<FormState>();
    final saved = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Edit profile'),
        content: Form(
          key: formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  controller: nameController,
                  decoration: const InputDecoration(labelText: 'Name'),
                  validator: (value) => value == null || value.trim().isEmpty
                      ? 'Enter your name'
                      : null,
                ),
                TextFormField(
                  controller: emailController,
                  decoration: const InputDecoration(labelText: 'Email'),
                  keyboardType: TextInputType.emailAddress,
                ),
                TextFormField(
                  controller: ageController,
                  decoration: const InputDecoration(labelText: 'Age'),
                  keyboardType: TextInputType.number,
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              if (formKey.currentState!.validate()) {
                Navigator.pop(context, true);
              }
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
    if (saved != true || !mounted) {
      nameController.dispose();
      emailController.dispose();
      ageController.dispose();
      return;
    }

    final ageText = ageController.text.trim();
    final age = ageText.isEmpty ? null : int.tryParse(ageText);
    if (ageText.isNotEmpty && age == null) {
      _showMessage('Age must be a whole number.');
      nameController.dispose();
      emailController.dispose();
      ageController.dispose();
      return;
    }

    final updated = UserProfile(
      id: profile?.id ?? 1,
      name: nameController.text.trim(),
      email: emailController.text.trim().isEmpty
          ? null
          : emailController.text.trim(),
      age: age,
      createdAt: profile?.createdAt ?? DateTime.now(),
    );
    try {
      await _profileService.saveProfile(updated);
      if (mounted) {
        setState(() => _profile = Future.value(updated));
        _showMessage('Profile saved.');
      }
    } catch (error) {
      if (mounted) _showMessage('Could not save profile: $error');
    } finally {
      nameController.dispose();
      emailController.dispose();
      ageController.dispose();
    }
  }

  Future<void> _requestNotifications() async {
    setState(() => _working = true);
    try {
      final granted = await NotificationService.instance.ensurePermissions();
      if (mounted) {
        _showMessage(
          granted
              ? 'Notification permission enabled.'
              : 'Notification permission is off. Open Android Settings to enable reminders.',
        );
        _reload();
      }
    } catch (error) {
      if (mounted) _showMessage('Could not request notification permission: $error');
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }

  Future<void> _openNotificationSettings() async {
    try {
      await NotificationService.instance.openNotificationSettings();
    } catch (error) {
      if (mounted) _showMessage('Could not open notification settings: $error');
    }
  }

  Future<void> _scheduleTest() async {
    try {
      await NotificationService.instance.scheduleTestNotification();
      if (mounted) {
        _showMessage('Test notification scheduled for about one minute from now.');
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
                        child: const Icon(Icons.person,
                            color: Color(0xFF2459A9), size: 34),
                      ),
                      const SizedBox(height: 12),
                      Text(name,
                          style: const TextStyle(
                              fontWeight: FontWeight.w800, fontSize: 18)),
                      const SizedBox(height: 3),
                      Text(
                        details.isEmpty
                            ? 'One profile stored on this device'
                            : details,
                        style: const TextStyle(color: Color(0xFF667085), fontSize: 12),
                      ),
                      const SizedBox(height: 12),
                      OutlinedButton.icon(
                        onPressed: _editProfile,
                        icon: const Icon(Icons.edit_outlined, size: 17),
                        label: const Text('Edit profile'),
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
                            child: const Icon(Icons.notifications_outlined,
                                color: Color(0xFF2459A9)),
                          ),
                          title: const Text('Notifications'),
                          subtitle: Text(subtitle),
                          trailing: _working
                              ? const SizedBox(
                                  width: 24,
                                  height: 24,
                                  child: CircularProgressIndicator(strokeWidth: 2),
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
                      leading: const Icon(Icons.dark_mode_outlined,
                          color: Color(0xFF2459A9)),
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
                      leading: const Icon(Icons.alarm_add_outlined,
                          color: Color(0xFF2459A9)),
                      title: const Text('Test notification'),
                      subtitle: const Text('Show a reminder in about one minute'),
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
                    ListTile(
                      leading: const Icon(Icons.lock_outline,
                          color: Color(0xFF19A477)),
                      title: const Text('Local data'),
                      subtitle: const Text('Your data is stored only on this device'),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => _showInformation(
                        'Local data',
                        'Your medicines, reminders, and dose history are stored '
                        'only in this device database. The data is not encrypted.',
                      ),
                    ),
                    const Divider(height: 1),
                    ListTile(
                      leading: const Icon(Icons.info_outline,
                          color: Color(0xFF2459A9)),
                      title: const Text('About MedTime Plus'),
                      subtitle: const Text('Version 1.0.0 • Local reminder organizer'),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => _showInformation(
                        'About MedTime Plus',
                        'MedTime Plus helps you organize medicine schedules and '
                        'track dose history offline. It is not a medical app.',
                      ),
                    ),
                    const Divider(height: 1),
                    ListTile(
                      leading: const Icon(Icons.delete_forever_outlined,
                          color: Color(0xFFDC5555)),
                      title: const Text('Clear local data'),
                      subtitle: const Text('Delete profile, medicines and history'),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: _working ? null : _clearData,
                    ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
