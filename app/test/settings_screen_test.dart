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

  testWidgets('shows keyboard install instructions', (WidgetTester tester) async {
    await tester.pumpWidget(MaterialApp(
      home: SettingsScreen(settings: const AppSettings(), onChanged: (_) {}, progress: DemoProgressStore()),
    ));

    await tester.scrollUntilVisible(find.textContaining('Hebrew (Gboard)'), 300);
    expect(find.textContaining('Hebrew (Gboard)'), findsOneWidget);
    expect(find.textContaining('Greek (Gboard)'), findsOneWidget);
  });
}
