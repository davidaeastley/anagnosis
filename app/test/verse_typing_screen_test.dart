import 'package:biblical_languages/data/sources.dart';
import 'package:biblical_languages/ui/verse_typing_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const verse = ReadingVerse(ord: 1, reference: 'Genesis 1:1', words: [
    ReadingWord(surface: 'בְּרֵאשִׁית', strong: 7225, morph: 'HR/Ncfsa'),
    ReadingWord(surface: 'בָּרָא', strong: 1254, morph: 'HVqp3ms'),
  ]);

  testWidgets('typing the exact word (diacritics ignored) advances and counts it correct', (tester) async {
    await tester.pumpWidget(const MaterialApp(
      home: VerseTypingScreen(language: 'hebrew', verse: verse, vocabByStrong: {}),
    ));
    await tester.pumpAndSettle();

    expect(find.text('Word 1 of 2'), findsOneWidget);

    // Type the first word's bare consonants (no niqqud) on the device
    // keyboard — matchesLeniently should still accept it against the
    // pointed surface.
    await tester.enterText(find.byType(TextField), 'בראשית');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Check'));
    await tester.pumpAndSettle();

    expect(find.text('Correct!'), findsOneWidget);

    await tester.tap(find.text('Next word'));
    await tester.pumpAndSettle();

    expect(find.text('Word 2 of 2'), findsOneWidget);
  });

  testWidgets('a wrong answer reveals the correct surface form and still advances', (tester) async {
    await tester.pumpWidget(const MaterialApp(
      home: VerseTypingScreen(language: 'hebrew', verse: verse, vocabByStrong: {}),
    ));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), 'א');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Check'));
    await tester.pumpAndSettle();

    expect(find.textContaining('Correct answer:'), findsOneWidget);

    await tester.tap(find.text('Next word'));
    await tester.pumpAndSettle();
    expect(find.text('Word 2 of 2'), findsOneWidget);
  });

  testWidgets('finishing every word shows the summary screen', (tester) async {
    const oneWordVerse = ReadingVerse(ord: 1, reference: 'Genesis 1:1', words: [
      ReadingWord(surface: 'בָּרָא', strong: 1254, morph: 'HVqp3ms'),
    ]);
    await tester.pumpWidget(const MaterialApp(
      home: VerseTypingScreen(language: 'hebrew', verse: oneWordVerse, vocabByStrong: {}),
    ));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), 'ברא');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Check'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Finish'));
    await tester.pumpAndSettle();

    expect(find.textContaining('/ 1 words correct'), findsOneWidget);
  });
}
