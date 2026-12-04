import '../database/database_helper.dart';
import '../database/database_tables.dart';
import '../models/dose_log_model.dart';
import 'profile_session.dart';

class HistoryRecord {
  const HistoryRecord({required this.dose, required this.medicineName, this.strength});

  final DoseLog dose;
  final String medicineName;
  final String? strength;
}

class HistoryService {
  HistoryService({DatabaseHelper? databaseHelper}) : _databaseHelper = databaseHelper ?? DatabaseHelper.instance;

  final DatabaseHelper _databaseHelper;

  Future<List<HistoryRecord>> getHistory({
    required DateTime start,
    required DateTime end,
    int? profileId,
  }) async {
    final db = await _databaseHelper.database;
    final activeProfileId = profileId ?? ProfileSession.instance.activeId;
    final rows = await db.rawQuery('''
      SELECT d.*, m.medicine_name, m.strength
      FROM ${DatabaseTables.doseLogs} d
      INNER JOIN ${DatabaseTables.medicines} m ON m.id = d.medicine_id
      WHERE d.scheduled_at >= ? AND d.scheduled_at < ? AND m.profile_id = ?
      ORDER BY d.scheduled_at DESC
    ''', [start.toIso8601String(), end.toIso8601String(), activeProfileId]);
    return rows
        .map((row) => HistoryRecord(
              dose: DoseLog.fromMap(row),
              medicineName: row['medicine_name'] as String,
              strength: row['strength'] as String?,
            ))
        .toList();
  }
}
