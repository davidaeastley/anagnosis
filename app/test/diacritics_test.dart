import 'package:biblical_languages/parsing/diacritics.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('stripDiacritics', () {
    test('removes Hebrew niqqud, leaving the bare consonants', () {
      expect(stripDiacritics('בָּרָא'), 'ברא');
    });

    test('removes Greek breathing/accent marks from precomposed letters', () {
      // ἐγέννησεν ("he begat") with smooth breathing + accent on the first vowel.
      expect(stripDiacritics('ἐγέννησεν'), 'εγεννησεν');
    });

    test('removes a standalone combining mark the on-screen keyboard would insert', () {
      // Base letter + a separately-inserted combining acute accent (U+0301).
      expect(stripDiacritics('α\u0301'), 'α');
    });

    test('folds Latin case and leaves plain Latin letters alone', () {
      expect(stripDiacritics('Dominus'), 'dominus');
    });

    test('is a no-op on already-bare text', () {
      expect(stripDiacritics('hello'), 'hello');
    });
  });

  group('matchesLeniently', () {
    test('matches despite missing niqqud', () {
      expect(matchesLeniently('ברא', 'בָּרָא'), isTrue);
    });

    test('matches despite missing Greek diacritics', () {
      expect(matchesLeniently('εγεννησεν', 'ἐγέννησεν'), isTrue);
    });

    test('ignores surrounding whitespace', () {
      expect(matchesLeniently('  ברא  ', 'בָּרָא'), isTrue);
    });

    test('still fails on a genuinely different word', () {
      expect(matchesLeniently('לא', 'בָּרָא'), isFalse);
    });
  });
}
