import 'package:flutter/foundation.dart';
import 'package:sqflite/sqflite.dart';

import '../database/database_helper.dart';
import '../database/database_tables.dart';
import '../models/appointment_model.dart';
import '../models/doctor_model.dart';
import '../models/medicine_model.dart';
import '../models/reminder_model.dart';
import '../models/symptom_log_model.dart';
import '../models/user_model.dart';
import '../models/vitals_log_model.dart';
import '../services/appointment_service.dart';
import '../services/doctor_service.dart';
import '../services/medicine_service.dart';
import '../services/notification_service.dart';
import '../services/profile_service.dart';
import '../services/profile_session.dart';
import '../services/refill_service.dart';
import '../services/symptom_service.dart';
import '../services/vitals_service.dart';

/// Debug-only demo data for manual testing. Never used by release flow.
class DemoDataSeeder {
  DemoDataSeeder({
    DatabaseHelper? databaseHelper,
    ProfileService? profileService,
    MedicineService? medicineService,
    VitalsService? vitalsService,
    SymptomService? symptomService,
    DoctorService? doctorService,
    AppointmentService? appointmentService,
    NotificationService? notificationService,
    RefillService? refillService,
  })  : _dbHelper = databaseHelper ?? DatabaseHelper.instance,
        _profileService = profileService ?? ProfileService.instance,
        _medicineService = medicineService ?? MedicineService(),
        _vitalsService = vitalsService ?? VitalsService.instance,
        _symptomService = symptomService ?? SymptomService.instance,
        _doctorService = doctorService ?? DoctorService.instance,
        _appointmentService = appointmentService ?? AppointmentService.instance,
        _notificationService = notificationService ?? NotificationService.instance,
        _refillService = refillService ?? RefillService.instance;

  final DatabaseHelper _dbHelper;
  final ProfileService _profileService;
  final MedicineService _medicineService;
  final VitalsService _vitalsService;
  final SymptomService _symptomService;
  final DoctorService _doctorService;
  final AppointmentService _appointmentService;
  final NotificationService _notificationService;
  final RefillService _refillService;

  static const _ahmedName = 'Ahmed';
  static const _fatherName = 'Abdullah Khan';
  static const _emptyName = 'Empty Test';
  static const _demoNames = {_ahmedName, _fatherName, _emptyName};

  bool get _enabled => kDebugMode;

  Future<void> load() async {
    _assertDebug();
    // Idempotent: remove previously seeded demo profiles only.
    await _deleteDemoProfilesIfPresent();

    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);

    final ahmedId = await _profileService.saveProfile(UserProfile(
      name: _ahmedName,
      relation: 'Self',
      age: 22,
      bloodGroup: 'A+',
      createdAt: now,
    ));
    final fatherId = await _profileService.saveProfile(UserProfile(
      name: _fatherName,
      relation: 'Father',
      age: 58,
      bloodGroup: 'B+',
      createdAt: now,
    ));
    final emptyId = await _profileService.saveProfile(UserProfile(
      name: _emptyName,
      createdAt: now,
    ));
    assert(emptyId > 0);

    await ProfileSession.instance.switchTo(ahmedId);

    final ahmed = await _seedAhmedMedicines(ahmedId, today);
    final father = await _seedFatherMedicines(fatherId, today);

    await _seedDoseHistory(
      ahmedId: ahmedId,
      fatherId: fatherId,
      ahmed: ahmed,
      father: father,
      today: today,
    );
    await _seedVitals(ahmedId: ahmedId, fatherId: fatherId, today: today);
    await _seedSymptomsDoctorsAppointments(
      fatherId: fatherId,
      fatherMeds: father,
      today: today,
      now: now,
    );

