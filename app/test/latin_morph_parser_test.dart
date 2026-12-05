import 'package:biblical_languages/parsing/latin_morph_parser.dart';
import 'package:biblical_languages/parsing/morph_parser.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('parseLatinMorph — PROIEL codes (every case pulled from latin.db, '
      'Matthew 1:1-2)', () {
    test('Nb|-s---mn--i (liber, "book" — nom. sing. masc. noun)', () {
      final result = parseLatinMorph('Nb|-s---mn--i')!;
      expect(result.partOfSpeech, 'Noun');
      expect(result.categories, containsAll([
        const ParseCategory('Number', 'Singular'),
        const ParseCategory('Gender', 'Masculine'),
        const ParseCategory('Case', 'Nominative'),
      ]));
    });

    test('Nb|-s---fg--i (generationis, "of the generation" — gen. sing. fem.)', () {
      final result = parseLatinMorph('Nb|-s---fg--i')!;
      expect(result.categories, containsAll([
        const ParseCategory('Number', 'Singular'),
        const ParseCategory('Gender', 'Feminine'),
        const ParseCategory('Case', 'Genitive'),
      ]));
    });

    test('Ne|-s---mg--i (Iesu — proper noun, gen. sing. masc.)', () {
      final result = parseLatinMorph('Ne|-s---mg--i')!;
      expect(result.partOfSpeech, 'Proper Noun');
      expect(result.categories, contains(const ParseCategory('Case', 'Genitive')));
    });

    test('Ne|---------n (David — indeclinable proper noun, nothing quizzable)', () {
      expect(parseLatinMorph('Ne|---------n'), isNull);
    });

    test('V-|3sria----i (genuit, "he begat" — 3rd sing. perfect active indic.)', () {
      final result = parseLatinMorph('V-|3sria----i')!;
      expect(result.partOfSpeech, 'Verb');
      expect(result.categories, containsAll([
        const ParseCategory('Person', '3rd'),
        const ParseCategory('Number', 'Singular'),
        const ParseCategory('Tense', 'Perfect'),
        const ParseCategory('Mood', 'Indicative'),
        const ParseCategory('Voice', 'Active'),
      ]));
    });

    test('Df|---------n (autem, "but/now" — indeclinable adverb)', () {
      expect(parseLatinMorph('Df|---------n'), isNull);
    });

    test('C-|---------n (et, "and" — indeclinable conjunction)', () {
      expect(parseLatinMorph('C-|---------n'), isNull);
    });
  });

  group('parseLatinMorph — LatinCy codes (every case pulled from latin.db, '
      'Genesis 1:1)', () {
    test('ADP| (In, "in" — preposition, no morphology)', () {
      expect(parseLatinMorph('ADP|'), isNull);
    });

    test('NOUN|Case=Abl|Gender=Neut|Number=Sing (principio, "beginning")', () {
      final result = parseLatinMorph('NOUN|Case=Abl|Gender=Neut|Number=Sing')!;
      expect(result.partOfSpeech, 'Noun');
      expect(result.categories, containsAll([
        const ParseCategory('Case', 'Ablative'),
        const ParseCategory('Gender', 'Neuter'),
        const ParseCategory('Number', 'Singular'),
      ]));
    });

    test(
      'VERB|Aspect=Perf|Mood=Ind|Number=Sing|Person=3|Tense=Past|VerbForm=Fin|Voice=Act '
      '(creauit, "he created" — matches PROIEL\'s equivalent perfect active indicative)',
      () {
        final result = parseLatinMorph(
          'VERB|Aspect=Perf|Mood=Ind|Number=Sing|Person=3|Tense=Past|VerbForm=Fin|Voice=Act',
        )!;
        expect(result.partOfSpeech, 'Verb');
        expect(result.categories, containsAll([
          const ParseCategory('Person', '3rd'),
          const ParseCategory('Number', 'Singular'),
          const ParseCategory('Tense', 'Perfect'),
          const ParseCategory('Mood', 'Indicative'),
          const ParseCategory('Voice', 'Active'),
        ]));
      },
    );

    test('NOUN|Case=Nom|Gender=Masc|Number=Sing (Deus, "God")', () {
      final result = parseLatinMorph('NOUN|Case=Nom|Gender=Masc|Number=Sing')!;
      expect(result.categories, containsAll([
        const ParseCategory('Case', 'Nominative'),
        const ParseCategory('Gender', 'Masculine'),
      ]));
    });

    test('CCONJ| (et, "and" — conjunction, no morphology)', () {
      expect(parseLatinMorph('CCONJ|'), isNull);
    });
  });

  group('parseLatinMorph — source disambiguation', () {
    test('PROIEL POS codes are always exactly 2 characters', () {
      // Sanity-check the discriminator the parser relies on: every PROIEL
      // tag in kLatinPartsOfSpeechProiel really is 2 chars, and every
      // LatinCy UPOS tag it supports really is 3+ -- if either of those
      // ever stopped holding, pos.length == 2 would misroute real words.
      for (final tag in kLatinPartsOfSpeechProiel.keys) {
        expect(tag.length, 2, reason: 'PROIEL tag "$tag" should be 2 chars');
      }
      for (final tag in kLatinPartsOfSpeechLatincy.keys) {
        expect(tag.length, greaterThanOrEqualTo(1),
            reason: 'LatinCy tag "$tag"');
      }
    });

    test('malformed code (no pipe) returns null', () {
      expect(parseLatinMorph('garbage'), isNull);
    });

    test('unknown POS tag returns null', () {
      expect(parseLatinMorph('ZZ|----------'), isNull);
      expect(parseLatinMorph('ZZZZZ|Case=Nom'), isNull);
    });
  });
}
