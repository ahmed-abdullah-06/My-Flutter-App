import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../models/user_model.dart';
import '../services/appointment_service.dart';
import '../services/notification_service.dart';
import '../services/profile_service.dart';
import '../services/profile_session.dart';
import '../services/refill_service.dart';
import '../widgets/app_header.dart';
import '../widgets/profile_form_dialog.dart';

/// Add, edit, delete and switch between local profiles.
class ProfileManagerScreen extends StatefulWidget {
  const ProfileManagerScreen({super.key});

  @override
  State<ProfileManagerScreen> createState() => _ProfileManagerScreenState();
}

class _ProfileManagerScreenState extends State<ProfileManagerScreen> {
  final _service = ProfileService();
  late Future<List<UserProfile>> _profiles;
  bool _working = false;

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

  void _reload() => _profiles = _service.getProfiles();

  Future<void> _add() async {
    final created = await showProfileFormDialog(context, title: 'Add profile');
    if (created == null) return;
    try {
      final id = await _service.saveProfile(created);
      await _service.setActiveProfileId(id);
      await ProfileSession.instance.load();
      if (mounted) {
        setState(_reload);
        _showMessage('${created.name} added and selected.');
      }
    } catch (error) {
      if (mounted) _showMessage('Could not add profile: $error');
    }
  }

  Future<void> _edit(UserProfile profile) async {
    final updated = await showProfileFormDialog(
      context,
      title: 'Edit profile',
      profile: profile,
    );
    if (updated == null) return;
    try {
      await _service.saveProfile(updated);
      await ProfileSession.instance.load();
      if (mounted) {
        setState(_reload);
        _showMessage('Profile updated.');
      }
    } catch (error) {
      if (mounted) _showMessage('Could not save profile: $error');
    }
  }

  Future<void> _activate(UserProfile profile) async {
    if (profile.id == null || profile.id == ProfileSession.instance.activeId) {
      return;
    }
    await ProfileSession.instance.switchTo(profile.id!);
    if (mounted) _showMessage('Switched to ${profile.name}.');
  }

  Future<void> _delete(UserProfile profile, int totalProfiles) async {
    if (profile.id == null) return;
    if (totalProfiles <= 1) {
      _showMessage('Keep at least one profile.');
      return;
    }
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Delete ${profile.name}?'),
        content: const Text(
          'This permanently deletes this profile, its medicines, reminders '
          'and dose history from this device. It cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete profile'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    setState(() => _working = true);
    try {
      final deletedActiveProfile = profile.id == ProfileSession.instance.activeId;
      await _service.deleteProfile(profile.id!);
      if (deletedActiveProfile) {
        final remaining = await _service.getProfiles();
        if (remaining.isNotEmpty) {
          await ProfileSession.instance.switchTo(remaining.first.id!);
        }
      }
      // Reminders for the deleted profile must disappear from the device.
      if (defaultTargetPlatform == TargetPlatform.android) {
        await NotificationService.instance.cancelAllReminders();
        await NotificationService.instance.rescheduleAllReminders();
        await RefillService.instance.rescheduleAll();
        await AppointmentService.instance.rescheduleAll();
      }
      if (mounted) {
        setState(_reload);
        _showMessage('Profile deleted.');
      }
    } catch (error) {
      if (mounted) {
        _showMessage(error.toString().replaceFirst('Bad state: ', ''));
      }
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: const AppHeader(),
      body: FutureBuilder<List<UserProfile>>(
        future: _profiles,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Text('Could not load profiles.'),
                  const SizedBox(height: 12),
                  OutlinedButton(
                    onPressed: () => setState(_reload),
                    child: const Text('Retry'),
                  ),
                ],
              ),
            );
          }

