abstract final class AppConstants {
  /// Maximum number of reminder times allowed per medicine.
  ///
  /// Notification IDs are derived from the medicine ID and the reminder index,
  /// so this limit also bounds the reserved ID range for each medicine.
  static const int maxRemindersPerMedicine = 99;

  /// A pending dose becomes "missed" only after this much time has passed.
  ///
  /// Doses inside the grace window stay pending so the user can still mark
  /// them as Taken. After the window they become Missed, but can still be
  /// corrected with "Taken late" so the real intake time is recorded.
  static const Duration overdueGrace = Duration(minutes: 60);

  /// Stable, deterministic notification ID for one reminder of a medicine.
  static int notificationId(int medicineId, int index) =>
      medicineId * 100 + index;

  /// Every notification ID that may belong to [medicineId].
  ///
  /// Used to cancel old schedules after edits, where reminder rows are
  /// recreated and their previous IDs are no longer available in the database.
  static List<int> notificationIdsForMedicine(int medicineId) => List<int>.generate(
        maxRemindersPerMedicine + 1,
        (index) => notificationId(medicineId, index),
      );

  /// Fallback zone when the device timezone cannot be detected.
  static const String fallbackTimeZone = 'Africa/Cairo';

  /// Key in `app_settings` that stores the id of the profile in use.
  static const String activeProfileKey = 'active_profile_id';

  /// Supported snooze options shown on notifications and dose cards.
  static const List<int> snoozeMinutesOptions = [10, 15, 30];

  /// Deterministic notification ID for a one-off snooze.
  ///
  /// Uses a high range so it cannot collide with regular reminder IDs
  /// (which are medicineId * 100 + index).
  static int snoozeNotificationId(int medicineId, int minutes) =>
      1000000 + medicineId * 100 + minutes;
}
