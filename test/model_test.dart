import 'package:flutter_test/flutter_test.dart';
import 'package:medtime_plus/models/dose_log_model.dart';
import 'package:medtime_plus/models/medicine_model.dart';
import 'package:medtime_plus/models/reminder_model.dart';
import 'package:medtime_plus/models/user_model.dart';

void main() {
  test('Medicine survives a toMap/fromMap round trip', () {
    final medicine = Medicine(
      id: 3,
      name: 'Vitamin D',
      strength: '1000 IU',
      type: 'Tablet',
      instructions: 'After breakfast',
      startDate: DateTime(2026, 1, 1),
      endDate: DateTime(2026, 12, 31),
      stockQuantity: 20.5,
      stockUnit: 'tablets',
      doseQuantity: 1,
      lowStockThreshold: 5,
      isActive: false,
      createdAt: DateTime(2026, 1, 1, 9),
    );

    final restored = Medicine.fromMap(medicine.toMap());

    expect(restored.id, 3);
    expect(restored.name, 'Vitamin D');
    expect(restored.strength, '1000 IU');
    expect(restored.startDate, DateTime(2026, 1, 1));
    expect(restored.endDate, DateTime(2026, 12, 31));
    expect(restored.stockQuantity, 20.5);
    expect(restored.doseQuantity, 1);
    expect(restored.isActive, isFalse);
    expect(restored.createdAt, DateTime(2026, 1, 1, 9));
  });

  test('Reminder keeps notification id and enabled flag', () {
    final reminder = Reminder(
      id: 2,
      medicineId: 1,
      reminderTime: '08:30',
      isEnabled: false,
      notificationId: 105,
    );
    final restored = Reminder.fromMap(reminder.toMap());

    expect(restored.medicineId, 1);
    expect(restored.reminderTime, '08:30');
    expect(restored.isEnabled, isFalse);
    expect(restored.notificationId, 105);
  });

  test('DoseLog keeps scheduled and action times separate', () {
    final dose = DoseLog(
      id: 9,
      medicineId: 1,
      scheduledAt: DateTime(2026, 11, 18, 9),
      actionAt: DateTime(2026, 11, 18, 9, 35),
      status: 'taken',
      quantityTaken: 1,
    );
    final restored = DoseLog.fromMap(dose.toMap());

    expect(restored.scheduledAt, DateTime(2026, 11, 18, 9));
    expect(restored.actionAt, DateTime(2026, 11, 18, 9, 35));
    expect(restored.status, 'taken');
    expect(restored.quantityTaken, 1);
  });

  test('UserProfile handles optional email and age', () {
    final profile = UserProfile(
      id: 1,
      name: 'Ahmed',
      createdAt: DateTime(2026, 11, 18),
    );
    final restored = UserProfile.fromMap(profile.toMap());

    expect(restored.name, 'Ahmed');
    expect(restored.email, isNull);
    expect(restored.age, isNull);
  });
}
