import 'package:material_ui/material_ui.dart';

import '../models/user_model.dart';
import '../services/profile_service.dart';
import '../services/profile_session.dart';
import '../services/report_service.dart';
import '../utils/app_colors.dart';
import '../widgets/app_header.dart';
import 'report_preview_screen.dart';

/// Chooses a profile and a period, then prepares the PDF health report.
class ReportScreen extends StatefulWidget {
  const ReportScreen({super.key});

  @override
  State<ReportScreen> createState() => _ReportScreenState();
}

class _ReportScreenState extends State<ReportScreen> {
  static const _presets = <(String, int)>[
    ('Last 7 days', 7),
    ('Last 30 days', 30),
    ('Last 90 days', 90),
  ];

  final _profileService = ProfileService.instance;
  final _reportService = ReportService.instance;

  List<UserProfile> _profiles = const [];
  int? _selectedProfileId;
  late DateTime _start;
  late DateTime _end;
  String? _presetLabel;
  bool _loadingProfiles = true;
  bool _generating = false;
  bool _profilesFailed = false;

  @override
  void initState() {
    super.initState();
    _end = _today();
    _start = _addDays(_end, -29);
    _presetLabel = 'Last 30 days';
    _selectedProfileId = ProfileSession.instance.activeId;
    _loadProfiles();
  }

  Future<void> _loadProfiles() async {
    setState(() {
      _loadingProfiles = true;
      _profilesFailed = false;
    });
    try {
      final profiles = await _profileService.getProfiles();
      if (!mounted) return;
      setState(() {
        _profiles = profiles;
        final selectedStillExists = profiles.any(
          (profile) => profile.id == _selectedProfileId,
        );
        if (!selectedStillExists) {
          _selectedProfileId = profiles.isEmpty ? null : profiles.first.id;
        }
        _loadingProfiles = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loadingProfiles = false;
        _profilesFailed = true;
      });
    }
  }

  int get _dayCount => ReportService.dayCountBetween(_start, _end);

  bool get _canGenerate =>
      !_loadingProfiles && !_generating && _selectedProfileId != null;

  void _applyPreset((String, int) preset) {
    final today = _today();
    setState(() {
      _end = today;
      _start = _addDays(today, -(preset.$2 - 1));
      _presetLabel = preset.$1;
    });
  }

  void _applyThisMonth() {
    final today = _today();
    setState(() {
      _end = today;
      _start = DateTime(today.year, today.month, 1);
      _presetLabel = 'This month';
    });
  }

