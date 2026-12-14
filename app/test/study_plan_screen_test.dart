import 'package:biblical_languages/data/demo_sources.dart';
import 'package:biblical_languages/data/study_plan.dart';
import 'package:biblical_languages/ui/study_plan_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('defaults to the weekly-habit track and lets you save a plan', (tester) async {
    final progress = DemoProgressStore();

    await tester.pumpWidget(MaterialApp(
      home: StudyPlanScreen(language: 'hebrew', progress: progress),
    ));
    await tester.pumpAndSettle();

    expect(find.text('Weekly habit'), findsOneWidget);
    expect(find.text('Lessons per week:'), findsOneWidget);

    await tester.tap(find.text('Save plan'));
    await tester.pumpAndSettle();

    final saved = await progress.loadStudyPlan('hebrew');
    expect(saved, isNotNull);
    expect(saved!.mode, StudyPlanMode.volume);
  });

  testWidgets('switching to the target-date track shows the block picker and date button', (tester) async {
    final progress = DemoProgressStore();

    await tester.pumpWidget(MaterialApp(
      home: StudyPlanScreen(language: 'greek', progress: progress),
    ));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Target date'));
    await tester.pumpAndSettle();

    expect(find.text('Reach:'), findsOneWidget);
    expect(find.text('Pick a date'), findsOneWidget);
  });

  testWidgets('loads and displays a previously saved plan\'s progress', (tester) async {
    final progress = DemoProgressStore();
    await progress.saveStudyPlan('latin', const StudyPlan.volume(lessonsPerWeek: 4));
    await progress.completeLesson('latin', 0);

    await tester.pumpWidget(MaterialApp(
      home: StudyPlanScreen(language: 'latin', progress: progress),
    ));
    await tester.pumpAndSettle();

    expect(find.textContaining('this week'), findsWidgets);
  });
}
