class VitalsLog {
  const VitalsLog({
    this.id,
    this.profileId = 1,
    required this.recordedAt,
    required this.vitalType,
    required this.value,
    this.secondaryValue,
    this.unit,
    this.note,
    required this.createdAt,
  });

  final int? id;
  final int profileId;
  final DateTime recordedAt;

  /// Free-text category, e.g. 'blood_pressure', 'heart_rate', 'weight',
  /// 'temperature' or 'blood_glucose'.
  final String vitalType;

  /// Primary reading. For blood pressure this is the systolic value.
  final double value;

  /// Second reading, e.g. diastolic for blood pressure.
  final double? secondaryValue;
  final String? unit;
  final String? note;
  final DateTime createdAt;

  Map<String, Object?> toMap() => {
        'id': id,
        'profile_id': profileId,
        'recorded_at': recordedAt.toIso8601String(),
        'vital_type': vitalType,
        'value': value,
        'secondary_value': secondaryValue,
        'unit': unit,
        'note': note,
        'created_at': createdAt.toIso8601String(),
      };

  factory VitalsLog.fromMap(Map<String, Object?> map) => VitalsLog(
        id: map['id'] as int?,
        profileId: (map['profile_id'] as int?) ?? 1,
        recordedAt: DateTime.parse(map['recorded_at'] as String),
        vitalType: map['vital_type'] as String,
        value: (map['value'] as num).toDouble(),
        secondaryValue: (map['secondary_value'] as num?)?.toDouble(),
        unit: map['unit'] as String?,
        note: map['note'] as String?,
        createdAt: DateTime.parse(map['created_at'] as String),
      );
}
