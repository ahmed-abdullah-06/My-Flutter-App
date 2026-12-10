import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_all.dart' as tz;
import 'package:timezone/timezone.dart' as tz;

import '../models/medicine_model.dart';
import '../models/reminder_model.dart';
import '../utils/app_constants.dart';
import 'medicine_service.dart';
import 'profile_service.dart';
import 'reminder_service.dart';

/// Owns local notification setup, permissions and daily reminder scheduling.
class NotificationService {
  NotificationService._();

  static final NotificationService instance = NotificationService._();
  static const _channelId = 'medicine_reminders';
  static const _refillChannelId = 'refill_reminders';
  static const _appointmentChannelId = 'appointment_reminders';
  static const _testNotificationId = 900000;
  static const _actionSnooze10 = 'snooze_10';
  static const _actionSnooze15 = 'snooze_15';
  static const _actionSnooze30 = 'snooze_30';

  final _plugin = FlutterLocalNotificationsPlugin();
  final _medicineService = MedicineService();
  final _reminderService = ReminderService();

  Future<void>? _initializing;
  bool _exactAlarmGranted = false;
  final Map<int, String> _profileNameCache = <int, String>{};

  Future<String> _profileLabel(int profileId) async {
    final cached = _profileNameCache[profileId];
    if (cached != null) return cached;
    final profile = await ProfileService.instance.getProfileById(profileId);
    final name = (profile?.name.trim().isNotEmpty ?? false) ? profile!.name.trim() : 'Profile $profileId';
    _profileNameCache[profileId] = name;
    return name;
  }

