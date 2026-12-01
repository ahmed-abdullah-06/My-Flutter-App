import '../database/database_helper.dart';
import '../database/database_tables.dart';
import '../models/dose_log_model.dart';

class HistoryRecord {
  const HistoryRecord({required this.dose, required this.medicineName, this.strength});

  final DoseLog dose;
  final String medicineName;
  final String? strength;
}

class HistoryService {
  HistoryService({DatabaseHelper? databaseHelper}) : _databaseHelper = databaseHelper ?? DatabaseHelper.instance;

  final DatabaseHelper _databaseHelper;

  Future<List<HistoryRecord>> getHistory({required DateTime start, required DateTime end}) async {
    final db = await _databaseHelper.database;
    final rows = await db.rawQuery('''
      SELECT d.*, m.medicine_name, m.strength
      FROM ${DatabaseTables.doseLogs} d
      INNER JOIN ${DatabaseTables.medicines} m ON m.id = d.medicine_id
      WHERE d.scheduled_at >= ? AND d.scheduled_at < ?
      ORDER BY d.scheduled_at DESC
    ''', [start.toIso8601String(), end.toIso8601String()]);
    return rows
        .map((row) => HistoryRecord(
              dose: DoseLog.fromMap(row),
              medicineName: row['medicine_name'] as String,
              strength: row['strength'] as String?,
            ))
        .toList();
  }
}
