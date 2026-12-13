import 'package:flutter_test/flutter_test.dart';
import 'package:medtime_plus/database/interaction_seed_data.dart';
import 'package:medtime_plus/models/interaction_rule_model.dart';
import 'package:medtime_plus/models/medicine_model.dart';
import 'package:medtime_plus/utils/interaction_matcher.dart';

Medicine _medicine(int id, String name) =>
    Medicine(id: id, name: name, createdAt: DateTime(2026, 12, 13));

InteractionRule _rule({
  int id = 1,
  required String first,
  required String second,
  String severity = InteractionRule.moderate,
  bool isActive = true,
}) => InteractionRule(
  id: id,
  medicineName: first,
  interactingMedicineName: second,
  severity: severity,
  description: 'Test interaction',
  isActive: isActive,
  isSeeded: true,
  createdAt: DateTime(2026, 12, 13),
);

List<InteractionRule> _seedRules() => [
  for (var index = 0; index < interactionSeedData.length; index++)
    InteractionRule(
      id: index + 1,
      medicineName: interactionSeedData[index].medicine,
      interactingMedicineName: interactionSeedData[index].interactingMedicine,
      severity: interactionSeedData[index].severity,
      description: interactionSeedData[index].description,
      isSeeded: true,
      createdAt: DateTime(2026, 12, 13),
    ),
];

