import '../database/database_helper.dart';
import '../database/database_tables.dart';
import '../models/doctor_model.dart';
import 'profile_session.dart';

/// CRUD for the profile's doctors.
///
/// Doctors are contact records only; the app does not verify credentials or
/// give medical advice. Removing a doctor leaves existing appointments in
/// place with no doctor attached (the FK is `ON DELETE SET NULL`).
class DoctorService {
  DoctorService({DatabaseHelper? databaseHelper})
    : _databaseHelper = databaseHelper ?? DatabaseHelper.instance;

  static final DoctorService instance = DoctorService();

  final DatabaseHelper _databaseHelper;

  Future<List<Doctor>> getDoctors({
    int? profileId,
    bool includeInactive = false,
  }) async {
    final db = await _databaseHelper.database;
    final where = <String>['profile_id = ?'];
    final args = <Object?>[profileId ?? ProfileSession.instance.activeId];
    if (!includeInactive) {
      where.add('is_active = ?');
      args.add(1);
    }
    final rows = await db.query(
      DatabaseTables.doctors,
      where: where.join(' AND '),
      whereArgs: args,
      orderBy: 'name COLLATE NOCASE',
    );
    return rows.map(Doctor.fromMap).toList();
  }

  Future<Doctor?> getDoctorById(int id) async {
    final db = await _databaseHelper.database;
    final rows = await db.query(
      DatabaseTables.doctors,
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    return rows.isEmpty ? null : Doctor.fromMap(rows.first);
  }

  /// Inserts a new doctor, or updates an existing one and returns its id.
  Future<int> saveDoctor(Doctor doctor) async {
    final db = await _databaseHelper.database;
    final values = doctor.toMap()..remove('id');

    if (doctor.id == null) {
      values['profile_id'] = doctor.profileId <= 0
          ? ProfileSession.instance.activeId
          : doctor.profileId;
      return db.insert(DatabaseTables.doctors, values);
    }

    final changed = await db.update(
      DatabaseTables.doctors,
      values,
      where: 'id = ? AND profile_id = ?',
      whereArgs: [doctor.id, doctor.profileId],
    );
    if (changed == 0) {
      throw StateError('This doctor no longer exists.');
    }
    return doctor.id!;
  }

  /// Deletes one doctor belonging to the given (or active) profile.
  Future<void> deleteDoctor(int id, {int? profileId}) async {
    final db = await _databaseHelper.database;
    await db.delete(
      DatabaseTables.doctors,
      where: 'id = ? AND profile_id = ?',
      whereArgs: [id, profileId ?? ProfileSession.instance.activeId],
    );
  }
}
