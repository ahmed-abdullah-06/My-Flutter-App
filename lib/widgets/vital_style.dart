import 'package:material_ui/material_ui.dart';

import '../utils/app_colors.dart';

/// Icon and accent colour for a vitals type key.
IconData vitalIcon(String key) => switch (key) {
  'blood_pressure' => Icons.favorite_outline,
  'blood_glucose' => Icons.water_drop_outlined,
  'heart_rate' => Icons.monitor_heart_outlined,
  'weight' => Icons.monitor_weight_outlined,
  'temperature' => Icons.thermostat_outlined,
  _ => Icons.insights_outlined,
};

Color vitalColor(String key) => switch (key) {
  'blood_pressure' => AppColors.primary,
  'blood_glucose' => AppColors.warning,
  'heart_rate' => AppColors.error,
  'weight' => AppColors.success,
  'temperature' => const Color(0xFFE07A3B),
  _ => AppColors.muted,
};
