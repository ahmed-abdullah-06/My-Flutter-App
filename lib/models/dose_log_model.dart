class DoseLog {
  const DoseLog({
    this.id,
    required this.medicineId,
    required this.scheduledAt,
    this.actionAt,
    required this.status,
    this.quantityTaken,
  });

  final int? id;
  final int medicineId;
  final DateTime scheduledAt;
  final DateTime? actionAt;
  final String status;
  final double? quantityTaken;

  Map<String, Object?> toMap() => {
        'id': id,
        'medicine_id': medicineId,
        'scheduled_at': scheduledAt.toIso8601String(),
        'action_at': actionAt?.toIso8601String(),
        'status': status,
        'quantity_taken': quantityTaken,
      };

  factory DoseLog.fromMap(Map<String, Object?> map) => DoseLog(
        id: map['id'] as int?,
        medicineId: map['medicine_id'] as int,
        scheduledAt: DateTime.parse(map['scheduled_at'] as String),
        actionAt: map['action_at'] == null ? null : DateTime.parse(map['action_at'] as String),
        status: map['status'] as String,
        quantityTaken: (map['quantity_taken'] as num?)?.toDouble(),
      );
}
