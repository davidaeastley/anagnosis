import 'package:biblical_languages/data/demo_sources.dart';
import 'package:biblical_languages/data/sources.dart';
import 'package:biblical_languages/ui/lesson_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('a vocab lesson lists its words and finishing it introduces them + completes the lesson',
      (tester) async {
    final vocab = DemoVocabSource();
    final progress = DemoProgressStore();
    const spec = LessonSpec.vocab(index: 0, vocabOffset: 0, vocabCount: 3);

    await tester.pumpWidget(MaterialApp(
      home: LessonScreen(
        language: 'hebrew',
        spec: spec,
        vocab: vocab,
        parsing: vocab,
        reading: vocab,
        progress: progress,
      ),
    ));
    await tester.pumpAndSettle();

    expect(find.byType(Card), findsWidgets);
    expect(find.text('Finish lesson'), findsOneWidget);

    // Finish is disabled until the end-of-lesson quiz checks are answered.
    var finishButton = tester.widget<FilledButton>(find.widgetWithText(FilledButton, 'Finish lesson'));
    expect(finishButton.onPressed, isNull);

    while (find.textContaining('Quick check').evaluate().isNotEmpty) {
      // The quiz's own option tiles are the last ListTiles in the tree —
      // the word list above it uses plain (non-tappable) ListTiles too. The
      // quiz card is its own small scroll view, so scroll the target into
      // view before tapping rather than assuming it's already on-screen.
      final optionTile = find.byType(ListTile).last;
      await tester.ensureVisible(optionTile);
      await tester.tap(optionTile, warnIfMissed: false);
      await tester.pumpAndSettle();
      final nextOrDone = find.widgetWithText(TextButton, 'Next check').evaluate().isNotEmpty
          ? find.widgetWithText(TextButton, 'Next check')
          : find.widgetWithText(TextButton, 'Done');
      await tester.ensureVisible(nextOrDone);
      await tester.tap(nextOrDone, warnIfMissed: false);
      await tester.pumpAndSettle();
    }

    finishButton = tester.widget<FilledButton>(find.widgetWithText(FilledButton, 'Finish lesson'));
    expect(finishButton.onPressed, isNotNull);

    await tester.tap(find.text('Finish lesson'));
    await tester.pumpAndSettle();

    expect(await progress.lessonsCompletedCount('hebrew'), 1);
    expect((await progress.introducedStrongs('hebrew')).length, greaterThanOrEqualTo(3));
  });

  testWidgets('switching a quiz question to Type mode shows the on-screen keyboard and grades a typed answer',
      (tester) async {
    final vocab = DemoVocabSource();
    final progress = DemoProgressStore();
    const spec = LessonSpec.vocab(index: 0, vocabOffset: 0, vocabCount: 3);

    await tester.pumpWidget(MaterialApp(
      home: LessonScreen(
        language: 'hebrew',
        spec: spec,
        vocab: vocab,
        parsing: vocab,
        reading: vocab,
        progress: progress,
      ),
    ));
    await tester.pumpAndSettle();

    expect(find.textContaining('Quick check'), findsOneWidget);

    await tester.tap(find.text('Type'));
    await tester.pumpAndSettle();

    expect(find.text('Type the word'), findsOneWidget);
    expect(find.byIcon(Icons.backspace_outlined), findsOneWidget);

    final letterKey = find.text('א').first;
    await tester.ensureVisible(letterKey);
    await tester.tap(letterKey, warnIfMissed: false);
    await tester.pumpAndSettle();
    final checkButton = find.text('Check');
    await tester.ensureVisible(checkButton);
    await tester.tap(checkButton, warnIfMissed: false);
    await tester.pumpAndSettle();

    // Either a correct or incorrect typed answer still shows feedback and a
    // way to move on.
    expect(find.textContaining('Correct').evaluate().length, greaterThanOrEqualTo(1));
    expect(find.widgetWithText(TextButton, 'Next check').evaluate().isNotEmpty ||
        find.widgetWithText(TextButton, 'Done').evaluate().isNotEmpty, isTrue);
  });

  testWidgets('a concept lesson explains the concept and lets you drill it, then finish',
      (tester) async {
    final vocab = DemoVocabSource();
    final progress = DemoProgressStore();
    final concept = conceptsForLanguage('hebrew').first;
    final spec = LessonSpec.concept(index: 0, concept: concept);

    await tester.pumpWidget(MaterialApp(
      home: LessonScreen(
        language: 'hebrew',
        spec: spec,
        vocab: vocab,
        parsing: vocab,
        reading: vocab,
        progress: progress,
      ),
    ));
    await tester.pumpAndSettle();

    expect(find.text(concept.label), findsOneWidget);

    // Finish is disabled until the drill is answered.
    final finishButton = tester.widget<FilledButton>(find.widgetWithText(FilledButton, 'Finish lesson'));
    expect(finishButton.onPressed, isNull);

    await tester.tap(find.text('Try it'));
    await tester.pumpAndSettle();

    await tester.tap(find.byType(ListTile).first);
    await tester.pumpAndSettle();

    final finishButtonAfter = tester.widget<FilledButton>(find.widgetWithText(FilledButton, 'Finish lesson'));
    expect(finishButtonAfter.onPressed, isNotNull);

    await tester.ensureVisible(find.text('Finish lesson'));
    await tester.tap(find.text('Finish lesson'), warnIfMissed: false);
    await tester.pumpAndSettle();

    expect(await progress.lessonsCompletedCount('hebrew'), 1);
  });

  testWidgets('a reading checkpoint lesson offers to start reading and completes on return',
      (tester) async {
    final vocab = DemoVocabSource();
    final progress = DemoProgressStore();
    const spec = LessonSpec.reading(index: 0, readingReference: 'Genesis 1');

    await tester.pumpWidget(MaterialApp(
      home: LessonScreen(
        language: 'hebrew',
        spec: spec,
        vocab: vocab,
        parsing: vocab,
        reading: vocab,
        progress: progress,
      ),
    ));
    await tester.pumpAndSettle();

    expect(find.text('Start reading'), findsOneWidget);

    await tester.tap(find.text('Start reading'));
    await tester.pumpAndSettle();

    // Pop the pushed ReadingScreen to simulate the learner finishing it.
    await tester.pageBack();
    await tester.pumpAndSettle();

    expect(await progress.lessonsCompletedCount('hebrew'), 1);
  });
}
