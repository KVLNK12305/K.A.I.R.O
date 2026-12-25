import 'package:flutter_test/flutter_test.dart';
import 'package:kairo/core/models/daily_plan.dart';
import 'package:kairo/core/services/streak_service.dart';

void main() {
  DateTime d(int day) => DateTime(2026, 10, day);

  group('Peak streak', () {
    test('A day counts when everything planned is completed; one Peak is enough', () {
      final both = DailyPlan()
        ..peak1Title = 'A'
        ..peak2Title = 'B'
        ..peak1Completed = true
        ..peak2Completed = true;
      final oneDone = DailyPlan()
        ..peak1Title = 'A'
        ..peak2Title = 'B'
        ..peak1Completed = true;
      final onlyOneSet = DailyPlan()
        ..peak1Title = 'A'
        ..peak1Completed = true;

      expect(StreakService.isDayComplete(both), isTrue);
      expect(StreakService.isDayComplete(oneDone), isFalse);
      expect(StreakService.isDayComplete(DailyPlan()), isFalse);
      expect(StreakService.isDayComplete(onlyOneSet), isTrue);
    });

    test('Unfinished today does not break a run that reached yesterday', () {
      final days = {d(11), d(12), d(13)};
      expect(StreakService.currentStreakFrom(days, DateTime(2026, 10, 14, 9)), 3);
      expect(StreakService.currentStreakFrom({...days, d(14)}, DateTime(2026, 10, 14, 21)), 4);
    });

    test('A missed day resets the current run', () {
      final days = {d(10), d(11), d(13)};
      expect(StreakService.currentStreakFrom(days, DateTime(2026, 10, 14)), 1);
      expect(StreakService.currentStreakFrom(days, DateTime(2026, 10, 15)), 0);
    });

    test('The next length to reach is always ahead', () {
      int next(int current) => StreakRecord(current, current, const {}).next;
      expect([next(0), next(3), next(75), next(100), next(250)], [3, 7, 100, 200, 300]);
    });

    test('Best streak is the longest consecutive run, across month boundaries', () {
      final days = {
        DateTime(2026, 9, 29), DateTime(2026, 9, 30), DateTime(2026, 10, 1), // 3
        d(5), d(6), // 2
      };
      expect(StreakService.bestStreakFrom(days), 3);
      expect(StreakService.bestStreakFrom({}), 0);
    });
  });
}
