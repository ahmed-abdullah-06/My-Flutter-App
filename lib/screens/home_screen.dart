import 'package:material_ui/material_ui.dart';

import '../models/medicine_model.dart';
import '../models/user_model.dart';
import '../routes/app_routes.dart';
import '../services/dose_service.dart';
import '../services/notification_service.dart';
import '../services/profile_service.dart';
import '../services/profile_session.dart';
import '../services/refill_service.dart';
import '../utils/app_constants.dart';
import '../widgets/app_header.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, this.enableData = true});

  final bool enableData;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final _doseService = DoseService();
  late Future<List<TodayDose>> _todayDoses;
  late Future<List<Medicine>> _lowStockMedicines;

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
    if (!widget.enableData) {
      _todayDoses = Future.value(const <TodayDose>[]);
      _lowStockMedicines = Future.value(const <Medicine>[]);
      return;
    }
    final profileId = ProfileSession.instance.activeId;
    _todayDoses = _loadToday(profileId);
    _lowStockMedicines =
        _doseService.getLowStockMedicines(profileId: profileId);
  }

  Future<List<TodayDose>> _loadToday(int profileId) async {
    await _doseService.prepareToday();
    return _doseService.getTodayDoses(profileId: profileId);
  }

  Future<void> _record(TodayDose todayDose, String action) async {
    final doseId = todayDose.dose.id;
    if (doseId == null) return;

    if (action == 'takenLate') {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Record as taken late?'),
          content: Text(
            'This ${todayDose.medicine.name} dose was scheduled for '
            '${_time(todayDose.dose.scheduledAt)}. The original scheduled time '
            'will be kept and the real action time recorded.',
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
    }

    try {
      switch (action) {
        case 'taken':
          await _doseService.markAsTaken(doseId);
        case 'takenLate':
          await _doseService.markMissedAsTaken(doseId);
        case 'skipped':
          await _doseService.markAsSkipped(doseId);
      }
      // Taken (including late) deducts stock, so refresh the refill forecast
      // and its heads-up notification for this medicine.
      final medicineId = todayDose.medicine.id;
      if (action != 'skipped' && medicineId != null) {
        try {
          await RefillService.instance.rescheduleForMedicine(medicineId);
        } catch (_) {
          // Stock is already saved; a failed notification must not block it.
        }
      }
      if (mounted) setState(_reload);
    } catch (error) {
      if (mounted) {
        _showMessage(error.toString().replaceFirst('Bad state: ', ''));
      }
    }
  }

  Future<void> _snooze(TodayDose todayDose, int minutes) async {
    final medicine = todayDose.medicine;
    final medicineId = medicine.id;
    if (medicineId == null) return;
    try {
      await NotificationService.instance.snoozeReminder(
        medicineId: medicineId,
        medicineName: medicine.name,
        minutes: minutes,
      );
      if (mounted) {
        _showMessage('Snoozed ${medicine.name} for $minutes minutes.');
      }
    } catch (_) {
      if (mounted) {
        _showMessage('Could not schedule snooze. Check notification permissions.');
      }
    }
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  String _time(DateTime value) =>
      '${value.hour.toString().padLeft(2, '0')}:${value.minute.toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: const AppHeader(showProfileSwitcher: true),
      body: FutureBuilder<List<TodayDose>>(
        future: _todayDoses,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return _ErrorState(
              message: 'Could not load today\'s doses.',
              onRetry: () => setState(_reload),
            );
          }

          final doses = snapshot.data ?? [];
          final taken = doses.where((item) => item.dose.status == 'taken').length;
          final completed =
              doses.where((item) => item.dose.status != 'pending').length;
          final pending = doses.length - completed;
          final percent = completed == 0 ? 0 : ((taken / completed) * 100).round();

          return RefreshIndicator(
            onRefresh: () async => setState(_reload),
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Row(
                  children: [
                    Expanded(child: _Greeting()),
                    SizedBox(
                      height: 42,
                      child: FilledButton.icon(
                        onPressed: () async {
                          await Navigator.pushNamed(context, AppRoutes.addMedicine);
                          if (mounted) setState(_reload);
                        },
                        icon: const Icon(Icons.add, size: 18),
                        label: const Text('Add\nmedicine', textAlign: TextAlign.center),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Card(
                  color: const Color(0xFF2459A9),
                  child: Padding(
                    padding: const EdgeInsets.all(18),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('Today\'s progress',
                            style: TextStyle(
                                color: Colors.white70,
                                fontWeight: FontWeight.w600)),
                        const SizedBox(height: 8),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text('$percent%',
                                style: Theme.of(context)
                                    .textTheme
                                    .headlineLarge
                                    ?.copyWith(
                                        color: Colors.white,
                                        fontWeight: FontWeight.w900)),
                            const SizedBox(width: 8),
                            Padding(
                              padding: const EdgeInsets.only(bottom: 8),
                              child: Text('$taken of $completed completed',
                                  style: const TextStyle(color: Colors.white70)),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(10),
                          child: LinearProgressIndicator(
                            value: completed == 0 ? 0 : taken / completed,
                            minHeight: 7,
                            backgroundColor: Colors.white24,
                            color: Colors.white,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          '$pending upcoming or pending dose${pending == 1 ? '' : 's'}',
                          style: const TextStyle(
                              color: Colors.white70, fontSize: 11),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                Row(
                  children: [
                    const Expanded(
                      child: Text('Doses taken',
                          style: TextStyle(fontWeight: FontWeight.w700)),
                    ),
                    Text('$completed completed',
                        style: TextStyle(
                            color: Theme.of(context).colorScheme.primary,
                            fontWeight: FontWeight.w600)),
                  ],
                ),
                const SizedBox(height: 8),
                if (doses.isEmpty) const _EmptyDoses(),
                ...doses.map(
                  (item) => _DoseCard(
                    item: item,
                    onAction: (action) => _record(item, action),
                    onSnooze: (minutes) => _snooze(item, minutes),
                  ),
                ),
                FutureBuilder<List<Medicine>>(
                  future: _lowStockMedicines,
                  builder: (context, stockSnapshot) => Column(
                    children: stockSnapshot.data
                            ?.map(
                              (medicine) => Card(
                                color: Theme.of(context).colorScheme.errorContainer,
                                child: ListTile(
                                  leading: const Icon(Icons.warning_amber_outlined),
                                  title: Text('Low stock: ${medicine.name}'),
                                  subtitle: Text(
                                    '${medicine.stockQuantity} ${ medicine.stockUnit ?? ''}'
                                        .trim(),
                                  ),
                                ),
                              ),
                            )
                            .toList() ??
                        const <Widget>[],
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

/// Greeting uses the saved profile name and the current time of day.
class _Greeting extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final hour = now.hour;
    final salutation = hour < 12
        ? 'Good morning'
        : hour < 17
            ? 'Good afternoon'
            : 'Good evening';
    return FutureBuilder<UserProfile?>(
      future: ProfileService.instance.getProfile(),
      builder: (context, snapshot) {
        final name = snapshot.data?.name;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '${now.day}/${now.month}/${now.year}'.toUpperCase(),
              style: TextStyle(
                color: Theme.of(context).colorScheme.primary,
                fontSize: 12,
                fontWeight: FontWeight.w800,
                letterSpacing: 1,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              name == null ? salutation : '$salutation, $name',
              style: Theme.of(context).textTheme.headlineSmall
                  ?.copyWith(fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 3),
            Text(
              'Here is a calm look at your medication schedule.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        );
      },
    );
  }
}

class _DoseCard extends StatelessWidget {
  const _DoseCard({required this.item, required this.onAction, required this.onSnooze});

  final TodayDose item;
  final ValueChanged<String> onAction;
  final ValueChanged<int> onSnooze;

  @override
  Widget build(BuildContext context) {
    final status = item.dose.status;
    final time = TimeOfDay.fromDateTime(item.dose.scheduledAt).format(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(
              child: Text(item.medicine.name,
                  style: Theme.of(context).textTheme.titleMedium),
            ),
            Chip(label: Text(status[0].toUpperCase() + status.substring(1))),
          ]),
          Text('${item.medicine.strength ?? 'No strength'} - Scheduled $time'),
          if (status == 'pending') ...[
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                PopupMenuButton<int>(
                  tooltip: 'Snooze reminder',
                  onSelected: onSnooze,
                  itemBuilder: (context) => [
                    for (final minutes in AppConstants.snoozeMinutesOptions)
                      PopupMenuItem(value: minutes, child: Text('Snooze ${minutes}m')),
                  ],
                  child: const Chip(
                    avatar: Icon(Icons.snooze, size: 18),
                    label: Text('Snooze'),
                  ),
                ),
                TextButton(
                  onPressed: () => onAction('skipped'),
                  child: const Text('Skip'),
                ),
                FilledButton(
                  onPressed: () => onAction('taken'),
                  child: const Text('Taken'),
                ),
              ],
            ),
          ],
          if (status == 'missed')
            Align(
              alignment: Alignment.centerRight,
              child: OutlinedButton.icon(
                onPressed: () => onAction('takenLate'),
                icon: const Icon(Icons.history_toggle_off, size: 16),
                label: const Text('Taken late'),
              ),
            ),
        ]),
      ),
    );
  }
}

class _EmptyDoses extends StatelessWidget {
  const _EmptyDoses();

  @override
  Widget build(BuildContext context) => const Padding(
        padding: EdgeInsets.symmetric(vertical: 40),
        child: Center(child: Text('No doses scheduled for today.')),
      );
}

class _ErrorState extends StatelessWidget {
  const _ErrorState({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(message),
            const SizedBox(height: 12),
            OutlinedButton(onPressed: onRetry, child: const Text('Retry')),
          ],
        ),
      );
}
