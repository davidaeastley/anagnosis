import 'package:flutter/material.dart';

/// A self-contained on-screen keyboard for typing Hebrew, Greek, or Latin —
/// built so this app never depends on the user having installed an OS-level
/// Hebrew/Greek keyboard (see settings_screen.dart's own disclaimer that
/// nothing in the app used to require one). Every typed-answer drill shares
/// this one widget rather than relying on [TextField]'s normal system
/// keyboard, which also sidesteps autocorrect/predictive text fighting a
/// learner typing an ancient language.
///
/// Letter keys append their character to [controller]; diacritic keys append
/// a standalone Unicode combining mark (niqqud for Hebrew, breathing/accent
/// marks for Greek) immediately after it — [stripDiacritics] (see
/// diacritics.dart) is what every grading call site uses to compare typed
/// answers leniently, so getting a diacritic exactly right is optional, not
/// a correctness requirement.
class ScriptKeyboard extends StatelessWidget {
  final String language; // 'hebrew' | 'greek' | 'latin'
  final TextEditingController controller;

  const ScriptKeyboard({super.key, required this.language, required this.controller});

  static const List<String> _hebrewLetters = [
    'א', 'ב', 'ג', 'ד', 'ה', 'ו', 'ז', 'ח', 'ט', 'י', 'כ',
    'ל', 'מ', 'נ', 'ס', 'ע', 'פ', 'צ', 'ק', 'ר', 'ש', 'ת',
  ];
  static const List<String> _hebrewFinals = ['ך', 'ם', 'ן', 'ף', 'ץ'];

  /// (insert char, button label) pairs — label uses a dotted-circle
  /// placeholder (◌) since a bare combining mark renders invisibly on its own.
  static const List<(String, String)> _hebrewNiqqud = [
    ('\u05B0', '◌ְ'), // sheva
    ('\u05B1', '◌ֱ'), // hataf segol
    ('\u05B2', '◌ֲ'), // hataf patach
    ('\u05B3', '◌ֳ'), // hataf qamats
    ('\u05B4', '◌ִ'), // hiriq
    ('\u05B5', '◌ֵ'), // tsere
    ('\u05B6', '◌ֶ'), // segol
    ('\u05B7', '◌ַ'), // patach
    ('\u05B8', '◌ָ'), // qamats
    ('\u05B9', '◌ֹ'), // holam
    ('\u05BB', '◌ֻ'), // qubuts
    ('\u05BC', '◌ּ'), // dagesh
    ('\u05C1', '◌ׁ'), // shin dot
    ('\u05C2', '◌ׂ'), // sin dot
  ];

  static const List<String> _greekLetters = [
    'α', 'β', 'γ', 'δ', 'ε', 'ζ', 'η', 'θ', 'ι', 'κ', 'λ', 'μ', 'ν',
    'ξ', 'ο', 'π', 'ρ', 'σ', 'ς', 'τ', 'υ', 'φ', 'χ', 'ψ', 'ω',
  ];

  static const List<(String, String)> _greekDiacritics = [
    ('\u0313', '◌᾿'), // smooth breathing
    ('\u0314', '◌῾'), // rough breathing
    ('\u0301', '◌́'), // acute
    ('\u0300', '◌̀'), // grave
    ('\u0342', '◌͂'), // circumflex
    ('\u0345', '◌ͅ'), // iota subscript
    ('\u0308', '◌̈'), // diaeresis
  ];

  static const List<String> _latinLetters = [
    'a', 'b', 'c', 'd', 'e', 'f', 'g', 'h', 'i', 'j', 'k', 'l', 'm',
    'n', 'o', 'p', 'q', 'r', 's', 't', 'u', 'v', 'w', 'x', 'y', 'z',
  ];

  void _insert(String text) {
    final selection = controller.selection;
    final cursor = selection.start >= 0 ? selection.start : controller.text.length;
    final newText = controller.text.replaceRange(cursor, cursor, text);
    controller.value = TextEditingValue(
      text: newText,
      selection: TextSelection.collapsed(offset: cursor + text.length),
    );
  }

  void _backspace() {
    final text = controller.text;
    if (text.isEmpty) return;
    final cursor = controller.selection.start >= 0 ? controller.selection.start : text.length;
    if (cursor == 0) return;
    final newText = text.replaceRange(cursor - 1, cursor, '');
    controller.value = TextEditingValue(
      text: newText,
      selection: TextSelection.collapsed(offset: cursor - 1),
    );
  }

  @override
  Widget build(BuildContext context) {
    final letters = switch (language) {
      'hebrew' => _hebrewLetters,
      'greek' => _greekLetters,
      _ => _latinLetters,
    };
    final finals = language == 'hebrew' ? _hebrewFinals : const <String>[];
    final diacritics = switch (language) {
      'hebrew' => _hebrewNiqqud,
      'greek' => _greekDiacritics,
      _ => const <(String, String)>[],
    };
    final isHebrew = language == 'hebrew';

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Directionality(
          textDirection: isHebrew ? TextDirection.rtl : TextDirection.ltr,
          child: _KeyRow(keys: [for (final l in letters) (l, l), for (final f in finals) (f, f)], onTap: _insert),
        ),
        if (diacritics.isNotEmpty) ...[
          const SizedBox(height: 4),
          _KeyRow(keys: diacritics, onTap: _insert, small: true),
        ],
        const SizedBox(height: 4),
        Row(
          children: [
            Expanded(
              child: OutlinedButton(
                onPressed: () => _insert(' '),
                child: const Text('Space'),
              ),
            ),
            const SizedBox(width: 8),
            OutlinedButton(
              onPressed: _backspace,
              child: const Icon(Icons.backspace_outlined),
            ),
          ],
        ),
      ],
    );
  }
}

class _KeyRow extends StatelessWidget {
  final List<(String, String)> keys; // (text to insert, button label)
  final void Function(String) onTap;
  final bool small;

  const _KeyRow({required this.keys, required this.onTap, this.small = false});

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 4,
      runSpacing: 4,
      children: [
        for (final (insertText, label) in keys)
          SizedBox(
            width: small ? 36 : 40,
            height: small ? 36 : 40,
            child: OutlinedButton(
              style: OutlinedButton.styleFrom(padding: EdgeInsets.zero),
              onPressed: () => onTap(insertText),
              child: Text(label, style: TextStyle(fontSize: small ? 14 : 18)),
            ),
          ),
      ],
    );
  }
}
