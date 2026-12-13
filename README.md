# MedTime Plus

**Your Health. Your Schedule. Your Reminder.**

MedTime Plus is an **offline Android** medication reminder and tracking organiser built with Flutter. A user stores local profiles (caregivers can keep one per person), saves medicines with several daily reminder times, receives local notifications, records doses as Taken / Missed / Skipped, reviews history and adherence, monitors stock, and creates an offline PDF health report for a profile and date range. One profile is active at a time, and its medicines, doses, history and statistics are shown throughout the app.

> **Safety boundary:** MedTime Plus is a personal organiser, not a medical professional, prescription service or diagnostic tool. The user enters all medicine details and schedules from instructions they already have. The app never calculates a dose, recommends a medicine, or tells the user how to respond to a missed dose. Reminders are best-effort notifications and are not guaranteed or emergency alerts.

---

## 1. Features

### Mandatory
- Multiple local profiles created on first launch (Splash → Profile Setup → Home).
- Profile manager to add, edit, delete and switch profiles; the active profile is remembered across restarts.
- Home app bar profile switcher; Medicines, History and Statistics only show the active profile's data.
- Add, view, edit and deactivate medicines; name, strength, type, instructions, start/end dates.
- One or more user-entered daily reminder times per medicine.
- Local Android notifications with permission handling and stable IDs.
- Home dashboard with today's doses, statuses, progress, upcoming/pending count and low-stock warnings.
- Mark doses Taken or Skipped; overdue pending doses become Missed after a documented grace window.
- Correct a Missed dose to **Taken late** while preserving the original `scheduled_at` and storing the real `action_at`.
- SQLite persistence across restarts; all core features work offline.
- Searchable, date-filtered dose history.

### Additional
- Statistics screen with `fl_chart` visuals: adherence per medicine, current and best adherence streak, a Monday-to-Sunday heatmap, a 30-day trend line, a dose-breakdown pie chart and daily/7-day summaries.
- Daily and 7-day adherence statistics with taken/missed/skipped counts.
- Stock quantity, unit, dose quantity and low-stock threshold; stock is deducted only for Taken doses inside one transaction.
- Refill overview (Navigation drawer) predicting stock run-out dates, with an informational heads-up notification before the estimated run-out date.
- Vitals log (Navigation drawer) storing blood pressure, blood sugar, heart rate, weight and temperature readings with date, time and note per active profile; readings can be edited or deleted.
- Vitals charts (Navigation drawer) with `fl_chart` 7, 30 and 90 day trends and red highlighting for readings outside general reference bands.
- Symptom journal (Navigation drawer) recording a symptom or side effect with a severity from 1 to 5, an optional linked medicine, date, time and note per active profile.
- Doctors list (Navigation drawer) storing a name, specialty, phone and notes for the active profile.
- Appointments (Navigation drawer) with doctor, date and time, reason, notes and status, plus a local reminder notification ahead of each upcoming appointment.
- Interaction checker (Navigation drawer) with severity-rated warnings for the active profile's medicines from a built-in list of 34 commonly documented interactions, plus a warning dialog before saving a medicine that conflicts with an existing one.
- PDF health report (Navigation drawer) for any saved profile and an inclusive date range: profile details, medicines and schedules, overall and per-medicine adherence, vitals readings and symptom journal entries, rendered on the device with an in-app preview, share sheet and Save / print dialog.
- Active/Completed medicine tabs.
- Confirmation dialogs for deactivating, late corrections and clearing local data.

### Optional / not included
Dark mode, custom notification sounds, medicine photos and CSV/backup export are intentionally out of scope for this release. The dark-appearance setting is shown as informational only. The PDF report is a local export, not a sync or backup feature.

---

## 2. Technology and dependencies

| Package | Purpose |
|---|---|
| Flutter + Dart | Android UI and app logic (Material 3) |
| `sqflite` | SQLite persistence |
| `path` | Database file path |
| `flutter_local_notifications` (23.0.2) | Schedule and show local notifications |
| `timezone` | Timezone-aware `TZDateTime` scheduling |
| `flutter_timezone` | Read the device IANA timezone at startup |
| `fl_chart` (1.3.2) | Bar, line and pie charts on the statistics screen |
| `pdf` (3.13.1) | Build the health report PDF with `pdf` widgets |
| `printing` (5.15.1) | In-app PDF preview, system share sheet and Save / print dialog |
| `cupertino_icons`, `flutter_lints` | Icons and recommended lint rules |

