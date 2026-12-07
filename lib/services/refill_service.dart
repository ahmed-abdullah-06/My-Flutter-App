import 'dart:math' as math;

import '../database/database_helper.dart';
import '../database/database_tables.dart';
import '../models/medicine_model.dart';
import '../models/reminder_model.dart';
import '../utils/app_constants.dart';
import 'medicine_service.dart';
import 'notification_service.dart';
import 'reminder_service.dart';

/// How urgent a refill estimate is.
enum RefillStatus { outOfStock, dueSoon, onTrack, unavailable }

/// Estimated stock run-out for one medicine.
///
/// The estimate is informational only: it uses the stock the user entered,
/// the dose quantity and the saved schedule. It never recommends a medicine
/// or a dose.
class RefillPrediction {
  const RefillPrediction({
    required this.medicine,
    required this.remainingStock,
    required this.doseQuantity,
    required this.runOutDate,
    required this.daysRemaining,
    required this.status,
    required this.basedOnHistory,
    this.note,
  });

  final Medicine medicine;
  final double? remainingStock;
  final double? doseQuantity;
  final DateTime? runOutDate;
  final int? daysRemaining;
  final RefillStatus status;

  /// True when an as-needed medicine was estimated from recorded use.
  final bool basedOnHistory;

  /// Extra explanation shown in the UI, e.g. why no date is available.
  final String? note;

  bool get hasPrediction => runOutDate != null;

  bool get isAsNeeded =>
      medicine.isAsNeeded || medicine.scheduleType == Medicine.asNeededSchedule;
}

/// Predicts refill dates and keeps the refill notifications in sync.
///
/// Prediction is pure date/stock arithmetic over the same schedule rules used
/// by dose generation: fixed reminder times, selected weekdays and interval
/// schedules. As-needed medicines are skipped unless recorded Taken doses give
/// an observed daily usage rate.
class RefillService {
  RefillService({
    DatabaseHelper? databaseHelper,
    MedicineService? medicineService,
    ReminderService? reminderService,
    NotificationService? notificationService,
  }) : _databaseHelper = databaseHelper ?? DatabaseHelper.instance,
       _medicineService = medicineService ?? MedicineService(),
       _reminderService = reminderService ?? ReminderService(),
       _notificationService =
           notificationService ?? NotificationService.instance;

  static final RefillService instance = RefillService();

  /// The forecast window. Anything beyond this is reported as lasting longer
  /// rather than projected indefinitely.
  static const int _horizonDays = 366;

  /// Window used to estimate how often an as-needed medicine is taken.
  static const int _asNeededHistoryDays = 30;

  static const double _epsilon = 1e-9;

  final DatabaseHelper _databaseHelper;
  final MedicineService _medicineService;
  final ReminderService _reminderService;
  final NotificationService _notificationService;

  /// Active-profile medicines that can be forecast, soonest run-out first.
  Future<List<RefillPrediction>> getOverview({int? profileId}) async {
    final now = DateTime.now();
    final medicines = await _medicineService.getMedicines(profileId: profileId);
    final predictions = <RefillPrediction>[];

    for (final medicine in medicines) {
      final id = medicine.id;
      if (id == null) continue;
      final reminders = await _reminderService.getReminders(id);
      final dailyUse = _isAsNeeded(medicine)
          ? await _asNeededDailyQuantity(medicine)
          : null;
      final prediction = predict(
        medicine: medicine,
        reminders: reminders,
        now: now,
        asNeededDailyQuantity: dailyUse,
      );
      // A null prediction means "skip": as-needed without recorded use.
      if (prediction != null) predictions.add(prediction);
    }

    predictions.sort((a, b) {
      final aDate = a.runOutDate;
      final bDate = b.runOutDate;
      if (aDate == null && bDate == null) {
        return a.medicine.name.toLowerCase().compareTo(
          b.medicine.name.toLowerCase(),
        );
      }
      if (aDate == null) return 1;
      if (bDate == null) return -1;
      return aDate.compareTo(bDate);
    });
    return predictions;
  }

  /// Rebuilds every refill reminder (startup, profile deletion, timezone fix).
  ///
  /// All profiles are included so an inactive family member still gets their
  /// refill heads-up, matching the reminder scheduling behaviour.
  Future<void> rescheduleAll() async {
    final medicines = await _medicineService.getMedicines(
      includeInactive: true,
      allProfiles: true,
    );
    for (final medicine in medicines) {
      final id = medicine.id;
      if (id == null) continue;
      await _notificationService.cancelRefillReminder(id);
      if (!medicine.isActive) continue;
      await _scheduleForMedicine(medicine);
    }
  }

  /// Rebuilds the refill reminder for one medicine after a stock or schedule
  /// change. Missing or inactive medicines simply have their reminder removed.
  Future<void> rescheduleForMedicine(int medicineId) async {
    await _notificationService.cancelRefillReminder(medicineId);
    final medicine = await _medicineService.getMedicineById(medicineId);
    if (medicine == null || !medicine.isActive) return;
    await _scheduleForMedicine(medicine);
  }

