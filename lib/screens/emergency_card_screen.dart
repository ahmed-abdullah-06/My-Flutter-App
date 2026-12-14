import 'package:material_ui/material_ui.dart';

import '../models/medicine_model.dart';
import '../models/user_model.dart';
import '../services/medicine_service.dart';
import '../services/profile_service.dart';
import '../services/profile_session.dart';
import '../utils/app_colors.dart';
import '../widgets/app_header.dart';

/// Read-only emergency medical ID card for the active profile.
///
/// Shows key details and current medicines for quick reference. It is
/// informational only and not a substitute for professional medical care.
class EmergencyCardScreen extends StatefulWidget {
  const EmergencyCardScreen({super.key});

  @override
  State<EmergencyCardScreen> createState() => _EmergencyCardScreenState();
}

class _EmergencyCardScreenState extends State<EmergencyCardScreen> {
  final _profileService = ProfileService.instance;
  final _medicineService = MedicineService();

  late Future<_CardData> _data;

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
    _data = _load();
  }

  Future<_CardData> _load() async {
    final profile = await _profileService.getActiveProfile();
    final medicines = await _medicineService.getMedicines(
      profileId: ProfileSession.instance.activeId,
    );
    return _CardData(profile: profile, medicines: medicines);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: const AppHeader(showBack: true),
      body: FutureBuilder<_CardData>(
        future: _data,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Text('Could not load the emergency card.'),
                    const SizedBox(height: 12),
                    OutlinedButton(
                      onPressed: () => setState(_reload),
                      child: const Text('Retry'),
                    ),
                  ],
                ),
              ),
            );
          }
          final data = snapshot.data;
          final profile = data?.profile;
          final medicines = data?.medicines ?? const <Medicine>[];
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
            children: [
              Text(
                'Emergency medical ID',
                style: Theme.of(context).textTheme.headlineSmall
                    ?.copyWith(fontWeight: FontWeight.w900),
              ),
              const SizedBox(height: 4),
              const Text(
                'Quick reference for the active profile. Stored only on this '
                'device. This is not a medical record or diagnosis.',
                style: TextStyle(color: AppColors.muted),
              ),
              const SizedBox(height: 16),
              _CardShell(profile: profile, medicines: medicines),
              const SizedBox(height: 14),
              const Card(
                child: Padding(
                  padding: EdgeInsets.all(14),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                        Icons.info_outline_rounded,
                        color: AppColors.primary,
                        size: 20,
                      ),
                      SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'Keep this information up to date in the profile. In '
                          'an emergency, contact local emergency services or a '
                          'medical professional.',
                          style: TextStyle(
                            color: AppColors.muted,
                            fontSize: 12,
                            height: 1.4,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _CardData {
  const _CardData({required this.profile, required this.medicines});
  final UserProfile? profile;
  final List<Medicine> medicines;
}

class _CardShell extends StatelessWidget {
  const _CardShell({required this.profile, required this.medicines});

  final UserProfile? profile;
  final List<Medicine> medicines;

  @override
  Widget build(BuildContext context) {
    final name = profile?.name ?? 'No active profile';
    final age = profile?.age?.toString() ?? 'Not set';
    final blood = _value(profile?.bloodGroup);
    final contact = _value(profile?.emergencyContact);

    return Card(
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            color: const Color(0xFFB83A3A),
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
            child: Row(
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.18),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(
                    Icons.medical_information_outlined,
                    color: Colors.white,
                    size: 24,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'MEDICAL ID',
                        style: TextStyle(
                          color: Colors.white70,
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 1.1,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        name,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 20,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _Field(label: 'Name', value: name),
                _Field(label: 'Age', value: age),
                _Field(label: 'Blood group', value: blood),
                _Field(label: 'Emergency contact', value: contact),
                const Divider(height: 24),
                const Text(
                  'CURRENT MEDICINES',
                  style: TextStyle(
                    color: AppColors.muted,
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.8,
                  ),
                ),
                const SizedBox(height: 8),
                if (medicines.isEmpty)
                  const Text(
                    'No active medicines recorded for this profile.',
                    style: TextStyle(color: AppColors.muted, fontSize: 13),
                  )
                else
                  ...medicines.map(
                    (m) => Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Padding(
                            padding: EdgeInsets.only(top: 2),
                            child: Icon(
                              Icons.medication_outlined,
                              size: 16,
                              color: AppColors.primary,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              _medicineLabel(m),
                              style: const TextStyle(
                                color: AppColors.text,
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  static String _value(String? value) {
    final v = value?.trim() ?? '';
    return v.isEmpty ? 'Not set' : v;
  }

  static String _medicineLabel(Medicine m) {
    final parts = <String>[m.name];
    final strength = m.strength?.trim();
    if (strength != null && strength.isNotEmpty) parts.add(strength);
    final dose = m.doseQuantity;
    final unit = m.stockUnit?.trim();
    if (dose != null && dose > 0) {
      final doseText = dose % 1 == 0
          ? dose.toStringAsFixed(0)
          : dose.toStringAsFixed(1);
      parts.add(
        unit != null && unit.isNotEmpty
            ? '$doseText $unit / dose'
            : '$doseText per dose',
      );
    }
    return parts.join(' • ');
  }
}

class _Field extends StatelessWidget {
  const _Field({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 130,
            child: Text(
              label,
              style: const TextStyle(
                color: AppColors.muted,
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(
                color: AppColors.text,
                fontSize: 13,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
