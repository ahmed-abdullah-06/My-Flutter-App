abstract final class DatabaseTables {
  static const userProfile = 'user_profile';
  static const medicines = 'medicines';
  static const reminders = 'medicine_reminders';
  static const doseLogs = 'dose_logs';

  // Added in schema v2.
  static const vitalsLogs = 'vitals_logs';
  static const symptomLogs = 'symptom_logs';
  static const doctors = 'doctors';
  static const appointments = 'appointments';
  static const interactionRules = 'interaction_rules';
  static const appSettings = 'app_settings';
}