    await _rescheduleNotifications();
    await ProfileSession.instance.load();
  }

  Future<void> clear() async {
    _assertDebug();
    final removed = await _deleteDemoProfilesIfPresent();
    if (!removed) {
      throw StateError('No demo profiles found.');
    }
    await _rescheduleNotifications();
    await ProfileSession.instance.load();
  }

  void _assertDebug() {
    if (!_enabled) {
      throw StateError('Demo data is only available in debug builds.');
    }
  }

  bool _isDemoName(String name) => _demoNames.contains(name.trim());

  /// Removes only demo profiles (and their cascaded data). Returns true if any
  /// were found. Never touches real profiles.
  Future<bool> _deleteDemoProfilesIfPresent() async {
    final profiles = await _profileService.getProfiles();
    final demoProfiles = profiles.where((p) => _isDemoName(p.name)).toList();
    if (demoProfiles.isEmpty) return false;

    final nonDemo = profiles.where((p) => !_isDemoName(p.name)).toList();
    int? keepActiveId;
    if (nonDemo.isEmpty) {
      // Keep at least one profile (DB/service invariant).
      keepActiveId = await _profileService.saveProfile(UserProfile(
        name: 'My Profile',
        createdAt: DateTime.now(),
      ));
      await _profileService.setActiveProfileId(keepActiveId);
      await ProfileSession.instance.switchTo(keepActiveId);
    } else {
      final activeIsDemo =
          demoProfiles.any((p) => p.id == ProfileSession.instance.activeId);
      if (activeIsDemo) {
        keepActiveId = nonDemo.first.id!;
        await _profileService.setActiveProfileId(keepActiveId);
        await ProfileSession.instance.switchTo(keepActiveId);
      } else {
        keepActiveId = ProfileSession.instance.activeId;
      }
    }

    for (final p in demoProfiles) {
      final id = p.id;
      if (id == null || id == keepActiveId) continue;
      final current = await _profileService.getProfiles();
      if (current.length <= 1) break;
      await _profileService.deleteProfile(id);
    }

    // Defensive: remove any remaining demo profile except the active one.
    final remaining = await _profileService.getProfiles();
    if (remaining.length > 1) {
      for (final p in remaining.where((p) => _isDemoName(p.name)).toList()) {
        final id = p.id;
        if (id == null || id == ProfileSession.instance.activeId) continue;
        final nowProfiles = await _profileService.getProfiles();
        if (nowProfiles.length <= 1) break;
        await _profileService.deleteProfile(id);
      }
    }

    // If we created a placeholder and a real profile exists, prefer keeping the real one.
    final after = await _profileService.getProfiles();
    final placeholder =
        after.where((p) => p.name == 'My Profile' && !_isDemoName(p.name)).toList();
    final realNonPlaceholder =
        after.where((p) => !_isDemoName(p.name) && p.name != 'My Profile').toList();
    if (placeholder.length == 1 && realNonPlaceholder.isNotEmpty) {
      final phId = placeholder.first.id;
      if (phId != null && phId != ProfileSession.instance.activeId && after.length > 1) {
        await _profileService.deleteProfile(phId);
      }
    }

    // Make sure active profile is valid.
    final finalProfiles = await _profileService.getProfiles();
    final active = ProfileSession.instance.activeId;
    if (finalProfiles.isNotEmpty && !finalProfiles.any((p) => p.id == active)) {
      await _profileService.setActiveProfileId(finalProfiles.first.id!);
    }
    return true;
  }

  Future<void> _rescheduleNotifications() async {
    if (defaultTargetPlatform != TargetPlatform.android) return;
    await _notificationService.cancelAllReminders();
    await _notificationService.rescheduleAllReminders();
    await _refillService.rescheduleAll();
    await _appointmentService.rescheduleAll();
  }

  Future<_AhmedMeds> _seedAhmedMedicines(int profileId, DateTime today) async {
    final vitaminD3Id = await _medicineService.saveMedicineWithReminders(
      Medicine(
        profileId: profileId,
        name: 'Vitamin D3 1000 IU',
        type: 'Tablet',
        stockQuantity: 30,
        stockUnit: 'tablets',
        doseQuantity: 1,
        lowStockThreshold: 5,
        scheduleType: Medicine.fixedSchedule,
        createdAt: today,
      ),
      [const Reminder(medicineId: 0, reminderTime: '09:00')],
    );

    final amoxicillinId = await _medicineService.saveMedicineWithReminders(
      Medicine(
        profileId: profileId,
        name: 'Amoxicillin 500 mg',
        type: 'Tablet',
        startDate: today.subtract(const Duration(days: 1)),
        endDate: today.add(const Duration(days: 7)),
        stockQuantity: 21,
        stockUnit: 'tablets',
        doseQuantity: 1,
        lowStockThreshold: 5,
        scheduleType: Medicine.intervalSchedule,
        intervalHours: 8,
        createdAt: today,
      ),
      [const Reminder(medicineId: 0, reminderTime: '08:00')],
    );

    final panadolId = await _medicineService.saveMedicineWithReminders(
      Medicine(
        profileId: profileId,
        name: 'Panadol 500 mg',
        type: 'Tablet',
        stockQuantity: 20,
        stockUnit: 'tablets',
        doseQuantity: 1,
        lowStockThreshold: 4,
        scheduleType: Medicine.asNeededSchedule,
        isAsNeeded: true,
        createdAt: today,
      ),
      const [],
    );

    final allopurinolId = await _medicineService.saveMedicineWithReminders(
      Medicine(
        profileId: profileId,
        name: 'Allopurinol 100 mg',
        type: 'Tablet',
        stockQuantity: 3,
        stockUnit: 'tablets',
        doseQuantity: 1,
        lowStockThreshold: 5, // intentionally low stock
        scheduleType: Medicine.fixedSchedule,
        createdAt: today,
      ),
      [const Reminder(medicineId: 0, reminderTime: '10:00')],
    );

    return _AhmedMeds(
      vitaminD3Id: vitaminD3Id,
      amoxicillinId: amoxicillinId,
      panadolId: panadolId,
      allopurinolId: allopurinolId,
    );
  }

  Future<_FatherMeds> _seedFatherMedicines(int profileId, DateTime today) async {
    final warfarinId = await _medicineService.saveMedicineWithReminders(
      Medicine(
        profileId: profileId,
        name: 'Warfarin 5 mg',
        type: 'Tablet',
        stockQuantity: 60,
        stockUnit: 'tablets',
        doseQuantity: 1,
        lowStockThreshold: 10,
        scheduleType: Medicine.fixedSchedule,
        createdAt: today,
      ),
      [const Reminder(medicineId: 0, reminderTime: '20:00')],
    );

    final aspirinId = await _medicineService.saveMedicineWithReminders(
      Medicine(
        profileId: profileId,
        name: 'Aspirin 75 mg',
        type: 'Tablet',
        stockQuantity: 0,
        stockUnit: 'tablets',
        doseQuantity: 1,
        lowStockThreshold: 5,
        scheduleType: Medicine.fixedSchedule,
        createdAt: today,
      ),
      [const Reminder(medicineId: 0, reminderTime: '09:00')],
    );

    final lisinoprilId = await _medicineService.saveMedicineWithReminders(
      Medicine(
        profileId: profileId,
        name: 'Lisinopril 10 mg',
        type: 'Tablet',
        stockQuantity: 40,
        stockUnit: 'tablets',
        doseQuantity: 1,
        lowStockThreshold: 7,
        scheduleType: Medicine.fixedSchedule,
        createdAt: today,
      ),
      [const Reminder(medicineId: 0, reminderTime: '08:00')],
    );

    final ibuprofenId = await _medicineService.saveMedicineWithReminders(
      Medicine(
        profileId: profileId,
        name: 'Ibuprofen 400 mg (Brufen)',
        type: 'Tablet',
        stockQuantity: 10,
        stockUnit: 'tablets',
        doseQuantity: 1,
        lowStockThreshold: 3,
        scheduleType: Medicine.asNeededSchedule,
        isAsNeeded: true,
        createdAt: today,
      ),
      const [],
    );

    final metforminId = await _medicineService.saveMedicineWithReminders(
      Medicine(
        profileId: profileId,
        name: 'Metformin 500 mg',
        type: 'Tablet',
        stockQuantity: 100,
        stockUnit: 'tablets',
        doseQuantity: 1,
        lowStockThreshold: 10,
        scheduleType: Medicine.fixedSchedule,
        createdAt: today,
      ),
      [
        const Reminder(medicineId: 0, reminderTime: '08:00'),
        const Reminder(medicineId: 0, reminderTime: '20:00'),
      ],
    );

    final calciumId = await _medicineService.saveMedicineWithReminders(
      Medicine(
        profileId: profileId,
        name: 'Calcium 500 mg',
        type: 'Tablet',
        // No stock tracked.
        scheduleType: Medicine.fixedSchedule,
        weekdays: '1,3,5', // Mon, Wed, Fri
        createdAt: today,
      ),
      [const Reminder(medicineId: 0, reminderTime: '13:00')],
    );

    // Deactivated, no reminders.
    final warfarinOldId = await _medicineService.saveMedicineWithReminders(
      Medicine(
        profileId: profileId,
        name: 'Warfarin 2 mg (old course)',
        type: 'Tablet',
        stockQuantity: 0,
        stockUnit: 'tablets',
        doseQuantity: 1,
        lowStockThreshold: 0,
        scheduleType: Medicine.fixedSchedule,
        isActive: false,
        createdAt: today.subtract(const Duration(days: 120)),
      ),
      const [],
    );

    return _FatherMeds(
      warfarinId: warfarinId,
      aspirinId: aspirinId,
      lisinoprilId: lisinoprilId,
      ibuprofenId: ibuprofenId,
      metforminId: metforminId,
      calciumId: calciumId,
      warfarinOldId: warfarinOldId,
    );
  }
  Future<void> _seedDoseHistory({
    required int ahmedId,
    required int fatherId,
    required _AhmedMeds ahmed,
    required _FatherMeds father,
    required DateTime today,
  }) async {
    final db = await _dbHelper.database;
    final batch = db.batch();

    void addDose({
      required int profileId,
      required int medicineId,
      required DateTime scheduledAt,
      required String status,
      DateTime? actionAt,
      double? quantityTaken,
    }) {
      batch.insert(
        DatabaseTables.doseLogs,
        {
          'profile_id': profileId,
          'medicine_id': medicineId,
          'scheduled_at': scheduledAt.toIso8601String(),
          'action_at': actionAt?.toIso8601String(),
          'status': status,
          'quantity_taken': quantityTaken,
        },
        conflictAlgorithm: ConflictAlgorithm.ignore,
      );
    }

    // Ahmed: ~95% Taken, perfect 10-day streak ending today, 1-2 missed earlier.
    // Scheduled meds: Vitamin D3 daily 09:00, Allopurinol daily 10:00,
    // Amoxicillin every 8h anchor 08:00 (08:00,16:00,00:00) but only within
    // start=today-1 .. end=today+7. Panadol is as-needed (no scheduled doses).
    final ahmedFixed = <_DoseSlot>[
      _DoseSlot(ahmed.vitaminD3Id, 9, 0),
      _DoseSlot(ahmed.allopurinolId, 10, 0),
    ];
    final amoxSlots = const <_DoseSlotTime>[
      _DoseSlotTime(8, 0),
      _DoseSlotTime(16, 0),
      _DoseSlotTime(0, 0),
    ];

    int ahmedMissed = 0;
    for (int dayOffset = 34; dayOffset >= 0; dayOffset--) {
      final day = today.subtract(Duration(days: dayOffset));
      final inLast10 = dayOffset <= 9; // includes today -> perfect streak

      // Fixed daily meds
      for (int i = 0; i < ahmedFixed.length; i++) {
        final slot = ahmedFixed[i];
        final scheduledAt = DateTime(day.year, day.month, day.day, slot.hour, slot.minute);
        var status = 'taken';
        DateTime? actionAt = scheduledAt.add(const Duration(minutes: 5));
        double? qty = 1.0;

        // 2 missed doses earlier (not in last 10 days), deterministic.
        if (!inLast10 && ahmedMissed < 2) {
          final isMiss = (dayOffset == 20 && i == 0) || (dayOffset == 28 && i == 1);
          if (isMiss) {
            status = 'missed';
            actionAt = scheduledAt.add(const Duration(hours: 2));
            qty = null;
            ahmedMissed++;
          }
        }
        addDose(
          profileId: ahmedId,
          medicineId: slot.medicineId,
          scheduledAt: scheduledAt,
          status: status,
          actionAt: actionAt,
          quantityTaken: qty,
        );
      }

      // Amoxicillin: only on days within its course (today-1 .. today+7) and not future.
      final amoxStart = DateTime(today.year, today.month, today.day).subtract(const Duration(days: 1));
      final amoxEnd = DateTime(today.year, today.month, today.day).add(const Duration(days: 7));
      if (!day.isBefore(amoxStart) && !day.isAfter(amoxEnd) && !day.isAfter(today)) {
        for (final t in amoxSlots) {
          final scheduledAt = DateTime(day.year, day.month, day.day, t.hour, t.minute);
          // Keep Ahmed's streak perfect in last 10 days; amoxicillin only exists in that window anyway.
          addDose(
            profileId: ahmedId,
            medicineId: ahmed.amoxicillinId,
            scheduledAt: scheduledAt,
            status: 'taken',
            actionAt: scheduledAt.add(const Duration(minutes: 10)),
            quantityTaken: 1.0,
          );
        }
      }
    }

    // Father: mix of Taken/Missed/Skipped/Taken late, broken streak ~12 days ago.
    // Warfarin 20:00 daily, Aspirin 09:00 daily, Lisinopril 08:00 daily,
    // Metformin 08:00 & 20:00 daily, Calcium Mon/Wed/Fri 13:00 only.
    // Ibuprofen as-needed (no scheduled). Warfarin 2mg old course deactivated (no doses).
    final fatherDaily = <_DoseSlot>[
      _DoseSlot(father.warfarinId, 20, 0),
      _DoseSlot(father.aspirinId, 9, 0),
      _DoseSlot(father.lisinoprilId, 8, 0),
      _DoseSlot(father.metforminId, 8, 0),
      _DoseSlot(father.metforminId, 20, 0),
    ];

    for (int dayOffset = 34; dayOffset >= 0; dayOffset--) {
      final day = today.subtract(Duration(days: dayOffset));
      final weekday = day.weekday; // Mon=1..Sun=7

      for (int i = 0; i < fatherDaily.length; i++) {
        final slot = fatherDaily[i];
        final scheduledAt = DateTime(day.year, day.month, day.day, slot.hour, slot.minute);
        final outcome = _fatherOutcome(dayOffset: dayOffset, index: i, seed: 0);
        addDose(
          profileId: fatherId,
          medicineId: slot.medicineId,
          scheduledAt: scheduledAt,
          status: outcome.status,
          actionAt: outcome.actionAtFor(scheduledAt),
          quantityTaken: outcome.quantityTaken,
        );
      }

      // Calcium: Mon/Wed/Fri only.
      if (weekday == DateTime.monday || weekday == DateTime.wednesday || weekday == DateTime.friday) {
        final scheduledAt = DateTime(day.year, day.month, day.day, 13, 0);
        final outcome = _fatherOutcome(dayOffset: dayOffset, index: 99, seed: 7);
        addDose(
          profileId: fatherId,
          medicineId: father.calciumId,
          scheduledAt: scheduledAt,
          status: outcome.status,
          actionAt: outcome.actionAtFor(scheduledAt),
          quantityTaken: outcome.quantityTaken,
        );
      }
    }

    await batch.commit(noResult: true);
  }

  // Deterministic mixed outcome for father.
  // Current streak: 11 days (dayOffset 0..10) ending today.
  // Broken streak about 12 days ago (dayOffset 12) so current < best.
  // Best streak: 15 days (dayOffset 13..27) earlier.
  _DoseOutcome _fatherOutcome({required int dayOffset, required int index, required int seed}) {
    // Current streak: last 11 days including today all taken.
    if (dayOffset <= 10) {
      return const _DoseOutcome.taken();
    }
    // Break around 12 days ago.
    if (dayOffset == 11 || dayOffset == 12) {
      if (index % 2 == 0) return const _DoseOutcome.missed();
      return const _DoseOutcome.takenLate();
    }
    // Best (longer) streak earlier than the break.
    if (dayOffset >= 13 && dayOffset <= 27) {
      return const _DoseOutcome.taken();
    }
    // Older history: mixed taken/missed/skipped/taken-late.
    final key = (dayOffset * 13 + index * 7 + seed) % 20;
    if (key < 11) return const _DoseOutcome.taken();
    if (key < 14) return const _DoseOutcome.missed();
    if (key < 16) return const _DoseOutcome.skipped();
    if (key < 18) return const _DoseOutcome.takenLate();
    return const _DoseOutcome.taken();
  }
  Future<void> _seedVitals({
    required int ahmedId,
    required int fatherId,
    required DateTime today,
  }) async {
    // 8-10 readings per type, spread over last 90 days, per profile (none for Empty Test).
    // Include the specific required readings.
    final ahmedReadings = <VitalsLog>[
      // Blood pressure (systolic/diastolic)
      _bp(ahmedId, today, 85, 120, 80),
      _bp(ahmedId, today, 70, 118, 78),
      _bp(ahmedId, today, 55, 122, 82),
      _bp(ahmedId, today, 40, 125, 79),
      _bp(ahmedId, today, 25, 130, 85),
      _bp(ahmedId, today, 15, 128, 84),
      _bp(ahmedId, today, 7, 119, 77),
      _bp(ahmedId, today, 2, 121, 80),

      // Blood sugar (mg/dL)
      _v(ahmedId, today, 88, 7, 30, 'blood_glucose', 92, null, 'mg/dL', null),
      _v(ahmedId, today, 72, 7, 30, 'blood_glucose', 98, null, 'mg/dL', null),
      _v(ahmedId, today, 56, 7, 30, 'blood_glucose', 100, null, 'mg/dL', null),
      _v(ahmedId, today, 42, 7, 30, 'blood_glucose', 105, null, 'mg/dL', null),
      _v(ahmedId, today, 28, 7, 30, 'blood_glucose', 110, null, 'mg/dL', null),
      _v(ahmedId, today, 18, 7, 30, 'blood_glucose', 96, null, 'mg/dL', null),
      _v(ahmedId, today, 10, 7, 30, 'blood_glucose', 102, null, 'mg/dL', null),
      _v(ahmedId, today, 3, 7, 30, 'blood_glucose', 94, null, 'mg/dL', null),

      // Heart rate (bpm)
      _v(ahmedId, today, 84, 9, 0, 'heart_rate', 68, null, 'bpm', null),
      _v(ahmedId, today, 68, 9, 0, 'heart_rate', 74, null, 'bpm', null),
      _v(ahmedId, today, 52, 9, 0, 'heart_rate', 70, null, 'bpm', null),
      _v(ahmedId, today, 38, 9, 0, 'heart_rate', 76, null, 'bpm', null),
      _v(ahmedId, today, 26, 9, 0, 'heart_rate', 80, null, 'bpm', null),
      _v(ahmedId, today, 16, 9, 0, 'heart_rate', 72, null, 'bpm', null),
      _v(ahmedId, today, 8, 9, 0, 'heart_rate', 78, null, 'bpm', null),
      _v(ahmedId, today, 1, 9, 0, 'heart_rate', 73, null, 'bpm', null),

      // Temperature (°C)
      _v(ahmedId, today, 82, 18, 0, 'temperature', 36.6, null, '°C', null),
      _v(ahmedId, today, 66, 18, 0, 'temperature', 36.7, null, '°C', null),
      _v(ahmedId, today, 50, 18, 0, 'temperature', 36.8, null, '°C', null),
      _v(ahmedId, today, 36, 18, 0, 'temperature', 36.5, null, '°C', null),
      _v(ahmedId, today, 24, 18, 0, 'temperature', 36.9, null, '°C', null),
      _v(ahmedId, today, 14, 18, 0, 'temperature', 36.7, null, '°C', null),
      _v(ahmedId, today, 6, 18, 0, 'temperature', 36.8, null, '°C', null),
      _v(ahmedId, today, 2, 18, 0, 'temperature', 36.6, null, '°C', null),

      // Weight (kg) - specific required values + normal fill
      _v(ahmedId, today, 80, 7, 0, 'weight', 70.0, null, 'kg', null),
      _v(ahmedId, today, 60, 7, 0, 'weight', 70.5, null, 'kg', null),
      _v(ahmedId, today, 45, 7, 0, 'weight', 71.2, null, 'kg', null),
      _v(ahmedId, today, 30, 7, 0, 'weight', 71.0, null, 'kg', null),
      _v(ahmedId, today, 20, 7, 0, 'weight', 70.8, null, 'kg', null),
      _v(ahmedId, today, 12, 7, 0, 'weight', 71.1, null, 'kg', null),
      _v(ahmedId, today, 5, 7, 0, 'weight', 70.9, null, 'kg', null),
      _v(ahmedId, today, 1, 7, 0, 'weight', 71.0, null, 'kg', null),
    ];

    final fatherReadings = <VitalsLog>[
      // Blood pressure - includes all required specific readings
      _bp(fatherId, today, 90, 120, 80),
      _bp(fatherId, today, 75, 140, 90),
      _bp(fatherId, today, 60, 90, 60),
      _bp(fatherId, today, 45, 141, 91),
      _bp(fatherId, today, 30, 89, 59),
      _bp(fatherId, today, 20, 180, 110),
      _bp(fatherId, today, 10, 135, 85),
      _bp(fatherId, today, 5, 128, 82),
      _bp(fatherId, today, 1, 132, 84),

      // Blood sugar - includes all required specific readings
      _v(fatherId, today, 89, 7, 30, 'blood_glucose', 70, null, 'mg/dL', 'Fasting'),
      _v(fatherId, today, 74, 7, 30, 'blood_glucose', 95, null, 'mg/dL', null),
      _v(fatherId, today, 58, 7, 30, 'blood_glucose', 140, null, 'mg/dL', null),
      _v(fatherId, today, 44, 7, 30, 'blood_glucose', 69, null, 'mg/dL', null),
      _v(fatherId, today, 32, 7, 30, 'blood_glucose', 141, null, 'mg/dL', null),
      _v(fatherId, today, 18, 7, 30, 'blood_glucose', 250, null, 'mg/dL', 'High reading'),
      _v(fatherId, today, 9, 7, 30, 'blood_glucose', 110, null, 'mg/dL', null),
      _v(fatherId, today, 3, 7, 30, 'blood_glucose', 100, null, 'mg/dL', null),

      // Heart rate - includes all required specific readings
      _v(fatherId, today, 87, 8, 0, 'heart_rate', 60, null, 'bpm', null),
      _v(fatherId, today, 70, 8, 0, 'heart_rate', 72, null, 'bpm', null),
      _v(fatherId, today, 55, 8, 0, 'heart_rate', 100, null, 'bpm', null),
      _v(fatherId, today, 40, 8, 0, 'heart_rate', 59, null, 'bpm', null),
      _v(fatherId, today, 28, 8, 0, 'heart_rate', 101, null, 'bpm', null),
      _v(fatherId, today, 16, 8, 0, 'heart_rate', 130, null, 'bpm', 'After walk'),
      _v(fatherId, today, 8, 8, 0, 'heart_rate', 78, null, 'bpm', null),
      _v(fatherId, today, 2, 8, 0, 'heart_rate', 76, null, 'bpm', null),

      // Temperature - includes all required specific readings
      _v(fatherId, today, 86, 18, 0, 'temperature', 36.1, null, '°C', null),
      _v(fatherId, today, 64, 18, 0, 'temperature', 37.2, null, '°C', null),
      _v(fatherId, today, 48, 18, 0, 'temperature', 36.0, null, '°C', null),
      _v(fatherId, today, 34, 18, 0, 'temperature', 37.3, null, '°C', null),
      _v(fatherId, today, 22, 18, 0, 'temperature', 39.5, null, '°C', 'Fever'),
      _v(fatherId, today, 12, 18, 0, 'temperature', 36.8, null, '°C', null),
      _v(fatherId, today, 6, 18, 0, 'temperature', 36.7, null, '°C', null),
      _v(fatherId, today, 1, 18, 0, 'temperature', 36.6, null, '°C', null),

      // Weight - includes required values plus normal fill
      _v(fatherId, today, 83, 7, 0, 'weight', 70.0, null, 'kg', null),
      _v(fatherId, today, 62, 7, 0, 'weight', 70.5, null, 'kg', null),
      _v(fatherId, today, 46, 7, 0, 'weight', 71.2, null, 'kg', null),
      _v(fatherId, today, 33, 7, 0, 'weight', 71.8, null, 'kg', null),
      _v(fatherId, today, 21, 7, 0, 'weight', 72.0, null, 'kg', null),
      _v(fatherId, today, 11, 7, 0, 'weight', 71.6, null, 'kg', null),
      _v(fatherId, today, 4, 7, 0, 'weight', 71.9, null, 'kg', null),
      _v(fatherId, today, 1, 7, 0, 'weight', 72.1, null, 'kg', null),
    ];

    for (final log in [...ahmedReadings, ...fatherReadings]) {
      await _vitalsService.saveLog(log);
    }
  }

  VitalsLog _bp(int profileId, DateTime today, int daysAgo, double sys, double dia) {
    final recordedAt =
        DateTime(today.year, today.month, today.day, 8, 0).subtract(Duration(days: daysAgo));
    return VitalsLog(
      profileId: profileId,
      recordedAt: recordedAt,
      vitalType: 'blood_pressure',
      value: sys,
      secondaryValue: dia,
      unit: 'mmHg',
      createdAt: recordedAt,
    );
  }

  VitalsLog _v(
    int profileId,
    DateTime today,
    int daysAgo,
    int hour,
    int minute,
    String type,
    double value,
    double? secondary,
    String unit,
    String? note,
  ) {
    final recordedAt = DateTime(today.year, today.month, today.day, hour, minute)
        .subtract(Duration(days: daysAgo));
    return VitalsLog(
      profileId: profileId,
      recordedAt: recordedAt,
      vitalType: type,
      value: value,
      secondaryValue: secondary,
      unit: unit,
      note: note,
      createdAt: recordedAt,
    );
  }
  Future<void> _seedSymptomsDoctorsAppointments({
    required int fatherId,
    required _FatherMeds fatherMeds,
    required DateTime today,
    required DateTime now,
  }) async {
    // Symptoms (Abdullah Khan)
    await _symptomService.saveLog(SymptomLog(
      profileId: fatherId,
      medicineId: fatherMeds.metforminId,
      symptom: 'Nausea',
      severity: 3,
      recordedAt: today.subtract(const Duration(days: 5, hours: -9)),
      note:
          'Felt nauseous after breakfast and the morning dose. The feeling lasted for about an hour and made it hard to eat. Drank water and rested; symptoms eased before lunch. Will mention at next visit if it keeps happening. ',
      createdAt: now,
    ));
    await _symptomService.saveLog(SymptomLog(
      profileId: fatherId,
      medicineId: fatherMeds.lisinoprilId,
      symptom: 'Dizziness',
      severity: 5,
      recordedAt: today.subtract(const Duration(days: 2, hours: -8)),
      note: null, // no note
      createdAt: now,
    ));
    await _symptomService.saveLog(SymptomLog(
      profileId: fatherId,
      symptom: 'Headache',
      severity: 1,
      recordedAt: today.subtract(const Duration(days: 10, hours: -14)),
      note: null,
      createdAt: now,
    ));
    // Extra symptom to satisfy "one symptom with a very long note and one with no note"
    // (Nausea above has long note; Dizziness/Headache have no note.)
    await _symptomService.saveLog(SymptomLog(
      profileId: fatherId,
      symptom: 'Fatigue',
      severity: 2,
      recordedAt: today.subtract(const Duration(days: 15, hours: -11)),
      note: 'Mild tiredness in the afternoon.',
      createdAt: now,
    ));

    // Doctors
    final drSaraId = await _doctorService.saveDoctor(Doctor(
      profileId: fatherId,
      name: 'Dr. Sara Malik',
      specialty: 'Cardiologist',
      phone: '+92 300 5550101',
      createdAt: now,
    ));
    final drBilalId = await _doctorService.saveDoctor(Doctor(
      profileId: fatherId,
      name: 'Dr. Bilal Ahmed',
      specialty: 'General Physician',
      phone: '+92 321 5550202',
      note: 'Prefers morning appointments.',
      createdAt: now,
    ));
    await _doctorService.saveDoctor(Doctor(
      profileId: fatherId,
      name: 'Dr. Test Doctor',
      createdAt: now,
    ));

    // Appointments (Abdullah Khan)
    await _appointmentService.saveAppointment(Appointment(
      profileId: fatherId,
      doctorId: drSaraId,
      title: 'Cardiology checkup',
      scheduledAt: now.add(const Duration(minutes: 10)),
      status: Appointment.scheduled,
      reminderMinutesBefore: 5,
      createdAt: now,
    ));
    await _appointmentService.saveAppointment(Appointment(
      profileId: fatherId,
      doctorId: drBilalId,
      title: 'General follow-up',
      scheduledAt: DateTime(today.year, today.month, today.day, 10, 0).add(const Duration(days: 1)),
      status: Appointment.scheduled,
      reminderMinutesBefore: 60,
      createdAt: now,
    ));
    await _appointmentService.saveAppointment(Appointment(
      profileId: fatherId,
      doctorId: drSaraId,
      title: 'BP review',
      scheduledAt: DateTime(today.year, today.month, today.day, 11, 0).add(const Duration(days: 7)),
      status: Appointment.scheduled,
      reminderMinutesBefore: 60,
      createdAt: now,
    ));
    await _appointmentService.saveAppointment(Appointment(
      profileId: fatherId,
      doctorId: drSaraId,
      title: 'Completed visit',
      scheduledAt: DateTime(today.year, today.month, today.day, 15, 0).subtract(const Duration(days: 1)),
      status: Appointment.completed,
      reminderMinutesBefore: 60,
      createdAt: now,
    ));
    await _appointmentService.saveAppointment(Appointment(
      profileId: fatherId,
      doctorId: drBilalId,
      title: 'Cancelled visit',
      scheduledAt: DateTime(today.year, today.month, today.day, 12, 0).subtract(const Duration(days: 7)),
      status: Appointment.cancelled,
      reminderMinutesBefore: 60,
      createdAt: now,
    ));
    await _appointmentService.saveAppointment(Appointment(
      profileId: fatherId,
      doctorId: null,
      title: 'Lab results pickup',
      scheduledAt: DateTime(today.year, today.month, today.day, 9, 30).add(const Duration(days: 3)),
      status: Appointment.scheduled,
      reminderMinutesBefore: 30,
      createdAt: now,
    ));
  }
}

