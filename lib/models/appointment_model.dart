class Appointment {
  const Appointment({
    this.id,
    this.profileId = 1,
    this.doctorId,
    required this.title,
    required this.scheduledAt,
    this.location,
    this.note,
    this.status = 'scheduled',
    this.reminderMinutesBefore,
    required this.createdAt,
  });

  static const scheduled = 'scheduled';
  static const completed = 'completed';
  static const cancelled = 'cancelled';

  static const statusValues = <String>[scheduled, completed, cancelled];

  final int? id;
  final int profileId;
  final int? doctorId;
  final String title;
  final DateTime scheduledAt;
  final String? location;
  final String? note;

  /// Free-text status, e.g. 'scheduled', 'completed' or 'cancelled'.
  final String status;
  final int? reminderMinutesBefore;
  final DateTime createdAt;

  Map<String, Object?> toMap() => {
        'id': id,
        'profile_id': profileId,
        'doctor_id': doctorId,
        'title': title,
        'scheduled_at': scheduledAt.toIso8601String(),
        'location': location,
        'note': note,
        'status': status,
        'reminder_minutes_before': reminderMinutesBefore,
        'created_at': createdAt.toIso8601String(),
      };

  factory Appointment.fromMap(Map<String, Object?> map) => Appointment(
        id: map['id'] as int?,
        profileId: (map['profile_id'] as int?) ?? 1,
        doctorId: map['doctor_id'] as int?,
        title: map['title'] as String,
        scheduledAt: DateTime.parse(map['scheduled_at'] as String),
        location: map['location'] as String?,
        note: map['note'] as String?,
        status: map['status'] as String? ?? 'scheduled',
        reminderMinutesBefore: map['reminder_minutes_before'] as int?,
        createdAt: DateTime.parse(map['created_at'] as String),
      );
}