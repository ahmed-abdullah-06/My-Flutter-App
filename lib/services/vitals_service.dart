import '../database/database_helper.dart';
import '../database/database_tables.dart';
import '../models/vitals_log_model.dart';
import 'profile_session.dart';

/// CRUD for user-entered vitals readings, scoped to one profile.
///
/// Readings are stored in `vitals_logs`; dates are ISO 8601 strings and
/// queries compare them lexicographically, which matches chronological order.
class VitalsService {
  VitalsService({DatabaseHelper? databaseHelper})
    : _databaseHelper = databaseHelper ?? DatabaseHelper.instance;

  static final VitalsService instance = VitalsService();

  final DatabaseHelper _databaseHelper;

  /// Readings newest first. When [start] or [end] are supplied the range is
  /// inclusive of [start] and exclusive of [end].
  Future<List<VitalsLog>> getLogs({
    int? profileId,
    String? vitalType,
    DateTime? start,
    DateTime? end,
  }) async {
    final db = await _databaseHelper.database;
    final where = <String>['profile_id = ?'];
    final args = <Object?>[profileId ?? ProfileSession.instance.activeId];

    if (vitalType != null) {
      where.add('vital_type = ?');
      args.add(vitalType);
    }
    if (start != null) {
      where.add('recorded_at >= ?');
      args.add(start.toIso8601String());
    }
    if (end != null) {
      where.add('recorded_at < ?');
      args.add(end.toIso8601String());
    }

    final rows = await db.query(
      DatabaseTables.vitalsLogs,
      where: where.join(' AND '),
      whereArgs: args,
      orderBy: 'recorded_at DESC, id DESC',
    );
    return rows.map(VitalsLog.fromMap).toList();
  }

  /// Inserts a new reading, or updates an existing one and returns its id.
  Future<int> saveLog(VitalsLog log) async {
    final db = await _databaseHelper.database;
    final values = log.toMap();
    if (log.id == null) {
      values.remove('id');
      return db.insert(DatabaseTables.vitalsLogs, values);
    }

    final changed = await db.update(
      DatabaseTables.vitalsLogs,
      values..remove('id'),
      where: 'id = ? AND profile_id = ?',
      whereArgs: [log.id, log.profileId],
    );
    if (changed == 0) {
      throw StateError('This reading no longer exists.');
    }
    return log.id!;
  }

  /// Deletes one reading belonging to the given (or active) profile.
  Future<void> deleteLog(int id, {int? profileId}) async {
    final db = await _databaseHelper.database;
    await db.delete(
      DatabaseTables.vitalsLogs,
      where: 'id = ? AND profile_id = ?',
      whereArgs: [id, profileId ?? ProfileSession.instance.activeId],
    );
  }
}
