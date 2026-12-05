import 'package:biblical_languages/data/demo_sources.dart';
import 'package:biblical_languages/data/sources.dart';
import 'package:biblical_languages/ui/textbook_library_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('shows an empty-state message with an import button when no books are imported', (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: TextbookLibraryScreen(store: DemoTextbookStore()),
    ));
    await tester.pumpAndSettle();

    expect(find.text('No textbooks yet'), findsOneWidget);
    expect(find.text('Import a book'), findsOneWidget);
  });

  testWidgets('lists an already-imported textbook with its author and language', (tester) async {
    final store = DemoTextbookStore();
    await store.addTextbook(
      title: 'Basics of Biblical Greek Grammar',
      author: 'William Mounce',
      language: 'greek',
      format: TextbookFormat.epub,
      filePath: '/tmp/mounce.epub',
    );

    await tester.pumpWidget(MaterialApp(home: TextbookLibraryScreen(store: store)));
    await tester.pumpAndSettle();

    expect(find.text('Basics of Biblical Greek Grammar'), findsOneWidget);
    expect(find.text('William Mounce · Greek'), findsOneWidget);
  });

  testWidgets('removing a textbook takes it out of the list', (tester) async {
    final store = DemoTextbookStore();
    await store.addTextbook(
      title: 'To Be Removed',
      language: 'general',
      format: TextbookFormat.pdf,
      filePath: '/tmp/gone.pdf',
    );

    await tester.pumpWidget(MaterialApp(home: TextbookLibraryScreen(store: store)));
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.delete_outline));
    await tester.pumpAndSettle();

    expect(find.text('To Be Removed'), findsNothing);
    expect(find.text('No textbooks yet'), findsOneWidget);
  });
}
