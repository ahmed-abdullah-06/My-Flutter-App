/// Reference information for the vitals the app can store.
///
/// The ranges are general, non-personalised bands shown only to highlight a
/// reading that sits outside them. They are informational and are not medical
/// advice, a diagnosis or a target. Weight has no built-in range because a
/// meaningful range depends on the person.
class VitalReference {
  const VitalReference({
    required this.key,
    required this.label,
    required this.unit,
    this.secondaryLabel,
    this.secondaryUnit,
    this.min,
    this.max,
    this.secondaryMin,
    this.secondaryMax,
    this.decimals = 0,
  });

  /// Value stored in `vitals_logs.vital_type`.
  final String key;

  final String label;

  /// Primary unit, e.g. `mmHg`, `bpm`, `kg`, `°C`.
  final String unit;

  /// Label for the second value, used by blood pressure (diastolic).
  final String? secondaryLabel;

  /// Unit for the second value. Falls back to [unit] when null.
  final String? secondaryUnit;

  final double? min;
  final double? max;
  final double? secondaryMin;
  final double? secondaryMax;

  /// Digits shown after the decimal point.
  final int decimals;

  bool get hasRange => min != null && max != null;

  bool get hasSecondaryRange =>
      secondaryMin != null && secondaryMax != null;

  String get secondaryUnitOrPrimary => secondaryUnit ?? unit;

  /// True when the primary value sits inside the reference band. A type
  /// without a range is never flagged.
  bool valueInRange(double value) {
    if (!hasRange) return true;
    return value >= min! && value <= max!;
  }

  /// True when the secondary value sits inside its reference band. When the
  /// type has no secondary range, the value is never flagged.
  bool secondaryValueInRange(double value) {
    if (!hasSecondaryRange) return true;
    return value >= secondaryMin! && value <= secondaryMax!;
  }

  /// True when every supplied value is inside the reference bands.
  bool readingInRange({required double value, double? secondaryValue}) {
    if (!valueInRange(value)) return false;
    if (secondaryValue == null) return true;
    return secondaryValueInRange(secondaryValue);
  }

  String format(double value) => value.toStringAsFixed(decimals);

  String formatReading(double value, double? secondaryValue) {
    if (secondaryValue == null) return format(value);
    return '${format(value)}/${format(secondaryValue)}';
  }

  /// Human-readable reference band, or null when the type has none.
  String? get rangeLabel {
    if (!hasRange) return null;
    final primary = '${format(min!)}–${format(max!)}';
    if (!hasSecondaryRange) return '$primary $unit';
    return '$primary / ${format(secondaryMin!)}–${format(secondaryMax!)} '
        '$secondaryUnitOrPrimary';
  }
}

abstract final class VitalReferences {
  static const bloodPressure = VitalReference(
    key: 'blood_pressure',
    label: 'Blood pressure',
    unit: 'mmHg',
    secondaryLabel: 'Diastolic',
    min: 90,
    max: 140,
    secondaryMin: 60,
    secondaryMax: 90,
  );

  static const bloodGlucose = VitalReference(
    key: 'blood_glucose',
    label: 'Blood sugar',
    unit: 'mg/dL',
    min: 70,
    max: 140,
  );

  static const heartRate = VitalReference(
    key: 'heart_rate',
    label: 'Heart rate',
    unit: 'bpm',
    min: 60,
    max: 100,
  );

  static const weight = VitalReference(
    key: 'weight',
    label: 'Weight',
    unit: 'kg',
    decimals: 1,
  );

  static const temperature = VitalReference(
    key: 'temperature',
    label: 'Temperature',
    unit: '°C',
    min: 36.1,
    max: 37.2,
    decimals: 1,
  );

  static const all = <VitalReference>[
    bloodPressure,
    bloodGlucose,
    heartRate,
    weight,
    temperature,
  ];

  static bool isKnown(String key) => all.any((reference) => reference.key == key);

  /// Returns the matching definition, or a neutral fallback for a type saved
  /// by a newer version of the app.
  static VitalReference forKey(String key) {
    for (final reference in all) {
      if (reference.key == key) return reference;
    }
    return VitalReference(key: key, label: _humanize(key), unit: '');
  }

  static String _humanize(String key) {
    final words = key
        .split(RegExp(r'[_\s]+'))
        .where((word) => word.isNotEmpty)
        .map((word) => word[0].toUpperCase() + word.substring(1));
    return words.isEmpty ? key : words.join(' ');
  }
}
