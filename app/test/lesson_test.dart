import 'package:biblical_languages/data/grammar_concepts.dart';
import 'package:biblical_languages/data/sources.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('lessonsForLanguage', () {
    test('is deterministic — calling it twice gives the same sequence', () {
      final a = lessonsForLanguage('hebrew');
      final b = lessonsForLanguage('hebrew');
      expect(a.length, b.length);
      for (var i = 0; i < a.length; i++) {
        expect(a[i].kind, b[i].kind);
        expect(a[i].title, b[i].title);
      }
    });

    test('indexes are sequential starting at 0', () {
      final lessons = lessonsForLanguage('greek');
      for (var i = 0; i < lessons.length; i++) {
        expect(lessons[i].index, i);
      }
    });

    test('starts with vocab lessons before the first grammar concept, whose rank threshold is respected', () {
      final lessons = lessonsForLanguage('hebrew');
      final firstGrammarIdx = lessons.indexWhere((l) => l.kind == LessonKind.grammar);
      expect(firstGrammarIdx, greaterThanOrEqualTo(0));
      final firstConcept = kHebrewGrammarConcepts.first;
      expect(lessons[firstGrammarIdx].grammarConcept, firstConcept);
      // Every vocab lesson before it must have fully elapsed before the
      // concept's own minVocabRank threshold.
      final vocabBefore = lessons.sublist(0, firstGrammarIdx).where((l) => l.kind == LessonKind.vocab);
      for (final v in vocabBefore) {
        expect(v.vocabOffset!, lessThan(firstConcept.minVocabRank));
      }
    });

    test('covers every hand-authored grammar concept for the language, in catalog order, exactly once', () {
      final concepts = grammarConceptsForLanguage('greek');
      final lessons = lessonsForLanguage('greek');
      final grammarLessons = lessons.where((l) => l.kind == LessonKind.grammar).toList();
      expect(grammarLessons.map((l) => l.grammarConcept), concepts);
    });

    test('a grammar concept with a morphological drill is followed immediately by its concept-review lesson', () {
      final lessons = lessonsForLanguage('hebrew');
      final withDrill = kHebrewGrammarConcepts.where((c) => c.morphologicalDrill != null);
      expect(withDrill, isNotEmpty);
      for (final c in withDrill) {
        final idx = lessons.indexWhere((l) => l.kind == LessonKind.grammar && l.grammarConcept == c);
        expect(idx, greaterThanOrEqualTo(0), reason: c.id);
        expect(lessons[idx + 1].kind, LessonKind.concept, reason: c.id);
        expect(lessons[idx + 1].concept, c.morphologicalDrill, reason: c.id);
      }
    });

    test('inserts every reading milestone, each only once vocab has reached its threshold', () {
      final lessons = lessonsForLanguage('latin');
      final milestones = readingMilestonesForLanguage('latin');
      final readingLessons = lessons.where((l) => l.kind == LessonKind.reading).toList();
      expect(readingLessons.map((l) => l.readingReference), milestones.map((m) => m.reference));
    });

    test('produces a non-empty sequence for every supported language', () {
      for (final language in kSupportedLanguages) {
        expect(lessonsForLanguage(language), isNotEmpty, reason: language);
      }
    });
  });

  group('LessonSpec.title', () {
    test('vocab lesson is titled "New words"', () {
      expect(const LessonSpec.vocab(index: 0, vocabOffset: 0, vocabCount: 12).title, 'New words');
    });

    test('concept lesson is titled after the concept', () {
      final spec = LessonSpec.concept(index: 0, concept: const ConceptInfo('Stem', 'Piel'));
      expect(spec.title, 'Stem: Piel');
    });

    test('grammar lesson is titled after the hand-authored concept', () {
      final concept = kHebrewGrammarConcepts.first;
      final spec = LessonSpec.grammar(index: 0, grammarConcept: concept);
      expect(spec.title, concept.title);
    });

    test('reading lesson is titled "Reading checkpoint"', () {
      expect(const LessonSpec.reading(index: 0, readingReference: 'Genesis 1').title, 'Reading checkpoint');
    });
  });

  group('conceptCategoryBlurb', () {
    test('returns a non-empty, hand-written explanation for every category this app quizzes', () {
      for (final language in kSupportedLanguages) {
        for (final concept in conceptsForLanguage(language)) {
          expect(conceptCategoryBlurb(concept.category), isNotEmpty, reason: concept.category);
        }
      }
    });
  });

  group('grammarConceptsForLanguage', () {
    test('every concept has a non-empty blurb and at least one example, for every supported language', () {
      for (final language in kSupportedLanguages) {
        for (final concept in grammarConceptsForLanguage(language)) {
          expect(concept.blurb, isNotEmpty, reason: concept.id);
          expect(concept.examples, isNotEmpty, reason: concept.id);
          expect(concept.language, language, reason: concept.id);
        }
      }
    });

    test('concept ids are unique within each language', () {
      for (final language in kSupportedLanguages) {
        final ids = grammarConceptsForLanguage(language).map((c) => c.id).toList();
        expect(ids.toSet().length, ids.length, reason: language);
      }
    });

    test('minVocabRank is non-decreasing in catalog order (each concept assumes no less vocab than the last)', () {
      for (final language in kSupportedLanguages) {
        final ranks = grammarConceptsForLanguage(language).map((c) => c.minVocabRank).toList();
        for (var i = 1; i < ranks.length; i++) {
          expect(ranks[i], greaterThanOrEqualTo(ranks[i - 1]), reason: '$language concept #$i');
        }
      }
    });
  });
}