The report embeds two Unicode fonts from `assets/fonts/` so names, medicine names and notes typed in Arabic, Greek or Cyrillic can be drawn: **Noto Sans** (Regular and Bold) and **Noto Sans Arabic** as the fallback. Both are SIL OFL licensed; the licence text ships in `assets/fonts/OFL.txt`. The fonts add about 1.4 MB to the app.

No Firebase, backend, cloud sync, internet permission or online login is used. Sharing or printing a report only hands the finished file to the Android share or print dialog, which may include online targets chosen by the user.

---

## 3. Setup and build

Requirements: Flutter SDK (version per `pubspec.yaml`), Android SDK, Java 17, and a physical Android device for notification testing.

```powershell
flutter pub get
flutter analyze
flutter test
flutter run
```

Clean release build:

```powershell
flutter clean
flutter pub get
flutter analyze
flutter test
flutter build apk --release
```

**Release APK output:**
`build/app/outputs/flutter-apk/app-release.apk`

The release build currently uses the **debug signing key** so it installs directly on a test device. For Play Store distribution, generate a real upload keystore and add a `signingConfigs` block in `android/app/build.gradle.kts`.

> **Build note:** `android/gradle.properties` sets `kotlin.incremental=false` and `kotlin.incremental.android=false`. This machine keeps the project on `D:` but the Pub cache on `C:`; Kotlin's incremental caches cannot span those two roots and the release build failed with a `Could not close incremental caches` error. Full recompilation avoids that cross-drive cache bug. If your environment keeps everything on one drive, these flags are harmless but optional.

---

## 4. Project structure

```text
lib/
  main.dart                     App entry, MaterialApp, 5-destination shell
  models/
    user_model.dart             UserProfile
    medicine_model.dart         Medicine
    reminder_model.dart         Reminder
    dose_log_model.dart         DoseLog
    vitals_log_model.dart       VitalsLog reading
    symptom_log_model.dart      SymptomLog journal entry
    doctor_model.dart           Doctor contact
    appointment_model.dart      Appointment and status values
    interaction_rule_model.dart Interaction rule and severity levels
    interaction_warning_model.dart One matched warning for the checker
  database/
    database_helper.dart        Singleton, schema v4, foreign keys, seed data
    database_tables.dart        Table name constants
    interaction_seed_data.dart  Built-in interaction reference list (34 pairs)
  services/
    profile_service.dart        Local profiles, active profile id, clear data
    profile_session.dart        Active profile holder and change notifications
    medicine_service.dart       Medicine CRUD and transactional save with reminders
    reminder_service.dart       Reminder queries
    notification_service.dart   Timezone, permissions, schedule/cancel/reschedule
    dose_service.dart           Dose generation, reconciliation, Taken/Skipped/stock
    statistics_service.dart     Adherence, per-medicine, streak, heatmap and trend metrics
    history_service.dart        Date-filtered joined dose history
    refill_service.dart         Run-out prediction and refill notification refresh
    vitals_service.dart         Profile-scoped vitals CRUD and date-range queries
    symptom_service.dart        Profile-scoped symptom journal CRUD
    doctor_service.dart         Profile-scoped doctor CRUD
    appointment_service.dart    Appointment CRUD and reminder scheduling
    interaction_service.dart    Offline medicine interaction checks
    report_service.dart         Profile/date-range report data, PDF layout, share/save
  screens/
    splash_screen.dart          Init, profile check, routing
    profile_setup_screen.dart   First-launch profile form and permission rationale
    home_screen.dart            Dashboard and dose actions
    add_medicine_screen.dart    Add/Edit form with validation
    medicines_screen.dart       Active/Completed list and search
    medicine_details_screen.dart
    history_screen.dart         Date filter, search, late correction
    statistics_screen.dart      fl_chart dashboard: streak, heatmap, trend, per medicine
    refill_overview_screen.dart Predicted run-out dates and refill status
    vitals_screen.dart          Vitals list with add, edit and delete
    vitals_log_form_screen.dart Add/Edit vitals reading with date, time and note
    vitals_charts_screen.dart   fl_chart 7/30/90 day trends and out-of-range highlights
    symptoms_screen.dart        Symptom journal list with add, edit and delete
    symptom_log_form_screen.dart Add/Edit symptom with severity, medicine, date and note
    doctors_screen.dart         Doctor contact list with add, edit and delete
    doctor_form_screen.dart     Add/Edit doctor name, specialty, phone and notes
    appointments_screen.dart    Upcoming and past appointments with status actions
    appointment_form_screen.dart Add/Edit appointment, status and reminder lead time
    interaction_checker_screen.dart Severity-grouped warnings for active medicines
    report_screen.dart          Profile and date-range choice for the PDF report
    report_preview_screen.dart  Rendered PDF with Share and Save / print actions
    profile_screen.dart         Active profile, permission status, clear data, About
    profile_manager_screen.dart Add, edit, delete and switch local profiles
  widgets/
    app_header.dart             Shared AppBar
    app_drawer.dart             Navigation drawer
    profile_switcher.dart       Home app bar chip and profile bottom sheet
    profile_form_dialog.dart    Shared add/edit profile form
    vital_style.dart            Vitals icons and accent colours
    interaction_warning_tile.dart Severity-coloured warning card
    interaction_warning_dialog.dart Save-anyway warning shown from Add medicine
  routes/
    app_routes.dart             Named route constants
  utils/
    app_colors.dart             Blueprint colour palette
    app_theme.dart              Material 3 theme
    app_constants.dart          Stable notification IDs, grace window, limits
    vital_reference.dart        General vitals reference bands and formatting
    interaction_matcher.dart    Name/alias matching, warning severity sorting
    interaction_severity.dart   Severity labels, colours and disclaimer text
test/
  widget_test.dart              Navigation shell smoke test
  statistics_test.dart          Adherence, per-day and streak calculations
  app_constants_test.dart       Stable ID uniqueness
  model_test.dart               Model mapping round trips
  vitals_test.dart              Vitals model round trip and reference ranges
  care_test.dart                Symptom, doctor and appointment model/ID tests
  interaction_test.dart         Matcher, seed list, severity order and model tests
  report_test.dart              Date/number formatting, file names, PDF rendering
android/app/src/main/res/raw/keep.xml   Keeps notification icon in release builds
assets/fonts/                   Noto Sans + Noto Sans Arabic (SIL OFL) for the PDF
```

