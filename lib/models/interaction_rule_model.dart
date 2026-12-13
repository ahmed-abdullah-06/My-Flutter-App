/// One interaction rule.
///
/// Rows marked `isSeeded` are part of the built-in, name-based reference list:
/// [medicineName] and [interactingMedicineName] hold pipe-separated alias
/// lists such as `paracetamol|panadol`, and the ids are null.
///
/// Rows written for a saved medicine may keep [medicineId] and
/// [interactingMedicineId] instead of names.
class InteractionRule {
  const InteractionRule({
    this.id,
    this.medicineId,
    this.medicineName,
    this.interactingMedicineId,
    this.interactingMedicineName,
    this.interactingSubstance,
    this.severity = moderate,
    required this.description,
    this.source,
    this.isActive = true,
    this.isSeeded = false,
    required this.createdAt,
  });

  static const minor = 'minor';
  static const moderate = 'moderate';
  static const major = 'major';

  static const severityLevels = <String>[minor, moderate, major];

  final int? id;
  final int? medicineId;

  /// Pipe-separated name/alias list used for matching.
  final String? medicineName;
  final int? interactingMedicineId;

  /// Pipe-separated name/alias list used for matching.
  final String? interactingMedicineName;

  /// Free-text substance such as 'alcohol'. Not matched against medicines.
  final String? interactingSubstance;

  /// One of [minor], [moderate] or [major].
  final String severity;

  /// Neutral description of the documented interaction.
  final String description;
  final String? source;
  final bool isActive;
  final bool isSeeded;
  final DateTime createdAt;

  Map<String, Object?> toMap() => {
    'id': id,
    'medicine_id': medicineId,
    'medicine_name': medicineName,
    'interacting_medicine_id': interactingMedicineId,
    'interacting_medicine_name': interactingMedicineName,
    'interacting_substance': interactingSubstance,
    'severity': severity,
    'description': description,
    'source': source,
    'is_active': isActive ? 1 : 0,
    'is_seeded': isSeeded ? 1 : 0,
    'created_at': createdAt.toIso8601String(),
  };

  factory InteractionRule.fromMap(Map<String, Object?> map) => InteractionRule(
    id: map['id'] as int?,
    medicineId: map['medicine_id'] as int?,
    medicineName: map['medicine_name'] as String?,
    interactingMedicineId: map['interacting_medicine_id'] as int?,
    interactingMedicineName: map['interacting_medicine_name'] as String?,
    interactingSubstance: map['interacting_substance'] as String?,
    severity: map['severity'] as String? ?? moderate,
    description: map['description'] as String,
    source: map['source'] as String?,
    isActive: map['is_active'] == 1,
    isSeeded: map['is_seeded'] == 1,
    createdAt: DateTime.parse(map['created_at'] as String),
  );
}
