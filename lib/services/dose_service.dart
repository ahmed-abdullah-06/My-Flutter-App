import 'package:sqflite/sqflite.dart';

import '../database/database_helper.dart';
import '../database/database_tables.dart';
import '../models/dose_log_model.dart';
import '../models/medicine_model.dart';
import '../utils/app_constants.dart';
import 'profile_session.dart';

class TodayDose {
  const TodayDose({required this.dose, required this.medicine});

  final DoseLog dose;
  final Medicine medicine;
}

class DoseService {
  DoseService({DatabaseHelper? databaseHelper}) : _databaseHelper = databaseHelper ?? DatabaseHelper.instance;

  final DatabaseHelper _databaseHelper;

  /// Generates one pending dose per enabled reminder for the current local day.
  Future<void> generateTodayDoses() async {
    final db = await _databaseHelper.database;
    final now = DateTime.now();
    final dayStart = DateTime(now.year, now.month, now.day);
    final dayEnd = dayStart.add(const Duration(days: 1));
    final medicines = await db.query(DatabaseTables.medicines, where: 'is_active = ?', whereArgs: [1]);

    for (final medicineRow in medicines) {
      final medicine = Medicine.fromMap(medicineRow);
      if (medicine.isAsNeeded || medicine.scheduleType == Medicine.asNeededSchedule) continue;
      if (!_isActiveOn(medicine, dayStart)) continue;
      if (!_matchesWeekday(medicine, dayStart)) continue;

      final reminders = await db.query(
        DatabaseTables.reminders,
        where: 'medicine_id = ? AND is_enabled = ?',
        whereArgs: [medicine.id, 1],
      );

      for (final reminder in reminders) {
        final time = (reminder['reminder_time'] as String?) ?? '';
        final parts = time.split(':');
        if (parts.length != 2) continue;
        final hour = int.tryParse(parts[0]);
        final minute = int.tryParse(parts[1]);
        if (hour == null || minute == null) continue;

        if (medicine.scheduleType == Medicine.intervalSchedule) {
          final interval = medicine.intervalHours;
          if (interval == null || interval <= 0) continue;
          // Generate occurrences starting at the anchor time, repeating every N hours, within the day.
          var scheduledAt = DateTime(dayStart.year, dayStart.month, dayStart.day, hour, minute);
          // If the anchor is after day start in a weird case, it's fine; we iterate forward.
          // Also include occurrences that started earlier in the day by walking forward from anchor.
          // Anchor is the "start time" - we generate for today only.
          var guard = 0;
          while (scheduledAt.isBefore(dayEnd) && guard < 48) {
            if (!scheduledAt.isBefore(dayStart) && scheduledAt.isBefore(dayEnd)) {
              await _insertDose(db, medicine, scheduledAt);
            }
            scheduledAt = scheduledAt.add(Duration(hours: interval));
            guard++;
          }
        } else {
          // Fixed schedule (daily or selected weekdays).
          final scheduledAt = DateTime(dayStart.year, dayStart.month, dayStart.day, hour, minute);
          if (scheduledAt.isBefore(dayStart) || !scheduledAt.isBefore(dayEnd)) continue;
          await _insertDose(db, medicine, scheduledAt);
        }
      }
    }
  }

  Future<void> _insertDose(DatabaseExecutor db, Medicine medicine, DateTime scheduledAt) async {
    await db.insert(
      DatabaseTables.doseLogs,
      {
        'profile_id': medicine.profileId,
        'medicine_id': medicine.id,
        'scheduled_at': scheduledAt.toIso8601String(),
        'status': 'pending',
      },
      conflictAlgorithm: ConflictAlgorithm.ignore,
    );
  }

  Future<void> prepareToday() async {
    await generateTodayDoses();
    await reconcileOverdueDoses();
  }

  Future<List<TodayDose>> getTodayDoses({int? profileId}) async {
    final db = await _databaseHelper.database;
    final activeProfileId = profileId ?? ProfileSession.instance.activeId;
    final now = DateTime.now();
    final start = DateTime(now.year, now.month, now.day).toIso8601String();
    final end = DateTime(now.year, now.month, now.day).add(const Duration(days: 1)).toIso8601String();
    final rows = await db.rawQuery('''
      SELECT d.*, m.profile_id AS medicine_profile_id, m.medicine_name, m.strength, m.medicine_type, m.instructions,
        m.start_date, m.end_date, m.stock_quantity, m.stock_unit,
        m.dose_quantity, m.low_stock_threshold, m.is_active, m.schedule_type, m.interval_hours, m.weekdays, m.is_as_needed, m.created_at
      FROM ${DatabaseTables.doseLogs} d
      INNER JOIN ${DatabaseTables.medicines} m ON m.id = d.medicine_id
      WHERE d.scheduled_at >= ? AND d.scheduled_at < ? AND m.profile_id = ?
      ORDER BY d.scheduled_at
    ''', [start, end, activeProfileId]);
    return rows.map((row) {
      final dose = DoseLog.fromMap(row);
      final medicine = Medicine.fromMap({
        'id': row['medicine_id'],
        'profile_id': row['medicine_profile_id'],
        'medicine_name': row['medicine_name'],
        'strength': row['strength'],
        'medicine_type': row['medicine_type'],
        'instructions': row['instructions'],
        'start_date': row['start_date'],
        'end_date': row['end_date'],
        'stock_quantity': row['stock_quantity'],
        'stock_unit': row['stock_unit'],
        'dose_quantity': row['dose_quantity'],
        'low_stock_threshold': row['low_stock_threshold'],
        'is_active': row['is_active'],
        'schedule_type': row['schedule_type'],
        'interval_hours': row['interval_hours'],
        'weekdays': row['weekdays'],
        'is_as_needed': row['is_as_needed'],
        'created_at': row['created_at'],
      });
      return TodayDose(dose: dose, medicine: medicine);
    }).toList();
  }