Architecture follows **Screen → Service → DatabaseHelper → SQLite**. Screens never contain SQL.

---

## 5. Database design

Database file: `medtime_plus.db`. Foreign keys are enabled with `PRAGMA foreign_keys = ON`. Schema version 4.

### `user_profile`
| Column | Type | Notes |
|---|---|---|
| id | INTEGER PRIMARY KEY | One row per local profile |
| name | TEXT NOT NULL | Display name |
| email | TEXT NULL | Optional |
| age | INTEGER NULL | Optional |
| relation | TEXT NULL | Optional, e.g. self, parent, child |
| emergency_contact | TEXT NULL | Optional |
| blood_group | TEXT NULL | Optional |
| created_at | TEXT NOT NULL | ISO 8601 |

The active profile id is stored in `app_settings` under `active_profile_id`.
New installations and upgrades keep all existing rows; the first profile
becomes active when no setting exists.

### `medicines`
| Column | Type | Notes |
|---|---|---|
| id | INTEGER PRIMARY KEY AUTOINCREMENT | Medicine ID |
| profile_id | INTEGER NOT NULL DEFAULT 1 | Owning profile (logical link) |
| medicine_name | TEXT NOT NULL | User entered |
| strength, medicine_type, instructions | TEXT | User entered |
| start_date, end_date | TEXT | ISO 8601 |
| stock_quantity, dose_quantity, low_stock_threshold | REAL | Optional |
| stock_unit | TEXT | e.g. tablets, ml |
| is_active | INTEGER NOT NULL DEFAULT 1 | 1 active, 0 deactivated |
| created_at | TEXT NOT NULL | ISO 8601 |

### `medicine_reminders`
| Column | Type | Notes |
|---|---|---|
| id | INTEGER PRIMARY KEY AUTOINCREMENT | Row ID |
| medicine_id | INTEGER NOT NULL | FK → medicines(id), ON DELETE CASCADE |
| reminder_time | TEXT NOT NULL | `HH:mm` local time |
| is_enabled | INTEGER NOT NULL DEFAULT 1 | 1 enabled |
| notification_id | INTEGER UNIQUE | Stable ID = `medicineId * 100 + index` |

