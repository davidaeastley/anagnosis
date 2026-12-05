import 'package:biblical_languages/data/demo_sources.dart';
import 'package:biblical_languages/ui/review_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('ReviewScreen shows Vocab and Concepts tabs', (tester) async {
    final interlinear = DemoVocabSource();
    await tester.pumpWidget(MaterialApp(
      home: ReviewScreen(
        language: 'hebrew',
        interlinear: interlinear,
        parsing: interlinear,
        progress: DemoProgressStore(),
      ),
    ));
    await tester.pumpAndSettle();

    expect(find.text('Vocab'), findsOneWidget);
    expect(find.text('Concepts'), findsOneWidget);
  });

  testWidgets('Concepts tab quizzes the first grammar concept in catalog order', (tester) async {
    final interlinear = DemoVocabSource();
    await tester.pumpWidget(MaterialApp(
      home: ReviewScreen(
        language: 'hebrew',
        interlinear: interlinear,
        parsing: interlinear,
        progress: DemoProgressStore(),
      ),
    ));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Concepts'));
    await tester.pumpAndSettle();

    // Hebrew's concept catalog is its 7 stems, introduced in order — Qal
    // first — and the demo parsing data is all Qal-stem forms, so this
    // should always find a matching example.
    expect(find.text('What is the Stem?'), findsOneWidget);
  });

  testWidgets('answering a concept question reveals feedback and a Next button', (tester) async {
    final interlinear = DemoVocabSource();
    await tester.pumpWidget(MaterialApp(
      home: ReviewScreen(
        language: 'hebrew',
        interlinear: interlinear,
        parsing: interlinear,
        progress: DemoProgressStore(),
      ),
    ));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Concepts'));
    await tester.pumpAndSettle();

    await tester.tap(find.byType(ListTile).first);
    await tester.pumpAndSettle();

    expect(find.text('Next concept'), findsOneWidget);
  });
}
