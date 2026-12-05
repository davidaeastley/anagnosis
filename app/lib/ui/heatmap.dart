import 'package:flutter/material.dart';

import '../data/sources.dart' show HeatmapColorTheme;

/// Anki-heatmap-add-on-style review calendar: one column per week, one cell
/// per day, shaded by review count. [counts] keys are 'YYYY-MM-DD'. The
/// customization options (weeks shown, color, week-start day, month labels)
/// mirror what the real Anki add-on exposes — Phase 8.
class ReviewHeatmap extends StatelessWidget {
  final Map<String, int> counts;
  final int weeksToShow;
  final HeatmapColorTheme colorTheme;
  final bool weekStartsMonday;
  final bool showMonthLabels;

  const ReviewHeatmap({
    super.key,
    required this.counts,
    this.weeksToShow = 20,
    this.colorTheme = HeatmapColorTheme.green,
    this.weekStartsMonday = false,
    this.showMonthLabels = false,
  });

  /// The grid's columns (weeks), each a 7-day list ending with the week that
  /// contains [today], starting Sunday or Monday per [weekStartsMonday].
  /// Pulled out as a pure function so the "is today's cell actually on the
  /// grid" property is unit-testable without a widget pump.
  static List<List<DateTime>> buildWeeks(
    DateTime today,
    int weeksToShow, {
    bool weekStartsMonday = false,
  }) {
    final todayMidnight = DateTime(today.year, today.month, today.day);
    // weekday is 1 (Mon) .. 7 (Sun). Days since this column's start-of-week:
    // Sunday-start wants weekday % 7 (Sun=7 -> 0); Monday-start wants weekday - 1.
    final daysSinceWeekStart = weekStartsMonday ? todayMidnight.weekday - 1 : todayMidnight.weekday % 7;
    // Last column must be *this* week, so the offset is (weeksToShow - 1)
    // full weeks back from this week's start — not weeksToShow, which would
    // leave the current week off the grid.
    final start = todayMidnight.subtract(Duration(days: (weeksToShow - 1) * 7 + daysSinceWeekStart));
    return [
      for (var w = 0; w < weeksToShow; w++)
        List.generate(7, (d) => start.add(Duration(days: w * 7 + d))),
    ];
  }

  (Color, Color) get _colorRange => switch (colorTheme) {
        HeatmapColorTheme.green => (Colors.green.shade100, Colors.green.shade800),
        HeatmapColorTheme.blue => (Colors.blue.shade100, Colors.blue.shade800),
        HeatmapColorTheme.purple => (Colors.purple.shade100, Colors.purple.shade800),
      };

  @override
  Widget build(BuildContext context) {
    final today = DateTime.now();
    final todayMidnight = DateTime(today.year, today.month, today.day);
    final weeks = buildWeeks(today, weeksToShow, weekStartsMonday: weekStartsMonday);

    final maxCount = counts.values.isEmpty ? 1 : counts.values.reduce((a, b) => a > b ? a : b);
    // The theme's own divider color, not a hardcoded light grey — Colors.grey.shade200
    // reads fine on a white background but is jarringly bright on Dark/True Dark.
    final emptyColor = Theme.of(context).dividerColor;

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      reverse: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (showMonthLabels) _monthLabels(weeks),
          Row(
            children: [
              for (final week in weeks)
                Column(
                  children: [
                    for (final day in week) _dayCell(day, counts, maxCount, todayMidnight, emptyColor),
                  ],
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _monthLabels(List<List<DateTime>> weeks) {
    const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
    int? lastMonth;
    return Row(
      children: [
        for (final week in weeks)
          SizedBox(
            width: 17,
            child: Builder(builder: (context) {
              final month = week.first.month;
              final label = month != lastMonth ? months[month - 1] : '';
              lastMonth = month;
              return Text(label, style: const TextStyle(fontSize: 10, color: Colors.grey));
            }),
          ),
      ],
    );
  }

  Widget _dayCell(DateTime day, Map<String, int> counts, int maxCount, DateTime today, Color emptyColor) {
    final key = day.toIso8601String().substring(0, 10);
    final count = counts[key] ?? 0;
    final isFuture = day.isAfter(today);
    final intensity = isFuture ? 0.0 : (maxCount == 0 ? 0.0 : count / maxCount);
    final (low, high) = _colorRange;

    final color = isFuture
        ? Colors.transparent
        : count == 0
            ? emptyColor
            : Color.lerp(low, high, intensity);

    return Tooltip(
      message: '$key: $count review${count == 1 ? '' : 's'}',
      child: Container(
        width: 14,
        height: 14,
        margin: const EdgeInsets.all(1.5),
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(3),
        ),
      ),
    );
  }
}

/// Simple streak counter derived from the same review-count-by-day data.
int currentStreak(Map<String, int> counts) {
  var streak = 0;
  var day = DateTime.now();
  while (true) {
    final key = DateTime(day.year, day.month, day.day).toIso8601String().substring(0, 10);
    if ((counts[key] ?? 0) > 0) {
      streak++;
      day = day.subtract(const Duration(days: 1));
    } else {
      break;
    }
  }
  return streak;
}