### `dose_logs`
| Column | Type | Notes |
|---|---|---|
| id | INTEGER PRIMARY KEY AUTOINCREMENT | Log ID |
| profile_id | INTEGER NOT NULL DEFAULT 1 | Copied from the owning medicine |
| medicine_id | INTEGER NOT NULL | FK → medicines(id), ON DELETE CASCADE |
| scheduled_at | TEXT NOT NULL | Original scheduled time |
| action_at | TEXT NULL | Real time of user action |
| status | TEXT NOT NULL | `pending`, `taken`, `missed`, `skipped` |
| quantity_taken | REAL NULL | Recorded amount |
| UNIQUE | (medicine_id, scheduled_at) | Prevents duplicate doses |

### `vitals_logs`
| Column | Type | Notes |
|---|---|---|
| id | INTEGER PRIMARY KEY AUTOINCREMENT | Reading ID |
| profile_id | INTEGER NOT NULL DEFAULT 1 | Owning profile (logical link) |
| recorded_at | TEXT NOT NULL | ISO 8601 date and time entered by the user |
| vital_type | TEXT NOT NULL | `blood_pressure`, `blood_glucose`, `heart_rate`, `weight`, `temperature` |
| value | REAL NOT NULL | Primary value; systolic for blood pressure |
| secondary_value | REAL NULL | Diastolic for blood pressure |
| unit | TEXT NULL | Unit captured with the reading |
| note | TEXT NULL | Optional user note |
| created_at | TEXT NOT NULL | ISO 8601 |

### `symptom_logs`
| Column | Type | Notes |
|---|---|---|
| id | INTEGER PRIMARY KEY AUTOINCREMENT | Entry ID |
| profile_id | INTEGER NOT NULL DEFAULT 1 | Owning profile (logical link) |
| medicine_id | INTEGER NULL | Optional FK → medicines(id), ON DELETE SET NULL |
| dose_log_id | INTEGER NULL | Optional FK → dose_logs(id), ON DELETE SET NULL |
| symptom | TEXT NOT NULL | User entered symptom or side effect |
| severity | INTEGER NULL | User rating, 1–5 in the UI |
| recorded_at | TEXT NOT NULL | ISO 8601 date and time entered by the user |
| note | TEXT NULL | Optional user note |
| created_at | TEXT NOT NULL | ISO 8601 |

### `doctors`
| Column | Type | Notes |
|---|---|---|
| id | INTEGER PRIMARY KEY AUTOINCREMENT | Doctor ID |
| profile_id | INTEGER NOT NULL DEFAULT 1 | Owning profile (logical link) |
| name | TEXT NOT NULL | Doctor name |
| specialty, phone, email, clinic, address | TEXT NULL | Optional contact details |
| note | TEXT NULL | Optional notes |
| is_active | INTEGER NOT NULL DEFAULT 1 | Reserved for future archiving |
| created_at | TEXT NOT NULL | ISO 8601 |

### `appointments`
| Column | Type | Notes |
|---|---|---|
| id | INTEGER PRIMARY KEY AUTOINCREMENT | Appointment ID |
| profile_id | INTEGER NOT NULL DEFAULT 1 | Owning profile (logical link) |
| doctor_id | INTEGER NULL | Optional FK → doctors(id), ON DELETE SET NULL |
| title | TEXT NOT NULL | Reason for the appointment |
| scheduled_at | TEXT NOT NULL | ISO 8601 date and time |
| location | TEXT NULL | Reserved; not used by the current UI |
| note | TEXT NULL | Optional notes |
| status | TEXT NOT NULL | `scheduled`, `completed` or `cancelled` |
| reminder_minutes_before | INTEGER NULL | Lead time for the local reminder |
| created_at | TEXT NOT NULL | ISO 8601 |

### `interaction_rules`
| Column | Type | Notes |
|---|---|---|
| id | INTEGER PRIMARY KEY AUTOINCREMENT | Rule ID |
| medicine_id | INTEGER NULL | Optional FK → medicines(id), ON DELETE CASCADE (user-created rules) |
| medicine_name | TEXT NULL | Pipe-separated name/alias list, e.g. `paracetamol|panadol` |
| interacting_medicine_id | INTEGER NULL | Optional FK → medicines(id), ON DELETE SET NULL |
| interacting_medicine_name | TEXT NULL | Pipe-separated name/alias list |
| interacting_substance | TEXT NULL | Reserved for free-text substances such as alcohol |
| severity | TEXT NOT NULL DEFAULT 'moderate' | `minor`, `moderate` or `major` |
| description | TEXT NOT NULL | Neutral description of the documented interaction |
| source | TEXT NULL | `Built-in reference list` for seeded rows |
| is_active | INTEGER NOT NULL DEFAULT 1 | Inactive rules are ignored |
| is_seeded | INTEGER NOT NULL DEFAULT 0 | 1 for the built-in list |
| created_at | TEXT NOT NULL | ISO 8601 |

