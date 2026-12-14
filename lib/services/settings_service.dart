import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';

import '../database/database_helper.dart';
import '../database/database_tables.dart';

/// Simple key/value store backed by the `app_settings` table.
class SettingsService {
  SettingsService({DatabaseHelper? databaseHelper})
    : _databaseHelper = databaseHelper ?? DatabaseHelper.instance;

  static final SettingsService instance = SettingsService();

  final DatabaseHelper _databaseHelper;

  Future<String?> getValue(String key) async {
    final db = await _databaseHelper.database;
    final rows = await db.query(
      DatabaseTables.appSettings,
      columns: ['value'],
      where: '"key" = ?',
      whereArgs: [key],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return rows.first['value'] as String?;
  }

  Future<void> setValue(String key, String? value) async {
    final db = await _databaseHelper.database;
    await db.rawInsert(
      'INSERT OR REPLACE INTO ${DatabaseTables.appSettings} '
      '("key", "value", updated_at) VALUES (?, ?, ?)',
      [key, value, DateTime.now().toIso8601String()],
    );
  }

  Future<void> remove(String key) async {
    final db = await _databaseHelper.database;
    await db.delete(
      DatabaseTables.appSettings,
      where: '"key" = ?',
      whereArgs: [key],
    );
  }

  /// Generates a random salt for PIN hashing.
  static String generateSalt([int bytes = 16]) {
    final random = Random.secure();
    final values = List<int>.generate(bytes, (_) => random.nextInt(256));
    return base64Url.encode(values);
  }

  /// Hashes [pin] with [salt] using SHA-256.
  static String hashPin(String pin, String salt) {
    final digest = sha256.convert(utf8.encode('$salt:$pin'));
    return digest.toString();
  }
}
