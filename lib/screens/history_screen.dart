import 'package:material_ui/material_ui.dart';

import '../services/dose_service.dart';
import '../services/history_service.dart';
import '../services/profile_session.dart';
import '../services/refill_service.dart';
import '../widgets/app_header.dart';

enum _HistoryFilter { today, lastSevenDays, lastThirtyDays, custom }

class HistoryScreen extends StatefulWidget {
  const HistoryScreen({super.key});

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  final _service = HistoryService();
  final _doseService = DoseService();
  _HistoryFilter _filter = _HistoryFilter.today;
  DateTime? _customDate;
  String _search = '';
  late Future<List<HistoryRecord>> _history;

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

  void _reload() => _history = _loadHistory();

  Future<List<HistoryRecord>> _loadHistory() {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final start = switch (_filter) {
      _HistoryFilter.today => today,
      _HistoryFilter.lastSevenDays => today.subtract(const Duration(days: 6)),
      _HistoryFilter.lastThirtyDays => today.subtract(const Duration(days: 29)),
      _HistoryFilter.custom => _dateOnly(_customDate ?? today),
    };
    final end = _filter == _HistoryFilter.custom
        ? start.add(const Duration(days: 1))
        : today.add(const Duration(days: 1));
    return _service.getHistory(
      start: start,
      end: end,
      profileId: ProfileSession.instance.activeId,
    );
  }

  Future<void> _selectFilter(_HistoryFilter filter) async {
    if (filter == _HistoryFilter.custom) {
      final selected = await showDatePicker(
        context: context,
        firstDate: DateTime(2020),
        lastDate: DateTime.now(),
        initialDate: _customDate ?? DateTime.now(),
      );
      if (selected == null) return;
      _customDate = selected;
    }
    setState(() {
      _filter = filter;
      _reload();
    });
  }