A partial unique index on `(medicine_name, interacting_medicine_name)` where
`is_seeded = 1` keeps repeated seeding safe. The 34 built-in entries are
inserted on first run (fresh install or v4 upgrade) and are kept when local
data is cleared.

**Relationships:** each profile owns its medicines, reminders and dose logs; one medicine has many reminders and many dose logs. Each profile also owns its vitals readings, symptom journal entries, doctors and appointments. Removing a doctor or medicine keeps the related entry and clears the optional link. Deactivating a medicine stops future reminders but preserves history. Deleting one profile removes that profile's medicines, records, vitals, journal entries, doctors, appointments and any user-created interaction rules in one transaction and keeps at least one profile. The built-in interaction reference list is shared, not profile-scoped. Clearing local data deletes user records and keeps the built-in interaction list in one transaction.

---

## 6. Notification behaviour

- The plugin version is pinned in `pubspec.lock` (**23.0.2**). Android setup follows that version's README: `POST_NOTIFICATIONS`, `VIBRATE`, `RECEIVE_BOOT_COMPLETED` and `SCHEDULE_EXACT_ALARM` permissions; `ScheduledNotificationReceiver` and `ScheduledNotificationBootReceiver` are declared; desugaring is enabled; `compileSdk = 37`.
- `android/app/src/main/res/raw/keep.xml` keeps `ic_notification` so release resource shrinking cannot remove the icon.
- **Timezone:** `flutter_timezone` supplies the device IANA zone and `tz.setLocalLocation(...)` is called before scheduling. Without this, `timezone` defaults to UTC and daily alarms fire at the wrong local hour. If detection fails, `Africa/Cairo` is used as a documented fallback. After a timezone change, reopening the app rebuilds all schedules.
- **Permissions:** requested at profile setup and when saving a reminder, with an explanation. Profile → Notifications shows the current status; if denied, tapping opens Android notification settings. The app still works with permission denied, but no reminders will be shown.
- **Exact alarms:** `requestExactAlarmsPermission()` is used where available. If not granted, the app falls back to `inexactAllowWhileIdle` and the status reads "approximate timing". Android battery optimisation, Doze and manufacturer restrictions can delay or suppress delivery.
- **Stable IDs:** notification ID = `medicineId * 100 + reminder index` (max 99 times per medicine). Editing a medicine cancels the whole reserved ID range before rescheduling, so no stale alarm remains.
- **Reboot:** the plugin boot receiver restores schedules. This must be verified on a physical device; restoration behaviour depends on the device and plugin version.
- `rescheduleAllReminders()` runs at startup and rebuilds every active schedule, which also repairs alarms after edits, reboots and timezone changes.
- **Refill heads-up:** `RefillService` supplies the predicted run-out date and `NotificationService` schedules it on a separate `refill_reminders` channel. It fires at 09:00 three days before the estimate; if that lead moment has already passed but the run-out day is not over, a fallback delay of 30 minutes is used. Refill IDs are `3,000,000 + medicineId`, outside the reminder and snooze ranges. Schedules are refreshed after startup, medicine save/create, a Taken or Taken-late dose (stock deduction), deactivation and profile deletion.
- **Appointment reminders:** `AppointmentService` schedules one reminder on the `appointment_reminders` channel for each `scheduled` appointment in the future. The lead time is chosen in the form (10 minutes, 30 minutes, 1 hour, 2 hours or 1 day; default 1 hour). If the lead moment has already passed but the appointment is still ahead, a fallback of 1 minute is used. Saving, editing, changing status or deleting an appointment cancels the old notification first. Appointment IDs are `4,000,000 + appointmentId`, outside the reminder, snooze and refill ranges. Because `rescheduleAllReminders()` cancels every app notification, `AppointmentService.rescheduleAll()` runs after it at startup and after profile deletion.

---

## 7. Business rules

