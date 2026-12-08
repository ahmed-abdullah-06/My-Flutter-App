import 'package:material_ui/material_ui.dart';

import '../models/medicine_model.dart';
import '../services/profile_session.dart';
import '../services/refill_service.dart';
import '../utils/app_colors.dart';
import '../widgets/app_header.dart';

class RefillOverviewScreen extends StatefulWidget {
  const RefillOverviewScreen({super.key});

  @override
  State<RefillOverviewScreen> createState() => _RefillOverviewScreenState();
}

class _RefillOverviewScreenState extends State<RefillOverviewScreen> {
  final _service = RefillService.instance;
  late Future<List<RefillPrediction>> _predictions;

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
    _predictions = _service.getOverview(
      profileId: ProfileSession.instance.activeId,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: const AppHeader(showBack: true),
      body: FutureBuilder<List<RefillPrediction>>(
        future: _predictions,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return _ErrorState(onRetry: () => setState(_reload));
          }

          final predictions = snapshot.data ?? const <RefillPrediction>[];
          return RefreshIndicator(
            onRefresh: () async => setState(_reload),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
              children: [
                Text(
                  'Refill overview',
                  style: Theme.of(context).textTheme.headlineSmall
                      ?.copyWith(fontWeight: FontWeight.w900),
                ),
                const SizedBox(height: 4),
                const Text(
                  'Estimated run-out dates from current stock, dose quantity '
                  'and the saved schedule.',
                  style: TextStyle(color: AppColors.muted),
                ),
                const SizedBox(height: 16),
                if (predictions.isEmpty)
                  const _EmptyState()
                else ...[
                  ...predictions.map(
                    (prediction) => Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: _RefillCard(prediction: prediction),
                    ),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Estimates only. Stock is reduced when you record a dose '
                    'as Taken. MedTime Plus does not recommend medicines or '
                    'tell you how to respond to a missed dose.',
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

class _RefillCard extends StatelessWidget {
  const _RefillCard({required this.prediction});

  final RefillPrediction prediction;

  @override
  Widget build(BuildContext context) {
    final medicine = prediction.medicine;
    final status = _statusStyle(context, prediction.status);
    final stock = prediction.remainingStock;
    final dose = prediction.doseQuantity;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: status.color.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(11),
                  ),
                  child: Icon(status.icon, color: status.color, size: 21),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        medicine.name,
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 16,
                        ),
                      ),
                      if (medicine.strength != null &&
                          medicine.strength!.trim().isNotEmpty)
                        Text(
                          medicine.strength!,
                          style: const TextStyle(
                            color: AppColors.muted,
                            fontSize: 12,
                          ),
                        ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: status.color.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    status.label,
                    style: TextStyle(
                      color: status.color,
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            if (prediction.hasPrediction) ...[
              Row(
                children: [
                  const Icon(
                    Icons.event_available_outlined,
                    size: 17,
                    color: AppColors.primary,
                  ),
                  const SizedBox(width: 7),
                  Expanded(
                    child: Text(
                      'Estimated run-out: ${_date(prediction.runOutDate!)}',
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                  Text(
                    _daysLabel(prediction.daysRemaining),
                    style: TextStyle(
                      color: status.color,
                      fontWeight: FontWeight.w800,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
            ],
            if (stock != null)
              Text(
                [
                  '${_quantity(stock)} ${medicine.stockUnit ?? ''}'.trim(),
                  if (dose != null && dose > 0) '${_quantity(dose)} per dose',
                ].join(' • '),
                style: const TextStyle(color: AppColors.muted, fontSize: 12),
              ),
            const SizedBox(height: 5),
            Text(
              _scheduleLabel(medicine, prediction),
              style: const TextStyle(color: AppColors.muted, fontSize: 12),
            ),
            if (prediction.note != null) ...[
              const SizedBox(height: 8),
              Text(
                prediction.note!,
                style: TextStyle(
                  color: prediction.hasPrediction
                      ? AppColors.muted
                      : AppColors.warning,
                  fontSize: 11,
                  fontWeight: prediction.hasPrediction
                      ? FontWeight.w400
                      : FontWeight.w600,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  String _scheduleLabel(Medicine medicine, RefillPrediction prediction) {
    if (prediction.isAsNeeded) return 'As-needed medicine';
    if (medicine.scheduleType == Medicine.intervalSchedule) {
      final hours = medicine.intervalHours;
      return hours == null ? 'Interval schedule' : 'Every $hours hours';
    }
    final raw = medicine.weekdays;
    if (raw == null || raw.trim().isEmpty) return 'Every day';
    final labels = <int, String>{
      1: 'Mon',
      2: 'Tue',
      3: 'Wed',
      4: 'Thu',
      5: 'Fri',
      6: 'Sat',
      7: 'Sun',
    };
    final days =
        raw
            .split(',')
            .map((value) => int.tryParse(value.trim()))
            .whereType<int>()
            .where(labels.containsKey)
            .toList()
          ..sort();
    if (days.isEmpty || days.length == 7) return 'Every day';
    return days.map((day) => labels[day]).join(', ');
  }
}

class _StatusStyle {
  const _StatusStyle(this.label, this.color, this.icon);

  final String label;
  final Color color;
  final IconData icon;
}

_StatusStyle _statusStyle(BuildContext context, RefillStatus status) {
  return switch (status) {
    RefillStatus.outOfStock => const _StatusStyle(
      'Out of stock',
      AppColors.error,
      Icons.error_outline,
    ),
    RefillStatus.dueSoon => _StatusStyle(
      'Refill soon',
      AppColors.warning,
      Icons.warning_amber_outlined,
    ),
    RefillStatus.onTrack => const _StatusStyle(
      'On track',
      AppColors.success,
      Icons.check_circle_outline,
    ),
    RefillStatus.unavailable => _StatusStyle(
      'Not tracked',
      Theme.of(context).colorScheme.outline,
      Icons.help_outline,
    ),
  };
}

String _date(DateTime value) => '${value.day}/${value.month}/${value.year}';

String _daysLabel(int? days) {
  if (days == null) return '';
  if (days <= 0) return 'Today';
  if (days == 1) return '1 day left';
  return '$days days left';
}

String _quantity(double value) =>
    value % 1 == 0 ? value.toStringAsFixed(0) : value.toStringAsFixed(1);

class _EmptyState extends StatelessWidget {
  const _EmptyState();

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(26),
        child: Column(
          children: [
            const Icon(
              Icons.inventory_2_outlined,
              size: 52,
              color: AppColors.primary,
            ),
            const SizedBox(height: 14),
            Text(
              'No refill estimates yet',
              style: Theme.of(context).textTheme.titleMedium
                  ?.copyWith(fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 6),
            const Text(
              'Add stock and a dose quantity to an active medicine to see a '
              'run-out date. As-needed medicines appear after a Taken dose is '
              'recorded.',
              textAlign: TextAlign.center,
              style: TextStyle(color: AppColors.muted, fontSize: 12),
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
        const Text('Could not load refill estimates.'),
        const SizedBox(height: 12),
        OutlinedButton(onPressed: onRetry, child: const Text('Retry')),
      ],
    ),
  );
}
