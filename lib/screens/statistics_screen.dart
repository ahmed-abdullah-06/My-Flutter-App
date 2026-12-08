import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:material_ui/material_ui.dart';

import '../services/profile_session.dart';
import '../services/statistics_service.dart';
import '../utils/app_colors.dart';
import '../widgets/app_header.dart';

class StatisticsScreen extends StatefulWidget {
  const StatisticsScreen({super.key});

  @override
  State<StatisticsScreen> createState() => _StatisticsScreenState();
}

class _StatisticsScreenState extends State<StatisticsScreen> {
  final _service = StatisticsService();
  late Future<_StatisticsData> _data;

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

  Future<_StatisticsData> _load() async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final tomorrow = today.add(const Duration(days: 1));
    final profileId = ProfileSession.instance.activeId;

    // Run the metric queries together; the record .wait collects every result
    // (and every error) before reporting, so no future is left unhandled.
    final (
      todayStats,
      weeklyStats,
      medicineAdherence,
      streak,
      heatmap,
      trend,
    ) = await (
      _service.getStatistics(
        start: today,
        end: tomorrow,
        profileId: profileId,
      ),
      _service.getStatistics(
        start: today.subtract(const Duration(days: 6)),
        end: tomorrow,
        profileId: profileId,
      ),
      _service.getMedicineAdherence(
        start: today.subtract(const Duration(days: 29)),
        end: tomorrow,
        profileId: profileId,
      ),
      _service.getStreak(profileId: profileId),
      _service.getWeeklyHeatmap(profileId: profileId),
      _service.getAdherenceTrend(days: 30, profileId: profileId),
    ).wait;

    return _StatisticsData(
      today: todayStats,
      weekly: weeklyStats,
      medicineAdherence: medicineAdherence,
      streak: streak,
      heatmap: heatmap,
      trend: trend,
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: const AppHeader(),
    body: FutureBuilder<_StatisticsData>(
      future: _data,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.hasError) {
          return _ErrorState(onRetry: () => setState(_reload));
        }
        final data = snapshot.data!;
        return RefreshIndicator(
          onRefresh: () async => setState(_reload),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
            children: [
              Text(
                'Statistics',
                style: Theme.of(context).textTheme.headlineSmall
                    ?.copyWith(fontWeight: FontWeight.w900),
              ),
              const SizedBox(height: 4),
              const Text(
                'Adherence based on doses recorded as Taken, Missed or '
                'Skipped for the active profile.',
                style: TextStyle(color: AppColors.muted),
              ),
              const SizedBox(height: 16),
              _StreakCard(streak: data.streak),
              const SizedBox(height: 12),
              _WeeklyHeatmapCard(days: data.heatmap),
              const SizedBox(height: 12),
              _TrendCard(trend: data.trend),
              const SizedBox(height: 12),
              _MedicineAdherenceCard(items: data.medicineAdherence),
              const SizedBox(height: 12),
              _DoseBreakdownCard(statistics: data.weekly),
              const SizedBox(height: 12),
              _SummarySection(title: 'Today', statistics: data.today),
              const SizedBox(height: 12),
              _SummarySection(title: 'Last 7 days', statistics: data.weekly),
              const SizedBox(height: 12),
              const Text(
                'Pending future doses are excluded from adherence '
                'calculations. Statistics only reflect what was recorded; '
                'they cannot verify that a dose was actually taken.',
                textAlign: TextAlign.center,
                style: TextStyle(color: AppColors.muted, fontSize: 11),
              ),
            ],
          ),
        );
      },
    ),
  );
}

class _StatisticsData {
  const _StatisticsData({
    required this.today,
    required this.weekly,
    required this.medicineAdherence,
    required this.streak,
    required this.heatmap,
    required this.trend,
  });

  final DoseStatistics today;
  final DoseStatistics weekly;
  final List<MedicineAdherence> medicineAdherence;
  final AdherenceStreak streak;
  final List<DayAdherence> heatmap;
  final List<DayAdherence> trend;
}