- **Profile scoping:** Medicines, today's doses, history and statistics are read for the active profile only. The active id is stored in `app_settings`, restored at startup, and switching profiles refreshes every open screen. Notification schedules are rebuilt for **all** profiles so reminders still fire for family members who are not currently selected.
- **Dose generation:** on Home load, one `pending` row is created per enabled reminder of an active medicine whose start/end range includes today, for every profile. `ConflictAlgorithm.ignore` plus the UNIQUE key prevents duplicates.
- **Overdue rule:** a pending dose becomes `Missed` only after **60 minutes** past its scheduled time (`AppConstants.overdueGrace`), when the app next prepares today's doses. Future pending doses are never converted.
- **Late Taken:** a pending dose inside the grace window can be marked Taken normally. A Missed dose can be converted to Taken from Home or History using **Taken late**: `scheduled_at` is unchanged, `action_at` is the real time, and stock is deducted once inside a transaction.
- **Double action prevention:** updates use `WHERE id = ? AND status = ?`, so the same scheduled dose cannot be recorded twice.
- **Stock:** deducted only for Taken (including Taken late). Skipped and Missed never deduct. Stock units and dose quantity are checked in the form; negative stock is rejected.
- **Refill forecast:** the overview lists the active profile's active medicines and predicts when stock runs out from `stock_quantity`, `dose_quantity` and the saved schedule. Fixed times respect selected weekdays, interval schedules repeat within each day, and doses already past today are not counted again. The forecast stops at the course end date and is capped at one year. As-needed medicines are skipped unless recorded Taken doses in the last 30 days provide an observed daily usage rate. Missing stock or dose quantity shows **"Not tracked"** instead of inventing a date.
- **Adherence:** `taken / (taken + missed + skipped) * 100`. Future pending doses are excluded. If there is no completed dose, the UI shows **"No dose data yet"** instead of dividing by zero.
- **Adherence by medicine:** the same formula grouped by `medicine_id` over the last 30 days, ordered best adherence first. Medicines with no completed dose in the window are omitted because there is nothing to divide by.
- **Streaks:** a streak day has at least one completed dose and **all** completed doses were Taken; a Missed or Skipped dose breaks it. Days without completed doses are skipped rather than counted, so a weekday-only medicine is not penalised on its off days. The current streak walks back from today; the best streak scans the profile's full history. The pure calculation is `StatisticsService.computeStreak` and is unit tested.
- **Weekly heatmap:** the current calendar week (Monday–Sunday) with one cell per day, coloured green at 100%, amber at 50–99%, red below 50% and grey when no dose was completed. Future days and days without completed doses stay grey.
- **30-day trend:** daily adherence for the last 30 days including today. Days without completed doses leave a gap in the line instead of plotting an invented 0%.
- **Statistics scoping:** every metric query filters `dose_logs.profile_id` to the active profile, so switching profiles refreshes the whole dashboard.
- **Vitals:** readings are saved in `vitals_logs` with the active profile id, the entered date/time and an optional note; blood pressure stores systolic in `value` and diastolic in `secondary_value`. The list, edit and delete actions are scoped to the active profile. Chart ranges are 7, 30 or 90 days including today, filtered by `recorded_at`.
- **Vitals reference bands:** general bands (blood pressure 90–140/60–90 mmHg, blood sugar 70–140 mg/dL, heart rate 60–100 bpm, temperature 36.1–37.2 °C) only highlight readings in the UI. Weight has no built-in band because it depends on the person. Bands are not personalised targets and the app never diagnoses or recommends treatment.
- **Symptom journal:** entries are stored in `symptom_logs` with the active profile id, a required symptom, a user-chosen severity from 1 to 5, the entered date/time and an optional note. A medicine can be linked for context; deleting that medicine clears the link without deleting the entry. The journal is a personal record and is never interpreted as a diagnosis or a side-effect verdict.
- **Doctors:** contact records are scoped to the active profile. Deleting a doctor keeps linked appointments and clears their `doctor_id`; the appointment itself is not removed.
- **Appointments:** entries store the doctor link, reason (`title`), date/time, optional notes and a status of `scheduled`, `completed` or `cancelled`. Only scheduled appointments in the future receive a reminder. Changing status or deleting an appointment cancels the pending reminder immediately, and startup/profile deletion rebuild the schedules so no stale alarm remains.
- **Interaction checker:** `InteractionService` reads only the active profile's active medicines and the active rules in `interaction_rules`. Matching is offline and name-based: each side of a rule is a pipe-separated alias list, normalised to lowercase words, and a medicine matches when a whole alias appears in its name (so `Panadol 500 mg` matches `panadol`). Warnings are grouped as **Major**, **Moderate** or **Minor**; the same two medicines never produce a duplicate for one rule. `Add medicine` runs the same check before saving and asks the user to cancel or save anyway. The list is short, is not verified against a live drug database, and never diagnoses, ranks urgency, changes a medicine or replaces a doctor or pharmacist. The same "informational only, not medical advice" disclaimer appears on the checker screen and in the save dialog.
- **PDF health report:** `ReportService` loads one profile (active or not) and an inclusive start/end date range, then passes the range to `StatisticsService`, `VitalsService` and `SymptomService` with an end-exclusive bound (`end + 1 day`). Adherence counts only Taken, Missed and Skipped doses; pending future doses are excluded. Vitals and symptoms are limited to the chosen period. The medicine section is a **current** snapshot for that profile, including completed medicines and their enabled reminder times, not a reconstruction of the schedule on each past day. The PDF is laid out with `pdf` widgets (A4, page header/footer, generated-at time, page numbers) and rendered entirely on the device with the bundled Noto fonts; nothing is uploaded. The preview uses `PdfPreview`; **Share** calls `Printing.sharePdf` and **Save / print** calls `Printing.layoutPdf`, which lets Android store the file with "Save as PDF". The app does not keep its own copy. The report summarises the user's records and is informational only: it is not a diagnosis, prescription, official medical record or proof that a dose was taken.

