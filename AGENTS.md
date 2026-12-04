# AGENTS.md

MedTime Plus: offline Flutter app (`medtime_plus`, Dart ^3.13.7). `README.md` is the de facto spec; there are no CI workflows, task runner, codegen, or existing instruction files.

## Verify

```powershell
flutter pub get
flutter analyze
flutter test
flutter build apk --release   # build/app/outputs/flutter-apk/app-release.apk
```

- Focus a test with `flutter test test/statistics_test.dart` (also `model_test.dart`, `app_constants_test.dart`, `widget_test.dart`).
- `flutter analyze` excludes all platform folders; only `lib/` and `test/` are linted.
- Needs Android SDK + Java 17. Notification and reboot behaviour needs a physical Android device; `flutter test` and `flutter analyze` pass headless (verified).

## Wiring

- `lib/main.dart` → `SplashScreen` → `ProfileSetupScreen` on first launch → `AppShell` (IndexedStack of 5 tabs). Only profile setup, add-medicine and the profile manager use named routes (`lib/routes/app_routes.dart`); tab changes go through `AppNavigationScope`, not `Navigator`.
- `ProfileSession.instance` holds the active profile id/name, persists it via `ProfileService.setActiveProfileId` (`app_settings.active_profile_id`), and notifies screens. Data screens listen to it; services default to `ProfileSession.instance.activeId`.
- Screen → Service → `DatabaseHelper` → SQLite. Screens never contain SQL; put data logic in `lib/services/`.
- `DatabaseHelper.instance` is a singleton over `medtime_plus.db` (schema v3, `PRAGMA foreign_keys = ON`). `onCreate` and `onUpgrade` share the same schema; for future changes bump `_databaseVersion` and extend the matching `_upgradeToVn` with idempotent column adds.
- Only `android/` is customized. `ios/`, `web/`, `linux/`, `macos/`, `windows/` are untouched Flutter template output — don't look for app logic there.

## Gotchas

- Notification ID = `medicineId * 100 + index`, max 99 reminders per medicine. After an edit, cancel `AppConstants.notificationIdsForMedicine(id)` (it also covers legacy DB IDs) before rescheduling.
- `NotificationService` sets `tz.setLocalLocation` from `flutter_timezone` before scheduling; with the `timezone` default of UTC, daily alarms fire at the wrong local hour. Fallback zone is `Africa/Cairo`. Startup calls `rescheduleAllReminders()`; invoke it after timezone/permission changes. Scheduling is Android-gated in `SplashScreen`.
- Profile scoping: reads default to the active profile. `NotificationService.rescheduleAllReminders()` must keep using `getMedicines(allProfiles: true)` so inactive profiles still get reminders. Deleting a profile must cancel/reschedule notifications and keep at least one profile.
- Dose rules live in `DoseService`: `UNIQUE(medicine_id, scheduled_at)` + `ConflictAlgorithm.ignore` prevents duplicates; pending doses older than `AppConstants.overdueGrace` (60 min) become Missed only when Home prepares today; Taken and Taken-late deduct stock in one transaction with a status-guarded update, Skipped/Missed never deduct. Late corrections keep `scheduled_at` and record real `action_at`.
- `widget_test.dart` passes `enableHomeData: false` to `AppShell` to skip Home's DB work; keep that flag in shell tests. Other tabs still start DB/notification futures, so mock platform channels before adding real interaction assertions.
- Release APK is debug-signed; a real signing config in `android/app/build.gradle.kts` is still TODO.
- `android/gradle.properties` disables Kotlin incremental compilation because the project is on `D:` while the Pub cache is on `C:`; re-enabling it breaks release builds unless both move to one drive. `android/app/src/main/res/raw/keep.xml` preserves `ic_notification` through release shrinking.
- Product boundary: the app never calculates doses, recommends medicines, or advises on missed doses. Reminders are informational only — don't add medical logic or guaranteed-alert claims.

## Constraints

- Flutter app, SQLite only (sqflite), no cloud or Firebase
- Keep the existing structure: lib/models, lib/database, lib/services, lib/screens, lib/widgets
- Put each feature in its own files; do not rewrite unrelated code
- Run flutter analyze after changes
