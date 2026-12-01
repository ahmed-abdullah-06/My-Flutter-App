import '../database/database_helper.dart';
import '../database/database_tables.dart';
import '../models/reminder_model.dart';

class ReminderService {
  ReminderService({DatabaseHelper? databaseHelper}) : _databaseHelper = databaseHelper ?? DatabaseHelper.instance;

  final DatabaseHelper _databaseHelper;

  Future<List<Reminder>> getReminders(int medicineId) async {
    final db = await _databaseHelper.database;
    final rows = await db.query(
      DatabaseTables.reminders,
      where: 'medicine_id = ?',
      whereArgs: [medicineId],
      orderBy: 'reminder_time',
    );
    return rows.map(Reminder.fromMap).toList();
  }

  Future<int> addReminder(Reminder reminder) async {
    final db = await _databaseHelper.database;
    return db.insert(DatabaseTables.reminders, reminder.toMap()..remove('id'));
  }

  Future<int> updateReminder(Reminder reminder) async {
    if (reminder.id == null) {
      throw ArgumentError('An id is required when updating a reminder.');
    }
    final db = await _databaseHelper.database;
    return db.update(
      DatabaseTables.reminders,
      reminder.toMap()..remove('id'),
      where: 'id = ?',
      whereArgs: [reminder.id],
    );
  }

  Future<void> replaceReminders(int medicineId, List<Reminder> reminders) async {
    final db = await _databaseHelper.database;
    await db.transaction((transaction) async {
      await transaction.delete(DatabaseTables.reminders, where: 'medicine_id = ?', whereArgs: [medicineId]);
      for (final reminder in reminders) {
        await transaction.insert(
          DatabaseTables.reminders,
          reminder.toMap()
            ..remove('id')
            ..['medicine_id'] = medicineId,
        );
      }
    });
  }

  Future<int> deleteReminder(int id) async {
    final db = await _databaseHelper.database;
    return db.delete(DatabaseTables.reminders, where: 'id = ?', whereArgs: [id]);
  }
}
