import 'package:flutter_test/flutter_test.dart';
import 'package:medtime_plus/utils/app_constants.dart';

void main() {
  group('stable notification IDs', () {
    test('are deterministic for a medicine and reminder index', () {
      expect(AppConstants.notificationId(1, 0), 100);
      expect(AppConstants.notificationId(1, 5), 105);
      expect(AppConstants.notificationId(2, 0), 200);
      expect(AppConstants.notificationId(1, 0),
          AppConstants.notificationId(1, 0));
    });

    test('never collide between different medicines', () {
      final first = AppConstants.notificationIdsForMedicine(1).toSet();
      final second = AppConstants.notificationIdsForMedicine(2).toSet();
      expect(first.intersection(second), isEmpty);
    });

    test('reserve one full range per medicine', () {
      final ids = AppConstants.notificationIdsForMedicine(7);
      expect(ids.length, AppConstants.maxRemindersPerMedicine + 1);
      expect(ids.first, 700);
      expect(ids.last, 799);
    });
  });

  test('overdue grace window is one hour', () {
    expect(AppConstants.overdueGrace, const Duration(minutes: 60));
  });

  test('refill notification IDs stay outside reminder and snooze ranges', () {
    for (final medicineId in [1, 2, 99, 1000]) {
      final refillId = AppConstants.refillNotificationId(medicineId);
      expect(
        AppConstants.notificationIdsForMedicine(medicineId),
        isNot(contains(refillId)),
      );
      expect(refillId, isNot(
        AppConstants.snoozeNotificationId(medicineId, 30),
      ));
    }
    expect(AppConstants.refillReminderLeadDays, 3);
  });
}
