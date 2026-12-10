import 'package:material_ui/material_ui.dart';

import '../models/medicine_model.dart';
import '../models/symptom_log_model.dart';
import '../services/medicine_service.dart';
import '../services/profile_session.dart';
import '../services/symptom_service.dart';
import '../utils/app_colors.dart';
import '../widgets/app_header.dart';
import 'symptom_log_form_screen.dart';

enum _JournalAction { edit, delete }

class _JournalData {
  const _JournalData({required this.logs, required this.medicines});

  final List<SymptomLog> logs;
  final Map<int, Medicine> medicines;
}

/// Symptom and side-effect journal for the active profile.
class SymptomsScreen extends StatefulWidget {
  const SymptomsScreen({super.key});

  @override
  State<SymptomsScreen> createState() => _SymptomsScreenState();
}

class _SymptomsScreenState extends State<SymptomsScreen> {
  final _service = SymptomService();
  final _medicineService = MedicineService();
  late Future<_JournalData> _data;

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

  Future<_JournalData> _load() async {
    final profileId = ProfileSession.instance.activeId;
    final logs = await _service.getLogs(profileId: profileId);
    final medicines = await _medicineService.getMedicines(
      includeInactive: true,
      profileId: profileId,
    );
    return _JournalData(
      logs: logs,
      medicines: {
        for (final medicine in medicines)
          if (medicine.id != null) medicine.id!: medicine,
      },
    );
  }

  Future<void> _openForm([SymptomLog? log]) async {
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => SymptomLogFormScreen(log: log)),
    );
    if (saved == true && mounted) setState(_reload);
  }

  Future<void> _delete(SymptomLog log) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete journal entry?'),
        content: Text(
          '"${log.symptom}" from ${_dateTime(log.recordedAt)} will be removed.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            style: FilledButton.styleFrom(backgroundColor: AppColors.error),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    try {
      await _service.deleteLog(
        log.id!,
        profileId: ProfileSession.instance.activeId,
      );
      if (!mounted) return;
      setState(_reload);
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Journal entry deleted.')));
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not delete entry: $error')),
        );
      }
    }
  }

  Future<void> _handleAction(_JournalAction action, SymptomLog log) async {
    switch (action) {
      case _JournalAction.edit:
        await _openForm(log);
      case _JournalAction.delete:
        await _delete(log);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: const AppHeader(showBack: true),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _openForm,
        icon: const Icon(Icons.add),
        label: const Text('Add entry'),
      ),
      body: FutureBuilder<_JournalData>(
        future: _data,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return _ErrorState(onRetry: () => setState(_reload));
          }

          final data = snapshot.data ?? const _JournalData(
            logs: <SymptomLog>[],
            medicines: <int, Medicine>{},
          );
          return RefreshIndicator(
            onRefresh: () async => setState(_reload),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
              children: [
                Text(
                  'Symptom journal',
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 4),
                const Text(
                  'Symptoms and side effects for the active profile, with a '
                  'severity rating from 1 to 5 and an optional medicine link.',
                  style: TextStyle(color: AppColors.muted),
                ),
                const SizedBox(height: 16),
                if (data.logs.isEmpty)
                  _EmptyState(onAdd: _openForm)
                else ...[
                  ...data.logs.map(
                    (log) => Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: _JournalCard(
                        log: log,
                        medicine: log.medicineId == null
                            ? null
                            : data.medicines[log.medicineId],
                        onAction: (action) => _handleAction(action, log),
                      ),
                    ),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Severity is your own rating. The journal is a personal '
                    'record and does not provide a diagnosis or medical advice.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: AppColors.muted, fontSize: 11),
                  ),
                ],
              ],
            ),
          );
        },
      ),
    );
  }
}

class _JournalCard extends StatelessWidget {
  const _JournalCard({
    required this.log,
    required this.medicine,
    required this.onAction,
  });

  final SymptomLog log;
  final Medicine? medicine;
  final ValueChanged<_JournalAction> onAction;

  @override
  Widget build(BuildContext context) {
    final severity = log.severity;
    final accent = _severityColor(severity);

    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 12, 6, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: accent.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(11),
                  ),
                  child: Icon(Icons.healing_outlined, color: accent, size: 21),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        log.symptom,
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 15,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        _dateTime(log.recordedAt),
                        style: const TextStyle(
                          color: AppColors.muted,
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                ),
                if (severity != null)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: accent.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      'Severity $severity/5',
                      style: TextStyle(
                        color: accent,
                        fontSize: 9,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                PopupMenuButton<_JournalAction>(
                  tooltip: 'Journal options',
                  onSelected: onAction,
                  itemBuilder: (context) => const [
                    PopupMenuItem(
                      value: _JournalAction.edit,
                      child: ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: Icon(Icons.edit_outlined),
                        title: Text('Edit'),
                      ),
                    ),
                    PopupMenuItem(
                      value: _JournalAction.delete,
                      child: ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: Icon(
                          Icons.delete_outline,
                          color: AppColors.error,
                        ),
                        title: Text(
                          'Delete',
                          style: TextStyle(color: AppColors.error),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
            if (medicine != null) ...[
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 9,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: AppColors.primarySoft,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.medication_outlined,
                      size: 13,
                      color: AppColors.primary,
                    ),
                    const SizedBox(width: 5),
                    Flexible(
                      child: Text(
                        medicine!.name,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: AppColors.primary,
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            if (log.note != null && log.note!.trim().isNotEmpty) ...[
              const SizedBox(height: 8),
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: Text(
                  log.note!,
                  style: const TextStyle(
                    color: AppColors.muted,
                    fontSize: 12,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({required this.onAdd});

  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(26),
        child: Column(
          children: [
            const Icon(
              Icons.healing_outlined,
              size: 52,
              color: AppColors.primary,
            ),
            const SizedBox(height: 14),
            Text(
              'No journal entries yet',
              style: Theme.of(
                context,
              ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 6),
            const Text(
              'Record a symptom or side effect with severity, date, time and '
              'an optional note. You can link it to one of your medicines.',
              textAlign: TextAlign.center,
              style: TextStyle(color: AppColors.muted, fontSize: 12),
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: onAdd,
              icon: const Icon(Icons.add, size: 18),
              label: const Text('Add entry'),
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
        const Text('Could not load the symptom journal.'),
        const SizedBox(height: 12),
        OutlinedButton(onPressed: onRetry, child: const Text('Retry')),
      ],
    ),
  );
}

Color _severityColor(int? value) => switch (value ?? 3) {
  1 || 2 => AppColors.success,
  3 => AppColors.warning,
  _ => AppColors.error,
};

String _dateTime(DateTime value) =>
    '${value.day}/${value.month}/${value.year} '
    '${value.hour.toString().padLeft(2, '0')}:'
    '${value.minute.toString().padLeft(2, '0')}';