---

## 8. Testing

### Automated (run with `flutter test`)
- Navigation shell smoke test.
- Adherence formula, zero-data handling, per-medicine and per-day adherence.
- Streak rules: consecutive fully-taken days, neutral days without completed doses, Missed/Skipped breaks, today without data, best longer than current, future entries ignored and empty history.
- Stable notification ID generation and non-collision (including refill IDs).
- Refill prediction for fixed times, weekdays, interval schedules, as-needed history, course end and missing stock.
- Model `toMap`/`fromMap` round trips for all four records.
- Vitals model round trip, reference-band checks and fallback labels for unknown vital types.
- Symptom, doctor and appointment model round trips, appointment status values and appointment notification ID ranges.
- Interaction matching: normalisation, brand aliases, whole-word matching, inactive rules, self-conflicts, severity ordering, the add-medicine candidate filter, seed-list size/shape/uniqueness and the rule model round trip. Pure unit tests; no database or platform channels needed.
- Report helpers and PDF output: date/time and decimal formatting, inclusive day counts, safe file names (including non-Latin names), a full report with medicines, adherence and tables, an empty report, a long multi-page report, and a report containing Arabic names, medicine names and notes. PDF assertions check the `%PDF-` signature and size; no platform channels are used.

### Manual checklist (run on a physical Android device)
- [ ] First launch shows Splash → Profile Setup → Home; the first profile survives restart.
- [ ] Add a second profile, switch with the Home app bar switcher, and confirm Medicines, History and Statistics only show that profile's data.
- [ ] Edit a profile, delete a non-active profile, and confirm its medicines and history are removed.
- [ ] The last remaining profile cannot be deleted.
- [ ] Active profile survives a restart and is shown by name in the Home app bar.
- [ ] Add medicine with multiple times; reject empty name, bad numbers, end before start.
- [ ] Edit a medicine and confirm only the new time fires (old cancelled).
- [ ] Deactivate a medicine; history remains; reminders stop.
- [ ] Grant permission; receive a near-future test notification.
- [ ] Deny permission; app still works and Profile shows "Off" with a settings shortcut.
- [ ] Force-close and reopen; profile, medicines, reminders, doses persist.
- [ ] Airplane mode: all core screens work.
- [ ] Today's doses appear once; duplicate generation prevented.
- [ ] Taken deducts stock and stores action time; Skipped/Missed do not.
- [ ] Late Taken keeps the original scheduled time.
- [ ] Low-stock warning appears at and below the threshold.
- [ ] Refill overview opens from the drawer and shows run-out dates for the active profile only.
- [ ] Editing stock or the schedule changes the predicted run-out date and refreshes the refill heads-up.
- [ ] An as-needed medicine appears only after a Taken dose; a scheduled medicine without stock shows "Not tracked".
- [ ] History filters (Today, 7 days, 30 days, custom date) and name search.
- [ ] Statistics: mixed statuses, zero-data message, future pending excluded.
- [ ] Statistics shows per-medicine bars, current/best streak, this week's heatmap and the 30-day trend, and all values change when the active profile is switched.
- [ ] Vitals opens from the drawer, saves a reading with date, time and note, and edits and deletes it.
- [ ] Blood pressure stores systolic and diastolic; weight and temperature keep one decimal.
- [ ] Vitals charts switch between 7, 30 and 90 days and red-flag out-of-range readings while weight shows no band.
- [ ] Symptom journal opens from the drawer, saves a symptom with severity 1–5, date, time, note and an optional medicine, then edits and deletes it.
- [ ] Deleting a linked medicine keeps its journal entries and clears the medicine link.
- [ ] Doctors opens from the drawer, saves name, specialty, phone and notes, then edits and deletes a doctor.
- [ ] Appointments opens from the drawer, saves doctor, date, time, reason, notes and status, and groups upcoming and past entries.
- [ ] A reminder notification fires at the chosen lead time before a scheduled appointment; cancelling or deleting it prevents the alarm.
- [ ] Switching profiles shows only that profile's journal entries, doctors and appointments.
- [ ] Interaction checker opens from the drawer and lists severity-grouped warnings for the active profile's active medicines only.
- [ ] Adding a medicine that conflicts with an existing active one shows the warning dialog; Cancel does not save and Save anyway does.
- [ ] The checker screen and the save dialog both show the "informational only, not medical advice" disclaimer.
- [ ] Renaming an existing medicine to a conflicting name warns; editing its stock does not re-prompt.
- [ ] Health report opens from the drawer, lists every saved profile (including a non-active one), and accepts the presets and a custom date range.
- [ ] Preview renders profile details, medicines and schedules, overall and per-medicine adherence, vitals, symptoms and the informational disclaimer.
- [ ] Empty sections show a note instead of an empty table; a single-day range shows "1 day".
- [ ] Share opens the Android share sheet with a `.pdf` file, and Save / print → "Save as PDF" stores a readable file.
- [ ] Changing the profile or period changes the report, and vitals/symptoms outside the period are excluded.
- [ ] A profile or medicine with Arabic text renders correctly in the preview and the saved PDF.
- [ ] Reboot restoration (if configured on the test device).
- [ ] `flutter analyze` clean; `flutter build apk --release` installs and runs.

