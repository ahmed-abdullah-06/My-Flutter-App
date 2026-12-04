import 'package:flutter/material.dart';

import '../services/profile_session.dart';
import '../services/statistics_service.dart';
import '../widgets/app_header.dart';

class StatisticsScreen extends StatefulWidget {
  const StatisticsScreen({super.key});
  @override
  State<StatisticsScreen> createState() => _StatisticsScreenState();
}

class _StatisticsScreenState extends State<StatisticsScreen> {
  final _service = StatisticsService();
  late Future<DoseStatistics> _daily;
  late Future<DoseStatistics> _weekly;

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
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final profileId = ProfileSession.instance.activeId;
    _daily = _service.getStatistics(
      start: today,
      end: today.add(const Duration(days: 1)),
      profileId: profileId,
    );
    _weekly = _service.getStatistics(
      start: today.subtract(const Duration(days: 6)),
      end: today.add(const Duration(days: 1)),
      profileId: profileId,
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: const AppHeader(),
        body: FutureBuilder<List<DoseStatistics>>(
          future: Future.wait([_daily, _weekly]),
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());
            if (snapshot.hasError) return _ErrorState(onRetry: () => setState(_reload));
            final values = snapshot.data!;
            return RefreshIndicator(
              onRefresh: () async => setState(_reload),
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  Text('Statistics',
                      style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w900)),
                  const SizedBox(height: 4),
                  const Text('A simple overview of your recorded dose activity.',
                      style: TextStyle(color: Color(0xFF667085))),
                  const SizedBox(height: 16),
                  _DoseBreakdown(statistics: values[1]),
                  const SizedBox(height: 16),
                  _SummarySection(title: 'Today', statistics: values[0]),
                  const SizedBox(height: 16),
                  _SummarySection(title: 'Last 7 days', statistics: values[1]),
                  const SizedBox(height: 12),
                  const Text('Pending future doses are excluded from adherence calculations.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Color(0xFF667085), fontSize: 12)),
                ],
              ),
            );
          },
        ),
      );
}

class _DoseBreakdown extends StatelessWidget {
  const _DoseBreakdown({required this.statistics});
  final DoseStatistics statistics;

  @override
  Widget build(BuildContext context) {
    final adherence = statistics.adherence;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Dose breakdown',
                style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
            const SizedBox(height: 3),
            const Text('Completed doses this week',
                style: TextStyle(color: Color(0xFF667085), fontSize: 12)),
            const SizedBox(height: 16),
            Center(
              child: SizedBox(
                width: 150,
                height: 150,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    SizedBox(
                      width: 150,
                      height: 150,
                      child: CircularProgressIndicator(
                        value: adherence == null ? 0 : adherence / 100,
                        strokeWidth: 12,
                        backgroundColor: const Color(0xFFFF8A8A).withValues(alpha: 0.35),
                        color: const Color(0xFF19A477),
                      ),
                    ),
                    Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (adherence == null)
                          const Padding(
                            padding: EdgeInsets.symmetric(horizontal: 12),
                            child: Text(
                              'No dose data yet',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                  color: Color(0xFF667085), fontSize: 13),
                            ),
                          )
                        else ...[
                          Text('${adherence.round()}%',
                              style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                                  color: const Color(0xFF17233C), fontWeight: FontWeight.w900)),
                          const Text('Adherence this week',
                              style: TextStyle(color: Color(0xFF667085), fontSize: 11)),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            _BreakdownRow(color: const Color(0xFF19A477), label: 'Taken', value: statistics.taken),
            _BreakdownRow(color: const Color(0xFFDC5555), label: 'Missed', value: statistics.missed),
            _BreakdownRow(color: const Color(0xFFE7A43B), label: 'Skipped', value: statistics.skipped),
          ],
        ),
      ),
    );
  }
}

class _BreakdownRow extends StatelessWidget {
  const _BreakdownRow({required this.color, required this.label, required this.value});
  final Color color;
  final String label;
  final int value;
  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: [
          Container(width: 8, height: 8, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
          const SizedBox(width: 8),
          Expanded(child: Text(label, style: const TextStyle(fontWeight: FontWeight.w600))),
          Text('$value', style: const TextStyle(fontWeight: FontWeight.w800)),
        ],
      ),
    );
  }
}

class _SummarySection extends StatelessWidget {
  const _SummarySection({required this.title, required this.statistics});
  final String title;
  final DoseStatistics statistics;

  @override
  Widget build(BuildContext context) {
    final adherence = statistics.adherence;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(title, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
          const SizedBox(height: 14),
          Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            const Text('Adherence', style: TextStyle(fontWeight: FontWeight.w600)),
            Text(adherence == null ? 'No dose data yet' : '${adherence.toStringAsFixed(0)}%',
                style: TextStyle(
                  color: Theme.of(context).colorScheme.primary,
                  fontWeight: FontWeight.w900,
                  fontSize: 18,
                )),
          ]),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: LinearProgressIndicator(
              value: adherence == null ? 0 : adherence / 100,
              minHeight: 8,
              backgroundColor: const Color(0xFFE7ECF4),
              color: const Color(0xFF2459A9),
            ),
          ),
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              _Metric(label: 'Taken', value: statistics.taken.toString(), color: const Color(0xFF19A477)),
              _Metric(label: 'Missed', value: statistics.missed.toString(), color: const Color(0xFFDC5555)),
              _Metric(label: 'Skipped', value: statistics.skipped.toString(), color: const Color(0xFFE7A43B)),
            ],
          ),
        ]),
      ),
    );
  }
}

class _Metric extends StatelessWidget {
  const _Metric({required this.label, required this.value, required this.color});
  final String label;
  final String value;
  final Color color;
  @override
  Widget build(BuildContext context) => Column(children: [
        Text(value, style: Theme.of(context).textTheme.headlineSmall?.copyWith(color: color, fontWeight: FontWeight.bold)),
        Text(label),
      ]);
}

class _ErrorState extends StatelessWidget {
  const _ErrorState({required this.onRetry});
  final VoidCallback onRetry;
  @override
  Widget build(BuildContext context) => Center(child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
        const Text('Could not load statistics.'),
        const SizedBox(height: 12),
        OutlinedButton(onPressed: onRetry, child: const Text('Retry')),
      ]));
}
