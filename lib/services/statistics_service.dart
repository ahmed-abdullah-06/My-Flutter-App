import '../database/database_helper.dart';
import '../database/database_tables.dart';
import 'profile_session.dart';

/// Taken / Missed / Skipped counts for one period or one day.
class DoseStatistics {
  const DoseStatistics({
    required this.taken,
    required this.missed,
    required this.skipped,
  });

  final int taken;
  final int missed;
  final int skipped;

  int get completedDue => taken + missed + skipped;
  double? get adherence =>
      completedDue == 0 ? null : taken / completedDue * 100;

  bool get hasData => completedDue > 0;
}

/// Adherence for one medicine over the selected period.
class MedicineAdherence {
  const MedicineAdherence({
    required this.medicineId,
    required this.medicineName,
    required this.statistics,
  });

  final int medicineId;
  final String medicineName;
  final DoseStatistics statistics;

  double? get adherence => statistics.adherence;
}

/// One calendar day with its completed-dose counts.
class DayAdherence {
  const DayAdherence({required this.date, required this.statistics});

  /// Local date at midnight; never carries a time component.
  final DateTime date;
  final DoseStatistics statistics;

  double? get adherence => statistics.adherence;
  bool get hasData => statistics.hasData;
}

/// Consecutive-day adherence counts.
class AdherenceStreak {
  const AdherenceStreak({required this.current, required this.best});

  static const empty = AdherenceStreak(current: 0, best: 0);

  final int current;
  final int best;
}

/// Read-only adherence metrics for the statistics screen.
///
/// Every query is scoped to one profile: the supplied [profileId] or the
/// currently active profile. Pending future doses are excluded because only
/// records completed as Taken, Missed or Skipped count towards adherence.
class StatisticsService {
  StatisticsService({DatabaseHelper? databaseHelper})
    : _databaseHelper = databaseHelper ?? DatabaseHelper.instance;

  final DatabaseHelper _databaseHelper;

  static const _completedStatuses = "('taken', 'missed', 'skipped')";

  /// Taken / Missed / Skipped counts between [start] (inclusive) and [end].
  Future<DoseStatistics> getStatistics({
    required DateTime start,
    required DateTime end,
    int? profileId,
  }) async {
    final db = await _databaseHelper.database;
    final activeProfileId = _profileId(profileId);
    final rows = await db.rawQuery(
      '''
      SELECT status, COUNT(*) AS count
      FROM ${DatabaseTables.doseLogs}
      WHERE scheduled_at >= ? AND scheduled_at < ?
        AND profile_id = ?
        AND status IN $_completedStatuses
      GROUP BY status
    ''',
      [start.toIso8601String(), end.toIso8601String(), activeProfileId],
    );
    var taken = 0;
    var missed = 0;
    var skipped = 0;
    for (final row in rows) {
      final count = (row['count'] as num).toInt();
      switch (row['status']) {
        case 'taken':
          taken = count;
        case 'missed':
          missed = count;
        case 'skipped':
          skipped = count;
      }
    }
    return DoseStatistics(taken: taken, missed: missed, skipped: skipped);
  }

  /// Adherence per medicine between [start] and [end], best adherence first.
  ///
  /// Medicines without any completed dose in the period are not returned:
  /// there is nothing to divide by.
  Future<List<MedicineAdherence>> getMedicineAdherence({
    required DateTime start,
    required DateTime end,
    int? profileId,
  }) async {
    final db = await _databaseHelper.database;
    final activeProfileId = _profileId(profileId);
    final rows = await db.rawQuery(
      '''
      SELECT d.medicine_id AS medicine_id,
             m.medicine_name AS medicine_name,
             d.status AS status,
             COUNT(*) AS count
      FROM ${DatabaseTables.doseLogs} d
      JOIN ${DatabaseTables.medicines} m ON m.id = d.medicine_id
      WHERE d.scheduled_at >= ? AND d.scheduled_at < ?
        AND d.profile_id = ?
        AND d.status IN $_completedStatuses
      GROUP BY d.medicine_id, d.status
      ORDER BY m.medicine_name COLLATE NOCASE
    ''',
      [start.toIso8601String(), end.toIso8601String(), activeProfileId],
    );

    final byMedicine = <int, _MedicineCounts>{};
    for (final row in rows) {
      final id = (row['medicine_id'] as num).toInt();
      final counts = byMedicine.putIfAbsent(
        id,
        () => _MedicineCounts(row['medicine_name'] as String),
      );
      counts.add(row['status'] as String, (row['count'] as num).toInt());
    }

    final result = byMedicine.entries
        .map(
          (entry) => MedicineAdherence(
            medicineId: entry.key,
            medicineName: entry.value.name,
            statistics: entry.value.toStatistics(),
          ),
        )
        .where((item) => item.statistics.hasData)
        .toList();

    result.sort((a, b) {
      final left = a.adherence;
      final right = b.adherence;
      if (left == null && right == null) {
        return a.medicineName.compareTo(b.medicineName);
      }
      if (left == null) return 1;
      if (right == null) return -1;
      return right.compareTo(left);
    });
    return result;
  }

