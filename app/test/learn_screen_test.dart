import 'package:biblical_languages/data/demo_sources.dart';
import 'package:biblical_languages/data/sources.dart';
import 'package:biblical_languages/ui/learn_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('groups lessons under block headers, starting with Foundations, and shows a progress count per block',
      (tester) async {
    final vocab = DemoVocabSource();
    final progress = DemoProgressStore();

    await tester.pumpWidget(MaterialApp(
      home: LearnScreen(
        language: 'hebrew',
        vocab: vocab,
        parsing: vocab,
        reading: vocab,
        progress: progress,
      ),
    ));
    await tester.pumpAndSettle();

    expect(find.text('Foundations'), findsOneWidget);
    // Every lesson still renders as "N. <title>" inside its block, same as before grouping was added.
    expect(find.textContaining('1. New words'), findsOneWidget);
    // A fresh learner has completed nothing yet, so the first block's count reads "0/<n>".
    expect(find.textContaining('0/'), findsWidgets);
  });

  testWidgets('completing a lesson is reflected in its block\'s progress count', (tester) async {
    final vocab = DemoVocabSource();
    final progress = DemoProgressStore();
    await progress.completeLesson('hebrew', 0);

    await tester.pumpWidget(MaterialApp(
      home: LearnScreen(
        language: 'hebrew',
        vocab: vocab,
        parsing: vocab,
        reading: vocab,
        progress: progress,
      ),
    ));
    await tester.pumpAndSettle();

    expect(find.textContaining('1/'), findsWidgets);
  });
}
