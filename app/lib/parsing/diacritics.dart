import 'diacritics_data.dart';

/// Removes vowel points, accents, and breathing marks from [text] — used to
/// lenient-grade a typed answer against the corpus's own (fully marked)
/// surface form. Typing exact Hebrew niqqud or Greek polytonic diacritics on
/// an on-screen keyboard is fiddly and not the point of a writing/spelling
/// drill; getting the consonants/letters right is. Both the typed answer and
/// the correct answer should be run through this before comparing.
///
/// Works rune-by-rune: a precomposed accented character (e.g. "ά", "é") is
/// replaced by its bare base letter via [kDecompositionBase]; a standalone
/// combining mark (e.g. a Hebrew niqqud point following its consonant, the
/// way this app's own on-screen keyboard inserts them — see
/// [ScriptKeyboard]) is dropped via [kCombiningMarks]. Case is also folded
/// (toLowerCase) so Latin answers aren't marked wrong over capitalization.
String stripDiacritics(String text) {
  final buffer = StringBuffer();
  for (final rune in text.runes) {
    if (kCombiningMarks.contains(rune)) continue;
    final base = kDecompositionBase[rune];
    buffer.write(base ?? String.fromCharCode(rune));
  }
  return buffer.toString().toLowerCase();
}

/// Whether [typed] matches [correct] once both are diacritic-stripped and
/// surrounding whitespace is trimmed — the standard grading rule for every
/// typed-answer drill in this app (see [ScriptKeyboard] callers).
bool matchesLeniently(String typed, String correct) {
  return stripDiacritics(typed.trim()) == stripDiacritics(correct.trim());
}
