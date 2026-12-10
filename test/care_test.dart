import 'package:flutter_test/flutter_test.dart';
import 'package:medtime_plus/models/appointment_model.dart';
import 'package:medtime_plus/models/doctor_model.dart';
import 'package:medtime_plus/models/symptom_log_model.dart';
import 'package:medtime_plus/utils/app_constants.dart';

void main() {
  test('SymptomLog survives a toMap/fromMap round trip', () {
    final log = SymptomLog(
      id: 4,
      profileId: 2,
      medicineId: 9,
      symptom: 'Nausea',
      severity: 4,
      recordedAt: DateTime(2026, 12, 10, 9, 15),
      note: 'About an hour after the morning dose',
      createdAt: DateTime(2026, 12, 10, 9, 20),
    );

    final restored = SymptomLog.fromMap(log.toMap());

    expect(restored.id, 4);
    expect(restored.profileId, 2);
    expect(restored.medicineId, 9);
    expect(restored.symptom, 'Nausea');
    expect(restored.severity, 4);
    expect(restored.recordedAt, DateTime(2026, 12, 10, 9, 15));
    expect(restored.note, 'About an hour after the morning dose');
    expect(restored.createdAt, DateTime(2026, 12, 10, 9, 20));
  });

  test('SymptomLog round trip keeps an entry without a medicine link', () {
    final log = SymptomLog(
      symptom: 'Dizziness',
      severity: 2,
      recordedAt: DateTime(2026, 12, 10, 18, 0),
      createdAt: DateTime(2026, 12, 10, 18, 1),
    );

    final restored = SymptomLog.fromMap(log.toMap());

    expect(restored.medicineId, isNull);
    expect(restored.severity, 2);
  });

  test('Doctor survives a toMap/fromMap round trip', () {
    final doctor = Doctor(
      id: 3,
      profileId: 2,
      name: 'Dr. Sara Hassan',
      specialty: 'Cardiology',
      phone: '+20 100 000 0000',
      note: 'Clinic on Sundays',
      createdAt: DateTime(2026, 12, 10, 10, 0),
    );

    final restored = Doctor.fromMap(doctor.toMap());

    expect(restored.id, 3);
    expect(restored.profileId, 2);
    expect(restored.name, 'Dr. Sara Hassan');
    expect(restored.specialty, 'Cardiology');
    expect(restored.phone, '+20 100 000 0000');
    expect(restored.note, 'Clinic on Sundays');
    expect(restored.isActive, isTrue);
    expect(restored.createdAt, DateTime(2026, 12, 10, 10, 0));
  });

  test('Appointment survives a toMap/fromMap round trip', () {
    final appointment = Appointment(
      id: 8,
      profileId: 2,
      doctorId: 3,
      title: 'Follow-up visit',
      scheduledAt: DateTime(2026, 12, 20, 11, 30),
      note: 'Bring the latest blood test results',
      status: Appointment.scheduled,
      reminderMinutesBefore: 120,
      createdAt: DateTime(2026, 12, 10, 10, 5),
    );

    final restored = Appointment.fromMap(appointment.toMap());

    expect(restored.id, 8);
    expect(restored.profileId, 2);
    expect(restored.doctorId, 3);
    expect(restored.title, 'Follow-up visit');
    expect(restored.scheduledAt, DateTime(2026, 12, 20, 11, 30));
    expect(restored.note, 'Bring the latest blood test results');
    expect(restored.status, Appointment.scheduled);
    expect(restored.reminderMinutesBefore, 120);
    expect(restored.createdAt, DateTime(2026, 12, 10, 10, 5));
  });

  test('Appointment statuses are the supported values', () {
    expect(
      Appointment.statusValues,
      [Appointment.scheduled, Appointment.completed, Appointment.cancelled],
    );
  });

  test('Appointment notification IDs stay outside other ID ranges', () {
    final appointmentId = AppConstants.appointmentNotificationId(7);

    expect(appointmentId, greaterThanOrEqualTo(4000000));
    expect(appointmentId, isNot(
      AppConstants.notificationId(7, 0),
    ));
    expect(appointmentId, isNot(
      AppConstants.refillNotificationId(7),
    ));
    expect(appointmentId, isNot(
      AppConstants.snoozeNotificationId(7, 10),
    ));
    expect(
      AppConstants.appointmentNotificationId(7),
      isNot(AppConstants.appointmentNotificationId(8)),
    );
  });
}
