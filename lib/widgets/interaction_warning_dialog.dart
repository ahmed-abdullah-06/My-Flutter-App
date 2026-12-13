import 'package:material_ui/material_ui.dart';

import '../models/interaction_warning_model.dart';
import '../utils/app_colors.dart';
import '../utils/interaction_severity.dart';
import 'interaction_warning_tile.dart';

/// Shows the warnings found for a medicine about to be saved.
///
/// Returns `true` when the user chooses to save anyway. Choosing Cancel or
/// dismissing the dialog returns `false`; the medicine is not saved by this
/// dialog itself.
Future<bool> showInteractionWarningDialog(
  BuildContext context, {
  required List<InteractionWarning> warnings,
}) async {
  final result = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      icon: const Icon(
        Icons.warning_amber_rounded,
        color: AppColors.warning,
        size: 28,
      ),
      title: Text(
        warnings.length == 1
            ? 'Possible interaction'
            : '${warnings.length} possible interactions',
      ),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 440, maxHeight: 380),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'The medicine you entered may interact with an active '
                'medicine in this profile. Review the warning before saving.',
                style: TextStyle(fontSize: 13, height: 1.35),
              ),
              const SizedBox(height: 12),
              for (var index = 0; index < warnings.length; index++) ...[
                if (index > 0) const SizedBox(height: 8),
                InteractionWarningTile(warning: warnings[index]),
              ],
              const SizedBox(height: 12),
              const Text(
                interactionDisclaimer,
                style: TextStyle(
                  color: AppColors.muted,
                  fontSize: 11.5,
                  height: 1.35,
                ),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, true),
          child: const Text('Save anyway'),
        ),
      ],
    ),
  );
  return result ?? false;
}
