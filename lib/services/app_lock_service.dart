import 'package:flutter/services.dart';
import 'package:local_auth/local_auth.dart';

import 'settings_service.dart';

/// Stores an app-lock PIN as a salted hash and handles unlock checks.
class AppLockService {
  AppLockService({SettingsService? settings, LocalAuthentication? auth})
    : _settings = settings ?? SettingsService.instance,
      _auth = auth ?? LocalAuthentication();

  static final AppLockService instance = AppLockService();

  static const pinHashKey = 'app_lock_pin_hash';
  static const pinSaltKey = 'app_lock_pin_salt';
  static const biometricEnabledKey = 'app_lock_biometric_enabled';

  final SettingsService _settings;
  final LocalAuthentication _auth;

  Future<bool> isPinSet() async =>
      (await _settings.getValue(pinHashKey)) != null;

  Future<bool> isBiometricEnabled() async =>
      (await _settings.getValue(biometricEnabledKey)) == '1';

  Future<bool> canUseBiometrics() async {
    try {
      final supported = await _auth.isDeviceSupported();
      if (!supported) return false;
      final canCheck = await _auth.canCheckBiometrics;
      if (canCheck) return true;
      final available = await _auth.getAvailableBiometrics();
      return available.isNotEmpty;
    } on PlatformException {
      return false;
    }
  }

  Future<void> setPin(String pin) async {
    final salt = SettingsService.generateSalt();
    final hash = SettingsService.hashPin(pin, salt);
    await _settings.setValue(pinSaltKey, salt);
    await _settings.setValue(pinHashKey, hash);
  }

  Future<void> clearPin() async {
    await _settings.remove(pinHashKey);
    await _settings.remove(pinSaltKey);
    await _settings.remove(biometricEnabledKey);
  }

  Future<void> setBiometricEnabled(bool enabled) async {
    await _settings.setValue(biometricEnabledKey, enabled ? '1' : '0');
  }

  Future<bool> verifyPin(String pin) async {
    final salt = await _settings.getValue(pinSaltKey);
    final expected = await _settings.getValue(pinHashKey);
    if (salt == null || expected == null) return false;
    final actual = SettingsService.hashPin(pin, salt);
    if (actual.length != expected.length) return false;
    var diff = 0;
    for (var i = 0; i < actual.length; i++) {
      diff |= actual.codeUnitAt(i) ^ expected.codeUnitAt(i);
    }
    return diff == 0;
  }

  /// Prompts for device biometric/PIN credential. Returns true on success.
  Future<bool> authenticateWithBiometrics() async {
    try {
      return await _auth.authenticate(
        localizedReason: 'Unlock MedTime Plus',
        options: const AuthenticationOptions(
          biometricOnly: false,
          stickyAuth: true,
          useErrorDialogs: true,
        ),
      );
    } on PlatformException {
      return false;
    }
  }
}
