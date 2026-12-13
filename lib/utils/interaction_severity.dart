import 'package:material_ui/material_ui.dart';

import '../models/interaction_rule_model.dart';
import 'app_colors.dart';

/// Shared severity labels, colours and icons for the interaction checker.
String interactionSeverityLabel(String severity) => switch (severity) {
  InteractionRule.major => 'Major',
  InteractionRule.moderate => 'Moderate',
  InteractionRule.minor => 'Minor',
  _ => 'Unknown',
};

Color interactionSeverityColor(String severity) => switch (severity) {
  InteractionRule.major => AppColors.error,
  InteractionRule.moderate => AppColors.warning,
  InteractionRule.minor => AppColors.primary,
  _ => AppColors.muted,
};

IconData interactionSeverityIcon(String severity) => switch (severity) {
  InteractionRule.major => Icons.report_gmailerrorred_rounded,
  InteractionRule.moderate => Icons.warning_amber_rounded,
  InteractionRule.minor => Icons.info_outline_rounded,
  _ => Icons.help_outline_rounded,
};

/// Severity paragraph used in every place that shows warnings.
const String interactionDisclaimer =
    'Informational only. This is not medical advice. The checker does not '
    'diagnose, confirm or rule out an interaction, and it does not tell you '
    'to change any medicine. Never stop or change a medicine because of this '
    'app; ask your doctor or pharmacist.';
