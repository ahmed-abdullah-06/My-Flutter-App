import 'package:sqflite/sqflite.dart';

import '../database/database_helper.dart';
import '../database/database_tables.dart';
import '../models/user_model.dart';
import '../utils/app_constants.dart';

/// Owns local user profiles and the id of the profile currently in use.
class ProfileService {
  ProfileService({DatabaseHelper? databaseHelper})
      : _databaseHelper = databaseHelper ?? DatabaseHelper.instance;

  static final ProfileService instance = ProfileService();

  final DatabaseHelper _databaseHelper;

  Future<List<UserProfile>> getProfiles() async {
    final db = await _databaseHelper.database;
    final rows = await db.query(
      DatabaseTables.userProfile,
      orderBy: 'created_at, id',
    );
    return rows.map(UserProfile.fromMap).toList();
  }

  Future<bool> hasProfiles() async {
    final db = await _databaseHelper.database;
    final count = Sqflite.firstIntValue(
      await db.rawQuery('SELECT COUNT(*) FROM ${DatabaseTables.userProfile}'),
    );
    return (count ?? 0) > 0;
  }

  /// The profile stored in `app_settings`, or the first profile as a fallback.
  Future<UserProfile?> getProfile() => getActiveProfile();

  Future<UserProfile?> getActiveProfile() async {
    final activeId = await getActiveProfileId();
    if (activeId != null) {
      final profile = await getProfileById(activeId);
      if (profile != null) return profile;
    }
    final profiles = await getProfiles();
    if (profiles.isEmpty) return null;
    final first = profiles.first;
    if (first.id != null) await setActiveProfileId(first.id!);
    return first;
  }

  Future<UserProfile?> getProfileById(int id) async {
    final db = await _databaseHelper.database;
    final rows = await db.query(
      DatabaseTables.userProfile,
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    return rows.isEmpty ? null : UserProfile.fromMap(rows.first);
  }

  Future<int?> getActiveProfileId() async {
    final db = await _databaseHelper.database;
    final rows = await db.query(
      DatabaseTables.appSettings,
      columns: ['value'],
      where: '"key" = ?',
      whereArgs: [AppConstants.activeProfileKey],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return int.tryParse(rows.first['value'] as String? ?? '');
  }

  Future<void> setActiveProfileId(int profileId) async {
    final db = await _databaseHelper.database;
    await db.rawInsert(
      'INSERT OR REPLACE INTO ${DatabaseTables.appSettings} '
      '("key", "value", updated_at) VALUES (?, ?, ?)',
      [
        AppConstants.activeProfileKey,
        profileId.toString(),
        DateTime.now().toIso8601String(),
      ],
    );
  }

  /// Inserts a new profile or updates an existing one, returning its id.
  Future<int> saveProfile(UserProfile profile) async {
    final db = await _databaseHelper.database;
    final values = profile.toMap();
    if (profile.id == null) {
      values.remove('id');
      return db.insert(DatabaseTables.userProfile, values);
    }
    final changed = await db.update(
      DatabaseTables.userProfile,
      values..remove('id'),
      where: 'id = ?',
      whereArgs: [profile.id],
    );
    if (changed == 0) {
      // The row disappeared (for example after clearing data); recreate it
      // with the same id so any surviving references stay valid.
      return db.insert(DatabaseTables.userProfile, profile.toMap());
    }
    return profile.id!;
  }

  /// Deletes one profile together with every medicine, reminder and record
  /// that belongs to it. The last remaining profile cannot be removed.
  Future<void> deleteProfile(int profileId) async {
    final db = await _databaseHelper.database;
    await db.transaction((transaction) async {
      final count = Sqflite.firstIntValue(
        await transaction.rawQuery(
          'SELECT COUNT(*) FROM ${DatabaseTables.userProfile}',
        ),
      );
      if ((count ?? 0) <= 1) {
        throw StateError('Keep at least one profile.');
      }

      const medicineScope =
          'medicine_id IN (SELECT id FROM ${DatabaseTables.medicines} WHERE profile_id = ?)';

      // Children first because foreign keys are enabled.
      await transaction.delete(
        DatabaseTables.doseLogs,
        where: medicineScope,
        whereArgs: [profileId],
      );
      await transaction.delete(
        DatabaseTables.symptomLogs,
        where: 'profile_id = ?',
        whereArgs: [profileId],
      );
      await transaction.delete(
        DatabaseTables.reminders,
        where: medicineScope,
        whereArgs: [profileId],
      );
      await transaction.delete(
        DatabaseTables.appointments,
        where: 'profile_id = ?',
        whereArgs: [profileId],
      );
      await transaction.delete(
        DatabaseTables.interactionRules,
        where: medicineScope,
        whereArgs: [profileId],
      );
      await transaction.delete(
        DatabaseTables.vitalsLogs,
        where: 'profile_id = ?',
        whereArgs: [profileId],
      );
      await transaction.delete(
        DatabaseTables.doctors,
        where: 'profile_id = ?',
        whereArgs: [profileId],
      );
      await transaction.delete(
        DatabaseTables.medicines,
        where: 'profile_id = ?',
        whereArgs: [profileId],
      );
      await transaction.delete(
        DatabaseTables.userProfile,
        where: 'id = ?',
        whereArgs: [profileId],
      );
    });
  }

  /// Erases all locally stored app data in one transaction.
  ///
  /// Notification cancellation is handled by the caller, because it is a
  /// platform action rather than a database change.
  Future<void> clearAllData() async {
    final db = await _databaseHelper.database;
    await db.transaction((transaction) async {
      // Children first: symptom_logs, appointments and interaction_rules
      // reference other rows, and foreign keys are enabled in DatabaseHelper.
      await transaction.delete(DatabaseTables.doseLogs);
      await transaction.delete(DatabaseTables.symptomLogs);
      await transaction.delete(DatabaseTables.reminders);
      await transaction.delete(DatabaseTables.appointments);
      // The built-in interaction reference list is kept so the checker keeps
      // working; only user-created rules are removed.
      await transaction.delete(
        DatabaseTables.interactionRules,
        where: 'is_seeded = 0',
      );
      await transaction.delete(DatabaseTables.vitalsLogs);
      await transaction.delete(DatabaseTables.doctors);
      await transaction.delete(DatabaseTables.medicines);
      await transaction.delete(DatabaseTables.userProfile);
      await transaction.delete(DatabaseTables.appSettings);
    });
  }
}