class _AhmedMeds {
  const _AhmedMeds({
    required this.vitaminD3Id,
    required this.amoxicillinId,
    required this.panadolId,
    required this.allopurinolId,
  });
  final int vitaminD3Id;
  final int amoxicillinId;
  final int panadolId;
  final int allopurinolId;
}

class _FatherMeds {
  const _FatherMeds({
    required this.warfarinId,
    required this.aspirinId,
    required this.lisinoprilId,
    required this.ibuprofenId,
    required this.metforminId,
    required this.calciumId,
    required this.warfarinOldId,
  });
  final int warfarinId;
  final int aspirinId;
  final int lisinoprilId;
  final int ibuprofenId;
  final int metforminId;
  final int calciumId;
  final int warfarinOldId;
}

class _DoseSlot {
  const _DoseSlot(this.medicineId, this.hour, this.minute);
  final int medicineId;
  final int hour;
  final int minute;
}

class _DoseSlotTime {
  const _DoseSlotTime(this.hour, this.minute);
  final int hour;
  final int minute;
}

class _DoseOutcome {
  const _DoseOutcome.taken() : status = 'taken', lateMinutes = null;
  const _DoseOutcome.missed() : status = 'missed', lateMinutes = null;
  const _DoseOutcome.skipped() : status = 'skipped', lateMinutes = null;
  const _DoseOutcome.takenLate() : status = 'taken', lateMinutes = 95;

  final String status;
  final int? lateMinutes;

  double? get quantityTaken => (status == 'taken') ? 1.0 : null;

  DateTime? actionAtFor(DateTime scheduledAt) {
    switch (status) {
      case 'taken':
        return scheduledAt.add(Duration(minutes: lateMinutes ?? 10));
      case 'missed':
        return scheduledAt.add(const Duration(hours: 2));
      case 'skipped':
        return scheduledAt.add(const Duration(minutes: 30));
      default:
        return null;
    }
  }
}
