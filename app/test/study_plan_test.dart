import 'package:biblical_languages/data/sources.dart';
import 'package:biblical_languages/data/study_plan.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('lessonIndexWhereBlockBegins', () {
    test('Foundations begins at lesson 0 for every supported language', () {
      for (final language in kSupportedLanguages) {
        expect(lessonIndexWhereBlockBegins(language, 'Foundations'), 0, reason: language);
      }
    });

    test('later blocks begin after Foundations, in increasing order', () {
      final foundations = lessonIndexWhereBlockBegins('hebrew', 'Foundations');
      final year1 = lessonIndexWhereBlockBegins('hebrew', 'Year 1');
      final year2 = lessonIndexWhereBlockBegins('hebrew', 'Year 2');
      expect(year1, greaterThan(foundations));
      expect(year2, greaterThan(year1));
    });

    test('an unknown block label returns the full lesson count', () {
      final lessons = lessonsForLanguage('greek');
      expect(lessonIndexWhereBlockBegins('greek', 'Not a real block'), lessons.length);
    });
  });

  group('computeStudyPlanProgress — target date', () {
    test('computes remaining lessons, required pace, and actual pace from recent completions', () {
      final plan = StudyPlan.targetDate(targetBlockLabel: 'Year 2', targetDate: DateTime(2027, 1, 15));
      final now = DateTime(2027, 1, 1); // 14 days out
      final progress = computeStudyPlanProgress(
        plan: plan,
        lessonsCompleted: 10,
        targetLessonIndex: 24, // 14 lessons remaining
        recentCompletions: List.filled(7, now), // 7 completions in the last ~14 days -> 3.5/week
        now: now,
      );

      expect(progress.mode, StudyPlanMode.targetDate);
      expect(progress.lessonsRemaining, 14);
      expect(progress.daysRemaining, 14);
      expect(progress.requiredLessonsPerWeek, closeTo(7.0, 0.001)); // 14 lessons / 2 weeks
      expect(progress.actualLessonsPerWeek, closeTo(3.5, 0.001));
      expect(progress.onTrack, isFalse); // averaging 3.5/week against a 7/week requirement
    });

    test('is on track when actual pace already meets or beats the required pace', () {
      final plan = StudyPlan.targetDate(targetBlockLabel: 'Year 2', targetDate: DateTime(2027, 1, 15));
      final now = DateTime(2027, 1, 1);
      final progress = computeStudyPlanProgress(
        plan: plan,
        lessonsCompleted: 10,
        targetLessonIndex: 24,
        recentCompletions: List.filled(14, now), // 7/week — matches the requirement exactly
        now: now,
      );
      expect(progress.onTrack, isTrue);
    });

    test('is on track with zero remaining lessons even with no recent completions at all', () {
      final plan = StudyPlan.targetDate(targetBlockLabel: 'Year 1', targetDate: DateTime(2027, 1, 15));
      final progress = computeStudyPlanProgress(
        plan: plan,
        lessonsCompleted: 30,
        targetLessonIndex: 30,
        recentCompletions: const [],
        now: DateTime(2027, 1, 1),
      );
      expect(progress.lessonsRemaining, 0);
      expect(progress.onTrack, isTrue);
    });

    test('required pace is infinite, not a crash, once the target date has already passed with lessons still remaining', () {
      final plan = StudyPlan.targetDate(targetBlockLabel: 'Year 2', targetDate: DateTime(2027, 1, 1));
      final progress = computeStudyPlanProgress(
        plan: plan,
        lessonsCompleted: 10,
        targetLessonIndex: 24,
        recentCompletions: const [],
        now: DateTime(2027, 1, 15), // 2 weeks past the deadline
      );
      expect(progress.daysRemaining, lessThan(0));
      expect(progress.requiredLessonsPerWeek, double.infinity);
      expect(progress.onTrack, isFalse);
    });
  });

  group('computeStudyPlanProgress — weekly volume', () {
    test('metThisWeek is true once completions reach the weekly target', () {
      final progress = computeStudyPlanProgress(
        plan: const StudyPlan.volume(lessonsPerWeek: 5),
        lessonsCompleted: 20,
        completionsThisWeek: 5,
      );
      expect(progress.mode, StudyPlanMode.volume);
      expect(progress.weeklyTarget, 5);
      expect(progress.completionsThisWeek, 5);
      expect(progress.metThisWeek, isTrue);
    });

    test('metThisWeek is false while still short of the weekly target', () {
      final progress = computeStudyPlanProgress(
        plan: const StudyPlan.volume(lessonsPerWeek: 5),
        lessonsCompleted: 20,
        completionsThisWeek: 2,
      );
      expect(progress.metThisWeek, isFalse);
    });
  });

  group('StudyPlan JSON round-trip', () {
    test('a target-date plan survives toJson/fromJson', () {
      final plan = StudyPlan.targetDate(targetBlockLabel: 'Year 2', targetDate: DateTime(2027, 6, 1));
      final restored = StudyPlan.fromJson(plan.toJson());
      expect(restored, isNotNull);
      expect(restored!.mode, StudyPlanMode.targetDate);
      expect(restored.targetBlockLabel, 'Year 2');
      expect(restored.targetDate, DateTime(2027, 6, 1));
    });

    test('a volume plan survives toJson/fromJson', () {
      const plan = StudyPlan.volume(lessonsPerWeek: 9);
      final restored = StudyPlan.fromJson(plan.toJson());
      expect(restored, isNotNull);
      expect(restored!.mode, StudyPlanMode.volume);
      expect(restored.lessonsPerWeek, 9);
    });

    test('malformed JSON (e.g. an unrecognized mode) returns null rather than throwing', () {
      expect(StudyPlan.fromJson({'mode': 'not_a_real_mode'}), isNull);
    });
  });
}
