import 'package:flutter/foundation.dart';

import '../models/user_model.dart';
import 'profile_service.dart';

/// Holds the profile currently in use and notifies screens when it changes.
///
/// Services fall back to [activeId] when no profile id is supplied, and every
/// screen listens to this object so switching profiles refreshes its data.
class ProfileSession extends ChangeNotifier {
  ProfileSession._();

  static final ProfileSession instance = ProfileSession._();

  UserProfile? _activeProfile;
  int _activeId = 1;

  UserProfile? get activeProfile => _activeProfile;
  int get activeId => _activeId;

  /// Reads the saved active profile (or the first profile as a fallback).
  Future<void> load() async {
    final profile = await ProfileService.instance.getActiveProfile();
    _activeProfile = profile;
    _activeId = profile?.id ?? 1;
    notifyListeners();
  }

  /// Persists and applies a profile switch.
  Future<void> switchTo(int profileId) async {
    if (_activeId == profileId && _activeProfile?.id == profileId) return;
    final profile = await ProfileService.instance.getProfileById(profileId);
    if (profile?.id == null) return;
    await ProfileService.instance.setActiveProfileId(profileId);
    _activeProfile = profile;
    _activeId = profileId;
    notifyListeners();
  }

  /// Drops in-memory state, e.g. after clearing all local data.
  void reset() {
    _activeProfile = null;
    _activeId = 1;
    notifyListeners();
  }
}