/// Green when every completed dose was taken, amber at 50% or more, red below.
Color _adherenceColor(double? adherence) {
  if (adherence == null) return const Color(0xFFE7ECF4);
  if (adherence >= 99.5) return AppColors.success;
  if (adherence >= 50) return AppColors.warning;
  return AppColors.error;
}

String _percent(double? value) =>
    value == null ? 'No data' : '${value.round()}%';

String _shortDate(DateTime date) => '${date.day}/${date.month}';

class _StreakCard extends StatelessWidget {
  const _StreakCard({required this.streak});

  final AdherenceStreak streak;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Streaks',
              style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
            ),
            const SizedBox(height: 3),
            const Text(
              'Consecutive days where every completed dose was taken. Days '
              'without a completed dose are skipped.',
              style: TextStyle(color: AppColors.muted, fontSize: 12),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: _StreakValue(
                    label: 'Current streak',
                    value: streak.current,
                    color: streak.current > 0
                        ? AppColors.success
                        : AppColors.muted,
                  ),
                ),
                Container(width: 1, height: 54, color: const Color(0xFFE7ECF4)),
                Expanded(
                  child: _StreakValue(
                    label: 'Best streak',
                    value: streak.best,
                    color: AppColors.primary,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _StreakValue extends StatelessWidget {
  const _StreakValue({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final int value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Icon(Icons.local_fire_department_rounded, color: color, size: 26),
            const SizedBox(width: 4),
            Text(
              '$value',
              style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                color: AppColors.text,
                fontWeight: FontWeight.w900,
              ),
            ),
          ],
        ),
        const SizedBox(height: 2),
        Text(
          value == 1 ? 'day' : 'days',
          style: const TextStyle(color: AppColors.muted, fontSize: 11),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12),
        ),
      ],
    );
  }
}

class _WeeklyHeatmapCard extends StatelessWidget {
  const _WeeklyHeatmapCard({required this.days});

  final List<DayAdherence> days;

  static const _weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

  @override
  Widget build(BuildContext context) {
    final today = DateTime.now();
    final todayKey = DateTime(today.year, today.month, today.day);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'This week',
              style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
            ),
            const SizedBox(height: 3),
            const Text(
              'Daily adherence heatmap, Monday to Sunday.',
              style: TextStyle(color: AppColors.muted, fontSize: 12),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                for (var index = 0; index < days.length; index++) ...[
                  if (index > 0) const SizedBox(width: 6),
                  Expanded(
                    child: _HeatCell(
                      label: _weekdays[index % _weekdays.length],
                      day: days[index],
                      isToday: _isSameDate(days[index].date, todayKey),
                    ),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 14),
            const Wrap(
              spacing: 14,
              runSpacing: 6,
              children: [
                _HeatLegend(color: AppColors.success, label: '100%'),
                _HeatLegend(color: AppColors.warning, label: '50-99%'),
                _HeatLegend(color: AppColors.error, label: 'Below 50%'),
                _HeatLegend(color: Color(0xFFE7ECF4), label: 'No data'),
              ],
            ),
          ],
        ),
      ),
    );
  }

  static bool _isSameDate(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;
}

class _HeatCell extends StatelessWidget {
  const _HeatCell({
    required this.label,
    required this.day,
    required this.isToday,
  });

  final String label;
  final DayAdherence day;
  final bool isToday;

