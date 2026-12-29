// Smoke tests for the bottom-nav shell: tab switching and the language
// selector that appears on every tab except Home.
import 'package:biblical_languages/data/demo_sources.dart';
import 'package:biblical_languages/data/sources.dart';
import 'package:biblical_languages/ui/app_shell.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Widget buildApp() {
    final interlinear = DemoVocabSource();
    return MaterialApp(
      home: AppShell(
        interlinear: interlinear,
        progress: DemoProgressStore(),
        parsing: interlinear,
        reading: interlinear,
        settingsStore: DemoSettingsStore(),
        textbookStore: DemoTextbookStore(),
        // Already seen: otherwise the first-launch keyboard tutorial dialog
        // (see home_screen.dart) blocks every tab-switch tap in these tests.
        initialSettings: const AppSettings(hasSeenKeyboardTutorial: true),
        onSettingsChanged: (_) {},
      ),
    );
  }

  testWidgets('starts on Home, with no language selector shown', (WidgetTester tester) async {
    await tester.pumpWidget(buildApp());
    await tester.pumpAndSettle();

    expect(find.text('Anagnosis'), findsOneWidget);
    expect(find.byType(ChoiceChip), findsNothing);
  });

  testWidgets('switching to Review shows the language selector and that language\'s review screen',
      (WidgetTester tester) async {
    await tester.pumpWidget(buildApp());
    await tester.pumpAndSettle();

    await tester.tap(find.text('Review'));
    await tester.pumpAndSettle();

    expect(find.text('Hebrew review'), findsOneWidget);
    expect(find.byType(ChoiceChip), findsNWidgets(3));
  });

  testWidgets('picking a different language in the selector updates the active tab',
      (WidgetTester tester) async {
    await tester.pumpWidget(buildApp());
    await tester.pumpAndSettle();

    await tester.tap(find.text('Review'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ChoiceChip, 'Greek'));
    await tester.pumpAndSettle();

    expect(find.text('Greek review'), findsOneWidget);
  });

  testWidgets('Bank tab shows the three vocabulary-bank sub-tabs', (WidgetTester tester) async {
    await tester.pumpWidget(buildApp());
    await tester.pumpAndSettle();

    await tester.tap(find.text('Bank'));
    await tester.pumpAndSettle();

    expect(find.text('New words'), findsOneWidget);
    expect(find.text('Known words'), findsOneWidget);
    expect(find.text('Frequency list'), findsOneWidget);
  });

  testWidgets('Learn tab shows the lesson list with the first lesson unlocked',
      (WidgetTester tester) async {
    await tester.pumpWidget(buildApp());
    await tester.pumpAndSettle();

    await tester.tap(find.text('Learn'));
    await tester.pumpAndSettle();

    expect(find.textContaining('1. '), findsOneWidget);
    expect(find.byIcon(Icons.lock_outline), findsWidgets);
  });
}