  Future<void> _pickCustomRange() async {
    final range = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2000),
      lastDate: _today(),
      initialDateRange: DateTimeRange(start: _start, end: _end),
      helpText: 'Report period',
      saveText: 'Use period',
    );
    if (range == null || !mounted) return;
    setState(() {
      _start = DateTime(range.start.year, range.start.month, range.start.day);
      _end = DateTime(range.end.year, range.end.month, range.end.day);
      _presetLabel = null;
    });
  }

  Future<void> _generate() async {
    final profileId = _selectedProfileId;
    if (profileId == null) return;
    setState(() => _generating = true);
    try {
      final report = await _reportService.loadReport(
        profileId: profileId,
        start: _start,
        end: _end,
      );
      if (!mounted) return;
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (context) => ReportPreviewScreen(report: report),
        ),
      );
    } on StateError catch (error) {
      if (mounted) {
        _showMessage(error.message);
        _loadProfiles();
      }
    } catch (_) {
      if (mounted) {
        _showMessage('Could not prepare the report. Please try again.');
      }
    } finally {
      if (mounted) setState(() => _generating = false);
    }
  }

  void _showMessage(String message) =>
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));

  @override
  Widget build(BuildContext context) {
    final selectedProfile = _profiles
        .where((profile) => profile.id == _selectedProfileId)
        .firstOrNull;

    return Scaffold(
      appBar: const AppHeader(showBack: true),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
        children: [
          Text(
            'Health report',
            style: Theme.of(context).textTheme.headlineSmall
                ?.copyWith(fontWeight: FontWeight.w900),
          ),
          const SizedBox(height: 4),
          const Text(
            'Create a PDF summary of one profile for a period you choose. '
            'The report is built on this device.',
            style: TextStyle(color: AppColors.muted),
          ),
          const SizedBox(height: 16),
          _ProfileCard(
            profiles: _profiles,
            selectedId: _selectedProfileId,
            loading: _loadingProfiles,
            failed: _profilesFailed,
            onRetry: _loadProfiles,
            onChanged: (value) => setState(() => _selectedProfileId = value),
          ),
          const SizedBox(height: 12),
          _PeriodCard(
            start: _start,
            end: _end,
            dayCount: _dayCount,
            presetLabel: _presetLabel,
            presets: _presets,
            onPresetSelected: _applyPreset,
            onThisMonth: _applyThisMonth,
            onCustomRange: _pickCustomRange,
          ),
          const SizedBox(height: 12),
          _ContentsCard(
            profileName: selectedProfile?.name,
            start: _start,
            end: _end,
          ),
          const SizedBox(height: 12),
          const _DisclaimerCard(),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: _canGenerate ? _generate : null,
              icon: _generating
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.picture_as_pdf_outlined),
              label: Text(
                _generating ? 'Preparing report...' : 'Preview report',
              ),
              style: FilledButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 14),
              ),
            ),
          ),
          if (selectedProfile == null && !_loadingProfiles) ...[
            const SizedBox(height: 8),
            const Text(
              'A profile is needed before a report can be created.',
              textAlign: TextAlign.center,
              style: TextStyle(color: AppColors.error, fontSize: 12),
            ),
          ],
        ],
      ),
    );
  }

  static DateTime _today() {
    final now = DateTime.now();
    return DateTime(now.year, now.month, now.day);
  }

  static DateTime _addDays(DateTime date, int days) =>
      DateTime(date.year, date.month, date.day + days);
}

extension on Iterable<UserProfile> {
  UserProfile? get firstOrNull {
    for (final profile in this) {
      return profile;
    }
    return null;
  }
}

class _ProfileCard extends StatelessWidget {
  const _ProfileCard({
    required this.profiles,
    required this.selectedId,
    required this.loading,
    required this.failed,
    required this.onRetry,
    required this.onChanged,
  });

  final List<UserProfile> profiles;
  final int? selectedId;
  final bool loading;
  final bool failed;
  final VoidCallback onRetry;
  final ValueChanged<int?> onChanged;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Profile',
              style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
            ),
            const SizedBox(height: 3),
            const Text(
              'Any saved profile can be reported, including one that is not '
              'currently active.',
              style: TextStyle(color: AppColors.muted, fontSize: 12),
            ),
            const SizedBox(height: 12),
            if (loading)
              const Center(
                child: Padding(
                  padding: EdgeInsets.symmetric(vertical: 8),
                  child: CircularProgressIndicator(),
                ),
              )
            else if (failed)
              Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Could not load profiles.',
                      style: TextStyle(color: AppColors.error),
                    ),
                  ),
                  TextButton(onPressed: onRetry, child: const Text('Retry')),
                ],
              )
            else if (profiles.isEmpty)
              const Text(
                'No profiles found. Complete profile setup first.',
                style: TextStyle(color: AppColors.error),
              )
            else
              DropdownButtonFormField<int>(
                key: ValueKey(selectedId),
                initialValue: selectedId,
                isExpanded: true,
                decoration: const InputDecoration(
                  labelText: 'Report for',
                  border: OutlineInputBorder(),
                ),
                items: [
                  for (final profile in profiles)
                    DropdownMenuItem<int>(
                      value: profile.id,
                      child: Text(
                        _label(profile),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                ],
                onChanged: onChanged,
              ),
          ],
        ),
      ),
    );
  }

  static String _label(UserProfile profile) {
    final relation = profile.relation?.trim();
    final details = <String>[
      if (relation != null && relation.isNotEmpty) relation,
      if (profile.age != null) '${profile.age} years',
      if (profile.id == ProfileSession.instance.activeId) 'active',
    ];
    return details.isEmpty
        ? profile.name
        : '${profile.name} (${details.join(', ')})';
  }
}