void main() {
  test('Normalization ignores case, punctuation and extra spaces', () {
    expect(
      InteractionMatcher.normalize('  Panadol  Extra, 500mg '),
      'panadol extra 500mg',
    );
  });

  test('Brand aliases match a user-entered medicine name', () {
    expect(
      InteractionMatcher.matchesAliases(
        'Panadol 500 mg',
        'paracetamol|acetaminophen|panadol|tylenol',
      ),
      isTrue,
    );
    expect(
      InteractionMatcher.matchesAliases('Coumadin 5mg', 'warfarin|coumadin'),
      isTrue,
    );
  });

  test('Matching is whole word, not a partial substring', () {
    expect(InteractionMatcher.matchesAliases('Aspirin', 'asa'), isFalse);
    expect(InteractionMatcher.matchesAliases('Aspirin 100mg', 'aspirin'), isTrue);
    expect(InteractionMatcher.matchesAliases('Aspirin', ''), isFalse);
    expect(InteractionMatcher.matchesAliases('Aspirin', null), isFalse);
  });

  test('Seeded list has about 30 unique, well-formed entries', () {
    expect(interactionSeedData.length, greaterThanOrEqualTo(30));

    final pairs = <String>{};
    for (final seed in interactionSeedData) {
      expect(seed.medicine.trim(), isNotEmpty);
      expect(seed.interactingMedicine.trim(), isNotEmpty);
      expect(
        InteractionRule.severityLevels,
        contains(seed.severity),
        reason: 'Unexpected severity for ${seed.medicine}',
      );
      expect(seed.description.trim(), isNotEmpty);

      final first = seed.medicine.split('|').first;
      final second = seed.interactingMedicine.split('|').first;
      final key = first.compareTo(second) <= 0
          ? '$first|$second'
          : '$second|$first';
      expect(pairs.add(key), isTrue, reason: 'Duplicate pair: $key');
    }
  });

  test('Built-in rules detect a documented pair through brand names', () {
    final warnings = InteractionMatcher.findWarnings(
      medicines: [
        _medicine(1, 'Coumadin 5 mg'),
        _medicine(2, 'Panadol Extra'),
      ],
      rules: _seedRules(),
    );

    expect(warnings, hasLength(1));
    expect(warnings.first.severity, InteractionRule.moderate);
    expect(warnings.first.medicineName, 'Coumadin 5 mg');
    expect(warnings.first.interactingMedicineName, 'Panadol Extra');
  });

  test('Matching works whichever medicine was added first', () {
    final warnings = InteractionMatcher.findWarnings(
      medicines: [
        _medicine(1, 'Clarithromycin'),
        _medicine(2, 'Simvastatin'),
      ],
      rules: _seedRules(),
    );

    expect(warnings, hasLength(1));
    expect(warnings.first.severity, InteractionRule.major);
    expect(warnings.first.description, contains('simvastatin'));
  });

  test('A medicine never conflicts with itself', () {
    final warnings = InteractionMatcher.findWarnings(
      medicines: [_medicine(1, 'Aspirin 100 mg')],
      rules: [
        _rule(id: 1, first: 'aspirin|asa', second: 'aspirin|asa'),
      ],
    );

    expect(warnings, isEmpty);
  });

  test('Inactive rules are ignored', () {
    final warnings = InteractionMatcher.findWarnings(
      medicines: [_medicine(1, 'Warfarin'), _medicine(2, 'Aspirin')],
      rules: [
        _rule(
          first: 'warfarin',
          second: 'aspirin',
          isActive: false,
        ),
      ],
    );

    expect(warnings, isEmpty);
  });

  test('Warnings are ordered major, then moderate, then minor', () {
    final warnings = InteractionMatcher.findWarnings(
      medicines: [
        _medicine(1, 'Allopurinol'),
        _medicine(2, 'Amoxicillin'),
        _medicine(3, 'Aspirin'),
        _medicine(4, 'Clopidogrel'),
        _medicine(5, 'Ibuprofen'),
        _medicine(6, 'Warfarin'),
      ],
      rules: [
        _rule(
          id: 1,
          first: 'allopurinol',
          second: 'amoxicillin',
          severity: InteractionRule.minor,
        ),
        _rule(
          id: 2,
          first: 'aspirin',
          second: 'clopidogrel',
          severity: InteractionRule.moderate,
        ),
        _rule(
          id: 3,
          first: 'warfarin',
          second: 'aspirin',
          severity: InteractionRule.major,
        ),
      ],
    );

    expect(
      warnings.map((warning) => warning.severity),
      [
        InteractionRule.major,
        InteractionRule.moderate,
        InteractionRule.minor,
      ],
    );
  });

  test('A synthetic candidate is only reported in its own warnings', () {
    const candidateId = -1;
    final warnings = InteractionMatcher.findWarnings(
      medicines: [
        _medicine(1, 'Warfarin'),
        _medicine(2, 'Lisinopril'),
        Medicine(
          id: candidateId,
          name: 'Aspirin 81 mg',
          createdAt: DateTime(2026, 12, 13),
        ),
      ],
      rules: [
        _rule(id: 1, first: 'warfarin', second: 'aspirin'),
        _rule(id: 2, first: 'ibuprofen', second: 'lisinopril'),
      ],
    );

    final candidateWarnings = warnings
        .where((warning) => warning.involvesMedicineId(candidateId))
        .toList();
    expect(candidateWarnings, hasLength(1));
    expect(
      {
        candidateWarnings.first.medicineName,
        candidateWarnings.first.interactingMedicineName,
      },
      {'Warfarin', 'Aspirin 81 mg'},
    );
  });

  test('InteractionRule survives a toMap/fromMap round trip', () {
    final rule = InteractionRule(
      id: 7,
      medicineName: 'warfarin|coumadin',
      interactingMedicineName: 'aspirin|asa',
      severity: InteractionRule.major,
      description: 'Both can increase the risk of bleeding.',
      source: 'Built-in reference list',
      isSeeded: true,
      createdAt: DateTime(2026, 12, 13, 8, 30),
    );

    final restored = InteractionRule.fromMap(rule.toMap());

    expect(restored.id, 7);
    expect(restored.medicineId, isNull);
    expect(restored.medicineName, 'warfarin|coumadin');
    expect(restored.interactingMedicineName, 'aspirin|asa');
    expect(restored.severity, InteractionRule.major);
    expect(restored.description, 'Both can increase the risk of bleeding.');
    expect(restored.source, 'Built-in reference list');
    expect(restored.isActive, isTrue);
    expect(restored.isSeeded, isTrue);
    expect(restored.createdAt, DateTime(2026, 12, 13, 8, 30));
  });

  test('Severity rank sorts the documented levels', () {
    expect(
      InteractionMatcher.severityRank(InteractionRule.major),
      greaterThan(InteractionMatcher.severityRank(InteractionRule.moderate)),
    );
    expect(
      InteractionMatcher.severityRank(InteractionRule.moderate),
      greaterThan(InteractionMatcher.severityRank(InteractionRule.minor)),
    );
  });
}
