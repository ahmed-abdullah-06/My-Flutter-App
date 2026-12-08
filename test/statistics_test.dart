import 'package:flutter_test/flutter_test.dart';
import 'package:medtime_plus/services/statistics_service.dart';

void main() {
  DayAdherence day(
    DateTime date, {
    int taken = 0,
    int missed = 0,
    int skipped = 0,
  }) {
    return DayAdherence(
      date: date,
      statistics: DoseStatistics(
        taken: taken,
        missed: missed,
        skipped: skipped,
      ),
    );
  }

  DateTime date(int month, int day) => DateTime(2026, month, day);

  group('adherence calculations', () {
    test('uses completed due doses only', () {
      const statistics = DoseStatistics(taken: 3, missed: 1, skipped: 1);

      expect(statistics.completedDue, 5);
      expect(statistics.adherence, 60);
      expect(statistics.hasData, isTrue);
    });

    test('empty period has no adherence percentage', () {
      const statistics = DoseStatistics(taken: 0, missed: 0, skipped: 0);

      expect(statistics.completedDue, 0);
      expect(statistics.adherence, isNull);
      expect(statistics.hasData, isFalse);
    });

    test('skipped doses lower per-medicine adherence', () {
      const medicine = MedicineAdherence(
        medicineId: 7,
        medicineName: 'Vitamin D',
        statistics: DoseStatistics(taken: 4, missed: 1, skipped: 1),
      );

      expect(medicine.statistics.completedDue, 6);
      expect(medicine.adherence, closeTo(66.666, 0.001));
    });

    test('per-day adherence matches the shared formula', () {
      final entry = day(date(12, 8), taken: 2, missed: 0, skipped: 1);

      expect(entry.hasData, isTrue);
      expect(entry.adherence, closeTo(66.666, 0.001));
      expect(day(date(12, 9)).adherence, isNull);
      expect(day(date(12, 9)).hasData, isFalse);
    });
  });

  group('streak calculations', () {
    test('counts consecutive fully-taken days up to today', () {
      final streak = StatisticsService.computeStreak(
        daily: [
          day(date(12, 6)),
          day(date(12, 6), taken: 2),
          day(date(12, 7), taken: 1),
          day(date(12, 8), taken: 3),
        ],
        asOf: date(12, 8),
      );

      expect(streak.current, 3);
      expect(streak.best, 3);
    });

    test('skips days without completed doses instead of breaking', () {
      final streak = StatisticsService.computeStreak(
        daily: [
          day(date(12, 3), taken: 1),
          day(date(12, 5), taken: 2),
          day(date(12, 6), taken: 1),
          day(date(12, 8), taken: 1),
        ],
        asOf: date(12, 8),
      );

      expect(streak.current, 4);
      expect(streak.best, 4);
    });

    test('a missed dose today breaks the current streak', () {
      final streak = StatisticsService.computeStreak(
        daily: [
          day(date(12, 7), taken: 2),
          day(date(12, 8), taken: 1, missed: 1),
        ],
        asOf: date(12, 8),
      );

      expect(streak.current, 0);
      expect(streak.best, 1);
    });

    test('a skipped dose today breaks the current streak', () {
      final streak = StatisticsService.computeStreak(
        daily: [day(date(12, 7), taken: 1), day(date(12, 8), skipped: 1)],
        asOf: date(12, 8),
      );

      expect(streak.current, 0);
      expect(streak.best, 1);
    });

    test('today without data keeps the streak through yesterday', () {
      final streak = StatisticsService.computeStreak(
        daily: [day(date(12, 6), taken: 1), day(date(12, 7), taken: 1)],
        asOf: date(12, 8),
      );

      expect(streak.current, 2);
      expect(streak.best, 2);
    });

    test('best streak can be longer than the current streak', () {
      final streak = StatisticsService.computeStreak(
        daily: [
          day(date(12, 1), taken: 1),
          day(date(12, 2), taken: 1),
          day(date(12, 3), taken: 1),
          day(date(12, 4), taken: 1),
          day(date(12, 5), taken: 1, missed: 1),
          day(date(12, 6), taken: 1),
          day(date(12, 7), taken: 1),
        ],
        asOf: date(12, 8),
      );

      expect(streak.current, 2);
      expect(streak.best, 4);
    });

    test('ignores entries after the as-of date', () {
      final streak = StatisticsService.computeStreak(
        daily: [
          day(date(12, 7), taken: 1),
          day(date(12, 8), taken: 1),
          day(date(12, 9), taken: 0, missed: 2),
        ],
        asOf: date(12, 8),
      );

      expect(streak.current, 2);
      expect(streak.best, 2);
    });

    test('empty history has no streak', () {
      final streak = StatisticsService.computeStreak(
        daily: const [],
        asOf: date(12, 8),
      );

      expect(streak.current, 0);
      expect(streak.best, 0);
    });
  });
}
