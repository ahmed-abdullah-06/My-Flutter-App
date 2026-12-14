import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart';

import '../database/database_helper.dart';

/// Exports and restores the local SQLite database as a single file.
///
/// The backup is the raw database file. Restoring replaces the current local
/// data, so callers must confirm with the user and reschedule notifications
/// after a successful restore.
class BackupService {
  BackupService({DatabaseHelper? databaseHelper})
    : _databaseHelper = databaseHelper ?? DatabaseHelper.instance;

  static final BackupService instance = BackupService();

  static const fileName = 'medtime_plus_backup.db';

  final DatabaseHelper _databaseHelper;

  Future<String> _databasePath() async =>
      p.join(await getDatabasesPath(), DatabaseHelper.databaseName);

  /// Lets the user choose where to save a copy of the database and returns the
  /// saved path, or null if the user cancelled.
  Future<String?> exportToDeviceStorage() async {
    final db = await _databaseHelper.database;
    // Flush WAL so the main .db file contains the latest data.
    await db.rawQuery('PRAGMA wal_checkpoint(FULL)');
    final sourcePath = await _databasePath();
    final source = File(sourcePath);
    if (!await source.exists()) {
      throw StateError('No local database was found to back up.');
    }
    final bytes = await source.readAsBytes();
    final savePath = await FilePicker.platform.saveFile(
      dialogTitle: 'Save MedTime Plus backup',
      fileName: fileName,
      type: FileType.custom,
      allowedExtensions: const ['db'],
      bytes: bytes,
    );
    if (savePath == null) return null;

    // On some Android versions saveFile returns a path but does not write bytes.
    final target = File(savePath);
    final exists = await target.exists();
    if (!exists || await target.length() == 0) {
      await target.parent.create(recursive: true);
      await target.writeAsBytes(bytes, flush: true);
    }

    // Also keep a copy in app documents as a fallback location.
    try {
      final dir = await getApplicationDocumentsDirectory();
      await File(p.join(dir.path, fileName)).writeAsBytes(bytes, flush: true);
    } catch (_) {
      // Best-effort only; the user-selected file is the real export.
    }
    return target.path;
  }

  /// Lets the user pick a backup file and replaces the current database.
  ///
  /// Returns the chosen path, or null if the picker was cancelled.
  Future<String?> restoreFromPickedFile() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.any,
      allowMultiple: false,
      withData: false,
    );
    if (result == null || result.files.isEmpty) return null;
    final path = result.files.single.path;
    if (path == null || path.trim().isEmpty) {
      throw StateError('The selected file could not be read.');
    }
    await restoreFromPath(path);
    return path;
  }

  /// Restores [path] over the current database after a basic header check.
  Future<void> restoreFromPath(String path) async {
    final source = File(path);
    if (!await source.exists()) {
      throw StateError('The selected backup file does not exist.');
    }
    final bytes = await source.openRead(0, 16).first;
    final header = String.fromCharCodes(bytes.take(15));
    if (header != 'SQLite format 3') {
      throw StateError('That file is not a MedTime Plus backup database.');
    }

    await _databaseHelper.close();

    final dbPath = await _databasePath();
    await _deleteSidecar('$dbPath-wal');
    await _deleteSidecar('$dbPath-shm');

    final target = File(dbPath);
    await target.parent.create(recursive: true);
    await source.copy(dbPath);
  }

  Future<void> _deleteSidecar(String path) async {
    final file = File(path);
    if (await file.exists()) {
      await file.delete();
    }
  }
}
