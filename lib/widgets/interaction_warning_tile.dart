import 'package:material_ui/material_ui.dart';

import '../models/interaction_warning_model.dart';
import '../utils/app_colors.dart';
import '../utils/interaction_severity.dart';

/// One severity-coloured interaction warning, used by the checker screen and
/// the add-medicine dialog.
class InteractionWarningTile extends StatelessWidget {
  const InteractionWarningTile({super.key, required this.warning});

  final InteractionWarning warning;

  @override
  Widget build(BuildContext context) {
    final color = interactionSeverityColor(warning.severity);
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 11, 12, 12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.24)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                interactionSeverityIcon(warning.severity),
                size: 15,
                color: color,
              ),
              const SizedBox(width: 6),
              Text(
                '${interactionSeverityLabel(warning.severity)} severity',
                style: TextStyle(
                  color: color,
                  fontWeight: FontWeight.w800,
                  fontSize: 11,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              _MedicinePill(name: warning.medicineName),
              const Icon(
                Icons.close_rounded,
                size: 13,
                color: AppColors.muted,
              ),
              _MedicinePill(name: warning.interactingMedicineName),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            warning.description,
            style: const TextStyle(
              color: AppColors.text,
              fontSize: 12.5,
              height: 1.35,
            ),
          ),
        ],
      ),
    );
  }
}

class _MedicinePill extends StatelessWidget {
  const _MedicinePill({required this.name});

  final String name;

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(maxWidth: 220),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(7),
        border: Border.all(color: const Color(0xFFE0E6F0)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.medication_outlined,
            size: 12,
            color: AppColors.muted,
          ),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              name,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: AppColors.text,
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
