import 'package:biblical_languages/ui/script_keyboard.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('tapping Hebrew letter keys appends to the controller', (tester) async {
    final controller = TextEditingController();
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(body: ScriptKeyboard(language: 'hebrew', controller: controller)),
    ));

    await tester.tap(find.text('א'));
    await tester.tap(find.text('ב'));
    await tester.pumpAndSettle();

    expect(controller.text, 'אב');
  });

  testWidgets('backspace removes the last character', (tester) async {
    final controller = TextEditingController(text: 'αβγ');
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(body: ScriptKeyboard(language: 'greek', controller: controller)),
    ));

    await tester.tap(find.byIcon(Icons.backspace_outlined));
    await tester.pumpAndSettle();

    expect(controller.text, 'αβ');
  });

  testWidgets('a Greek diacritic key inserts a combining mark, not a visible letter', (tester) async {
    final controller = TextEditingController();
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(body: ScriptKeyboard(language: 'greek', controller: controller)),
    ));

    await tester.tap(find.text('α'));
    await tester.tap(find.text('◌́')); // acute accent key
    await tester.pumpAndSettle();

    expect(controller.text, 'α\u0301');
  });

  testWidgets('Latin keyboard shows a-z and space/backspace controls', (tester) async {
    final controller = TextEditingController();
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(body: ScriptKeyboard(language: 'latin', controller: controller)),
    ));

    await tester.tap(find.text('d'));
    await tester.tap(find.text('e'));
    await tester.tap(find.text('u'));
    await tester.tap(find.text('s'));
    await tester.pumpAndSettle();

    expect(controller.text, 'deus');
  });
}
