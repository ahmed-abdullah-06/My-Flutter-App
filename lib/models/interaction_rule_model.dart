class InteractionRule {
  const InteractionRule({
    this.id,
    required this.medicineId,
    this.interactingMedicineId,
    this.interactingSubstance,
    this.severity = 'moderate',
    required this.description,
    this.source,
    this.isActive = true,
    required this.createdAt,
  });

  final int? id;
  final int medicineId;

  /// Set one of these: another saved medicine or a free-text substance such
  /// as 'alcohol'. Both may be null for a general note on [medicineId].
  final int? interactingMedicineId;
  final String? interactingSubstance;

  /// Free-text severity, e.g. 'minor', 'moderate' or 'major'.
  final String severity;

  /// User-entered description of the interaction to watch for.
  final String description;
  final String? source;
  final bool isActive;
  final DateTime createdAt;

  Map<String, Object?> toMap() => {
        'id': id,
        'medicine_id': medicineId,
        'interacting_medicine_id': interactingMedicineId,
        'interacting_substance': interactingSubstance,
        'severity': severity,
        'description': description,
        'source': source,
        'is_active': isActive ? 1 : 0,
        'created_at': createdAt.toIso8601String(),
      };

  factory InteractionRule.fromMap(Map<String, Object?> map) => InteractionRule(
        id: map['id'] as int?,
        medicineId: map['medicine_id'] as int,
        interactingMedicineId: map['interacting_medicine_id'] as int?,
        interactingSubstance: map['interacting_substance'] as String?,
        severity: map['severity'] as String? ?? 'moderate',
        description: map['description'] as String,
        source: map['source'] as String?,
        isActive: map['is_active'] == 1,
        createdAt: DateTime.parse(map['created_at'] as String),
      );
}
