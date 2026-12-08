import 'package:material_ui/material_ui.dart';

import '../models/user_model.dart';
import '../routes/app_routes.dart';
import '../services/profile_service.dart';
import '../services/profile_session.dart';

const _manageProfiles = -1;

/// Compact profile chip shown in the app bar. Tapping it opens the switcher.
class ProfileSwitcherButton extends StatelessWidget {
  const ProfileSwitcherButton({super.key});

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: ProfileSession.instance,
      builder: (context, _) {
        final profile = ProfileSession.instance.activeProfile;
        final name = profile == null ? '' : _displayName(profile);
        return Padding(
          padding: const EdgeInsets.only(right: 8),
          child: InkWell(
            onTap: () => showProfileSwitcher(context),
            borderRadius: BorderRadius.circular(9),
            child: Container(
              height: 30,
              padding: const EdgeInsets.symmetric(horizontal: 8),
              decoration: BoxDecoration(
                color: const Color(0xFFF2F5F9),
                borderRadius: BorderRadius.circular(9),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (name.isEmpty)
                    const Icon(
                      Icons.person_outline,
                      size: 15,
                      color: Color(0xFF2459A9),
                    )
                  else ...[
                    CircleAvatar(
                      radius: 9,
                      backgroundColor: const Color(0xFF2459A9),
                      child: Text(
                        _initial(name),
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 9,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 70),
                      child: Text(
                        name,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Color(0xFF17233C),
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(width: 2),
                  const Icon(
                    Icons.keyboard_arrow_down,
                    size: 15,
                    color: Color(0xFF667085),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Shows the profile switcher bottom sheet and applies the chosen profile.
Future<void> showProfileSwitcher(BuildContext context) async {
  final selected = await showModalBottomSheet<int>(
    context: context,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
    ),
    builder: (_) => const _ProfileSwitcherSheet(),
  );
  if (selected == null) return;
  if (selected == _manageProfiles) {
    if (context.mounted) {
      await Navigator.pushNamed(context, AppRoutes.profileManager);
    }
    return;
  }
  await ProfileSession.instance.switchTo(selected);
}

String _displayName(UserProfile? profile) {
  final name = profile?.name.trim() ?? '';
  return name.isEmpty ? 'Profile' : name;
}

String _initial(String name) =>
    name.isEmpty ? '?' : name.substring(0, 1).toUpperCase();

class _ProfileSwitcherSheet extends StatelessWidget {
  const _ProfileSwitcherSheet();

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: FutureBuilder<List<UserProfile>>(
        future: ProfileService.instance.getProfiles(),
        builder: (context, snapshot) {
          final profiles = snapshot.data ?? const <UserProfile>[];
          final activeId = ProfileSession.instance.activeId;
          return Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Padding(
                padding: EdgeInsets.fromLTRB(20, 18, 20, 6),
                child: Text(
                  'Switch profile',
                  style: TextStyle(fontWeight: FontWeight.w900, fontSize: 17),
                ),
              ),
              const Padding(
                padding: EdgeInsets.fromLTRB(20, 0, 20, 10),
                child: Text(
                  'Medicines, history and statistics follow the active profile.',
                  style: TextStyle(color: Color(0xFF667085), fontSize: 12),
                ),
              ),
              if (snapshot.connectionState == ConnectionState.waiting)
                const Padding(
                  padding: EdgeInsets.all(24),
                  child: Center(child: CircularProgressIndicator()),
                )
              else if (profiles.isEmpty)
                const Padding(
                  padding: EdgeInsets.fromLTRB(20, 8, 20, 16),
                  child: Text('No profiles yet. Add one to get started.'),
                )
              else
                Flexible(
                  child: ListView(
                    shrinkWrap: true,
                    children: [
                      for (final profile in profiles)
                        ListTile(
                          leading: CircleAvatar(
                            backgroundColor: const Color(0xFFEAF1FF),
                            child: Text(
                              _initial(_displayName(profile)),
                              style: const TextStyle(
                                color: Color(0xFF2459A9),
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                          title: Text(
                            _displayName(profile),
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                          subtitle: Text(_profileDetails(profile)),
                          trailing: profile.id == activeId
                              ? const Icon(Icons.check_circle,
                                  color: Color(0xFF19A477))
                              : null,
                          onTap: profile.id == null
                              ? null
                              : () => Navigator.pop(context, profile.id),
                        ),
                    ],
                  ),
                ),
              const Divider(height: 1),
              ListTile(
                leading: const Icon(Icons.people_outline,
                    color: Color(0xFF2459A9)),
                title: const Text('Manage profiles'),
                subtitle: const Text('Add, edit or delete profiles'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => Navigator.pop(context, _manageProfiles),
              ),
              const SizedBox(height: 6),
            ],
          );
        },
      ),
    );
  }
}

String _profileDetails(UserProfile profile) {
  final parts = <String>[
    if (profile.relation != null && profile.relation!.trim().isNotEmpty)
      profile.relation!.trim(),
    if (profile.age != null) 'Age ${profile.age}',
    if (profile.email != null && profile.email!.trim().isNotEmpty)
      profile.email!.trim(),
  ];
  return parts.isEmpty ? 'Local profile' : parts.join(' • ');
}
