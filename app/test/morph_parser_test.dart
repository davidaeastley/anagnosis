import 'package:biblical_languages/parsing/morph_parser.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('parseHebrewVerb (every case checked against a real corpus example)', () {
    test('Qal Perfect 3ms — HVqp3ms (בָּרָא, "he created", Genesis 1:1)', () {
      final result = parseHebrewVerb('HVqp3ms')!;
      expect(result.partOfSpeech, 'Verb');
      expect(result.categories, containsAll([
        const ParseCategory('Stem', 'Qal'),
        const ParseCategory('Aspect', 'Perfect'),
        const ParseCategory('Person', '3rd'),
        const ParseCategory('Gender', 'Masculine'),
        const ParseCategory('Number', 'Singular'),
      ]));
    });

    test('Qal Consecutive Imperfect 3ms — Vqw3ms (וַ/יֹּאמֶר, "and he said")', () {
      final result = parseHebrewVerb('Vqw3ms')!;
      expect(result.categories, contains(const ParseCategory('Aspect', 'Consecutive Imperfect')));
    });

    test('Qal Consecutive Perfect — Vqq3cp (וְ/הָיוּ, "and they will be" — weqatal)', () {
      final result = parseHebrewVerb('Vqq3cp')!;
      expect(result.categories, containsAll([
        const ParseCategory('Aspect', 'Consecutive Perfect'),
        const ParseCategory('Person', '3rd'),
        const ParseCategory('Gender', 'Common'),
        const ParseCategory('Number', 'Plural'),
      ]));
    });

    test('Qal Imperative 2mp — HVqv2mp (פְּרוּ, "be fruitful!")', () {
      final result = parseHebrewVerb('HVqv2mp')!;
      expect(result.categories, containsAll([
        const ParseCategory('Aspect', 'Imperative'),
        const ParseCategory('Person', '2nd'),
        const ParseCategory('Gender', 'Masculine'),
        const ParseCategory('Number', 'Plural'),
      ]));
    });

    test('Qal Jussive 3ms — HVqj3ms (יְהִי, "let there be")', () {
      final result = parseHebrewVerb('HVqj3ms')!;
      expect(result.categories, contains(const ParseCategory('Aspect', 'Jussive')));
    });

    test('Qal Cohortative 1cp — HVqh1cp (נִלְבְּנָה, "let us make bricks")', () {
      final result = parseHebrewVerb('HVqh1cp')!;
      expect(result.categories, containsAll([
        const ParseCategory('Aspect', 'Cohortative'),
        const ParseCategory('Person', '1st'),
      ]));
    });

    test('Qal Participle msa — HVqrmsa (עֹשֶׂה, "doing/maker") has no Person category', () {
      final result = parseHebrewVerb('HVqrmsa')!;
      expect(result.categories, containsAll([
        const ParseCategory('Aspect', 'Participle'),
        const ParseCategory('Gender', 'Masculine'),
        const ParseCategory('Number', 'Singular'),
      ]));
      expect(result.categories.map((c) => c.name), isNot(contains('Person')));
    });

    test('Qal Passive Participle — HVqsmsa (אָרוּר, "cursed")', () {
      final result = parseHebrewVerb('HVqsmsa')!;
      expect(result.categories, contains(const ParseCategory('Aspect', 'Passive Participle')));
    });

    test('Qal Infinitive Construct — Vqc (וְ/לִ/מְשֹׁל) has only Stem+Aspect', () {
      final result = parseHebrewVerb('Vqc')!;
      expect(result.categories, [
        const ParseCategory('Stem', 'Qal'),
        const ParseCategory('Aspect', 'Infinitive Construct'),
      ]);
    });

    test('Qal Infinitive Absolute — HVqa (אָכֹל)', () {
      final result = parseHebrewVerb('HVqa')!;
      expect(result.categories, contains(const ParseCategory('Aspect', 'Infinitive Absolute')));
    });

    test('Hiphil Imperfect 1cs — HVhi1cs (אַרְבֶּה)', () {
      final result = parseHebrewVerb('HVhi1cs')!;
      expect(result.categories, contains(const ParseCategory('Stem', 'Hiphil')));
      expect(result.categories, contains(const ParseCategory('Aspect', 'Imperfect')));
    });

    test('Niphal Perfect — HVNp1cs (נִחַמְתִּי)', () {
      final result = parseHebrewVerb('HVNp1cs')!;
      expect(result.categories, contains(const ParseCategory('Stem', 'Niphal')));
    });

    test('Piel and Pual and Hophal and Hithpael stems all decode', () {
      expect(parseHebrewVerb('HVpp1cs')!.categories, contains(const ParseCategory('Stem', 'Piel')));
      expect(parseHebrewVerb('HVPp3fs')!.categories, contains(const ParseCategory('Stem', 'Pual')));
      expect(parseHebrewVerb('HVHp3ms')!.categories, contains(const ParseCategory('Stem', 'Hophal')));
      expect(parseHebrewVerb('HVtrmsa')!.categories, contains(const ParseCategory('Stem', 'Hithpael')));
    });

    test('rare/poetic stems outside the 7 taught stems are unsupported (null), not guessed', () {
      // 'o' (Polel-family), 'Q', 'r', 'v', 'u', 'm' etc. are real but rare
      // stems this app's parsing guide doesn't teach — must not silently
      // mislabel them as one of the 7 supported stems.
      expect(parseHebrewVerb('HVoi3ms'), isNull); // stem 'o'
      expect(parseHebrewVerb('HVQp3ms'), isNull); // stem 'Q'
      expect(parseHebrewVerb('Vmrmsa'), isNull); // stem 'm'
    });

    test('a non-verb segment (e.g. a noun or conjunction prefix) returns null', () {
      expect(parseHebrewVerb('HNcfsa'), isNull);
      expect(parseHebrewVerb('HC'), isNull);
    });
  });

  group('parseGreekMorph (every case checked against a real corpus example)', () {
    test('Verb Aorist Active Indicative 3rd singular — V-|3AAI-S-- (ἐγέννησεν, "he begat", Matthew 1:2)', () {
      final result = parseGreekMorph('V-|3AAI-S--')!;
      expect(result.partOfSpeech, 'Verb');
      expect(result.categories, containsAll([
        const ParseCategory('Person', '3rd'),
        const ParseCategory('Tense', 'Aorist'),
        const ParseCategory('Voice', 'Active'),
        const ParseCategory('Mood', 'Indicative'),
      ]));
      // No Case/Gender for a finite verb.
      expect(result.categories.map((c) => c.name), isNot(contains('Case')));
    });

    test('Perfect Passive Participle, genitive singular masculine — V-|-XPPGSM-', () {
      final result = parseGreekMorph('V-|-XPPGSM-')!;
      expect(result.categories, containsAll([
        const ParseCategory('Tense', 'Perfect'),
        const ParseCategory('Voice', 'Passive'),
        const ParseCategory('Mood', 'Participle'),
        const ParseCategory('Case', 'Genitive'),
        const ParseCategory('Number', 'Singular'),
        const ParseCategory('Gender', 'Masculine'),
      ]));
    });

    test('Pluperfect — V-|2YAI-P-- (τεθεμελίωτο-style pluperfect form)', () {
      final result = parseGreekMorph('V-|2YAI-P--')!;
      expect(result.categories, contains(const ParseCategory('Tense', 'Pluperfect')));
      expect(result.categories, contains(const ParseCategory('Number', 'Plural')));
    });

    test('Future Passive Subjunctive-shaped code still decodes each slot independently — V-|1PPS-S--', () {
      final result = parseGreekMorph('V-|1PPS-S--')!;
      expect(result.categories, containsAll([
        const ParseCategory('Person', '1st'),
        const ParseCategory('Tense', 'Present'),
        const ParseCategory('Voice', 'Passive'),
        const ParseCategory('Mood', 'Subjunctive'),
      ]));
    });

    test('Aorist imperative — V-|2AAD-P-- (ἐξετάσατε, "search ye out!", Matthew 2:8)', () {
      final result = parseGreekMorph('V-|2AAD-P--')!;
      expect(result.categories, contains(const ParseCategory('Mood', 'Imperative')));
    });

    test('Noun nominative singular feminine — N-|----NSF- (λεγόμενος-style noun form) has no Person/Tense', () {
      final result = parseGreekMorph('N-|----NSF-')!;
      expect(result.partOfSpeech, 'Noun');
      expect(result.categories, [
        const ParseCategory('Case', 'Nominative'),
        const ParseCategory('Number', 'Singular'),
        const ParseCategory('Gender', 'Feminine'),
      ]);
    });

    test('Article genitive singular feminine — RA|----GSF-', () {
      final result = parseGreekMorph('RA|----GSF-')!;
      expect(result.partOfSpeech, 'Article');
      expect(result.categories, containsAll([
        const ParseCategory('Case', 'Genitive'),
        const ParseCategory('Gender', 'Feminine'),
      ]));
    });

    test('Adjective with Comparative degree — A-|----GSMC', () {
      final result = parseGreekMorph('A-|----GSMC')!;
      expect(result.partOfSpeech, 'Adjective');
      expect(result.categories, contains(const ParseCategory('Degree', 'Comparative')));
    });

    test('a fully bare conjunction (all slots "-") returns null — nothing to quiz', () {
      expect(parseGreekMorph('C-|--------'), isNull);
    });

    test('malformed input (wrong slot count or missing pipe) returns null rather than throwing', () {
      expect(parseGreekMorph('garbage'), isNull);
      expect(parseGreekMorph('V-|SHORT'), isNull);
      expect(parseGreekMorph('ZZ|----NSF-'), isNull); // unknown POS
    });
  });
}
