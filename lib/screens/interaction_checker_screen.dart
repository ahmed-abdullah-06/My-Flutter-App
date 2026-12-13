import 'package:material_ui/material_ui.dart';

import '../models/interaction_rule_model.dart';
import '../models/interaction_warning_model.dart';
import '../models/medicine_model.dart';
import '../services/interaction_service.dart';
import '../services/medicine_service.dart';
import '../services/profile_session.dart';
import '../utils/app_colors.dart';
import '../utils/interaction_severity.dart';
import '../widgets/app_header.dart';
import '../widgets/interaction_warning_tile.dart';

class _CheckerData {
  const _CheckerData({required this.medicines, required this.warnings});

  final List<Medicine> medicines;
  final List<InteractionWarning> warnings;
}

/// Offline interaction warnings for the active profile's medicines.
class InteractionCheckerScreen extends StatefulWidget {
  const InteractionCheckerScreen({super.key});

  @override
  State<InteractionCheckerScreen> createState() =>
      _InteractionCheckerScreenState();
}

class _InteractionCheckerScreenState extends State<InteractionCheckerScreen> {
  final _interactionService = InteractionService.instance;
  final _medicineService = MedicineService();
  late Future<_CheckerData> _data;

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

  Future<_CheckerData> _load() async {
    final profileId = ProfileSession.instance.activeId;
    final medicines = await _medicineService.getMedicines(
      profileId: profileId,
    );
    final warnings = await _interactionService.checkProfile(
      profileId: profileId,
    );
    return _CheckerData(medicines: medicines, warnings: warnings);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: const AppHeader(showBack: true),
      body: FutureBuilder<_CheckerData>(
        future: _data,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return _ErrorState(onRetry: () => setState(_reload));
          }

          final data = snapshot.data;
          if (data == null) {
            return _ErrorState(onRetry: () => setState(_reload));
          }

          final grouped = <String, List<InteractionWarning>>{};
          for (final warning in data.warnings) {
            grouped.putIfAbsent(warning.severity, () => []).add(warning);
          }
          // Known levels first (most serious first); anything unexpected still
          // appears instead of being silently dropped.
          final orderedSeverities = <String>[
            ...InteractionRule.severityLevels.reversed,
            ...grouped.keys.where(
              (severity) =>
                  !InteractionRule.severityLevels.contains(severity),
            ),
          ];

          return RefreshIndicator(
            onRefresh: () async => setState(_reload),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
              children: [
                Text(
                  'Interaction checker',
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '${data.medicines.length} active medicine'
                  '${data.medicines.length == 1 ? '' : 's'} for the active '
                  'profile, checked against a built-in reference list.',
                  style: const TextStyle(color: AppColors.muted),
                ),
                const SizedBox(height: 14),
                const _DisclaimerCard(),
                const SizedBox(height: 16),
                if (data.medicines.isEmpty)
                  const _EmptyState(
                    icon: Icons.medication_outlined,
                    title: 'No active medicines to check',
                    message:
                        'Add an active medicine for this profile and it will '
                        'be checked automatically.',
                  )
                else if (data.warnings.isEmpty)
                  _EmptyState(
                    icon: Icons.verified_outlined,
                    iconColor: AppColors.success,
                    title: 'No matches in the built-in list',
                    message:
                        'That does not prove the medicines are safe together. '
                        'The list is short, matches by name and cannot cover '
                        'every medicine, brand, food or condition.',
                  )
                else ...[
                  Text(
                    data.warnings.length == 1
                        ? '1 warning found'
                        : '${data.warnings.length} warnings found',
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 13,
                    ),
                  ),
                  const SizedBox(height: 10),
                  for (final severity in orderedSeverities)
                    if ((grouped[severity] ?? const []).isNotEmpty) ...[
                      _SectionHeader(
                        severity: severity,
                        count: grouped[severity]!.length,
                      ),
                      for (final warning in grouped[severity]!) ...[
                        InteractionWarningTile(warning: warning),
                        const SizedBox(height: 8),
                      ],
                      const SizedBox(height: 6),
                    ],
                ],
                const SizedBox(height: 8),
                const _CoverageCard(),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _DisclaimerCard extends StatelessWidget {
  const _DisclaimerCard();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.warning.withValues(alpha: 0.09),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.warning.withValues(alpha: 0.35)),
      ),
      child: const Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.gpp_maybe_outlined, color: AppColors.warning, size: 21),
          SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Informational only — not medical advice',
                  style: TextStyle(
                    color: AppColors.text,
                    fontWeight: FontWeight.w800,
                    fontSize: 13,
                  ),
                ),
                SizedBox(height: 4),
                Text(
                  interactionDisclaimer,
                  style: TextStyle(
                    color: AppColors.muted,
                    fontSize: 11.5,
                    height: 1.35,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({required this.severity, required this.count});

  final String severity;
  final int count;

  @override
  Widget build(BuildContext context) {
    final color = interactionSeverityColor(severity);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8, top: 2),
      child: Row(
        children: [
          Icon(interactionSeverityIcon(severity), size: 15, color: color),
          const SizedBox(width: 6),
          Text(
            '${interactionSeverityLabel(severity)} ($count)',
            style: TextStyle(
              color: color,
              fontSize: 11,
              fontWeight: FontWeight.w900,
              letterSpacing: 0.3,
            ),
          ),
        ],
      ),
    );
  }
}

class _CoverageCard extends StatelessWidget {
  const _CoverageCard();

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: const [
            Text(
              'What this check covers',
              style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13),
            ),
            SizedBox(height: 8),
            _CoverageLine(
              text: 'Only the active medicines of the profile in use.',
            ),
            _CoverageLine(
              text:
                  'About 30 commonly documented interactions, matched by '
                  'generic medicine name and common brand aliases.',
            ),
            _CoverageLine(
              text:
                  'Not checked: food, alcohol, other substances, doses, '
                  'medical conditions, allergies or non-active medicines.',
            ),
            _CoverageLine(
              text:
                  'The list is not exhaustive and name matching can miss '
                  'unusual spellings or brands it does not know.',
            ),
          ],
        ),
      ),
    );
  }
}

class _CoverageLine extends StatelessWidget {
  const _CoverageLine({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Padding(
            padding: EdgeInsets.only(top: 2),
            child: Icon(Icons.circle, size: 5, color: AppColors.muted),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              style: const TextStyle(
                color: AppColors.muted,
                fontSize: 11.5,
                height: 1.35,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({
    required this.icon,
    required this.title,
    required this.message,
    this.iconColor = AppColors.primary,
  });

  final IconData icon;
  final String title;
  final String message;
  final Color iconColor;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          children: [
            Icon(icon, size: 48, color: iconColor),
            const SizedBox(height: 12),
            Text(
              title,
              textAlign: TextAlign.center,
              style: Theme.of(
                context,
              ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 6),
            Text(
              message,
              textAlign: TextAlign.center,
              style: const TextStyle(color: AppColors.muted, fontSize: 12),
            ),
          ],
        ),
      ),
    );
  }
}

class _ErrorState extends StatelessWidget {
  const _ErrorState({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Center(
    child: Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        const Text('Could not check interactions.'),
        const SizedBox(height: 12),
        OutlinedButton(onPressed: onRetry, child: const Text('Retry')),
      ],
    ),
  );
}
