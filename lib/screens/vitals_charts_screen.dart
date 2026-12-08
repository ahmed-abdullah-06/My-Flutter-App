import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:material_ui/material_ui.dart';

import '../models/vitals_log_model.dart';
import '../services/profile_session.dart';
import '../services/vitals_service.dart';
import '../utils/app_colors.dart';
import '../utils/vital_reference.dart';
import '../widgets/app_header.dart';
import '../widgets/vital_style.dart';
import 'vitals_log_form_screen.dart';

/// Trend charts for the active profile's vitals, with 7, 30 and 90 day ranges.
class VitalsChartsScreen extends StatefulWidget {
  const VitalsChartsScreen({super.key});

  @override
  State<VitalsChartsScreen> createState() => _VitalsChartsScreenState();
}

class _VitalsChartsScreenState extends State<VitalsChartsScreen> {
  static const _rangeOptions = [7, 30, 90];

  final _service = VitalsService();
  String _type = VitalReferences.all.first.key;
  int _days = 30;
  DateTime _rangeStart = DateTime.now();
  late Future<List<VitalsLog>> _logs;

  VitalReference get _reference => VitalReferences.forKey(_type);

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
    _rangeStart = today.subtract(Duration(days: _days - 1));
    _logs = _service.getLogs(
      profileId: ProfileSession.instance.activeId,
      vitalType: _type,
      start: _rangeStart,
      end: today.add(const Duration(days: 1)),
    );
  }

  void _selectType(String type) {
    if (type == _type) return;
    setState(() {
      _type = type;
      _reload();
    });
  }

  void _selectDays(int days) {
    if (days == _days) return;
    setState(() {
      _days = days;
      _reload();
    });
  }

  Future<void> _addReading() async {
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => VitalsLogFormScreen()),
    );
    if (saved == true && mounted) setState(_reload);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: const AppHeader(showBack: true),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
        children: [
          Text(
            'Vitals charts',
            style: Theme.of(
              context,
            ).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w900),
          ),
          const SizedBox(height: 4),
          const Text(
            'Trends for the active profile. Readings outside the general '
            'reference band are highlighted in red.',
            style: TextStyle(color: AppColors.muted),
          ),
          const SizedBox(height: 14),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final reference in VitalReferences.all) ...[
                  if (reference != VitalReferences.all.first)
                    const SizedBox(width: 8),
                  ChoiceChip(
                    selected: _type == reference.key,
                    showCheckmark: false,
                    avatar: Icon(
                      vitalIcon(reference.key),
                      size: 16,
                      color: _type == reference.key
                          ? Colors.white
                          : vitalColor(reference.key),
                    ),
                    label: Text(reference.label),
                    labelStyle: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: _type == reference.key
                          ? Colors.white
                          : AppColors.text,
                    ),
                    selectedColor: vitalColor(reference.key),
                    onSelected: (_) => _selectType(reference.key),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 12),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(6),
              child: Row(
                children: [
                  for (final days in _rangeOptions)
                    _RangeTab(
                      label: 'Last $days days',
                      selected: _days == days,
                      onTap: () => _selectDays(days),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          FutureBuilder<List<VitalsLog>>(
            future: _logs,
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Padding(
                  padding: EdgeInsets.only(top: 40),
                  child: Center(child: CircularProgressIndicator()),
                );
              }
              if (snapshot.hasError) {
                return _ErrorState(onRetry: () => setState(_reload));
              }
              final logs = snapshot.data ?? const <VitalsLog>[];
              if (logs.isEmpty) {
                return _EmptyState(
                  reference: _reference,
                  days: _days,
                  onAdd: _addReading,
                );
              }
              return Column(
                children: [
                  _ChartCard(
                    logs: logs,
                    reference: _reference,
                    days: _days,
                    start: _rangeStart,
                  ),
                  const SizedBox(height: 12),
                  _OutOfRangeCard(logs: logs, reference: _reference),
                  const SizedBox(height: 12),
                  const Text(
                    'Reference bands are general information, not '
                    'personalised targets. Charts show only the readings you '
                    'entered and are not a diagnosis or medical advice.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: AppColors.muted, fontSize: 11),
                  ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

class _RangeTab extends StatelessWidget {
  const _RangeTab({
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
              color: selected ? AppColors.primary : Colors.transparent,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(
              label,
              style: TextStyle(
                color: selected ? Colors.white : AppColors.muted,
                fontWeight: FontWeight.w700,
                fontSize: 12,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ChartCard extends StatelessWidget {
  const _ChartCard({
    required this.logs,
    required this.reference,
    required this.days,
    required this.start,
  });

  final List<VitalsLog> logs;
  final VitalReference reference;
  final int days;
  final DateTime start;

  static const _secondaryColor = Color(0xFF6C63C9);

  @override
  Widget build(BuildContext context) {
    final ascending = [...logs]
      ..sort((a, b) => a.recordedAt.compareTo(b.recordedAt));
    final secondaryLogs = reference.hasSecondaryRange
        ? ascending.where((log) => log.secondaryValue != null).toList()
        : const <VitalsLog>[];

    final primarySpots = [
      for (final log in ascending) FlSpot(_x(log.recordedAt), log.value),
    ];
    final secondarySpots = [
      for (final log in secondaryLogs)
        FlSpot(_x(log.recordedAt), log.secondaryValue!),
    ];

    final values = <double>[
      for (final log in ascending) log.value,
      for (final log in secondaryLogs) log.secondaryValue!,
    ];
    if (reference.min != null) values.add(reference.min!);
    if (reference.max != null) values.add(reference.max!);
    if (reference.secondaryMin != null) values.add(reference.secondaryMin!);
    if (reference.secondaryMax != null) values.add(reference.secondaryMax!);

    var low = values.reduce(math.min);
    var high = values.reduce(math.max);
    final span = high - low;
    final padding = span == 0 ? math.max(1.0, high * 0.1) : span * 0.18;
    final minY = math.max(0.0, low - padding);
    final maxY = high + padding;
    final yInterval = math.max(0.1, (maxY - minY) / 4);

    final lineColor = reference.key == 'blood_pressure'
        ? AppColors.primary
        : vitalColor(reference.key);
    final showAllDots = ascending.length <= 30;
    final bottomInterval = days <= 7
        ? 2
        : days <= 30
        ? 7
        : 15;

    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 16, 18, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  vitalIcon(reference.key),
                  size: 18,
                  color: vitalColor(reference.key),
                ),
                const SizedBox(width: 7),
                Expanded(
                  child: Text(
                    reference.label,
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 16,
                    ),
                  ),
                ),
                Text(
                  '${logs.length} ${logs.length == 1 ? 'reading' : 'readings'}',
                  style: const TextStyle(
                    color: AppColors.muted,
                    fontSize: 11,
                  ),
                ),
              ],
            ),
            if (reference.rangeLabel != null) ...[
              const SizedBox(height: 3),
              Text(
                'General reference band: ${reference.rangeLabel}',
                style: const TextStyle(color: AppColors.muted, fontSize: 11),
              ),
            ] else ...[
              const SizedBox(height: 3),
              const Text(
                'No built-in reference band for this vital.',
                style: TextStyle(color: AppColors.muted, fontSize: 11),
              ),
            ],
            const SizedBox(height: 16),
            SizedBox(
              height: 230,
              child: LineChart(
                LineChartData(
                  minX: 0,
                  maxX: days.toDouble(),
                  minY: minY,
                  maxY: maxY,
                  gridData: FlGridData(
                    show: true,
                    drawVerticalLine: false,
                    horizontalInterval: yInterval,
                    getDrawingHorizontalLine: (value) => const FlLine(
                      color: Color(0xFFE7ECF4),
                      strokeWidth: 1,
                      dashArray: [5, 5],
                    ),
                  ),
                  borderData: FlBorderData(show: false),
                  extraLinesData: ExtraLinesData(
                    horizontalLines: [
                      if (reference.min != null)
                        _referenceLine(reference.min!, AppColors.success),
                      if (reference.max != null)
                        _referenceLine(reference.max!, AppColors.success),
                      if (reference.secondaryMin != null)
                        _referenceLine(
                          reference.secondaryMin!,
                          _secondaryColor,
                        ),
                      if (reference.secondaryMax != null)
                        _referenceLine(
                          reference.secondaryMax!,
                          _secondaryColor,
                        ),
                    ],
                  ),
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
                        interval: yInterval,
                        reservedSize: 38,
                        getTitlesWidget: (value, meta) => SideTitleWidget(
                          meta: meta,
                          child: Text(
                            _axisLabel(value),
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
                        interval: bottomInterval.toDouble(),
                        reservedSize: 26,
                        getTitlesWidget: (value, meta) {
                          final dayOffset = value.round();
                          if (dayOffset < 0 || dayOffset >= days) {
                            return const SizedBox.shrink();
                          }
                          final date = start.add(Duration(days: dayOffset));
                          return SideTitleWidget(
                            meta: meta,
                            space: 6,
                            child: Text(
                              '${date.day}/${date.month}',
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
                      maxContentWidth: 210,
                      getTooltipItems: (spots) => spots.map((spot) {
                        final isSecondary = spot.barIndex == 1;
                        final source = isSecondary
                            ? secondaryLogs
                            : ascending;
                        final index = spot.spotIndex.clamp(
                          0,
                          source.length - 1,
                        );
                        final log = source[index];
                        final value = isSecondary
                            ? log.secondaryValue!
                            : log.value;
                        final label = isSecondary
                            ? (reference.secondaryLabel ?? 'Second')
                            : reference.hasSecondaryRange
                            ? 'Systolic'
                            : 'Value';
                        final inRange = isSecondary
                            ? reference.secondaryValueInRange(value)
                            : reference.valueInRange(value);
                        return LineTooltipItem(
                          '$label ${reference.format(value)} '
                          '${reference.unit}\n'
                          '${_dateTime(log.recordedAt)}'
                          '${inRange ? '' : ' • outside band'}',
                          TextStyle(
                            color: inRange ? Colors.white : const Color(0xFFFFC9C9),
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                  lineBarsData: [
                    LineChartBarData(
                      spots: primarySpots,
                      isCurved: ascending.length > 2,
                      curveSmoothness: 0.2,
                      barWidth: 2.5,
                      color: lineColor,
                      isStrokeCapRound: true,
                      dotData: FlDotData(
                        show: true,
                        checkToShowDot: (spot, bar) =>
                            showAllDots || !_primaryInRange(spot),
                        getDotPainter: (spot, percent, bar, index) {
                          final inRange = reference.valueInRange(spot.y);
                          return FlDotCirclePainter(
                            radius: inRange ? 3.5 : 5,
                            color: inRange ? lineColor : AppColors.error,
                            strokeWidth: inRange ? 0 : 1.5,
                            strokeColor: Colors.white,
                          );
                        },
                      ),
                      belowBarData: BarAreaData(
                        show: true,
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            lineColor.withValues(alpha: 0.18),
                            lineColor.withValues(alpha: 0.02),
                          ],
                        ),
                      ),
                    ),
                    if (secondarySpots.isNotEmpty)
                      LineChartBarData(
                        spots: secondarySpots,
                        isCurved: secondarySpots.length > 2,
                        curveSmoothness: 0.2,
                        barWidth: 2,
                        color: _secondaryColor,
                        isStrokeCapRound: true,
                        dashArray: const [6, 3],
                        dotData: FlDotData(
                          show: true,
                          checkToShowDot: (spot, bar) =>
                              showAllDots ||
                              !reference.secondaryValueInRange(spot.y),
                          getDotPainter: (spot, percent, bar, index) {
                            final inRange = reference.secondaryValueInRange(
                              spot.y,
                            );
                            return FlDotCirclePainter(
                              radius: inRange ? 3 : 4.5,
                              color: inRange
                                  ? _secondaryColor
                                  : AppColors.error,
                              strokeWidth: inRange ? 0 : 1.5,
                              strokeColor: Colors.white,
                            );
                          },
                        ),
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 14,
              runSpacing: 6,
              children: [
                _LegendDot(
                  color: lineColor,
                  label: reference.hasSecondaryRange ? 'Systolic' : 'Reading',
                ),
                if (reference.hasSecondaryRange)
                  const _LegendDot(
                    color: _secondaryColor,
                    label: 'Diastolic',
                  ),
                const _LegendDot(color: AppColors.error, label: 'Out of band'),
                if (reference.rangeLabel != null)
                  const _LegendDot(
                    color: AppColors.success,
                    label: 'Reference band',
                    dashed: true,
                  ),
              ],
            ),
            const SizedBox(height: 14),
            _SummaryRow(logs: ascending, reference: reference),
          ],
        ),
      ),
    );
  }

  double _x(DateTime value) =>
      value.difference(start).inMinutes / Duration.minutesPerDay;

  bool _primaryInRange(FlSpot spot) => reference.valueInRange(spot.y);

  static HorizontalLine _referenceLine(double y, Color color) => HorizontalLine(
    y: y,
    color: color.withValues(alpha: 0.55),
    strokeWidth: 1,
    dashArray: const [5, 4],
  );
}

class _SummaryRow extends StatelessWidget {
  const _SummaryRow({required this.logs, required this.reference});

  final List<VitalsLog> logs;
  final VitalReference reference;

  @override
  Widget build(BuildContext context) {
    if (logs.isEmpty) return const SizedBox.shrink();
    final latest = logs.last;
    final average =
        logs.fold<double>(0, (sum, log) => sum + log.value) / logs.length;
    final outOfRange = reference.hasRange
        ? logs
              .where(
                (log) => !reference.readingInRange(
                  value: log.value,
                  secondaryValue: log.secondaryValue,
                ),
              )
              .length
        : 0;

    return Row(
      children: [
        Expanded(
          child: _SummaryMetric(
            label: 'Latest',
            value: reference.formatReading(
              latest.value,
              latest.secondaryValue,
            ),
            caption: _shortDate(latest.recordedAt),
          ),
        ),
        Expanded(
          child: _SummaryMetric(
            label: 'Average',
            value: reference.format(average),
            caption: reference.unit,
          ),
        ),
        Expanded(
          child: _SummaryMetric(
            label: 'Outside band',
            value: reference.hasRange ? '$outOfRange' : '—',
            caption: reference.hasRange ? 'of ${logs.length}' : 'no band',
            valueColor: outOfRange > 0 ? AppColors.error : AppColors.text,
          ),
        ),
      ],
    );
  }
}

class _SummaryMetric extends StatelessWidget {
  const _SummaryMetric({
    required this.label,
    required this.value,
    required this.caption,
    this.valueColor = AppColors.text,
  });

  final String label;
  final String value;
  final String caption;
  final Color valueColor;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(
          label,
          style: const TextStyle(
            color: AppColors.muted,
            fontSize: 10,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 3),
        Text(
          value,
          maxLines: 1,
          overflow: TextOverflow.fade,
          softWrap: false,
          style: TextStyle(
            color: valueColor,
            fontSize: 16,
            fontWeight: FontWeight.w900,
          ),
        ),
        Text(
          caption,
          maxLines: 1,
          overflow: TextOverflow.fade,
          softWrap: false,
          style: const TextStyle(color: AppColors.muted, fontSize: 10),
        ),
      ],
    );
  }
}

class _LegendDot extends StatelessWidget {
  const _LegendDot({
    required this.color,
    required this.label,
    this.dashed = false,
  });

  final Color color;
  final String label;
  final bool dashed;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: dashed ? 14 : 8,
          height: dashed ? 2 : 8,
          decoration: BoxDecoration(
            color: color,
            shape: dashed ? BoxShape.rectangle : BoxShape.circle,
            borderRadius: dashed ? BorderRadius.circular(1) : null,
          ),
        ),
        const SizedBox(width: 5),
        Text(
          label,
          style: const TextStyle(color: AppColors.muted, fontSize: 10),
        ),
      ],
    );
  }
}

class _OutOfRangeCard extends StatelessWidget {
  const _OutOfRangeCard({required this.logs, required this.reference});

  final List<VitalsLog> logs;
  final VitalReference reference;

  @override
  Widget build(BuildContext context) {
    if (!reference.hasRange) {
      return Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Icon(
                vitalIcon(reference.key),
                color: vitalColor(reference.key),
                size: 20,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  '${reference.label} has no built-in reference band, so no '
                  'readings are flagged.',
                  style: const TextStyle(
                    color: AppColors.muted,
                    fontSize: 12,
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }

    final flagged = logs
        .where(
          (log) => !reference.readingInRange(
            value: log.value,
            secondaryValue: log.secondaryValue,
          ),
        )
        .toList();

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'Out-of-range readings',
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 15,
                    ),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: (flagged.isEmpty ? AppColors.success : AppColors.error)
                        .withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    '${flagged.length}',
                    style: TextStyle(
                      color: flagged.isEmpty
                          ? AppColors.success
                          : AppColors.error,
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            if (flagged.isEmpty)
              Row(
                children: [
                  const Icon(
                    Icons.check_circle_outline,
                    color: AppColors.success,
                    size: 19,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'All readings in this range are inside the general '
                      'reference band.',
                      style: const TextStyle(
                        color: AppColors.muted,
                        fontSize: 12,
                      ),
                    ),
                  ),
                ],
              )
            else
              ...flagged.map(
                (log) => Padding(
                  padding: const EdgeInsets.symmetric(vertical: 5),
                  child: Row(
                    children: [
                      Container(
                        width: 7,
                        height: 7,
                        decoration: const BoxDecoration(
                          color: AppColors.error,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 9),
                      Expanded(
                        child: Text(
                          _outOfRangeLabel(log, reference),
                          style: const TextStyle(fontSize: 12),
                        ),
                      ),
                      Text(
                        '${reference.formatReading(log.value, log.secondaryValue)} '
                        '${reference.unit}',
                        style: const TextStyle(
                          color: AppColors.error,
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        _shortDate(log.recordedAt),
                        style: const TextStyle(
                          color: AppColors.muted,
                          fontSize: 11,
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

class _EmptyState extends StatelessWidget {
  const _EmptyState({
    required this.reference,
    required this.days,
    required this.onAdd,
  });

  final VitalReference reference;
  final int days;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(26),
        child: Column(
          children: [
            Icon(vitalIcon(reference.key), size: 50, color: AppColors.primary),
            const SizedBox(height: 14),
            Text(
              'No ${reference.label.toLowerCase()} readings',
              style: Theme.of(
                context,
              ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 6),
            Text(
              'Nothing was recorded in the last $days days. Add a reading to '
              'start the trend.',
              textAlign: TextAlign.center,
              style: const TextStyle(color: AppColors.muted, fontSize: 12),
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
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 40),
    child: Column(
      children: [
        const Text('Could not load vitals charts.'),
        const SizedBox(height: 12),
        OutlinedButton(onPressed: onRetry, child: const Text('Retry')),
      ],
    ),
  );
}

String _outOfRangeLabel(VitalsLog log, VitalReference reference) {
  final parts = <String>[];
  final primaryLabel = reference.hasSecondaryRange ? 'Systolic' : 'Value';
  final primaryHigh = reference.max != null && log.value > reference.max!;
  if (!reference.valueInRange(log.value)) {
    parts.add('$primaryLabel ${primaryHigh ? 'above' : 'below'} band');
  }
  final secondary = log.secondaryValue;
  if (secondary != null && !reference.secondaryValueInRange(secondary)) {
    final high =
        reference.secondaryMax != null && secondary > reference.secondaryMax!;
    parts.add(
      '${reference.secondaryLabel ?? 'Second'} '
      '${high ? 'above' : 'below'} band',
    );
  }
  return parts.isEmpty ? 'Outside band' : parts.join(', ');
}

String _axisLabel(double value) =>
    value % 1 == 0 ? value.toStringAsFixed(0) : value.toStringAsFixed(1);

String _shortDate(DateTime value) => '${value.day}/${value.month}';

String _dateTime(DateTime value) =>
    '${value.day}/${value.month}/${value.year} '
    '${value.hour.toString().padLeft(2, '0')}:'
    '${value.minute.toString().padLeft(2, '0')}';
