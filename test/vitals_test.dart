import 'package:flutter_test/flutter_test.dart';
import 'package:medtime_plus/models/vitals_log_model.dart';
import 'package:medtime_plus/utils/vital_reference.dart';

void main() {
  test('VitalsLog survives a toMap/fromMap round trip', () {
    final reading = VitalsLog(
      id: 7,
      profileId: 3,
      recordedAt: DateTime(2026, 12, 8, 8, 30),
      vitalType: 'blood_pressure',
      value: 120,
      secondaryValue: 80,
      unit: 'mmHg',
      note: 'After breakfast',
      createdAt: DateTime(2026, 12, 8, 8, 35),
    );

    final restored = VitalsLog.fromMap(reading.toMap());

    expect(restored.id, 7);
    expect(restored.profileId, 3);
    expect(restored.recordedAt, DateTime(2026, 12, 8, 8, 30));
    expect(restored.vitalType, 'blood_pressure');
    expect(restored.value, 120);
    expect(restored.secondaryValue, 80);
    expect(restored.unit, 'mmHg');
    expect(restored.note, 'After breakfast');
    expect(restored.createdAt, DateTime(2026, 12, 8, 8, 35));
  });

  test('Reference bands flag readings outside the general range', () {
    const bloodPressure = VitalReferences.bloodPressure;

    expect(
      bloodPressure.readingInRange(value: 120, secondaryValue: 80),
      isTrue,
    );
    expect(
      bloodPressure.readingInRange(value: 150, secondaryValue: 80),
      isFalse,
    );
    expect(
      bloodPressure.readingInRange(value: 120, secondaryValue: 95),
      isFalse,
    );

    const temperature = VitalReferences.temperature;
    expect(temperature.readingInRange(value: 36.6), isTrue);
    expect(temperature.readingInRange(value: 38.2), isFalse);
  });

  test('Weight has no built-in band and is never flagged', () {
    const weight = VitalReferences.weight;

    expect(weight.hasRange, isFalse);
    expect(weight.rangeLabel, isNull);
    expect(weight.readingInRange(value: 82.4), isTrue);
    expect(weight.format(82.45), '82.5');
  });

  test('Range labels and values format correctly', () {
    expect(
      VitalReferences.bloodPressure.rangeLabel,
      '90–140 / 60–90 mmHg',
    );
    expect(
      VitalReferences.temperature.formatReading(36.6, null),
      '36.6',
    );
    expect(
      VitalReferences.bloodPressure.formatReading(120, 80),
      '120/80',
    );
  });

  test('Unknown vital types fall back to a readable label', () {
    final unknown = VitalReferences.forKey('blood_oxygen');

    expect(unknown.label, 'Blood Oxygen');
    expect(unknown.hasRange, isFalse);
    expect(VitalReferences.isKnown('blood_oxygen'), isFalse);
  });
}
