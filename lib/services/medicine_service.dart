import '../database/database_helper.dart';
import '../database/database_tables.dart';
import '../models/medicine_model.dart';
import '../models/reminder_model.dart';
import '../utils/app_constants.dart';
import 'profile_session.dart';

class MedicineService {
  MedicineService({DatabaseHelper? databaseHelper})
      : _databaseHelper = databaseHelper ?? DatabaseHelper.instance;

  final DatabaseHelper _databaseHelper;

  Future<int> addMedicine(Medicine medicine) async {
    final db = await _databaseHelper.database;
    return db.insert(DatabaseTables.medicines, medicine.toMap()..remove('id'));
  }

  /// Lists medicines for one profile.
  ///
  /// Defaults to the active profile. Pass [allProfiles] only for app-wide work
  /// such as rebuilding every notification schedule.
  Future<List<Medicine>> getMedicines({
    bool includeInactive = false,
    int? profileId,
    bool allProfiles = false,
  }) async {
    final db = await _databaseHelper.database;
    final clauses = <String>[];
    final args = <Object?>[];
    if (!includeInactive) {
      clauses.add('is_active = ?');
      args.add(1);
    }
    if (!allProfiles) {
      clauses.add('profile_id = ?');
      args.add(profileId ?? ProfileSession.instance.activeId);
    }
    final rows = await db.query(
      DatabaseTables.medicines,
      where: clauses.isEmpty ? null : clauses.join(' AND '),
      whereArgs: args.isEmpty ? null : args,
      orderBy: 'medicine_name COLLATE NOCASE',
    );
    return rows.map(Medicine.fromMap).toList();
  }

  /// Medicine ids are globally unique, so no profile filter is needed here.
  Future<Medicine?> getMedicineById(int id) async {
    final db = await _databaseHelper.database;
    final rows = await db.query(DatabaseTables.medicines, where: 'id = ?', whereArgs: [id], limit: 1);
    return rows.isEmpty ? null : Medicine.fromMap(rows.first);
  }

  Future<int> updateMedicine(Medicine medicine) async {
    if (medicine.id == null) {
      throw ArgumentError('An id is required when updating a medicine.');
    }
    final db = await _databaseHelper.database;
    return db.update(DatabaseTables.medicines, medicine.toMap()..remove('id'), where: 'id = ?', whereArgs: [medicine.id]);
  }

  Future<int> deactivateMedicine(int id) async {
    final db = await _databaseHelper.database;
    return db.update(DatabaseTables.medicines, {'is_active': 0}, where: 'id = ?', whereArgs: [id]);
  }

  Future<int> saveMedicineWithReminders(Medicine medicine, List<Reminder> reminders) async {
    final db = await _databaseHelper.database;
    return db.transaction((transaction) async {
      final values = medicine.toMap()..remove('id');
      // New medicines always belong to the profile that created them.
      if (medicine.id == null) {
        values['profile_id'] = medicine.profileId <= 0
            ? ProfileSession.instance.activeId
            : medicine.profileId;
      }
      final medicineId = medicine.id == null
          ? await transaction.insert(DatabaseTables.medicines, values)
          : await transaction.update(
              DatabaseTables.medicines,
              values,
              where: 'id = ?',
              whereArgs: [medicine.id],
            ).then((_) => medicine.id!);

      await transaction.delete(
        DatabaseTables.reminders,
        where: 'medicine_id = ?',
        whereArgs: [medicineId],
      );
      for (var index = 0; index < reminders.length; index++) {
        // Stable, deterministic IDs survive edits. The old schedule is
        // cancelled by NotificationService.cancelMedicineReminders() before
        // these rows are written, so no stale alarm is left behind.
        final row = reminders[index].copyWith(medicineId: medicineId).toMap()
          ..remove('id')
          ..['notification_id'] = AppConstants.notificationId(medicineId, index);
        await transaction.insert(DatabaseTables.reminders, row);
      }
      return medicineId;
    });
  }
}

extension on Reminder {
  Reminder copyWith({int? medicineId}) => Reminder(
        id: id,
        medicineId: medicineId ?? this.medicineId,
        reminderTime: reminderTime,
        isEnabled: isEnabled,
        notificationId: notificationId,
      );
}
