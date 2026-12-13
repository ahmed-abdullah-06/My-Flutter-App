import 'interaction_rule_model.dart';

/// One match between an active medicine and a rule from the built-in list.
///
/// The two names are the medicines the user actually entered, so brand names
/// stay visible even when the rule matched through a generic alias.
class InteractionWarning {
  const InteractionWarning({
    required this.rule,
    required this.medicineId,
    required this.medicineName,
    required this.interactingMedicineId,
    required this.interactingMedicineName,
  });

  final InteractionRule rule;
  final int medicineId;
  final String medicineName;
  final int interactingMedicineId;
  final String interactingMedicineName;

  String get severity => rule.severity;
  String get description => rule.description;

  bool involvesMedicineId(int id) =>
      medicineId == id || interactingMedicineId == id;
}
