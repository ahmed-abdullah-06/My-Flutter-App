import '../database/database_helper.dart';
import '../database/database_tables.dart';
import 'profile_session.dart';

class DoseStatistics {
  const DoseStatistics({required this.taken, required this.missed, required this.skipped});

  final int taken;
  final int missed;
  final int skipped;

  int get completedDue => taken + missed + skipped;
  double? get adherence => completedDue == 0 ? null : taken / completedDue * 100;
}

class StatisticsService {
  StatisticsService({DatabaseHelper? databaseHelper}) : _databaseHelper = databaseHelper ?? DatabaseHelper.instance;

  final DatabaseHelper _databaseHelper;

  Future<DoseStatistics> getStatistics({
    required DateTime start,
    required DateTime end,
    int? profileId,
  }) async {
    final db = await _databaseHelper.database;
    final activeProfileId = profileId ?? ProfileSession.instance.activeId;
    final rows = await db.rawQuery('''
      SELECT status, COUNT(*) AS count
      FROM ${DatabaseTables.doseLogs}
      WHERE scheduled_at >= ? AND scheduled_at < ?
        AND profile_id = ?
        AND status IN ('taken', 'missed', 'skipped')
      GROUP BY status
    ''', [start.toIso8601String(), end.toIso8601String(), activeProfileId]);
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
}