---

## 9. Known limitations

- Local profiles on one device; no accounts, cloud backup or sync. Uninstalling or clearing app data removes all records.
- SQLite data is local but **not encrypted**.
- Notification delivery depends on Android permission, exact-alarm access, battery optimisation and device maker restrictions; exact delivery is not guaranteed.
- If the timezone cannot be detected, `Africa/Cairo` is used; changing zone requires reopening the app to rebuild schedules.
- Reboot restoration depends on the device and plugin behaviour; verify before relying on it.
- Adherence reflects recorded actions and cannot verify that medicine was actually taken.
- Refill estimates depend on the stock and dose quantities the user enters and on doses recorded as Taken; real-world supply changes are not detected automatically.
- Appointment reminders are informational only; they do not confirm attendance or check whether a visit actually happened.
- The symptom journal stores what the user enters and never interprets a symptom, judges a cause or gives medical advice. Severity is the user's own 1–5 rating.
- The interaction checker covers 34 commonly documented pairs in a built-in list. It is not exhaustive, matches medicine names and a limited set of brand aliases, and does not check food, alcohol, doses, allergies, conditions or inactive medicines. Absence of a warning does not mean a combination is safe.
- The PDF report reflects records as entered at the moment it is created. It cannot verify that a dose was taken, does not interpret symptoms or readings, and is not a diagnosis, prescription or official medical record. Its medicine section is the current profile snapshot, so past schedule changes are not reconstructed. Sharing or printing sends the file to whatever app or printer the user picks, and the app keeps no copy.
- The report embeds Noto Sans and Noto Sans Arabic (about 1.4 MB) so non-Latin names render; the Arabic text is reordered for right-to-left display, and very complex scripts or emoji outside those fonts appear as placeholders.
- Dark mode, medicine photos and CSV/backup export are not implemented.
- Release APK is debug-signed (see §3).

---

## 10. Submission notes

The following artefacts accompany the source and release APK: SQLite schema explanation (§5), ER diagram, use-case diagram, application flowchart, UI screenshots, project report, presentation slides, completed testing checklist (§8) and a short demo covering medicine entry → reminder → dose action → history → statistics → PDF health report.

Suggested report chapters: Introduction, Problem Statement, Objectives, Scope, Requirements, Hardware/Software, Architecture, Use Case Diagram, Flowchart, Database Design & ER Diagram, UI Screens, Implementation, Testing & Results, Limitations, Conclusion & Future Enhancements.
