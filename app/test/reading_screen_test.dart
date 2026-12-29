import 'package:biblical_languages/data/demo_sources.dart';
import 'package:biblical_languages/ui/reading_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('ReadingScreen shows the verse reference and every word of Genesis 1:1', (tester) async {
    final interlinear = DemoVocabSource();
    await tester.pumpWidget(MaterialApp(
      home: ReadingScreen(
        language: 'hebrew',
        reading: interlinear,
        vocab: interlinear,
        progress: DemoProgressStore(),
      ),
    ));
    await tester.pumpAndSettle();

    expect(find.text('Genesis 1:1'), findsOneWidget);
    expect(find.text('בְּרֵאשִׁית'), findsOneWidget);
    expect(find.text('1 / 1'), findsOneWidget); // only one demo verse loaded
  });

  testWidgets('tapping a word opens a bottom sheet with its gloss', (tester) async {
    final interlinear = DemoVocabSource();
    await tester.pumpWidget(MaterialApp(
      home: ReadingScreen(
        language: 'hebrew',
        reading: interlinear,
        vocab: interlinear,
        progress: DemoProgressStore(),
      ),
    ));
    await tester.pumpAndSettle();

    // "אֵת" (H853) is both in the verse and in the demo vocab list.
    await tester.tap(find.text('אֵת'));
    await tester.pumpAndSettle();

    expect(find.text('(untranslated direct object marker)'), findsOneWidget);
  });

  testWidgets('Previous/Next are disabled at the ends of the (single-verse) demo passage', (tester) async {
    final interlinear = DemoVocabSource();
    await tester.pumpWidget(MaterialApp(
      home: ReadingScreen(
        language: 'hebrew',
        reading: interlinear,
        vocab: interlinear,
        progress: DemoProgressStore(),
      ),
    ));
    await tester.pumpAndSettle();

    final previous = tester.widget<OutlinedButton>(find.widgetWithText(OutlinedButton, 'Previous'));
    final next = tester.widget<OutlinedButton>(find.widgetWithText(OutlinedButton, 'Next'));
    expect(previous.onPressed, isNull);
    expect(next.onPressed, isNull);
  });

  testWidgets('toggling the interlinear button shows glosses inline under each word', (tester) async {
    final interlinear = DemoVocabSource();
    await tester.pumpWidget(MaterialApp(
      home: ReadingScreen(
        language: 'hebrew',
        reading: interlinear,
        vocab: interlinear,
        progress: DemoProgressStore(),
      ),
    ));
    await tester.pumpAndSettle();

    expect(find.text('(untranslated direct object marker)'), findsNothing);

    await tester.tap(find.byTooltip('Show interlinear'));
    await tester.pumpAndSettle();

    expect(find.text('(untranslated direct object marker)'), findsWidgets);
  });

  testWidgets('Greek reading can switch to the Septuagint and shows parsing on tap', (tester) async {
    final interlinear = DemoVocabSource();
    await tester.pumpWidget(MaterialApp(
      home: ReadingScreen(
        language: 'greek',
        reading: interlinear,
        vocab: interlinear,
        progress: DemoProgressStore(),
      ),
    ));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Septuagint'));
    await tester.pumpAndSettle();
    expect(find.text('Genesis 1:1'), findsOneWidget);

    await tester.tap(find.text('ἐποίησεν'));
    await tester.pumpAndSettle();
    expect(find.text('Dictionary form: ποιέω'), findsOneWidget);
    expect(find.text('verb: aorist indicative active 3rd singular'), findsOneWidget);
  });

  testWidgets('a word sheet links to the full dictionary entry', (tester) async {
    final interlinear = DemoVocabSource();
    await tester.pumpWidget(MaterialApp(
      home: ReadingScreen(
        language: 'hebrew',
        reading: interlinear,
        vocab: interlinear,
        progress: DemoProgressStore(),
      ),
    ));
    await tester.pumpAndSettle();

    await tester.tap(find.text('אֵת'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Full dictionary entry'));
    await tester.pumpAndSettle();

    expect(find.text('Sample full entry for the object marker.'), findsOneWidget);
  });

  testWidgets('opening at a given initialOrd starts on that verse', (tester) async {
    final interlinear = DemoVocabSource();
    await tester.pumpWidget(MaterialApp(
      home: ReadingScreen(
        language: 'hebrew',
        reading: interlinear,
        vocab: interlinear,
        progress: DemoProgressStore(),
        initialOrd: 1,
      ),
    ));
    await tester.pumpAndSettle();

    expect(find.text('1 / 1'), findsOneWidget);
  });
}