  Future<void> _markLate(HistoryRecord record) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Record as taken late?'),
        content: Text(
          '${record.medicineName} was scheduled for '
          '${_dateTime(record.dose.scheduledAt)}. The scheduled time will be '
          'kept and the real action time recorded.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Record taken'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await _doseService.markMissedAsTaken(record.dose.id!);
      try {
        await RefillService.instance
            .rescheduleForMedicine(record.dose.medicineId);
      } catch (_) {
        // The dose is recorded; a failed notification must not undo it.
      }
      if (mounted) setState(_reload);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(error.toString().replaceFirst('Bad state: ', ''))),
        );
      }
    }
  }

  DateTime _dateOnly(DateTime value) =>
      DateTime(value.year, value.month, value.day);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: const AppHeader(),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Dose history',
                  style: Theme.of(context).textTheme.headlineSmall
                      ?.copyWith(fontWeight: FontWeight.w900),
                ),
                const SizedBox(height: 4),
                const Text(
                  'Review scheduled doses and the actions you recorded.',
                  style: TextStyle(color: Color(0xFF667085)),
                ),
                const SizedBox(height: 14),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(8),
                    child: Row(
                      children: [
                        _HistoryTab(
                          label: 'Today',
                          selected: _filter == _HistoryFilter.today,
                          onTap: () => _selectFilter(_HistoryFilter.today),
                        ),
                        _HistoryTab(
                          label: 'Last 7 days',
                          selected: _filter == _HistoryFilter.lastSevenDays,
                          onTap: () =>
                              _selectFilter(_HistoryFilter.lastSevenDays),
                        ),
                        _HistoryTab(
                          label: '30 days',
                          selected: _filter == _HistoryFilter.lastThirtyDays,
                          onTap: () =>
                              _selectFilter(_HistoryFilter.lastThirtyDays),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () => _selectFilter(_HistoryFilter.custom),
                        icon: const Icon(Icons.calendar_today_outlined, size: 17),
                        label: Text(
                          _filter == _HistoryFilter.custom && _customDate != null
                              ? '${_customDate!.day}/${_customDate!.month}/${_customDate!.year}'
                              : 'Custom date',
                        ),
                        style: OutlinedButton.styleFrom(
                          backgroundColor: Colors.white,
                          side: const BorderSide(color: Color(0xFFE1E6EF)),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                TextField(
                  onChanged: (value) => setState(() => _search = value),
                  decoration: InputDecoration(
                    hintText: 'Search by medicine name',
                    prefixIcon: const Icon(Icons.search),
                    filled: true,
                    fillColor: Colors.white,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: FutureBuilder<List<HistoryRecord>>(
              future: _history,
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (snapshot.hasError) {
                  return _ErrorState(onRetry: () => setState(_reload));
                }
                final query = _search.trim().toLowerCase();
                final records = (snapshot.data ?? [])
                    .where((record) => record.medicineName.toLowerCase().contains(query))
                    .toList();
                if (records.isEmpty) {
                  return const _EmptyState();
                }
                return RefreshIndicator(
                  onRefresh: () async => setState(_reload),
                  child: ListView.separated(
                    padding: const EdgeInsets.all(16),
                    itemCount: records.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 8),
                    itemBuilder: (context, index) => _HistoryCard(
                      record: records[index],
                      onLate: () => _markLate(records[index]),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _HistoryTab extends StatelessWidget {
  const _HistoryTab({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 3),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(10),
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 10),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: selected ? const Color(0xFF2459A9) : Colors.transparent,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(
              label,
              style: TextStyle(
                color: selected ? Colors.white : const Color(0xFF667085),
                fontWeight: FontWeight.w700,
                fontSize: 13,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _HistoryCard extends StatelessWidget {
  const _HistoryCard({required this.record, required this.onLate});

  final HistoryRecord record;
  final VoidCallback onLate;

  @override
  Widget build(BuildContext context) {
    final dose = record.dose;
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
        child: Row(
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: _statusColor(context, dose.status).withValues(alpha: 0.10),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(
                _statusIcon(dose.status),
                color: _statusColor(context, dose.status),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(record.medicineName,
                      style: const TextStyle(fontWeight: FontWeight.w800)),
                  const SizedBox(height: 3),
                  Text(
                    record.strength ?? 'No strength',
                    style: const TextStyle(color: Color(0xFF667085), fontSize: 12),
                  ),
                  const SizedBox(height: 4),
                  Text('Scheduled ${_dateTime(dose.scheduledAt)}',
                      style: const TextStyle(color: Color(0xFF667085), fontSize: 11)),
                  if (dose.actionAt != null)
                    Text('Action ${_dateTime(dose.actionAt!)}',
                        style: const TextStyle(color: Color(0xFF667085), fontSize: 11)),
                  if (dose.status == 'missed' && dose.id != null)
                    Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton.icon(
                        onPressed: onLate,
                        icon: const Icon(Icons.history_toggle_off, size: 14),
                        label: const Text('Taken late'),
                        style: TextButton.styleFrom(
                          padding: const EdgeInsets.symmetric(horizontal: 6),
                          minimumSize: Size.zero,
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                      ),
                    ),
                ],
              ),
            ),
            Text(
              dose.status[0].toUpperCase() + dose.status.substring(1),
              style: TextStyle(
                color: _statusColor(context, dose.status),
                fontWeight: FontWeight.w800,
                fontSize: 12,
              ),
            ),
          ],
        ),
      ),
    );
  }

  IconData _statusIcon(String status) => switch (status) {
        'taken' => Icons.check_circle_outline,
        'missed' => Icons.cancel_outlined,
        'skipped' => Icons.remove_circle_outline,
        _ => Icons.schedule_outlined,
      };

  Color _statusColor(BuildContext context, String status) => switch (status) {
        'taken' => Theme.of(context).colorScheme.secondary,
        'missed' => Theme.of(context).colorScheme.error,
        _ => Theme.of(context).colorScheme.outline,
      };
}

String _dateTime(DateTime value) =>
    '${value.day}/${value.month}/${value.year} ${value.hour.toString().padLeft(2, '0')}:${value.minute.toString().padLeft(2, '0')}';

class _EmptyState extends StatelessWidget {
  const _EmptyState();

  @override
  Widget build(BuildContext context) =>
      const Center(child: Text('No dose history for this period.'));
}

class _ErrorState extends StatelessWidget {
  const _ErrorState({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Text('Could not load dose history.'),
            const SizedBox(height: 12),
            OutlinedButton(onPressed: onRetry, child: const Text('Retry')),
          ],
        ),
      );
}