  /// Removes the refill reminder when a medicine is deactivated or deleted.
  Future<void> cancelForMedicine(int medicineId) =>
      _notificationService.cancelRefillReminder(medicineId);

  Future<void> _scheduleForMedicine(Medicine medicine) async {
    final id = medicine.id;
    if (id == null) return;
    final reminders = await _reminderService.getReminders(id);
    final dailyUse = _isAsNeeded(medicine)
        ? await _asNeededDailyQuantity(medicine)
        : null;
    final prediction = predict(
      medicine: medicine,
      reminders: reminders,
      asNeededDailyQuantity: dailyUse,
    );
    final runOutDate = prediction?.runOutDate;
    if (runOutDate == null) return;
    await _notificationService.scheduleRefillReminder(
      medicineId: id,
      medicineName: medicine.name,
      profileId: medicine.profileId,
      runOutDate: runOutDate,
    );
  }

  /// Estimates the run-out date for one medicine.
  ///
  /// Returns null when an as-needed medicine has no recorded history, so the
  /// caller can skip it. Other medicines always return a prediction; when a
  /// date cannot be calculated, [RefillPrediction.note] explains why.
  static RefillPrediction? predict({
    required Medicine medicine,
    required List<Reminder> reminders,
    DateTime? now,
    double? asNeededDailyQuantity,
  }) {
    final current = now ?? DateTime.now();
    final today = _dateOnly(current);
    final isAsNeeded = _isAsNeeded(medicine);

    if (isAsNeeded &&
        (asNeededDailyQuantity == null || asNeededDailyQuantity <= 0)) {
      return null;
    }

    final stock = medicine.stockQuantity;
    final dose = medicine.doseQuantity;

    if (stock == null) {
      return _unavailable(
        medicine,
        remainingStock: null,
        doseQuantity: dose,
        note: 'Add a stock quantity to estimate refills.',
      );
    }
    if (dose == null || dose <= 0) {
      return _unavailable(
        medicine,
        remainingStock: stock,
        doseQuantity: dose,
        note: 'Add a positive dose quantity to estimate refills.',
      );
    }
    if (stock <= _epsilon) {
      return RefillPrediction(
        medicine: medicine,
        remainingStock: stock,
        doseQuantity: dose,
        runOutDate: today,
        daysRemaining: 0,
        status: RefillStatus.outOfStock,
        basedOnHistory: false,
        note: 'No stock is recorded for this medicine.',
      );
    }

    if (isAsNeeded) {
      final days = math.max(0, (stock / asNeededDailyQuantity!).floor());
      return _withDate(
        medicine,
        currentStock: stock,
        doseQuantity: dose,
        runOutDate: today.add(Duration(days: days)),
        today: today,
        basedOnHistory: true,
        note:
            'Estimated from doses recorded as Taken in the last '
            '$_asNeededHistoryDays days.',
      );
    }

    final enabled = reminders.where((reminder) => reminder.isEnabled).toList();
    if (enabled.isEmpty) {
      return _unavailable(
        medicine,
        remainingStock: stock,
        doseQuantity: dose,
        note: 'Add at least one reminder time to estimate refills.',
      );
    }

    final startLimit = medicine.startDate == null
        ? null
        : _dateOnly(medicine.startDate!);
    final endLimit = medicine.endDate == null
        ? null
        : _dateOnly(medicine.endDate!);

    var remaining = stock;
    var sawFutureDose = false;
    for (var offset = 0; offset <= _horizonDays; offset++) {
      final day = today.add(Duration(days: offset));
      if (startLimit != null && day.isBefore(startLimit)) continue;
      if (endLimit != null && day.isAfter(endLimit)) break;
      if (!_matchesWeekday(medicine, day)) continue;

      for (final occurrence in _occurrencesForDay(medicine, enabled, day)) {
        if (!occurrence.isAfter(current)) continue; // already passed
        sawFutureDose = true;
        if (remaining + _epsilon < dose) {
          return _withDate(
            medicine,
            currentStock: stock,
            doseQuantity: dose,
            runOutDate: day,
            today: today,
            basedOnHistory: false,
          );
        }
        remaining -= dose;
        if (remaining <= _epsilon) {
          return _withDate(
            medicine,
            currentStock: stock,
            doseQuantity: dose,
            runOutDate: day,
            today: today,
            basedOnHistory: false,
          );
        }
      }
    }

    if (!sawFutureDose) {
      return _unavailable(
        medicine,
        remainingStock: stock,
        doseQuantity: dose,
        note: 'No future doses are scheduled with the current dates.',
      );
    }

    final lastsBeyondCourse = endLimit != null && stock > 0;
    return _unavailable(
      medicine,
      remainingStock: stock,
      doseQuantity: dose,
      note: lastsBeyondCourse
          ? 'Current stock lasts past the course end date.'
          : 'Current stock lasts longer than one year at this schedule.',
    );
  }