class _PeriodCard extends StatelessWidget {
  const _PeriodCard({
    required this.start,
    required this.end,
    required this.dayCount,
    required this.presetLabel,
    required this.presets,
    required this.onPresetSelected,
    required this.onThisMonth,
    required this.onCustomRange,
  });

  final DateTime start;
  final DateTime end;
  final int dayCount;
  final String? presetLabel;
  final List<(String, int)> presets;
  final ValueChanged<(String, int)> onPresetSelected;
  final VoidCallback onThisMonth;
  final VoidCallback onCustomRange;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Report period',
              style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
            ),
            const SizedBox(height: 8),
            Text(
              ReportService.formatRange(start, end),
              style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
            ),
            const SizedBox(height: 2),
            Text(
              dayCount == 1 ? '1 day' : '$dayCount days',
              style: const TextStyle(color: AppColors.muted, fontSize: 12),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final preset in presets)
                  ChoiceChip(
                    label: Text(preset.$1),
                    selected: presetLabel == preset.$1,
                    onSelected: (_) => onPresetSelected(preset),
                    labelStyle: const TextStyle(fontSize: 12),
                    visualDensity: VisualDensity.compact,
                  ),
                ChoiceChip(
                  label: const Text('This month'),
                  selected: presetLabel == 'This month',
                  onSelected: (_) => onThisMonth(),
                  labelStyle: const TextStyle(fontSize: 12),
                  visualDensity: VisualDensity.compact,
                ),
              ],
            ),
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: onCustomRange,
                icon: const Icon(Icons.date_range_outlined, size: 18),
                label: const Text('Choose exact dates'),
              ),
            ),
            const Text(
              'Vitals and symptoms are limited to this period. The medicine '
              'list shows every medicine saved for the profile and whether it '
              'is active or completed.',
              style: TextStyle(color: AppColors.muted, fontSize: 11.5),
            ),
          ],
        ),
      ),
    );
  }
}

class _ContentsCard extends StatelessWidget {
  const _ContentsCard({
    required this.profileName,
    required this.start,
    required this.end,
  });

  final String? profileName;
  final DateTime start;
  final DateTime end;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'What the PDF includes',
              style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
            ),
            const SizedBox(height: 3),
            Text(
              profileName == null
                  ? 'Profile details, medicines, adherence, vitals and '
                        'symptoms.'
                  : 'Profile details for $profileName, medicines and schedule, '
                        'adherence for ${ReportService.formatRange(start, end)}, '
                        'vitals and symptoms.',
              style: const TextStyle(color: AppColors.muted, fontSize: 12),
            ),
            const SizedBox(height: 10),
            const _ContentsLine(
              icon: Icons.person_outline,
              text: 'Profile details you entered',
            ),
            const _ContentsLine(
              icon: Icons.medication_outlined,
              text: 'Medicines, schedule, stock and status',
            ),
            const _ContentsLine(
              icon: Icons.insights_outlined,
              text: 'Overall and per-medicine adherence',
            ),
            const _ContentsLine(
              icon: Icons.monitor_heart_outlined,
              text: 'Vitals readings from the period',
            ),
            const _ContentsLine(
              icon: Icons.healing_outlined,
              text: 'Symptom journal entries from the period',
            ),
          ],
        ),
      ),
    );
  }
}

class _ContentsLine extends StatelessWidget {
  const _ContentsLine({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        children: [
          Icon(icon, size: 16, color: AppColors.primary),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              style: const TextStyle(color: AppColors.text, fontSize: 12.5),
            ),
          ),
        ],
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
                  'Informational only - not medical advice',
                  style: TextStyle(
                    color: AppColors.text,
                    fontWeight: FontWeight.w800,
                    fontSize: 13,
                  ),
                ),
                SizedBox(height: 4),
                Text(
                  'The report summarises records you entered. It is not a '
                  'diagnosis, a prescription or an official medical record, '
                  'and it does not verify that a dose was taken. Nothing is '
                  'uploaded: the PDF is created on this device.',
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