  /// Per-day counts for days that have completed doses, ascending by date.
  ///
  /// Days without completed doses are omitted so callers can fill their own
  /// continuous series, such as the 30-day trend and the weekly heatmap.
  Future<List<DayAdherence>> getDailyBreakdown({
    required DateTime start,
    required DateTime end,
    int? profileId,
  }) async {
    final db = await _databaseHelper.database;
    final activeProfileId = _profileId(profileId);
    final rows = await db.rawQuery(
      '''
      SELECT substr(scheduled_at, 1, 10) AS day,
             status,
             COUNT(*) AS count
      FROM ${DatabaseTables.doseLogs}
      WHERE scheduled_at >= ? AND scheduled_at < ?
        AND profile_id = ?
        AND status IN $_completedStatuses
      GROUP BY day, status
      ORDER BY day
    ''',
      [start.toIso8601String(), end.toIso8601String(), activeProfileId],
    );

    final buckets = <String, _StatusCounts>{};
    for (final row in rows) {
      final day = row['day'] as String;
      final counts = buckets.putIfAbsent(day, _StatusCounts.new);
      counts.add(row['status'] as String, (row['count'] as num).toInt());
    }

    final days =
        buckets.entries
            .map(
              (entry) => DayAdherence(
                date: _dateKey(DateTime.parse(entry.key)),
                statistics: entry.value.toStatistics(),
              ),
            )
            .toList()
          ..sort((a, b) => a.date.compareTo(b.date));
    return days;
  }

  /// Current and best adherence streak for the profile.
  ///
  /// A streak day has at least one completed dose and every completed dose was
  /// Taken. Days without completed doses are skipped rather than counted, so a
  /// weekday-only medicine is not penalised on its off days. The current
  /// streak ends today; a day with a Missed or Skipped dose breaks it.
  Future<AdherenceStreak> getStreak({int? profileId, DateTime? asOf}) async {
    final today = _dateKey(asOf ?? DateTime.now());
    final db = await _databaseHelper.database;
    final activeProfileId = _profileId(profileId);
    final rows = await db.rawQuery(
      '''
      SELECT MIN(substr(scheduled_at, 1, 10)) AS first_day
      FROM ${DatabaseTables.doseLogs}
      WHERE profile_id = ? AND status IN $_completedStatuses
    ''',
      [activeProfileId],
    );
    final firstDay = rows.isEmpty ? null : rows.first['first_day'] as String?;
    if (firstDay == null) return AdherenceStreak.empty;

    final daily = await getDailyBreakdown(
      start: DateTime.parse(firstDay),
      end: _addDays(today, 1),
      profileId: activeProfileId,
    );
    return computeStreak(daily: daily, asOf: today);
  }

  /// The current calendar week (Monday to Sunday) as seven day entries.
  ///
  /// Days without completed doses carry empty statistics; the screen draws
  /// them as "no data" cells instead of 0% adherence.
  Future<List<DayAdherence>> getWeeklyHeatmap({
    int? profileId,
    DateTime? asOf,
  }) async {
    final today = _dateKey(asOf ?? DateTime.now());
    final weekStart = _addDays(today, -(today.weekday - 1));
    final recorded = await getDailyBreakdown(
      start: weekStart,
      end: _addDays(weekStart, 7),
      profileId: profileId,
    );
    return _fillSeries(recorded, weekStart, 7);
  }