  static RefillPrediction _withDate(
    Medicine medicine, {
    required double currentStock,
    required double doseQuantity,
    required DateTime runOutDate,
    required DateTime today,
    required bool basedOnHistory,
    String? note,
  }) {
    final days = runOutDate.difference(today).inDays;
    final status = days <= AppConstants.refillReminderLeadDays
        ? RefillStatus.dueSoon
        : RefillStatus.onTrack;
    return RefillPrediction(
      medicine: medicine,
      remainingStock: currentStock,
      doseQuantity: doseQuantity,
      runOutDate: runOutDate,
      daysRemaining: days,
      status: status,
      basedOnHistory: basedOnHistory,
      note: note,
    );
  }

  static RefillPrediction _unavailable(
    Medicine medicine, {
    required double? remainingStock,
    required double? doseQuantity,
    required String note,
  }) {
    return RefillPrediction(
      medicine: medicine,
      remainingStock: remainingStock,
      doseQuantity: doseQuantity,
      runOutDate: null,
      daysRemaining: null,
      status: RefillStatus.unavailable,
      basedOnHistory: false,
      note: note,
    );
  }

  /// The future dose times for one calendar day, in chronological order.
  static List<DateTime> _occurrencesForDay(
    Medicine medicine,
    List<Reminder> reminders,
    DateTime day,
  ) {
    if (medicine.scheduleType == Medicine.intervalSchedule) {
      final anchor = _parseTime(reminders.first.reminderTime);
      final intervalHours = medicine.intervalHours;
      if (anchor == null || intervalHours == null || intervalHours <= 0) {
        return const <DateTime>[];
      }
      final times = <DateTime>[];
      final startMinutes = anchor.hour * 60 + anchor.minute;
      final step = intervalHours * 60;
      for (
        var minutes = startMinutes;
        minutes < Duration.minutesPerDay;
        minutes += step
      ) {
        times.add(
          DateTime(day.year, day.month, day.day, minutes ~/ 60, minutes % 60),
        );
      }
      return times;
    }

    final times = <DateTime>{};
    for (final reminder in reminders) {
      final time = _parseTime(reminder.reminderTime);
      if (time == null) continue;
      times.add(DateTime(day.year, day.month, day.day, time.hour, time.minute));
    }
    final sorted = times.toList()..sort();
    return sorted;
  }

  static _TimeOfDay? _parseTime(String raw) {
    final parts = raw.split(':');
    if (parts.length != 2) return null;
    final hour = int.tryParse(parts[0]);
    final minute = int.tryParse(parts[1]);
    if (hour == null || minute == null) return null;
    if (hour < 0 || hour > 23 || minute < 0 || minute > 59) return null;
    return _TimeOfDay(hour, minute);
  }

  static bool _matchesWeekday(Medicine medicine, DateTime day) {
    if (medicine.scheduleType != Medicine.fixedSchedule) return true;
    final raw = medicine.weekdays;
    if (raw == null || raw.trim().isEmpty) return true;
    final allowed = raw
        .split(',')
        .map((value) => int.tryParse(value.trim()))
        .whereType<int>()
        .toSet();
    if (allowed.isEmpty || allowed.length == 7) return true;
    return allowed.contains(day.weekday);
  }

  static bool _isAsNeeded(Medicine medicine) =>
      medicine.isAsNeeded || medicine.scheduleType == Medicine.asNeededSchedule;

  static DateTime _dateOnly(DateTime value) =>
      DateTime(value.year, value.month, value.day);

  /// Observed daily quantity for an as-needed medicine.
  ///
  /// Taken doses from the last [_asNeededHistoryDays] days are summed and
  /// divided by the observed period (at least one day), so the result is a
  /// simple consumption rate rather than a recommendation.
  Future<double?> _asNeededDailyQuantity(Medicine medicine) async {
    final id = medicine.id;
    if (id == null) return null;
    final db = await _databaseHelper.database;
    final now = DateTime.now();
    final cutoff = now.subtract(const Duration(days: _asNeededHistoryDays));
    final rows = await db.query(
      DatabaseTables.doseLogs,
      where: 'medicine_id = ? AND status = ? AND scheduled_at >= ?',
      whereArgs: [id, 'taken', cutoff.toIso8601String()],
      orderBy: 'scheduled_at',
    );

    var total = 0.0;
    DateTime? observedStart;
    for (final row in rows) {
      final quantity =
          (row['quantity_taken'] as num?)?.toDouble() ??
          medicine.doseQuantity ??
          0;
      if (quantity <= 0) continue;
      total += quantity;
      final scheduled = DateTime.tryParse(
        (row['scheduled_at'] as String?) ?? '',
      );
      if (scheduled != null &&
          (observedStart == null || scheduled.isBefore(observedStart))) {
        observedStart = scheduled;
      }
    }
    if (total <= 0) return null;

    final windowStart = observedStart == null
        ? cutoff
        : (observedStart.isAfter(cutoff) ? observedStart : cutoff);
    final observedDays = math.max(
      1.0,
      now.difference(windowStart).inMinutes / Duration.minutesPerDay,
    );
    return total / observedDays;
  }
}

class _TimeOfDay {
  const _TimeOfDay(this.hour, this.minute);

  final int hour;
  final int minute;
}
