import 'package:material_ui/material_ui.dart';

import '../models/vitals_log_model.dart';
import '../services/profile_session.dart';
import '../services/vitals_service.dart';
import '../utils/app_colors.dart';
import '../utils/vital_reference.dart';
import '../widgets/app_header.dart';
import '../widgets/vital_style.dart';
import 'vitals_log_form_screen.dart';

enum _ReadingAction { edit, delete }

/// Lists the active profile's vitals readings and offers add, edit and delete.
class VitalsScreen extends StatefulWidget {
  const VitalsScreen({super.key});

  @override
  State<VitalsScreen> createState() => _VitalsScreenState();
}

class _VitalsScreenState extends State<VitalsScreen> {
  final _service = VitalsService();
  late Future<List<VitalsLog>> _logs;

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
    _logs = _service.getLogs(profileId: ProfileSession.instance.activeId);
  }

  Future<void> _openForm([VitalsLog? log]) async {
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => VitalsLogFormScreen(log: log)),
    );
    if (saved == true && mounted) setState(_reload);
  }

  Future<void> _delete(VitalsLog log) async {
    final reference = VitalReferences.forKey(log.vitalType);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete reading?'),
        content: Text(
          '${reference.label} '
          '${reference.formatReading(log.value, log.secondaryValue)} '
          '${reference.unit} from ${_dateTime(log.recordedAt)} will be removed.',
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
      ).showSnackBar(const SnackBar(content: Text('Reading deleted.')));
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not delete reading: $error')),
        );
      }
    }
  }

  Future<void> _handleAction(_ReadingAction action, VitalsLog log) async {
    switch (action) {
      case _ReadingAction.edit:
        await _openForm(log);
      case _ReadingAction.delete:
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
        label: const Text('Add reading'),
      ),
      body: FutureBuilder<List<VitalsLog>>(
        future: _logs,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return _ErrorState(onRetry: () => setState(_reload));
          }

          final logs = snapshot.data ?? const <VitalsLog>[];
          return RefreshIndicator(
            onRefresh: () async => setState(_reload),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
              children: [
                Text(
                  'Vitals',
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 4),
                const Text(
                  'Blood pressure, blood sugar, heart rate, weight and '
                  'temperature for the active profile.',
                  style: TextStyle(color: AppColors.muted),
                ),
                const SizedBox(height: 16),
                if (logs.isEmpty)
                  _EmptyState(onAdd: _openForm)
                else ...[
                  ...logs.map(
                    (log) => Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: _ReadingCard(
                        log: log,
                        onAction: (action) => _handleAction(action, log),
                      ),
                    ),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Readings outside the general reference band are marked '
                    'for information only. They are not a diagnosis and the '
                    'app does not give medical advice.',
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

class _ReadingCard extends StatelessWidget {
  const _ReadingCard({required this.log, required this.onAction});

  final VitalsLog log;
  final ValueChanged<_ReadingAction> onAction;

  @override
  Widget build(BuildContext context) {
    final reference = VitalReferences.forKey(log.vitalType);
    final inRange = reference.readingInRange(
      value: log.value,
      secondaryValue: log.secondaryValue,
    );
    final accent = vitalColor(log.vitalType);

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
                  child: Icon(vitalIcon(log.vitalType), color: accent, size: 21),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        reference.label,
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
                _RangeBadge(reference: reference, inRange: inRange),
                PopupMenuButton<_ReadingAction>(
                  tooltip: 'Reading options',
                  onSelected: onAction,
                  itemBuilder: (context) => const [
                    PopupMenuItem(
                      value: _ReadingAction.edit,
                      child: ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: Icon(Icons.edit_outlined),
                        title: Text('Edit'),
                      ),
                    ),
                    PopupMenuItem(
                      value: _ReadingAction.delete,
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
            const SizedBox(height: 10),
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: [
                  Text(
                    reference.formatReading(log.value, log.secondaryValue),
                    style: TextStyle(
                      fontSize: 26,
                      fontWeight: FontWeight.w900,
                      color: inRange ? AppColors.text : AppColors.error,
                    ),
                  ),
                  if (reference.unit.isNotEmpty) ...[
                    const SizedBox(width: 5),
                    Text(
                      reference.unit,
                      style: const TextStyle(
                        color: AppColors.muted,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            if (log.note != null && log.note!.trim().isNotEmpty) ...[
              const SizedBox(height: 5),
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: Text(
                  log.note!,
                  style: const TextStyle(color: AppColors.muted, fontSize: 12),
                ),
              ),
            ],
            if (reference.rangeLabel != null) ...[
              const SizedBox(height: 5),
              Text(
                'Reference ${reference.rangeLabel}',
                style: const TextStyle(color: AppColors.muted, fontSize: 11),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _RangeBadge extends StatelessWidget {
  const _RangeBadge({required this.reference, required this.inRange});

  final VitalReference reference;
  final bool inRange;

  @override
  Widget build(BuildContext context) {
    if (!reference.hasRange) {
      return const Padding(
        padding: EdgeInsets.only(right: 2),
        child: Text(
          'No range',
          style: TextStyle(color: AppColors.muted, fontSize: 10),
        ),
      );
    }
    final color = inRange ? AppColors.success : AppColors.error;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        inRange ? 'In range' : 'Out of range',
        style: TextStyle(
          color: color,
          fontSize: 9,
          fontWeight: FontWeight.w800,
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
              Icons.monitor_heart_outlined,
              size: 52,
              color: AppColors.primary,
            ),
            const SizedBox(height: 14),
            Text(
              'No vitals readings yet',
              style: Theme.of(
                context,
              ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 6),
            const Text(
              'Add a blood pressure, blood sugar, heart rate, weight or '
              'temperature reading with its date, time and an optional note.',
              textAlign: TextAlign.center,
              style: TextStyle(color: AppColors.muted, fontSize: 12),
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: onAdd,
              icon: const Icon(Icons.add, size: 18),
              label: const Text('Add reading'),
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
        const Text('Could not load vitals readings.'),
        const SizedBox(height: 12),
        OutlinedButton(onPressed: onRetry, child: const Text('Retry')),
      ],
    ),
  );
}

String _dateTime(DateTime value) =>
    '${value.day}/${value.month}/${value.year} '
    '${value.hour.toString().padLeft(2, '0')}:'
    '${value.minute.toString().padLeft(2, '0')}';