  /// The last [days] days, including today, in ascending date order.
  ///
  /// Days without completed doses carry empty statistics so the trend chart
  /// can leave a gap rather than plotting an invented 0%.
  Future<List<DayAdherence>> getAdherenceTrend({
    int days = 30,
    int? profileId,
    DateTime? asOf,
  }) async {
    if (days <= 0) return const [];
    final today = _dateKey(asOf ?? DateTime.now());
    final start = _addDays(today, -(days - 1));
    final recorded = await getDailyBreakdown(
      start: start,
      end: _addDays(today, 1),
      profileId: profileId,
    );
    return _fillSeries(recorded, start, days);
  }

  /// Pure streak calculation, exposed so it can be unit tested without a DB.
  ///
  /// Days after [asOf] are ignored. `null` counts (no completed doses) are
  /// neutral: they neither extend nor break a run.
  static AdherenceStreak computeStreak({
    required List<DayAdherence> daily,
    required DateTime asOf,
  }) {
    final today = _dateKey(asOf);
    final byDay = <DateTime, DayAdherence>{
      for (final day in daily) _dateKey(day.date): day,
    };

    bool? qualifies(DateTime day) {
      final entry = byDay[day];
      if (entry == null || !entry.hasData) return null;
      return entry.statistics.taken == entry.statistics.completedDue;
    }

    DateTime? earliest;
    for (final day in byDay.keys) {
      if (day.isAfter(today)) continue;
      if (earliest == null || day.isBefore(earliest)) earliest = day;
    }

    var current = 0;
    if (earliest != null) {
      var cursor = today;
      while (!cursor.isBefore(earliest)) {
        final result = qualifies(cursor);
        if (result == null) {
          cursor = _addDays(cursor, -1);
          continue;
        }
        if (!result) break;
        current++;
        cursor = _addDays(cursor, -1);
      }
    }

    var best = 0;
    var run = 0;
    final ordered = byDay.keys.where((day) => !day.isAfter(today)).toList()
      ..sort();
    for (final day in ordered) {
      final entry = byDay[day]!;
      if (!entry.hasData) continue;
      if (entry.statistics.taken == entry.statistics.completedDue) {
        run++;
        if (run > best) best = run;
      } else {
        run = 0;
      }
    }
    if (current > best) best = current;
    return AdherenceStreak(current: current, best: best);
  }

  static List<DayAdherence> _fillSeries(
    List<DayAdherence> recorded,
    DateTime start,
    int length,
  ) {
    final byDay = {for (final day in recorded) _dateKey(day.date): day};
    return [
      for (var index = 0; index < length; index++)
        byDay[_addDays(start, index)] ??
            DayAdherence(
              date: _addDays(start, index),
              statistics: const DoseStatistics(taken: 0, missed: 0, skipped: 0),
            ),
    ];
  }

  int _profileId(int? profileId) =>
      profileId ?? ProfileSession.instance.activeId;

  /// Calendar-date arithmetic that stays on midnight across DST changes.
  static DateTime _addDays(DateTime date, int days) =>
      DateTime(date.year, date.month, date.day + days);

  static DateTime _dateKey(DateTime date) =>
      DateTime(date.year, date.month, date.day);
}

class _StatusCounts {
  int taken = 0;
  int missed = 0;
  int skipped = 0;

  void add(String status, int count) {
    switch (status) {
      case 'taken':
        taken = count;
      case 'missed':
        missed = count;
      case 'skipped':
        skipped = count;
    }
  }

  DoseStatistics toStatistics() =>
      DoseStatistics(taken: taken, missed: missed, skipped: skipped);
}

class _MedicineCounts {
  _MedicineCounts(this.name);

  final String name;
  int taken = 0;
  int missed = 0;
  int skipped = 0;

  void add(String status, int count) {
    switch (status) {
      case 'taken':
        taken = count;
      case 'missed':
        missed = count;
      case 'skipped':
        skipped = count;
    }
  }

  DoseStatistics toStatistics() =>
      DoseStatistics(taken: taken, missed: missed, skipped: skipped);
}
