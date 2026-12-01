import 'package:sqflite/sqflite.dart';

import '../database/database_helper.dart';
import '../database/database_tables.dart';
import '../models/user_model.dart';

/// Owns all access to the single local user profile.
class ProfileService {
  ProfileService({DatabaseHelper? databaseHelper})
      : _databaseHelper = databaseHelper ?? DatabaseHelper.instance;

  static final ProfileService instance = ProfileService();

  final DatabaseHelper _databaseHelper;

  Future<UserProfile?> getProfile() async {
    final db = await _databaseHelper.database;
    final rows = await db.query(DatabaseTables.userProfile, limit: 1);
    return rows.isEmpty ? null : UserProfile.fromMap(rows.first);
  }

  /// Stores the one local profile (insert or replace row id 1).
  Future<void> saveProfile(UserProfile profile) async {
    final db = await _databaseHelper.database;
    await db.insert(
      DatabaseTables.userProfile,
      profile.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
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
      await transaction.delete(DatabaseTables.interactionRules);
      await transaction.delete(DatabaseTables.vitalsLogs);
      await transaction.delete(DatabaseTables.doctors);
      await transaction.delete(DatabaseTables.medicines);
      await transaction.delete(DatabaseTables.userProfile);
      await transaction.delete(DatabaseTables.appSettings);
    });
  }
}