  @override
  Widget build(BuildContext context) {
    final adherence = day.hasData ? day.adherence : null;
    final color = _adherenceColor(adherence);
    final hasData = day.hasData;
    final tooltip = hasData
        ? '${_shortDate(day.date)}: ${_percent(adherence)} taken '
              '(${day.statistics.taken}/${day.statistics.completedDue})'
        : '${_shortDate(day.date)}: no completed doses';
    return Tooltip(
      message: tooltip,
      child: Column(
        children: [
          Text(
            label,
            style: TextStyle(
              color: isToday ? AppColors.text : AppColors.muted,
              fontSize: 10,
              fontWeight: isToday ? FontWeight.w800 : FontWeight.w600,
            ),
          ),
          const SizedBox(height: 5),
          Container(
            height: 42,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(9),
              border: isToday
                  ? Border.all(color: AppColors.text, width: 1.6)
                  : null,
            ),
            child: Text(
              '${day.date.day}',
              style: TextStyle(
                color: hasData ? Colors.white : AppColors.muted,
                fontSize: 12,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _HeatLegend extends StatelessWidget {
  const _HeatLegend({required this.color, required this.label});

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(3),
          ),
        ),
        const SizedBox(width: 4),
        Text(
          label,
          style: const TextStyle(color: AppColors.muted, fontSize: 10),
        ),
      ],
    );
  }
}

class _TrendCard extends StatelessWidget {
  const _TrendCard({required this.trend});

  final List<DayAdherence> trend;

  @override
  Widget build(BuildContext context) {
    final withData = trend.where((day) => day.hasData).toList();
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 18, 18, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              '30-day trend',
              style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
            ),
            const SizedBox(height: 3),
            const Text(
              'Daily adherence percentage. Days without completed doses leave '
              'a gap in the line.',
              style: TextStyle(color: AppColors.muted, fontSize: 12),
            ),
            const SizedBox(height: 18),
            if (withData.isEmpty)
              const _ChartEmpty(
                message: 'No completed doses in the last 30 days.',
              )
            else
              SizedBox(
                height: 180,
                child: LineChart(
                  LineChartData(
                    minX: 0,
                    maxX: (trend.length - 1).toDouble(),
                    minY: 0,
                    maxY: 100,
                    gridData: FlGridData(
                      show: true,
                      drawVerticalLine: false,
                      horizontalInterval: 25,
                      getDrawingHorizontalLine: (value) => const FlLine(
                        color: Color(0xFFE7ECF4),
                        strokeWidth: 1,
                        dashArray: [5, 5],
                      ),
                    ),
                    borderData: FlBorderData(show: false),
                    titlesData: FlTitlesData(
                      topTitles: const AxisTitles(
                        sideTitles: SideTitles(showTitles: false),
                      ),
                      rightTitles: const AxisTitles(
                        sideTitles: SideTitles(showTitles: false),
                      ),
                      leftTitles: AxisTitles(
                        sideTitles: SideTitles(
                          showTitles: true,
                          interval: 50,
                          reservedSize: 36,
                          getTitlesWidget: (value, meta) => SideTitleWidget(
                            meta: meta,
                            child: Text(
                              '${value.toInt()}%',
                              style: const TextStyle(
                                color: AppColors.muted,
                                fontSize: 10,
                              ),
                            ),
                          ),
                        ),
                      ),
                      bottomTitles: AxisTitles(
                        sideTitles: SideTitles(
                          showTitles: true,
                          interval: 7,
                          reservedSize: 26,
                          getTitlesWidget: (value, meta) {
                            final index = value.round();
                            if (index < 0 || index >= trend.length) {
                              return const SizedBox.shrink();
                            }
                            return SideTitleWidget(
                              meta: meta,
                              space: 6,
                              child: Text(
                                _shortDate(trend[index].date),
                                style: const TextStyle(
                                  color: AppColors.muted,
                                  fontSize: 10,
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                    ),
                    lineTouchData: LineTouchData(
                      touchTooltipData: LineTouchTooltipData(
                        getTooltipColor: (_) => AppColors.text,
                        getTooltipItems: (spots) => spots.map((spot) {
                          final index = spot.x.round().clamp(
                            0,
                            trend.length - 1,
                          );
                          final day = trend[index];
                          return LineTooltipItem(
                            '${_shortDate(day.date)}\n'
                            '${_percent(day.adherence)} '
                            '(${day.statistics.taken}/'
                            '${day.statistics.completedDue} taken)',
                            const TextStyle(
                              color: Colors.white,
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                            ),
                          );
                        }).toList(),
                      ),
                    ),
                    lineBarsData: [
                      LineChartBarData(
                        spots: [
                          for (var index = 0; index < trend.length; index++)
                            if (trend[index].hasData)
                              FlSpot(index.toDouble(), trend[index].adherence!),
                        ],
                        isCurved: true,
                        curveSmoothness: 0.25,
                        barWidth: 3,
                        color: AppColors.primary,
                        isStrokeCapRound: true,
                        dotData: FlDotData(show: withData.length <= 15),
                        belowBarData: BarAreaData(
                          show: true,
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [
                              AppColors.primary.withValues(alpha: 0.22),
                              AppColors.primary.withValues(alpha: 0.02),
                            ],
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
    );
  }
}

class _MedicineAdherenceCard extends StatelessWidget {
  const _MedicineAdherenceCard({required this.items});

  final List<MedicineAdherence> items;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 18, 18, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Adherence by medicine',
              style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
            ),
            const SizedBox(height: 3),
            const Text(
              'Last 30 days, best adherence first.',
              style: TextStyle(color: AppColors.muted, fontSize: 12),
            ),
            const SizedBox(height: 18),
            if (items.isEmpty)
              const _ChartEmpty(
                message: 'No completed doses in the last 30 days.',
              )
            else
              SizedBox(
                height: 230,
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: SizedBox(
                    width: math.max(
                      MediaQuery.sizeOf(context).width - 68,
                      items.length * 68.0,
                    ),
                    child: BarChart(
                      BarChartData(
                        minY: 0,
                        maxY: 100,
                        alignment: BarChartAlignment.spaceAround,
                        gridData: FlGridData(
                          show: true,
                          drawVerticalLine: false,
                          horizontalInterval: 25,
                          getDrawingHorizontalLine: (value) => const FlLine(
                            color: Color(0xFFE7ECF4),
                            strokeWidth: 1,
                            dashArray: [5, 5],
                          ),
                        ),
                        borderData: FlBorderData(show: false),
                        titlesData: FlTitlesData(
                          topTitles: const AxisTitles(
                            sideTitles: SideTitles(showTitles: false),
                          ),
                          rightTitles: const AxisTitles(
                            sideTitles: SideTitles(showTitles: false),
                          ),
                          leftTitles: AxisTitles(
                            sideTitles: SideTitles(
                              showTitles: true,
                              interval: 50,
                              reservedSize: 36,
                              getTitlesWidget: (value, meta) => SideTitleWidget(
                                meta: meta,
                                child: Text(
                                  '${value.toInt()}%',
                                  style: const TextStyle(
                                    color: AppColors.muted,
                                    fontSize: 10,
                                  ),
                                ),
                              ),
                            ),
                          ),
                          bottomTitles: AxisTitles(
                            sideTitles: SideTitles(
                              showTitles: true,
                              reservedSize: 46,
                              getTitlesWidget: (value, meta) {
                                final index = value.toInt();
                                if (index < 0 || index >= items.length) {
                                  return const SizedBox.shrink();
                                }
                                final name = items[index].medicineName;
                                final short = name.length > 10
                                    ? '${name.substring(0, 9)}…'
                                    : name;
                                return SideTitleWidget(
                                  meta: meta,
                                  space: 6,
                                  child: Transform.rotate(
                                    angle: -0.45,
                                    alignment: Alignment.topRight,
                                    child: Text(
                                      short,
                                      style: const TextStyle(
                                        color: AppColors.muted,
                                        fontSize: 10,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                );
                              },
                            ),
                          ),
                        ),
                        barTouchData: BarTouchData(
                          touchTooltipData: BarTouchTooltipData(
                            getTooltipColor: (_) => AppColors.text,
                            getTooltipItem: (group, groupIndex, rod, rodIndex) {
                              final item = items[group.x];
                              return BarTooltipItem(
                                '${item.medicineName}\n'
                                '${_percent(item.adherence)} '
                                '(${item.statistics.taken}/'
                                '${item.statistics.completedDue} taken)',
                                const TextStyle(
                                  color: Colors.white,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                ),
                              );
                            },
                          ),
                        ),
                        barGroups: [
                          for (var index = 0; index < items.length; index++)
                            BarChartGroupData(
                              x: index,
                              barRods: [
                                BarChartRodData(
                                  toY: items[index].adherence!,
                                  width: 18,
                                  color: _adherenceColor(
                                    items[index].adherence,
                                  ),
                                  borderRadius: const BorderRadius.vertical(
                                    top: Radius.circular(6),
                                  ),
                                ),
                              ],
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _DoseBreakdownCard extends StatelessWidget {
  const _DoseBreakdownCard({required this.statistics});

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
            const Text(
              'Dose breakdown',
              style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
            ),
            const SizedBox(height: 3),
            const Text(
              'Completed doses this week',
              style: TextStyle(color: AppColors.muted, fontSize: 12),
            ),
            const SizedBox(height: 10),
            SizedBox(
              height: 160,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  PieChart(
                    PieChartData(
                      borderData: FlBorderData(show: false),
                      sectionsSpace: 3,
                      centerSpaceRadius: 50,
                      sections: [
                        if (statistics.taken > 0)
                          PieChartSectionData(
                            value: statistics.taken.toDouble(),
                            color: AppColors.success,
                            radius: 24,
                            showTitle: false,
                          ),
                        if (statistics.missed > 0)
                          PieChartSectionData(
                            value: statistics.missed.toDouble(),
                            color: AppColors.error,
                            radius: 24,
                            showTitle: false,
                          ),
                        if (statistics.skipped > 0)
                          PieChartSectionData(
                            value: statistics.skipped.toDouble(),
                            color: AppColors.warning,
                            radius: 24,
                            showTitle: false,
                          ),
                        if (!statistics.hasData)
                          PieChartSectionData(
                            value: 1,
                            color: Color(0xFFE7ECF4),
                            radius: 24,
                            showTitle: false,
                          ),
                      ],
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
                              color: AppColors.muted,
                              fontSize: 12,
                            ),
                          ),
                        )
                      else ...[
                        Text(
                          '${adherence.round()}%',
                          style: Theme.of(context).textTheme.headlineMedium
                              ?.copyWith(
                                color: AppColors.text,
                                fontWeight: FontWeight.w900,
                              ),
                        ),
                        const Text(
                          'Adherence',
                          style: TextStyle(
                            color: AppColors.muted,
                            fontSize: 11,
                          ),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 6),
            _BreakdownRow(
              color: AppColors.success,
              label: 'Taken',
              value: statistics.taken,
            ),
            _BreakdownRow(
              color: AppColors.error,
              label: 'Missed',
              value: statistics.missed,
            ),
            _BreakdownRow(
              color: AppColors.warning,
              label: 'Skipped',
              value: statistics.skipped,
            ),
          ],
        ),
      ),
    );
  }
}

class _BreakdownRow extends StatelessWidget {
  const _BreakdownRow({
    required this.color,
    required this.label,
    required this.value,
  });

  final Color color;
  final String label;
  final int value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              label,
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
          ),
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
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
            ),
            const SizedBox(height: 14),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'Adherence',
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
                Text(
                  adherence == null
                      ? 'No dose data yet'
                      : '${adherence.toStringAsFixed(0)}%',
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.primary,
                    fontWeight: FontWeight.w900,
                    fontSize: 18,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: LinearProgressIndicator(
                value: adherence == null ? 0 : adherence / 100,
                minHeight: 8,
                backgroundColor: const Color(0xFFE7ECF4),
                color: AppColors.primary,
              ),
            ),
            const SizedBox(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                _Metric(
                  label: 'Taken',
                  value: statistics.taken.toString(),
                  color: AppColors.success,
                ),
                _Metric(
                  label: 'Missed',
                  value: statistics.missed.toString(),
                  color: AppColors.error,
                ),
                _Metric(
                  label: 'Skipped',
                  value: statistics.skipped.toString(),
                  color: AppColors.warning,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _Metric extends StatelessWidget {
  const _Metric({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      Text(
        value,
        style: Theme.of(context).textTheme.headlineSmall
            ?.copyWith(color: color, fontWeight: FontWeight.bold),
      ),
      Text(label),
    ],
  );
}

class _ChartEmpty extends StatelessWidget {
  const _ChartEmpty({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 120,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: const Color(0xFFF7F9FC),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(
        message,
        textAlign: TextAlign.center,
        style: const TextStyle(color: AppColors.muted, fontSize: 12),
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
        const Text('Could not load statistics.'),
        const SizedBox(height: 12),
        OutlinedButton(onPressed: onRetry, child: const Text('Retry')),
      ],
    ),
  );
}
