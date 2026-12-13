import '../models/interaction_rule_model.dart';
import '../models/interaction_warning_model.dart';
import '../models/medicine_model.dart';

/// Matches the profile's medicines against the interaction rules.
///
/// Matching is deliberately simple and offline: medicine names are lowercased,
/// punctuation is collapsed to spaces, and a rule matches when the whole alias
/// appears in the name. For example, a medicine called "Panadol 500 mg"
/// matches the alias `panadol`. This keeps brand names usable without a
/// network lookup, but it also means unusual spellings can be missed.
abstract final class InteractionMatcher {
  static final _nonAlphanumeric = RegExp(r'[^a-z0-9]+');
  static final _extraSpaces = RegExp(r'\s+');

  /// Lowercases and strips punctuation so comparisons are predictable.
  static String normalize(String value) => value
      .toLowerCase()
      .replaceAll(_nonAlphanumeric, ' ')
      .trim()
      .replaceAll(_extraSpaces, ' ');

  /// True when [medicineName] contains any `|`-separated alias as a whole
  /// word sequence.
  static bool matchesAliases(String medicineName, String? aliases) {
    if (aliases == null || aliases.trim().isEmpty) return false;
    final haystack = ' ${normalize(medicineName)} ';
    for (final alias in aliases.split('|')) {
      final needle = normalize(alias);
      if (needle.isEmpty) continue;
      if (haystack.contains(' $needle ')) return true;
    }
    return false;
  }

  /// Returns every medicine pair (from [medicines]) covered by [rules].
  ///
  /// [medicines] is expected to contain the profile's active medicines. A
  /// synthetic medicine may be appended when checking a medicine being added.
  /// One warning is produced per rule and medicine pair, ordered by severity
  /// (major first) and then by medicine name.
  static List<InteractionWarning> findWarnings({
    required List<Medicine> medicines,
    required List<InteractionRule> rules,
  }) {
    final warnings = <InteractionWarning>[];
    final seen = <String>{};

    for (final rule in rules) {
      if (!rule.isActive) continue;
      final firstNames = rule.medicineName;
      final secondNames = rule.interactingMedicineName;
      if (firstNames == null || secondNames == null) continue;

      final firstMatches = medicines
          .where((medicine) => matchesAliases(medicine.name, firstNames))
          .toList(growable: false);
      if (firstMatches.isEmpty) continue;
      final secondMatches = medicines
          .where((medicine) => matchesAliases(medicine.name, secondNames))
          .toList(growable: false);
      if (secondMatches.isEmpty) continue;

      for (final first in firstMatches) {
        for (final second in secondMatches) {
          final firstKey = _medicineKey(first);
          final secondKey = _medicineKey(second);
          if (firstKey == secondKey) continue;

          final pair = firstKey.compareTo(secondKey) <= 0
              ? '$firstKey|$secondKey'
              : '$secondKey|$firstKey';
          if (!seen.add('${rule.id ?? rule.description}|$pair')) continue;

          warnings.add(
            InteractionWarning(
              rule: rule,
              medicineId: first.id ?? 0,
              medicineName: first.name,
              interactingMedicineId: second.id ?? 0,
              interactingMedicineName: second.name,
            ),
          );
        }
      }
    }

    warnings.sort((a, b) {
      final bySeverity = severityRank(
        b.severity,
      ).compareTo(severityRank(a.severity));
      if (bySeverity != 0) return bySeverity;
      final byFirst = a.medicineName.toLowerCase().compareTo(
        b.medicineName.toLowerCase(),
      );
      if (byFirst != 0) return byFirst;
      return a.interactingMedicineName.toLowerCase().compareTo(
        b.interactingMedicineName.toLowerCase(),
      );
    });
    return warnings;
  }

  /// Higher means more serious; unknown values sort last.
  static int severityRank(String severity) => switch (severity) {
    InteractionRule.major => 3,
    InteractionRule.moderate => 2,
    InteractionRule.minor => 1,
    _ => 0,
  };

  static String _medicineKey(Medicine medicine) =>
      medicine.id?.toString() ?? normalize(medicine.name);
}
