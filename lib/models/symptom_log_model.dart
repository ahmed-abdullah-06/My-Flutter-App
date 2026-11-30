class SymptomLog {
  const SymptomLog({
    this.id,
    this.profileId = 1,
    this.medicineId,
    this.doseLogId,
    required this.symptom,
    this.severity,
    required this.recordedAt,
    this.note,
    required this.createdAt,
  });

  final int? id;
  final int profileId;

  /// Optional links to a medicine or a specific recorded dose.
  final int? medicineId;
  final int? doseLogId;

  final String symptom;

  /// User-entered 1-10 score; null means unspecified.
  final int? severity;
  final DateTime recordedAt;
  final String? note;
  final DateTime createdAt;

  Map<String, Object?> toMap() => {
        'id': id,
        'profile_id': profileId,
        'medicine_id': medicineId,
        'dose_log_id': doseLogId,
        'symptom': symptom,
        'severity': severity,
        'recorded_at': recordedAt.toIso8601String(),
        'note': note,
        'created_at': createdAt.toIso8601String(),
      };

  factory SymptomLog.fromMap(Map<String, Object?> map) => SymptomLog(
        id: map['id'] as int?,
        profileId: (map['profile_id'] as int?) ?? 1,
        medicineId: map['medicine_id'] as int?,
        doseLogId: map['dose_log_id'] as int?,
        symptom: map['symptom'] as String,
        severity: map['severity'] as int?,
        recordedAt: DateTime.parse(map['recorded_at'] as String),
        note: map['note'] as String?,
        createdAt: DateTime.parse(map['created_at'] as String),
      );
}
