import '../database/database_helper.dart';
import '../database/database_tables.dart';
import '../models/appointment_model.dart';
import '../utils/app_constants.dart';
import 'doctor_service.dart';
import 'notification_service.dart';
import 'profile_session.dart';

/// CRUD for appointments plus their local reminder notifications.
///
/// A reminder is scheduled only for `scheduled` appointments that are still in
/// the future. Saving, changing the status or deleting an appointment first
/// cancels the previous reminder so no stale alarm is left on the device.
class AppointmentService {
  AppointmentService({
    DatabaseHelper? databaseHelper,
    DoctorService? doctorService,
    NotificationService? notificationService,
  }) : _databaseHelper = databaseHelper ?? DatabaseHelper.instance,
       _doctorService = doctorService ?? DoctorService.instance,
       _notificationService =
           notificationService ?? NotificationService.instance;

  static final AppointmentService instance = AppointmentService();

  final DatabaseHelper _databaseHelper;
  final DoctorService _doctorService;
  final NotificationService _notificationService;

  /// Appointments for one profile, earliest first.
  Future<List<Appointment>> getAppointments({int? profileId}) async {
    final db = await _databaseHelper.database;
    final rows = await db.query(
      DatabaseTables.appointments,
      where: 'profile_id = ?',
      whereArgs: [profileId ?? ProfileSession.instance.activeId],
      orderBy: 'scheduled_at ASC, id ASC',
    );
    return rows.map(Appointment.fromMap).toList();
  }

  Future<Appointment?> getAppointmentById(int id) async {
    final db = await _databaseHelper.database;
    final rows = await db.query(
      DatabaseTables.appointments,
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    return rows.isEmpty ? null : Appointment.fromMap(rows.first);
  }

  /// Inserts a new appointment, or updates an existing one, and keeps its
  /// reminder in sync. Returns the appointment id and whether scheduling the
  /// reminder failed (the appointment is still saved in that case).
  Future<({int id, bool reminderFailed})> saveAppointment(
    Appointment appointment,
  ) async {
    final db = await _databaseHelper.database;
    final values = appointment.toMap()..remove('id');

    int id;
    if (appointment.id == null) {
      values['profile_id'] = appointment.profileId <= 0
          ? ProfileSession.instance.activeId
          : appointment.profileId;
      id = await db.insert(DatabaseTables.appointments, values);
    } else {
      final changed = await db.update(
        DatabaseTables.appointments,
        values,
        where: 'id = ? AND profile_id = ?',
        whereArgs: [appointment.id, appointment.profileId],
      );
      if (changed == 0) {
        throw StateError('This appointment no longer exists.');
      }
      id = appointment.id!;
    }

    var reminderFailed = false;
    try {
      await _syncReminder(appointment, id);
    } catch (_) {
      // The appointment is stored; reminders can be rebuilt on next launch.
      reminderFailed = true;
    }
    return (id: id, reminderFailed: reminderFailed);
  }

  /// Changes the status of one appointment and refreshes its reminder.
  Future<void> setStatus(int id, String status, {int? profileId}) async {
    final db = await _databaseHelper.database;
    final changed = await db.update(
      DatabaseTables.appointments,
      {'status': status},
      where: 'id = ? AND profile_id = ?',
      whereArgs: [id, profileId ?? ProfileSession.instance.activeId],
    );
    if (changed == 0) return;

    final appointment = await getAppointmentById(id);
    if (appointment == null) return;
    try {
      await _syncReminder(appointment, id);
    } catch (_) {
      // The status change is saved; a stale reminder is cancelled at startup.
    }
  }

  /// Cancels the reminder and removes one appointment.
  Future<void> deleteAppointment(int id, {int? profileId}) async {
    await _notificationService.cancelAppointmentReminder(id);
    final db = await _databaseHelper.database;
    await db.delete(
      DatabaseTables.appointments,
      where: 'id = ? AND profile_id = ?',
      whereArgs: [id, profileId ?? ProfileSession.instance.activeId],
    );
  }

  /// Rebuilds every appointment reminder (startup, timezone fix, profile
  /// deletion). Cancellations and past appointments are cleaned up too.
  Future<void> rescheduleAll() async {
    final db = await _databaseHelper.database;
    final rows = await db.query(DatabaseTables.appointments);
    for (final row in rows) {
      final appointment = Appointment.fromMap(row);
      final id = appointment.id;
      if (id == null) continue;
      try {
        await _syncReminder(appointment, id);
      } catch (_) {
        // One failed schedule must not block the rest of the rebuild.
        continue;
      }
    }
  }

  Future<void> _syncReminder(Appointment appointment, int id) async {
    await _notificationService.cancelAppointmentReminder(id);

    if (appointment.status != Appointment.scheduled) return;
    if (!appointment.scheduledAt.isAfter(DateTime.now())) return;

    final doctor = appointment.doctorId == null
        ? null
        : await _doctorService.getDoctorById(appointment.doctorId!);

    await _notificationService.scheduleAppointmentReminder(
      appointmentId: id,
      title: appointment.title,
      doctorName: doctor?.name,
      scheduledAt: appointment.scheduledAt,
      minutesBefore:
          appointment.reminderMinutesBefore ??
          AppConstants.defaultAppointmentReminderMinutes,
      profileId: appointment.profileId,
    );
  }
}
