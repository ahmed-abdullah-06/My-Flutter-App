import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_all.dart' as tz;
import 'package:timezone/timezone.dart' as tz;

import '../models/medicine_model.dart';
import '../models/reminder_model.dart';
import '../utils/app_constants.dart';
import 'medicine_service.dart';
import 'reminder_service.dart';

/// Owns local notification setup, permissions and daily reminder scheduling.
class NotificationService {
  NotificationService._();

  static final NotificationService instance = NotificationService._();
  static const _channelId = 'medicine_reminders';
  static const _testNotificationId = 900000;

  final _plugin = FlutterLocalNotificationsPlugin();
  final _medicineService = MedicineService();
  final _reminderService = ReminderService();

  Future<void>? _initializing;
  bool _exactAlarmGranted = false;

  /// Initializes the plugin and, importantly, sets the device timezone.
  ///
  /// The `timezone` package defaults to UTC when no local location is set,
  /// which would make every daily reminder fire at the wrong wall-clock time.
  Future<void> initialize() => _initializing ??= _initialize();

  Future<void> _initialize() async {
    tz.initializeTimeZones();
    await _setDeviceTimeZone();

    const settings = InitializationSettings(
      android: AndroidInitializationSettings('ic_notification'),
    );
    await _plugin.initialize(
      settings: settings,
      onDidReceiveNotificationResponse: _handleNotificationResponse,
    );
  }

  Future<void> _setDeviceTimeZone() async {
    try {
      final zone = await FlutterTimezone.getLocalTimezone();
      tz.setLocalLocation(tz.getLocation(zone.identifier));
    } catch (_) {
      // Some devices/IANA names are not in the bundled database.
      try {
        tz.setLocalLocation(tz.getLocation(AppConstants.fallbackTimeZone));
      } catch (_) {
        tz.setLocalLocation(tz.getLocation('UTC'));
      }
    }
  }

  AndroidFlutterLocalNotificationsPlugin? get _android =>
      _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();

  /// Requests notification and (where needed) exact-alarm permission.
  ///
  /// Call this after a user action, e.g. saving the first reminder or leaving
  /// profile setup. Returns true only if notifications are enabled.
  Future<bool> ensurePermissions() async {
    await initialize();
    final android = _android;
    if (android == null) return true; // Non-Android platforms: nothing to ask.

    var granted = await android.areNotificationsEnabled() ?? false;
    if (!granted) {
      granted = await android.requestNotificationsPermission() ?? false;
    }

    _exactAlarmGranted = await android.canScheduleExactNotifications() ?? false;
    if (!_exactAlarmGranted) {
      _exactAlarmGranted = await android.requestExactAlarmsPermission() ?? false;
    }
    return granted;
  }

  /// Current permission status, for display in Profile & Settings.
  Future<({bool notifications, bool exactAlarms})> permissionStatus() async {
    await initialize();
    final android = _android;
    if (android == null) return (notifications: true, exactAlarms: true);
    final notifications = await android.areNotificationsEnabled() ?? false;
    final exact = await android.canScheduleExactNotifications() ?? false;
    _exactAlarmGranted = exact;
    return (notifications: notifications, exactAlarms: exact);
  }

  /// Opens Android notification settings so a denied permission can be fixed.
  Future<void> openNotificationSettings() async {
    await initialize();
    await _android?.openAppNotificationSettings();
  }

  /// Rebuilds every active schedule (used at startup and after timezone change).
  Future<void> rescheduleAllReminders() async {
    await initialize();
    await cancelAllReminders();
    final medicines = await _medicineService.getMedicines(allProfiles: true);
    for (final medicine in medicines) {
      if (medicine.id == null) continue;
      await _scheduleForMedicine(medicine);
    }
  }

  /// Cancels old schedules then re-schedules one medicine.
  Future<void> rescheduleMedicineReminders(int medicineId) async {
    await initialize();
    await cancelMedicineReminders(medicineId);
    final medicine = await _medicineService.getMedicineById(medicineId);
    if (medicine == null || !medicine.isActive) return;
    await _scheduleForMedicine(medicine);
  }

  /// Cancels both stable IDs and any legacy IDs still stored in the database.
  Future<void> cancelMedicineReminders(int medicineId) async {
    await initialize();
    final ids = <int>{
      ...AppConstants.notificationIdsForMedicine(medicineId),
    };
    final reminders = await _reminderService.getReminders(medicineId);
    for (final reminder in reminders) {
      if (reminder.notificationId != null) ids.add(reminder.notificationId!);
      if (reminder.id != null) ids.add(reminder.id!);
    }
    for (final id in ids) {
      await _plugin.cancel(id: id);
    }
  }

  /// Cancels every notification owned by this app.
  Future<void> cancelAllReminders() async {
    await initialize();
    await _plugin.cancelAll();
  }

  Future<void> scheduleTestNotification() async {
    await initialize();
    await _plugin.zonedSchedule(
      id: _testNotificationId,
      title: 'MedTime Plus test reminder',
      body: 'This is a test notification. Reminders do not confirm that a dose was taken.',
      scheduledDate: tz.TZDateTime.now(tz.local).add(const Duration(minutes: 1)),
      notificationDetails: _notificationDetails,
      androidScheduleMode: _scheduleMode,
    );
  }

  Future<void> _scheduleForMedicine(Medicine medicine) async {
    final medicineId = medicine.id;
    if (medicineId == null) return;
    final reminders = await _reminderService.getReminders(medicineId);
    final enabled = reminders.where((reminder) => reminder.isEnabled).toList();
    for (var index = 0; index < enabled.length; index++) {
      await _scheduleReminder(medicine, enabled[index], index);
    }
  }

  Future<void> _scheduleReminder(
    Medicine medicine,
    Reminder reminder,
    int index,
  ) async {
    if (index > AppConstants.maxRemindersPerMedicine) return;
    final notificationId = AppConstants.notificationId(medicine.id!, index);
    final parts = reminder.reminderTime.split(':');
    if (parts.length != 2) return;
    final hour = int.tryParse(parts[0]);
    final minute = int.tryParse(parts[1]);
    if (hour == null || minute == null) return;

    final now = tz.TZDateTime.now(tz.local);
    var scheduled = tz.TZDateTime(
      tz.local,
      now.year,
      now.month,
      now.day,
      hour,
      minute,
    );
    if (!scheduled.isAfter(now)) {
      scheduled = scheduled.add(const Duration(days: 1));
    }

    await _plugin.zonedSchedule(
      id: notificationId,
      title: 'Medicine reminder',
      body: '${medicine.name} - ${reminder.reminderTime}',
      scheduledDate: scheduled,
      notificationDetails: _notificationDetails,
      androidScheduleMode: _scheduleMode,
      matchDateTimeComponents: DateTimeComponents.time,
      payload: medicine.id.toString(),
    );
  }

  NotificationDetails get _notificationDetails => const NotificationDetails(
        android: AndroidNotificationDetails(
          _channelId,
          'Medicine reminders',
          channelDescription: 'Daily reminders for medicines saved in MedTime Plus.',
          importance: Importance.high,
          priority: Priority.high,
        ),
      );

  AndroidScheduleMode get _scheduleMode => _exactAlarmGranted
      ? AndroidScheduleMode.exactAllowWhileIdle
      : AndroidScheduleMode.inexactAllowWhileIdle;

  static void _handleNotificationResponse(NotificationResponse response) {
    // Reminders are informational only. They never record a dose as taken.
  }
}
