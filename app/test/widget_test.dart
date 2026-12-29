// Smoke test: the demo app (in-memory data, no platform plugins needed)
// builds and shows its home screen without throwing.
import 'package:biblical_languages/data/demo_sources.dart';
import 'package:biblical_languages/data/sources.dart';
import 'package:biblical_languages/ui/home_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('HomeScreen renders language cards and the dashboard', (WidgetTester tester) async {
    final interlinear = DemoVocabSource();
    await tester.pumpWidget(MaterialApp(
      home: HomeScreen(
        interlinear: interlinear,
        progress: DemoProgressStore(),
        parsing: interlinear,
        reading: interlinear,
        settings: const AppSettings(hasSeenKeyboardTutorial: true),
        onSettingsChanged: (_) {},
      ),
    ));
    await tester.pumpAndSettle();

    expect(find.text('Hebrew'), findsOneWidget);
    expect(find.text('Greek'), findsOneWidget);
    expect(find.text('Latin'), findsOneWidget);
    expect(find.text('Level 1'), findsOneWidget);
    expect(find.text('0 XP'), findsOneWidget);
    expect(find.textContaining('Daily goal'), findsOneWidget);
  });

  testWidgets('tapping a language card selects it', (WidgetTester tester) async {
    final interlinear = DemoVocabSource();
    String? selected;
    await tester.pumpWidget(MaterialApp(
      home: HomeScreen(
        interlinear: interlinear,
        progress: DemoProgressStore(),
        parsing: interlinear,
        reading: interlinear,
        selectedLanguage: 'hebrew',
        onSelectLanguage: (language) => selected = language,
        settings: const AppSettings(hasSeenKeyboardTutorial: true),
        onSettingsChanged: (_) {},
      ),
    ));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Greek'));
    await tester.pumpAndSettle();

    expect(selected, 'greek');
  });

  testWidgets('shows the keyboard tutorial once on first launch and remembers it was seen', (tester) async {
    final interlinear = DemoVocabSource();
    AppSettings? changed;
    await tester.pumpWidget(MaterialApp(
      home: HomeScreen(
        interlinear: interlinear,
        progress: DemoProgressStore(),
        parsing: interlinear,
        reading: interlinear,
        onSettingsChanged: (s) => changed = s,
      ),
    ));
    await tester.pumpAndSettle();

    expect(find.text('Got it'), findsOneWidget);

    await tester.tap(find.text('Got it'));
    await tester.pumpAndSettle();

    expect(changed?.hasSeenKeyboardTutorial, true);
  });
}
