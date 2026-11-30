class Medicine {
  const Medicine({
    this.id,
    this.profileId = 1,
    required this.name,
    this.strength,
    this.type,
    this.instructions,
    this.startDate,
    this.endDate,
    this.stockQuantity,
    this.stockUnit,
    this.doseQuantity,
    this.lowStockThreshold,
    this.isActive = true,
    this.scheduleType = 'fixed',
    this.intervalHours,
    this.weekdays,
    this.isAsNeeded = false,
    required this.createdAt,
  });

  /// Accepted schedule_type values: 'fixed', 'interval', 'as_needed'.
  static const fixedSchedule = 'fixed';
  static const intervalSchedule = 'interval';
  static const asNeededSchedule = 'as_needed';

  final int? id;

  /// Logical link to user_profile.id; the v1 app only has profile 1.
  final int profileId;
  final String name;
  final String? strength;
  final String? type;
  final String? instructions;
  final DateTime? startDate;
  final DateTime? endDate;
  final double? stockQuantity;
  final String? stockUnit;
  final double? doseQuantity;
  final double? lowStockThreshold;
  final bool isActive;

  /// 'fixed' uses reminder rows, 'interval' uses [intervalHours],
  /// 'as_needed' has no repeating clock schedule.
  final String scheduleType;

  /// Repeat spacing for 'interval' schedules.
  final int? intervalHours;

  /// Comma-separated Dart weekday numbers for 'fixed' schedules,
  /// e.g. '1,3,5' (Monday, Wednesday, Friday). Null means every day.
  final String? weekdays;

  /// Mirrors an 'as_needed' schedule as a quick boolean for future queries.
  final bool isAsNeeded;

  final DateTime createdAt;

  Map<String, Object?> toMap() => {
        'id': id,
        'profile_id': profileId,
        'medicine_name': name,
        'strength': strength,
        'medicine_type': type,
        'instructions': instructions,
        'start_date': startDate?.toIso8601String(),
        'end_date': endDate?.toIso8601String(),
        'stock_quantity': stockQuantity,
        'stock_unit': stockUnit,
        'dose_quantity': doseQuantity,
        'low_stock_threshold': lowStockThreshold,
        'is_active': isActive ? 1 : 0,
        'schedule_type': scheduleType,
        'interval_hours': intervalHours,
        'weekdays': weekdays,
        'is_as_needed': isAsNeeded ? 1 : 0,
        'created_at': createdAt.toIso8601String(),
      };

  factory Medicine.fromMap(Map<String, Object?> map) => Medicine(
        id: map['id'] as int?,
        profileId: (map['profile_id'] as int?) ?? 1,
        name: map['medicine_name'] as String,
        strength: map['strength'] as String?,
        type: map['medicine_type'] as String?,
        instructions: map['instructions'] as String?,
        startDate: _date(map['start_date']),
        endDate: _date(map['end_date']),
        stockQuantity: (map['stock_quantity'] as num?)?.toDouble(),
        stockUnit: map['stock_unit'] as String?,
        doseQuantity: (map['dose_quantity'] as num?)?.toDouble(),
        lowStockThreshold: (map['low_stock_threshold'] as num?)?.toDouble(),
        isActive: map['is_active'] == 1,
        scheduleType: map['schedule_type'] as String? ?? fixedSchedule,
        intervalHours: map['interval_hours'] as int?,
        weekdays: map['weekdays'] as String?,
        isAsNeeded: map['is_as_needed'] == 1,
        createdAt: DateTime.parse(map['created_at'] as String),
      );

  static DateTime? _date(Object? value) => value == null ? null : DateTime.parse(value as String);
}
