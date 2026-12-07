import 'package:medtime_plus/services/statistics_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('adherence uses completed due doses only', () {
    const statistics = DoseStatistics(taken: 3, missed: 1, skipped: 1);

    expect(statistics.completedDue, 5);
    expect(statistics.adherence, 60);
  });

  test('empty period has no adherence percentage', () {
    const statistics = DoseStatistics(taken: 0, missed: 0, skipped: 0);

    expect(statistics.completedDue, 0);
    expect(statistics.adherence, isNull);
  });
}
