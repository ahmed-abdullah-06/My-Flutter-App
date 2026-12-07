import 'package:flutter_test/flutter_test.dart';
import 'package:medtime_plus/models/medicine_model.dart';
import 'package:medtime_plus/models/reminder_model.dart';
import 'package:medtime_plus/services/refill_service.dart';

void main() {
  // Monday, 7 December 2026, midnight local time.
  final monday = DateTime(2026, 12, 7);

  Medicine medicine({
    double? stock = 10,
    double? dose = 1,
    String scheduleType = Medicine.fixedSchedule,
    String? weekdays,
    int? intervalHours,
    bool asNeeded = false,
    DateTime? endDate,
  }) {
    return Medicine(
      id: 1,
      name: 'Test medicine',
      stockQuantity: stock,
      stockUnit: 'tablets',
      doseQuantity: dose,
      scheduleType: scheduleType,
      weekdays: weekdays,
      intervalHours: intervalHours,
      isAsNeeded: asNeeded,
      endDate: endDate,
      createdAt: monday,
    );
  }

  List<Reminder> reminders(List<String> times) =>
      times.map((time) => Reminder(medicineId: 1, reminderTime: time)).toList();

  group('scheduled refill prediction', () {
    test('uses every daily reminder time', () {
      final result = RefillService.predict(
        medicine: medicine(stock: 3),
        reminders: reminders(['08:00', '20:00']),
        now: monday,
      );

      expect(result, isNotNull);
      expect(result!.runOutDate, DateTime(2026, 12, 8));
      expect(result.daysRemaining, 1);
      expect(result.status, RefillStatus.dueSoon);
    });

    test('ignores doses that already passed today', () {
      final result = RefillService.predict(
        medicine: medicine(stock: 2),
        reminders: reminders(['08:00', '20:00']),
        now: DateTime(2026, 12, 7, 12),
      );

      expect(result!.runOutDate, DateTime(2026, 12, 8));
    });

    test('honours selected weekdays', () {
      final result = RefillService.predict(
        medicine: medicine(stock: 2, weekdays: '1'),
        reminders: reminders(['09:00']),
        now: monday,
      );

      expect(result!.runOutDate, DateTime(2026, 12, 14));
      expect(result.daysRemaining, 7);
    });

    test('expands interval schedules within each day', () {
      final result = RefillService.predict(
        medicine: medicine(
          stock: 3,
          scheduleType: Medicine.intervalSchedule,
          intervalHours: 8,
        ),
        reminders: reminders(['08:00']),
        now: monday,
      );

      expect(result!.runOutDate, DateTime(2026, 12, 8));
    });

    test('stops counting after the course end date', () {
      final result = RefillService.predict(
        medicine: medicine(stock: 100, endDate: monday),
        reminders: reminders(['08:00']),
        now: monday,
      );

      expect(result!.runOutDate, isNull);
      expect(result.status, RefillStatus.unavailable);
      expect(result.note, contains('course end'));
    });

    test('reports an empty stock as out of stock today', () {
      final result = RefillService.predict(
        medicine: medicine(stock: 0),
        reminders: reminders(['08:00']),
        now: monday,
      );

      expect(result!.status, RefillStatus.outOfStock);
      expect(result.runOutDate, monday);
    });

    test('explains a missing stock quantity', () {
      final result = RefillService.predict(
        medicine: medicine(stock: null),
        reminders: reminders(['08:00']),
        now: monday,
      );

      expect(result!.runOutDate, isNull);
      expect(result.status, RefillStatus.unavailable);
      expect(result.note, contains('stock quantity'));
    });
  });

  group('as-needed refill prediction', () {
    test('is skipped without recorded history', () {
      final result = RefillService.predict(
        medicine: medicine(asNeeded: true),
        reminders: const [],
        now: monday,
      );

      expect(result, isNull);
    });

    test('uses observed daily use when history exists', () {
      final result = RefillService.predict(
        medicine: medicine(stock: 5, asNeeded: true),
        reminders: const [],
        now: monday,
        asNeededDailyQuantity: 0.5,
      );

      expect(result, isNotNull);
      expect(result!.basedOnHistory, isTrue);
      expect(result.runOutDate, DateTime(2026, 12, 17));
      expect(result.daysRemaining, 10);
      expect(result.status, RefillStatus.onTrack);
    });
  });
}