  Future<List<Medicine>> getLowStockMedicines({int? profileId}) async {
    final db = await _databaseHelper.database;
    final activeProfileId = profileId ?? ProfileSession.instance.activeId;
    final rows = await db.query(
      DatabaseTables.medicines,
      where: 'is_active = ? AND profile_id = ? AND stock_quantity IS NOT NULL AND low_stock_threshold IS NOT NULL AND stock_quantity <= low_stock_threshold',
      whereArgs: [1, activeProfileId],
      orderBy: 'medicine_name COLLATE NOCASE',
    );
    return rows.map(Medicine.fromMap).toList();
  }

  /// Records a pending dose as Taken (including a dose inside the grace window).
  Future<void> markAsTaken(int doseId) => _recordTaken(doseId, 'pending');

  /// Corrects a previously missed dose to Taken, keeping the original
  /// scheduled_at and storing the real action_at. Stock is deducted once.
  Future<void> markMissedAsTaken(int doseId) => _recordTaken(doseId, 'missed');

  Future<void> _recordTaken(int doseId, String expectedStatus) async {
    final db = await _databaseHelper.database;
    await db.transaction((transaction) async {
      final doseRows = await transaction.query(
        DatabaseTables.doseLogs,
        where: 'id = ?',
        whereArgs: [doseId],
        limit: 1,
      );
      if (doseRows.isEmpty) throw StateError('Dose was not found.');
      final dose = DoseLog.fromMap(doseRows.first);
      if (dose.status != expectedStatus) {
        throw StateError('This dose has already been recorded as ${dose.status}.');
      }

      final medicineRows = await transaction.query(
        DatabaseTables.medicines,
        where: 'id = ?',
        whereArgs: [dose.medicineId],
        limit: 1,
      );
      if (medicineRows.isEmpty) throw StateError('Medicine was not found.');
      final medicine = Medicine.fromMap(medicineRows.first);
      final quantity = medicine.doseQuantity;
      if (medicine.stockQuantity != null && (quantity == null || quantity <= 0)) {
        throw StateError('Set a positive dose quantity before tracking stock for this medicine.');
      }
      if (medicine.stockQuantity != null && quantity! > medicine.stockQuantity!) {
        throw StateError('Not enough stock to record this dose.');
      }

      final changed = await transaction.update(
        DatabaseTables.doseLogs,
        {
          'status': 'taken',
          'action_at': DateTime.now().toIso8601String(),
          'quantity_taken': quantity,
        },
        where: 'id = ? AND status = ?',
        whereArgs: [doseId, expectedStatus],
      );
      if (changed == 0) {
        throw StateError('This dose has already been recorded.');
      }
      if (medicine.stockQuantity != null && quantity != null) {
        await transaction.update(
          DatabaseTables.medicines,
          {'stock_quantity': medicine.stockQuantity! - quantity},
          where: 'id = ?',
          whereArgs: [medicine.id],
        );
      }
    });
  }

  Future<void> markAsSkipped(int doseId) async {
    final db = await _databaseHelper.database;
    final changed = await db.update(
      DatabaseTables.doseLogs,
      {'status': 'skipped', 'action_at': DateTime.now().toIso8601String()},
      where: 'id = ? AND status = ?',
      whereArgs: [doseId, 'pending'],
    );
    if (changed == 0) throw StateError('This dose has already been recorded.');
  }

  /// Pending doses older than the documented grace window become missed.
  ///
  /// Doses inside [AppConstants.overdueGrace] remain actionable as Taken, and
  /// missed doses can still be corrected later with "Taken late". Future
  /// pending doses are never generated for a future day and are never touched.
  Future<void> reconcileOverdueDoses() async {
    final db = await _databaseHelper.database;
    final cutoff = DateTime.now()
        .subtract(AppConstants.overdueGrace)
        .toIso8601String();
    await db.update(
      DatabaseTables.doseLogs,
      {'status': 'missed', 'action_at': DateTime.now().toIso8601String()},
      where: 'status = ? AND scheduled_at < ?',
      whereArgs: ['pending', cutoff],
    );
  }

  bool _isActiveOn(Medicine medicine, DateTime day) {
    final start = medicine.startDate == null ? true : !day.isBefore(_dateOnly(medicine.startDate!));
    final end = medicine.endDate == null ? true : !day.isAfter(_dateOnly(medicine.endDate!));
    return start && end;
  }

  bool _matchesWeekday(Medicine medicine, DateTime day) {
    if (medicine.scheduleType != Medicine.fixedSchedule) return true;
    final raw = medicine.weekdays;
    if (raw == null || raw.trim().isEmpty) return true; // every day
    final allowed = raw
        .split(',')
        .map((v) => int.tryParse(v.trim()))
        .whereType<int>()
        .toSet();
    if (allowed.isEmpty) return true;
    return allowed.contains(day.weekday); // DateTime weekday: Mon=1..Sun=7
  }

  DateTime _dateOnly(DateTime value) => DateTime(value.year, value.month, value.day);
}
