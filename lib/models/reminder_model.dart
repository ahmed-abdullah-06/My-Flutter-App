class Reminder {
  const Reminder({
    this.id,
    required this.medicineId,
    required this.reminderTime,
    this.isEnabled = true,
    this.notificationId,
  });

  final int? id;
  final int medicineId;
  final String reminderTime;
  final bool isEnabled;
  final int? notificationId;

  Map<String, Object?> toMap() => {
        'id': id,
        'medicine_id': medicineId,
        'reminder_time': reminderTime,
        'is_enabled': isEnabled ? 1 : 0,
        'notification_id': notificationId,
      };

  factory Reminder.fromMap(Map<String, Object?> map) => Reminder(
        id: map['id'] as int?,
        medicineId: map['medicine_id'] as int,
        reminderTime: map['reminder_time'] as String,
        isEnabled: map['is_enabled'] == 1,
        notificationId: map['notification_id'] as int?,
      );
}
