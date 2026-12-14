import 'package:material_ui/material_ui.dart';

import '../services/app_lock_service.dart';
import '../utils/app_colors.dart';

/// Full-screen PIN/biometric gate shown on app start when a lock is set.
class LockScreen extends StatefulWidget {
  const LockScreen({
    super.key,
    required this.onUnlocked,
    this.canUseBiometrics = false,
    this.biometricEnabled = false,
  });

  final VoidCallback onUnlocked;
  final bool canUseBiometrics;
  final bool biometricEnabled;

  @override
  State<LockScreen> createState() => _LockScreenState();
}

class _LockScreenState extends State<LockScreen> {
  final _service = AppLockService.instance;
  String _pin = '';
  String? _error;
  bool _checking = false;

  @override
  void initState() {
    super.initState();
    // Try biometrics automatically when enabled.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (widget.biometricEnabled && widget.canUseBiometrics) {
        _unlockWithBiometrics();
      }
    });
  }

  void _append(String digit) {
    if (_checking || _pin.length >= 8) return;
    setState(() {
      _pin += digit;
      _error = null;
    });
  }

  void _backspace() {
    if (_checking || _pin.isEmpty) return;
    setState(() {
      _pin = _pin.substring(0, _pin.length - 1);
      _error = null;
    });
  }

  Future<void> _tryUnlock() async {
    if (_checking || _pin.length < 4) return;
    setState(() => _checking = true);
    final ok = await _service.verifyPin(_pin);
    if (!mounted) return;
    if (ok) {
      widget.onUnlocked();
      return;
    }
    setState(() {
      _checking = false;
      _pin = '';
      _error = 'Incorrect PIN. Try again.';
    });
  }

  Future<void> _unlockWithBiometrics() async {
    if (_checking) return;
    setState(() {
      _checking = true;
      _error = null;
    });
    final ok = await _service.authenticateWithBiometrics();
    if (!mounted) return;
    if (ok) {
      widget.onUnlocked();
      return;
    }
    setState(() => _checking = false);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 360),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    width: 72,
                    height: 72,
                    decoration: BoxDecoration(
                      color: AppColors.primary,
                      borderRadius: BorderRadius.circular(22),
                    ),
                    child: const Icon(
                      Icons.lock_outline_rounded,
                      color: Colors.white,
                      size: 36,
                    ),
                  ),
                  const SizedBox(height: 18),
                  Text(
                    'MedTime Plus is locked',
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w900,
                      color: AppColors.text,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Enter your PIN to continue. Your data stays on this device.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: AppColors.muted, fontSize: 13),
                  ),
                  const SizedBox(height: 24),
                  _PinDots(length: _pin.length),
                  const SizedBox(height: 10),
                  SizedBox(
                    height: 22,
                    child: _error == null
                        ? const SizedBox.shrink()
                        : Text(
                            _error!,
                            style: const TextStyle(
                              color: AppColors.error,
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                  ),
                  const SizedBox(height: 10),
                  _Keypad(
                    onDigit: _append,
                    onBackspace: _backspace,
                    onSubmit: _tryUnlock,
                    enabled: !_checking,
                  ),
                  if (widget.biometricEnabled && widget.canUseBiometrics) ...[
                    const SizedBox(height: 10),
                    TextButton.icon(
                      onPressed: _checking ? null : _unlockWithBiometrics,
                      icon: const Icon(Icons.fingerprint_rounded),
                      label: const Text('Use device unlock'),
                    ),
                  ],
                  if (_checking) ...[
                    const SizedBox(height: 8),
                    const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _PinDots extends StatelessWidget {
  const _PinDots({required this.length});

  final int length;

  @override
  Widget build(BuildContext context) {
    const total = 4;
    final shown = length.clamp(0, 8);
    final count = shown > total ? shown : total;
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        for (var i = 0; i < count; i++)
          Container(
            width: 14,
            height: 14,
            margin: const EdgeInsets.symmetric(horizontal: 7),
            decoration: BoxDecoration(
              color: i < shown ? AppColors.primary : Colors.transparent,
              borderRadius: BorderRadius.circular(7),
              border: Border.all(
                color: i < shown ? AppColors.primary : const Color(0xFFB9C7DD),
                width: 1.5,
              ),
            ),
          ),
      ],
    );
  }
}

class _Keypad extends StatelessWidget {
  const _Keypad({
    required this.onDigit,
    required this.onBackspace,
    required this.onSubmit,
    required this.enabled,
  });

  final ValueChanged<String> onDigit;
  final VoidCallback onBackspace;
  final VoidCallback onSubmit;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    Widget key(String label, {VoidCallback? onTap, IconData? icon}) {
      return Padding(
        padding: const EdgeInsets.all(6),
        child: SizedBox(
          width: 72,
          height: 56,
          child: OutlinedButton(
            onPressed: enabled ? (onTap ?? () => onDigit(label)) : null,
            style: OutlinedButton.styleFrom(
              backgroundColor: Colors.white,
              side: const BorderSide(color: Color(0xFFDCE6F5)),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            child: icon != null
                ? Icon(icon, color: AppColors.text)
                : Text(
                    label,
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w700,
                      color: AppColors.text,
                    ),
                  ),
          ),
        ),
      );
    }

    return Column(
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [key('1'), key('2'), key('3')],
        ),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [key('4'), key('5'), key('6')],
        ),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [key('7'), key('8'), key('9')],
        ),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            key('', icon: Icons.backspace_outlined, onTap: onBackspace),
            key('0'),
            key('', icon: Icons.check_rounded, onTap: onSubmit),
          ],
        ),
      ],
    );
  }
}