          final profiles = snapshot.data ?? [];
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Profiles',
                          style: Theme.of(context).textTheme.headlineSmall
                              ?.copyWith(fontWeight: FontWeight.w900),
                        ),
                        const SizedBox(height: 4),
                        const Text(
                          'Keep medicines, history and statistics separate '
                          'for each person.',
                          style: TextStyle(color: Color(0xFF667085)),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(
                      color: const Color(0xFFEAF1FF),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      '${profiles.length} profile${profiles.length == 1 ? '' : 's'}',
                      style: const TextStyle(
                        color: Color(0xFF2459A9),
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              if (profiles.isEmpty)
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      children: [
                        const Icon(Icons.people_outline,
                            size: 48, color: Color(0xFF2459A9)),
                        const SizedBox(height: 12),
                        const Text(
                          'No profiles yet',
                          style: TextStyle(fontWeight: FontWeight.w800),
                        ),
                        const SizedBox(height: 4),
                        const Text(
                          'Add a profile to organise medicines for one person.',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: Color(0xFF667085)),
                        ),
                        const SizedBox(height: 16),
                        FilledButton.icon(
                          onPressed: _working ? null : _add,
                          icon: const Icon(Icons.add),
                          label: const Text('Add profile'),
                        ),
                      ],
                    ),
                  ),
                )
              else ...[
                for (final profile in profiles)
                  Card(
                    margin: const EdgeInsets.only(bottom: 10),
                    color: profile.id == ProfileSession.instance.activeId
                        ? const Color(0xFFEAF1FF)
                        : null,
                    child: InkWell(
                      borderRadius: BorderRadius.circular(16),
                      onTap: () => _activate(profile),
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(14, 10, 6, 10),
                        child: Row(
                          children: [
                            CircleAvatar(
                              radius: 21,
                              backgroundColor: profile.id ==
                                      ProfileSession.instance.activeId
                                  ? const Color(0xFF2459A9)
                                  : const Color(0xFFE5EAF2),
                              child: Text(
                                _initial(profile.name),
                                style: TextStyle(
                                  color: profile.id ==
                                          ProfileSession.instance.activeId
                                      ? Colors.white
                                      : const Color(0xFF2459A9),
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Flexible(
                                        child: Text(
                                          profile.name,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            fontWeight: FontWeight.w800,
                                            fontSize: 15,
                                          ),
                                        ),
                                      ),
                                      if (profile.id ==
                                          ProfileSession.instance.activeId) ...[
                                        const SizedBox(width: 6),
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                              horizontal: 7, vertical: 2),
                                          decoration: BoxDecoration(
                                            color: const Color(0xFF19A477),
                                            borderRadius:
                                                BorderRadius.circular(20),
                                          ),
                                          child: const Text(
                                            'Active',
                                            style: TextStyle(
                                              color: Colors.white,
                                              fontSize: 9,
                                              fontWeight: FontWeight.w800,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    _details(profile),
                                    style: const TextStyle(
                                      color: Color(0xFF667085),
                                      fontSize: 12,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            PopupMenuButton<String>(
                              tooltip: 'Profile options',
                              onSelected: (value) {
                                if (value == 'edit') _edit(profile);
                                if (value == 'delete') {
                                  _delete(profile, profiles.length);
                                }
                              },
                              itemBuilder: (_) => const [
                                PopupMenuItem(
                                  value: 'edit',
                                  child: Text('Edit'),
                                ),
                                PopupMenuItem(
                                  value: 'delete',
                                  child: Text('Delete'),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                const SizedBox(height: 6),
                const Text(
                  'Tap a profile to make it active. New medicines, doses and '
                  'statistics use the active profile.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Color(0xFF667085), fontSize: 11),
                ),
              ],
            ],
          );
        },
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _working ? null : _add,
        icon: const Icon(Icons.add),
        label: const Text('Add profile'),
      ),
    );
  }

  String _initial(String name) =>
      name.trim().isEmpty ? '?' : name.trim().substring(0, 1).toUpperCase();

  String _details(UserProfile profile) {
    final parts = <String>[
      if (profile.relation != null && profile.relation!.trim().isNotEmpty)
        profile.relation!.trim(),
      if (profile.age != null) 'Age ${profile.age}',
      if (profile.email != null && profile.email!.trim().isNotEmpty)
        profile.email!.trim(),
    ];
    return parts.isEmpty ? 'Local profile' : parts.join(' • ');
  }
}
