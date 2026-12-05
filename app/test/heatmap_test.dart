import 'package:biblical_languages/ui/heatmap.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('ReviewHeatmap.buildWeeks', () {
    // Regression test: an earlier version was off by one week and silently
    // dropped the current week (including today) from the grid — the
    // streak counter still worked (separate code path), so this only
    // surfaced visually. Caught by testing on a real device.
    test('the last column is the week containing today, not the week before it', () {
      // Pick a few different weekdays so the bug (which depended on
      // today.weekday) can't hide behind one lucky day.
      for (final today in [
        DateTime(2026, 11, 30), // Monday
        DateTime(2026, 12, 2),  // Wednesday
        DateTime(2026, 12, 5),  // Saturday
        DateTime(2026, 12, 6),  // Sunday
      ]) {
        final weeks = ReviewHeatmap.buildWeeks(today, 20);
        final lastWeek = weeks.last;
        final todayMidnight = DateTime(today.year, today.month, today.day);

        expect(
          lastWeek.any((d) => d.isAtSameMomentAs(todayMidnight)),
          isTrue,
          reason: 'today ($today) should be in the last rendered week',
        );
      }
    });

    test('produces exactly weeksToShow columns of 7 days each', () {
      final weeks = ReviewHeatmap.buildWeeks(DateTime(2026, 6, 15), 12);
      expect(weeks, hasLength(12));
      for (final week in weeks) {
        expect(week, hasLength(7));
      }
    });

    test('weeks are contiguous (each day follows the previous by exactly one day)', () {
      final weeks = ReviewHeatmap.buildWeeks(DateTime(2026, 6, 15), 8);
      final allDays = weeks.expand((w) => w).toList();
      for (var i = 1; i < allDays.length; i++) {
        expect(allDays[i].difference(allDays[i - 1]), const Duration(days: 1));
      }
    });
  });
}
