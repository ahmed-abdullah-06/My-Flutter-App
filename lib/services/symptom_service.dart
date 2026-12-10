import '../database/database_helper.dart';
import '../database/database_tables.dart';
import '../models/symptom_log_model.dart';
import 'profile_session.dart';

/// CRUD for the symptom and side-effect journal, scoped to one profile.
///
/// Severity is stored exactly as the user chose it (1-5 in the UI). A symptom
/// may optionally point at a medicine, which is used only to show context in
/// the journal; no medical interpretation is applied.
class SymptomService {
  SymptomService({DatabaseHelper? databaseHelper})
    : _databaseHelper = databaseHelper ?? DatabaseHelper.instance;

  static final SymptomService instance = SymptomService();

  final DatabaseHelper _databaseHelper;

  /// Journal entries newest first. [start] is inclusive and [end] exclusive.
  Future<List<SymptomLog>> getLogs({
    int? profileId,
    int? medicineId,
    DateTime? start,
    DateTime? end,
  }) async {
    final db = await _databaseHelper.database;
    final where = <String>['profile_id = ?'];
    final args = <Object?>[profileId ?? ProfileSession.instance.activeId];

    if (medicineId != null) {
      where.add('medicine_id = ?');
      args.add(medicineId);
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
      DatabaseTables.symptomLogs,
      where: where.join(' AND '),
      whereArgs: args,
      orderBy: 'recorded_at DESC, id DESC',
    );
    return rows.map(SymptomLog.fromMap).toList();
  }

  /// Inserts a new entry, or updates an existing one and returns its id.
  Future<int> saveLog(SymptomLog log) async {
    final db = await _databaseHelper.database;
    final values = log.toMap()..remove('id');

    if (log.id == null) {
      values['profile_id'] = log.profileId <= 0
          ? ProfileSession.instance.activeId
          : log.profileId;
      return db.insert(DatabaseTables.symptomLogs, values);
    }

    final changed = await db.update(
      DatabaseTables.symptomLogs,
      values,
      where: 'id = ? AND profile_id = ?',
      whereArgs: [log.id, log.profileId],
    );
    if (changed == 0) {
      throw StateError('This journal entry no longer exists.');
    }
    return log.id!;
  }

  /// Deletes one entry belonging to the given (or active) profile.
  Future<void> deleteLog(int id, {int? profileId}) async {
    final db = await _databaseHelper.database;
    await db.delete(
      DatabaseTables.symptomLogs,
      where: 'id = ? AND profile_id = ?',
      whereArgs: [id, profileId ?? ProfileSession.instance.activeId],
    );
  }
}
