import 'package:biblical_languages/data/demo_sources.dart';
import 'package:biblical_languages/data/sources.dart';
import 'package:biblical_languages/ui/settings_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('selecting a viewing mode calls onChanged with the new mode', (WidgetTester tester) async {
    AppSettings? changed;
    await tester.pumpWidget(MaterialApp(
      home: SettingsScreen(
        settings: const AppSettings(),
        onChanged: (s) => changed = s,
        progress: DemoProgressStore(),
      ),
    ));

    await tester.tap(find.text('True Dark'));
    await tester.pumpAndSettle();

    expect(changed?.viewMode, ViewMode.trueDark);
  });

  testWidgets('dragging the daily goal slider calls onChanged with a new goal', (WidgetTester tester) async {
    AppSettings? changed;
    await tester.pumpWidget(MaterialApp(
      home: SettingsScreen(
        settings: const AppSettings(dailyGoal: 20),
        onChanged: (s) => changed = s,
        progress: DemoProgressStore(),
      ),
    ));

    await tester.drag(find.byType(Slider).first, const Offset(100, 0));
    await tester.pumpAndSettle();

    expect(changed, isNotNull);
    expect(changed!.dailyGoal, isNot(20));
  });

  testWidgets('toggling week-starts-Monday calls onChanged', (WidgetTester tester) async {
    AppSettings? changed;
    await tester.pumpWidget(MaterialApp(
      home: SettingsScreen(
        settings: const AppSettings(),
        onChanged: (s) => changed = s,
        progress: DemoProgressStore(),
      ),
    ));

    await tester.scrollUntilVisible(find.text('Week starts on Monday'), 300);
    await tester.tap(find.text('Week starts on Monday'));
    await tester.pumpAndSettle();

    expect(changed?.heatmapWeekStartsMonday, true);
  });

  testWidgets('keyboard tutorial button opens the install instructions dialog', (WidgetTester tester) async {
    await tester.pumpWidget(MaterialApp(
      home: SettingsScreen(settings: const AppSettings(), onChanged: (_) {}, progress: DemoProgressStore()),
    ));

    final button = find.text('How to add a Hebrew/Greek keyboard');
    await tester.scrollUntilVisible(button, 300);
    await tester.ensureVisible(button);
    await tester.pumpAndSettle();
    await tester.tap(button);
    await tester.pumpAndSettle();

    expect(find.text('Got it'), findsOneWidget);
    expect(find.textContaining('globe'), findsOneWidget);
  });
}
