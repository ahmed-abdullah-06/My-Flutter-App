import 'package:material_ui/material_ui.dart';

import '../models/user_model.dart';
import '../services/notification_service.dart';
import '../services/profile_service.dart';
import '../services/profile_session.dart';
import '../utils/app_colors.dart';
import '../main.dart';

/// First-launch screen. Creates the first local profile, then enters the app.
class ProfileSetupScreen extends StatefulWidget {
  const ProfileSetupScreen({super.key});

  @override
  State<ProfileSetupScreen> createState() => _ProfileSetupScreenState();
}

class _ProfileSetupScreenState extends State<ProfileSetupScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _ageController = TextEditingController();
  final _profileService = ProfileService();
  bool _saving = false;

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _ageController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    final ageText = _ageController.text.trim();
    final age = ageText.isEmpty ? null : int.tryParse(ageText);
    if (ageText.isNotEmpty && age == null) {
      _showMessage('Age must be a whole number.');
      return;
    }

    setState(() => _saving = true);
    try {
      final profileId = await _profileService.saveProfile(UserProfile(
        name: _nameController.text.trim(),
        email: _emailController.text.trim().isEmpty
            ? null
            : _emailController.text.trim(),
        age: age,
        createdAt: DateTime.now(),
      ));
      await _profileService.setActiveProfileId(profileId);
      await ProfileSession.instance.load();

      // Ask for reminder permission at a natural, user-initiated moment.
      if (!mounted) return;
      final granted = await _explainAndRequestPermission();
      if (!mounted) return;
      if (!granted) {
        _showMessage(
          'Profile saved. Enable notifications in Android Settings if you want reminders.',
        );
      }
      await Navigator.of(context).pushReplacement(
        MaterialPageRoute<void>(builder: (_) => const AppShell()),
      );
    } catch (error) {
      if (mounted) _showMessage('Could not save profile: $error');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<bool> _explainAndRequestPermission() async {
    final explained = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Medicine reminders'),
        content: const Text(
          'MedTime Plus can remind you at the times you enter. It needs '
          'notification permission to show those reminders. Your data stays '
          'on this device and no reminder is medical advice.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Not now'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Continue'),
          ),
        ],
      ),
    );
    if (explained != true) return false;
    return NotificationService.instance.ensurePermissions();
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Icon(Icons.favorite_outline,
                      color: AppColors.primary, size: 56),
                  const SizedBox(height: 16),
                  Text(
                    'Welcome to MedTime Plus',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.headlineSmall
                        ?.copyWith(fontWeight: FontWeight.w900),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Your Health. Your Schedule. Your Reminder.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: AppColors.muted, fontSize: 13),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Create your local profile to organise medicines. '
                    'You can add more profiles for family members later, and '
                    'everything is stored only on this device.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: AppColors.muted, fontSize: 12),
                  ),
                  const SizedBox(height: 28),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        children: [
                          TextFormField(
                            controller: _nameController,
                            textCapitalization: TextCapitalization.words,
                            decoration: const InputDecoration(
                              labelText: 'Name *',
                              prefixIcon: Icon(Icons.person_outline),
                            ),
                            validator: (value) => value == null ||
                                    value.trim().isEmpty
                                ? 'Enter your name'
                                : null,
                          ),
                          const SizedBox(height: 14),
                          TextFormField(
                            controller: _emailController,
                            keyboardType: TextInputType.emailAddress,
                            decoration: const InputDecoration(
                              labelText: 'Email (optional)',
                              prefixIcon: Icon(Icons.email_outlined),
                            ),
                          ),
                          const SizedBox(height: 14),
                          TextFormField(
                            controller: _ageController,
                            keyboardType: TextInputType.number,
                            decoration: const InputDecoration(
                              labelText: 'Age (optional)',
                              prefixIcon: Icon(Icons.numbers),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 24),
                  FilledButton.icon(
                    onPressed: _saving ? null : _save,
                    icon: const Icon(Icons.check),
                    label: Text(_saving ? 'Saving...' : 'Get started'),
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'MedTime Plus organises schedules you enter yourself. '
                    'It does not prescribe doses or give medical advice.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: AppColors.muted, fontSize: 11),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