  String _reminderTitle(String profileName) => 'Medicine reminder ($profileName)';
  String _snoozeTitle(String profileName) => 'Snoozed reminder ($profileName)';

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
      onDidReceiveBackgroundNotificationResponse: notificationTapBackground,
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
    await _android?.requestNotificationsPermission();
  }

  /// Rebuilds every active schedule (used at startup and after timezone change).
  Future<void> rescheduleAllReminders() async {
    await initialize();
    await cancelAllReminders();
    _profileNameCache.clear();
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
    _profileNameCache.remove(medicine.profileId);
    await _scheduleForMedicine(medicine);
  }

  /// Cancels both stable IDs and any legacy IDs still stored in the database.
  Future<void> cancelMedicineReminders(int medicineId) async {
    await initialize();
    final ids = <int>{
      ...AppConstants.notificationIdsForMedicine(medicineId),
      ...AppConstants.snoozeMinutesOptions
          .map((m) => AppConstants.snoozeNotificationId(medicineId, m)),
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
      notificationDetails: _notificationDetails(),
      androidScheduleMode: _scheduleMode,
    );
  }

  /// Schedules a one-off snooze notification for [minutes] from now.
  Future<void> snoozeReminder({
    required int medicineId,
    required String medicineName,
    required int minutes,
    String? profileName,
  }) async {
    await initialize();
    final id = AppConstants.snoozeNotificationId(medicineId, minutes);
    await _plugin.cancel(id: id);
    final resolvedProfileName = (profileName != null && profileName.trim().isNotEmpty)
        ? profileName.trim()
        : 'Profile';
    await _plugin.zonedSchedule(
      id: id,
      title: _snoozeTitle(resolvedProfileName),
      body: '$medicineName - snoozed for $minutes minutes',
      scheduledDate: tz.TZDateTime.now(tz.local).add(Duration(minutes: minutes)),
      notificationDetails: _notificationDetails(medicineId: medicineId, medicineName: medicineName),
      androidScheduleMode: _scheduleMode,
      payload: 'snooze:$medicineId',
    );
  }

  /// Schedules the refill heads-up for one medicine.
  ///
  /// The notification fires at [AppConstants.refillReminderHour] on the lead
  /// date ([AppConstants.refillReminderLeadDays] before [runOutDate]). If that
  /// moment has already passed, it is scheduled a short fallback delay from
  /// now so the heads-up still arrives before a still-valid run-out date.
  Future<void> scheduleRefillReminder({
    required int medicineId,
    required String medicineName,
    required int profileId,
    required DateTime runOutDate,
  }) async {
    await initialize();
    final notificationId = AppConstants.refillNotificationId(medicineId);
    await _plugin.cancel(id: notificationId);

    final runOutDay = DateTime(runOutDate.year, runOutDate.month, runOutDate.day);
    final leadDate = runOutDay.subtract(
      const Duration(days: AppConstants.refillReminderLeadDays),
    );
    final now = tz.TZDateTime.now(tz.local);
    var scheduled = tz.TZDateTime(
      tz.local,
      leadDate.year,
      leadDate.month,
      leadDate.day,
      AppConstants.refillReminderHour,
    );
    if (!scheduled.isAfter(now)) {
      final runOutEnd = tz.TZDateTime(
        tz.local,
        runOutDay.year,
        runOutDay.month,
        runOutDay.day,
        23,
        59,
      );
      if (!runOutEnd.isAfter(now)) return; // run-out day already over
      final fallback = now.add(AppConstants.refillReminderFallbackDelay);
      if (!fallback.isBefore(runOutEnd)) return;
      scheduled = fallback;
    }

    final profileName = await _profileLabel(profileId);
    final dateLabel = '${runOutDay.day}/${runOutDay.month}/${runOutDay.year}';
    await _plugin.zonedSchedule(
      id: notificationId,
      title: 'Refill heads-up ($profileName)',
      body: '$medicineName may run out around $dateLabel. '
          'Estimate only - check your supply before then.',
      scheduledDate: scheduled,
      notificationDetails: _refillNotificationDetails(),
      androidScheduleMode: _scheduleMode,
      payload: 'refill:$medicineId',
    );
  }

  /// Cancels the refill heads-up owned by one medicine.
  Future<void> cancelRefillReminder(int medicineId) async {
    await initialize();
    await _plugin.cancel(id: AppConstants.refillNotificationId(medicineId));
  }

  /// Schedules a one-off reminder ahead of an appointment.
  ///
  /// The reminder fires [minutesBefore] before [scheduledAt]. If that moment
  /// has already passed but the appointment is still ahead, a short fallback
  /// delay is used so the heads-up is not silently lost. Past appointments and
  /// cancelled/completed appointments are skipped by the caller.
  Future<void> scheduleAppointmentReminder({
    required int appointmentId,
    required String title,
    required DateTime scheduledAt,
    required int minutesBefore,
    required int profileId,
    String? doctorName,
  }) async {
    await initialize();
    final notificationId = AppConstants.appointmentNotificationId(
      appointmentId,
    );
    await _plugin.cancel(id: notificationId);

    final appointmentTime = tz.TZDateTime(
      tz.local,
      scheduledAt.year,
      scheduledAt.month,
      scheduledAt.day,
      scheduledAt.hour,
      scheduledAt.minute,
    );
    final now = tz.TZDateTime.now(tz.local);
    if (!appointmentTime.isAfter(now)) return;

    var reminderTime = appointmentTime.subtract(
      Duration(minutes: minutesBefore < 0 ? 0 : minutesBefore),
    );
    if (!reminderTime.isAfter(now)) {
      if (appointmentTime.difference(now) <= const Duration(minutes: 2)) {
        return;
      }
      reminderTime = now.add(const Duration(minutes: 1));
    }

    final profileName = await _profileLabel(profileId);
    final dateLabel =
        '${scheduledAt.day}/${scheduledAt.month}/${scheduledAt.year}';
    final timeLabel =
        '${scheduledAt.hour.toString().padLeft(2, '0')}:'
        '${scheduledAt.minute.toString().padLeft(2, '0')}';
    final doctorLabel = (doctorName != null && doctorName.trim().isNotEmpty)
        ? ' with ${doctorName.trim()}'
        : '';

    await _plugin.zonedSchedule(
      id: notificationId,
      title: 'Appointment reminder ($profileName)',
      body: '$title$doctorLabel - $dateLabel at $timeLabel',
      scheduledDate: reminderTime,
      notificationDetails: _appointmentNotificationDetails(),
      androidScheduleMode: _scheduleMode,
      payload: 'appointment:$appointmentId',
    );
  }

  /// Cancels the reminder owned by one appointment.
  Future<void> cancelAppointmentReminder(int appointmentId) async {
    await initialize();
    await _plugin.cancel(
      id: AppConstants.appointmentNotificationId(appointmentId),
    );
  }

  Future<void> _scheduleForMedicine(Medicine medicine) async {
    final medicineId = medicine.id;
    if (medicineId == null) return;
    if (medicine.isAsNeeded || medicine.scheduleType == Medicine.asNeededSchedule) {
      return; // no scheduled reminders for as-needed medicines
    }

    final profileName = await _profileLabel(medicine.profileId);
    final reminders = await _reminderService.getReminders(medicineId);
    final enabled = reminders.where((reminder) => reminder.isEnabled).toList();
    if (enabled.isEmpty) return;

    if (medicine.scheduleType == Medicine.intervalSchedule) {
      final interval = medicine.intervalHours;
      if (interval == null || interval <= 0) return;
      // Use the first (anchor) time.
      final anchor = enabled.first;
      final times = _expandIntervalTimes(anchor.reminderTime, interval);
      for (var index = 0; index < times.length && index <= AppConstants.maxRemindersPerMedicine; index++) {
        await _scheduleAtTime(
          medicine: medicine,
          timeString: times[index],
          index: index,
          weekdays: null, // interval repeats daily
          profileName: profileName,
        );
      }
      return;
    }

    // Fixed schedule: may have selected weekdays.
    final weekdays = _parseWeekdays(medicine.weekdays);
    for (var index = 0; index < enabled.length; index++) {
      await _scheduleReminder(medicine, enabled[index], index, weekdays, profileName);
    }
  }

  List<String> _expandIntervalTimes(String anchor, int intervalHours) {
    final parts = anchor.split(':');
    if (parts.length != 2) return [anchor];
    final hour = int.tryParse(parts[0]);
    final minute = int.tryParse(parts[1]);
    if (hour == null || minute == null) return [anchor];
    final result = <String>[];
    final seen = <String>{};
    // Generate occurrences within a 24-hour cycle.
    for (var h = hour; h < hour + 24; h += intervalHours) {
      final normalized = ((h % 24) + 24) % 24;
      final value = '${normalized.toString().padLeft(2, '0')}:${minute.toString().padLeft(2, '0')}';
      if (seen.add(value)) result.add(value);
    }
    result.sort();
    return result;
  }

  List<int>? _parseWeekdays(String? raw) {
    if (raw == null || raw.trim().isEmpty) return null; // every day
    final days = raw
        .split(',')
        .map((v) => int.tryParse(v.trim()))
        .whereType<int>()
        .where((d) => d >= 1 && d <= 7)
        .toList()
      ..sort();
    if (days.isEmpty || days.length == 7) return null;
    return days;
  }

  Future<void> _scheduleReminder(
    Medicine medicine,
    Reminder reminder,
    int index,
    List<int>? weekdays,
    String profileName,
  ) async {
    await _scheduleAtTime(
      medicine: medicine,
      timeString: reminder.reminderTime,
      index: index,
      weekdays: weekdays,
      profileName: profileName,
    );
  }

  Future<void> _scheduleAtTime({
    required Medicine medicine,
    required String timeString,
    required int index,
    required List<int>? weekdays,
    required String profileName,
  }) async {
    if (index > AppConstants.maxRemindersPerMedicine) return;
    final medicineId = medicine.id;
    if (medicineId == null) return;
    final notificationId = AppConstants.notificationId(medicineId, index);
    final parts = timeString.split(':');
    if (parts.length != 2) return;
    final hour = int.tryParse(parts[0]);
    final minute = int.tryParse(parts[1]);
    if (hour == null || minute == null) return;

    final now = tz.TZDateTime.now(tz.local);

    if (weekdays == null) {
      // Every day.
      var scheduled = tz.TZDateTime(tz.local, now.year, now.month, now.day, hour, minute);
      if (!scheduled.isAfter(now)) {
        scheduled = scheduled.add(const Duration(days: 1));
      }
      await _plugin.zonedSchedule(
        id: notificationId,
        title: _reminderTitle(profileName),
        body: '${medicine.name} - $timeString',
        scheduledDate: scheduled,
        notificationDetails: _notificationDetails(medicineId: medicineId, medicineName: medicine.name),
        androidScheduleMode: _scheduleMode,
        matchDateTimeComponents: DateTimeComponents.time,
        payload: 'reminder:$medicineId',
      );
      return;
    }

    // Specific weekdays: schedule one notification per weekday using a derived ID.
    // We keep the base ID for the first weekday and offset others within reserved space.
    // To stay within the 0-99 range per medicine, we pack weekday schedules by using
    // indices starting at `index * 7` offset is risky. Instead, schedule each weekday as
    // a separate zonedSchedule with deterministic ID: base + weekday.
    // But base is medicineId*100+index; adding weekday could collide across indices.
    // Simpler: only support weekdays for fixed schedules with reasonable reminder counts.
    // We'll schedule per (index, weekday) using a separate ID scheme that still fits? 
    // maxRemindersPerMedicine is 99 so we can use index*10 + weekday (weekday 1-7) if index < 10.
    // For safety, fall back to per-weekday IDs within a reserved block: medicineId*100 + (index*8 + weekday-1).
    for (final weekday in weekdays) {
      final id = _weekdayNotificationId(medicineId, index, weekday);
      if (id == null) continue; // out of reserved range
      final scheduled = _nextForWeekday(hour, minute, weekday);
      await _plugin.zonedSchedule(
        id: id,
        title: _reminderTitle(profileName),
        body: '${medicine.name} - $timeString',
        scheduledDate: scheduled,
        notificationDetails: _notificationDetails(medicineId: medicineId, medicineName: medicine.name),
        androidScheduleMode: _scheduleMode,
        matchDateTimeComponents: DateTimeComponents.dayOfWeekAndTime,
        payload: 'reminder:$medicineId',
      );
    }
  }

  /// Computes a stable ID for a (medicine, reminder index, weekday) combo.
  /// Layout: medicineId*100 + slot, where slot = index*7 + (weekday-1) gives 0..(n*7-1).
  /// This fits within 0-99 when index*7 <= 92 => index <= 13. For typical use (a few times)
  /// this is plenty. If it doesn't fit, return null (caller skips).
  int? _weekdayNotificationId(int medicineId, int index, int weekday) {
    final slot = index * 7 + (weekday - 1);
    if (slot > AppConstants.maxRemindersPerMedicine) return null;
    return AppConstants.notificationId(medicineId, slot);
  }

  tz.TZDateTime _nextForWeekday(int hour, int minute, int weekday) {
    final now = tz.TZDateTime.now(tz.local);
    var scheduled = tz.TZDateTime(tz.local, now.year, now.month, now.day, hour, minute);
    while (scheduled.weekday != weekday || !scheduled.isAfter(now)) {
      scheduled = scheduled.add(const Duration(days: 1));
    }
    return scheduled;
  }

  NotificationDetails _notificationDetails({int? medicineId, String? medicineName}) {
    final actions = <AndroidNotificationAction>[
      const AndroidNotificationAction(_actionSnooze10, 'Snooze 10m'),
      const AndroidNotificationAction(_actionSnooze15, 'Snooze 15m'),
      const AndroidNotificationAction(_actionSnooze30, 'Snooze 30m'),
    ];
    return NotificationDetails(
      android: AndroidNotificationDetails(
        _channelId,
        'Medicine reminders',
        channelDescription: 'Daily reminders for medicines saved in MedTime Plus.',
        importance: Importance.high,
        priority: Priority.high,
        actions: actions,
      ),
    );
  }

  NotificationDetails _refillNotificationDetails() {
    return const NotificationDetails(
      android: AndroidNotificationDetails(
        _refillChannelId,
        'Refill reminders',
        channelDescription:
            'Informational heads-up before a medicine is estimated to run out.',
        importance: Importance.defaultImportance,
        priority: Priority.defaultPriority,
      ),
    );
  }

  NotificationDetails _appointmentNotificationDetails() {
    return const NotificationDetails(
      android: AndroidNotificationDetails(
        _appointmentChannelId,
        'Appointment reminders',
        channelDescription:
            'Reminders ahead of doctor appointments saved in MedTime Plus.',
        importance: Importance.high,
        priority: Priority.high,
      ),
    );
  }

  AndroidScheduleMode get _scheduleMode => _exactAlarmGranted
      ? AndroidScheduleMode.exactAllowWhileIdle
      : AndroidScheduleMode.inexactAllowWhileIdle;

  static void _handleNotificationResponse(NotificationResponse response) {
    // Top-level/background handler will take care of actions; this is also
    // invoked in foreground. We dispatch async work without awaiting.
    NotificationService.instance._handleResponse(response);
  }

  Future<void> _handleResponse(NotificationResponse response) async {
    final actionId = response.actionId;
    if (actionId == null) return; // plain tap - no action
    final minutes = switch (actionId) {
      _actionSnooze10 => 10,
      _actionSnooze15 => 15,
      _actionSnooze30 => 30,
      _ => null,
    };
    if (minutes == null) return;

    final payload = response.payload ?? '';
    // payload format: "reminder:<medicineId>" or "snooze:<medicineId>"
    final parts = payload.split(':');
    if (parts.length != 2) return;
    final medicineId = int.tryParse(parts[1]);
    if (medicineId == null) return;

    // Look up medicine name for the snooze notification body.
    final medicine = await _medicineService.getMedicineById(medicineId);
    final name = medicine?.name ?? 'Medicine';
    final profileName = medicine == null ? 'Profile' : await _profileLabel(medicine.profileId);
    await snoozeReminder(
      medicineId: medicineId,
      medicineName: name,
      minutes: minutes,
      profileName: profileName,
    );
  }
}

/// Must be a top-level function for background notification actions.
@pragma('vm:entry-point')
void notificationTapBackground(NotificationResponse response) {
  NotificationService._handleNotificationResponse(response);
}
