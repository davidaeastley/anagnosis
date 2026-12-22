import 'package:biblical_languages/data/demo_sources.dart';
import 'package:biblical_languages/ui/parsing_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('ParsingScreen shows a word, a question, and options; grades on tap', (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: ParsingScreen(language: 'hebrew', parsing: DemoVocabSource(), vocab: DemoVocabSource(), progress: DemoProgressStore()),
    ));
    await tester.pumpAndSettle();

    // A "What is the X?" question should be showing for whichever word
    // (randomly) came up.
    expect(find.textContaining('What is the'), findsOneWidget);

    // Tapping any option should reveal feedback and a "Next" button.
    final anyOption = find.byType(ListTile).first;
    await tester.tap(anyOption);
    await tester.pumpAndSettle();

    expect(find.textContaining('Next'), findsOneWidget);
  });

  testWidgets('tapping Next advances through all categories then loads a new word', (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: ParsingScreen(language: 'hebrew', parsing: DemoVocabSource(), vocab: DemoVocabSource(), progress: DemoProgressStore()),
    ));
    await tester.pumpAndSettle();

    // Genesis 1:1 (HVqp3ms) has 5 categories: Stem, Aspect, Person, Gender, Number.
    for (var i = 0; i < 5; i++) {
      await tester.tap(find.byType(ListTile).first);
      await tester.pumpAndSettle();
      await tester.tap(find.textContaining('Next'));
      await tester.pumpAndSettle();
    }

    // Should now be on a new word (session counter incremented).
    expect(find.textContaining('1 words'), findsOneWidget);
  });

  testWidgets('opening the filter sheet shows Stem checkboxes for Hebrew', (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: ParsingScreen(language: 'hebrew', parsing: DemoVocabSource(), vocab: DemoVocabSource(), progress: DemoProgressStore()),
    ));
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.filter_list));
    await tester.pumpAndSettle();

    expect(find.text('Drill filter'), findsOneWidget);
    expect(find.text('Stem'), findsOneWidget);
    expect(find.widgetWithText(FilterChip, 'Piel'), findsOneWidget);
  });

  testWidgets('applying a Stem filter restricts drills to that stem and shows the filled icon', (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: ParsingScreen(language: 'hebrew', parsing: DemoVocabSource(), vocab: DemoVocabSource(), progress: DemoProgressStore()),
    ));
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.filter_list));
    await tester.pumpAndSettle();

    // The demo's Hebrew parsing examples are all Qal-stem forms.
    await tester.tap(find.widgetWithText(FilterChip, 'Qal'));
    await tester.tap(find.text('Apply'));
    await tester.pumpAndSettle();

    expect(find.byIcon(Icons.filter_list_alt), findsOneWidget);
    expect(find.textContaining("Couldn't find"), findsNothing);
  });

  testWidgets('switching to Produce mode asks which form matches and grades on tap', (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: ParsingScreen(language: 'hebrew', parsing: DemoVocabSource(), vocab: DemoVocabSource(), progress: DemoProgressStore()),
    ));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Produce'));
    await tester.pumpAndSettle();

    expect(find.text('Which form matches?'), findsOneWidget);
    // The target's surface form stays hidden until answered — only the
    // gloss/morphology description and the option list should be showing.
    expect(find.textContaining('What is the'), findsNothing);

    await tester.tap(find.byType(ListTile).first);
    await tester.pumpAndSettle();

    expect(find.text('Next word'), findsOneWidget);
  });

  testWidgets('Produce + Type mode shows a keyboard and grades a typed answer', (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: ParsingScreen(language: 'hebrew', parsing: DemoVocabSource(), vocab: DemoVocabSource(), progress: DemoProgressStore()),
    ));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Produce'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Type'));
    await tester.pumpAndSettle();

    expect(find.text('Type the form'), findsOneWidget);
    expect(find.byIcon(Icons.backspace_outlined), findsOneWidget); // the on-screen keyboard

    // Typing something (right or wrong, doesn't matter for this check) and
    // tapping Check should reveal feedback and a Next word button.
    await tester.tap(find.text('א').first);
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Check'));
    await tester.tap(find.text('Check'));
    await tester.pumpAndSettle();

    expect(find.text('Next word'), findsOneWidget);
  });
}

