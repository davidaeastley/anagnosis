import 'dart:convert';
import 'dart:io';

import 'package:biblical_languages/data/interlinear_repository.dart';
import 'package:biblical_languages/data/progress_repository.dart';
import 'package:biblical_languages/data/sources.dart';
import 'package:biblical_languages/data/study_plan.dart';
import 'package:biblical_languages/srs/fsrs.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();
  final databaseFactory = databaseFactoryFfi;

  group('InterlinearRepository (against the real bundled asset)', () {
    late Database db;
    late InterlinearRepository repo;

    setUpAll(() async {
      // Points at the app's own bundled asset rather than a separate test
      // copy — one 93MB file on disk instead of three.
      final fixture = p.join(Directory.current.path, 'assets', 'interlinear.db');
      db = await databaseFactory.openDatabase(fixture, options: OpenDatabaseOptions(readOnly: true));
      final septuagint = await databaseFactoryFfi.openDatabase(
        '${Directory.current.path}/assets/lxx.db',
        options: OpenDatabaseOptions(readOnly: true),
      );
      final dictionaries = await databaseFactoryFfi.openDatabase(
        '${Directory.current.path}/assets/dictionaries.db',
        options: OpenDatabaseOptions(readOnly: true),
      );
      repo = InterlinearRepository(db, septuagint: septuagint, dictionaries: dictionaries);
    });

    tearDownAll(() async => db.close());

    test('top Hebrew word by rank is the direct-object marker, matching known corpus stats', () async {
      final words = await repo.wordsByRank('hebrew', offset: 0, limit: 1);
      expect(words, hasLength(1));
      expect(words.first.rank, 1);
      expect(words.first.strong, 853); // Strong's H853, אֵת
    });

    test('the Septuagint reads from its own asset, with meanings and parsing', () async {
      final verse = await repo.verseAt(kSeptuagint, 1);
      expect(verse!.reference, 'Genesis 1:1');
      final made = verse.words[2];
      expect(made.lemma, 'ποιέω');
      expect(made.parsing, 'verb: aorist indicative active 3rd singular');
      expect((await repo.wordByStrong('greek', made.strong!))!.lemma, 'ποιέω');

      final books = await repo.listBooks(kSeptuagint);
      expect(books.first.displayName, 'Genesis');
      expect(books.map((b) => b.displayName), contains('Wisdom of Solomon'));
      expect(books.last.chapters.last.lastOrd, await repo.maxOrd(kSeptuagint));
    });

    test('full dictionary entries are found by Strong\'s number, none for Latin', () async {
      expect((await repo.fullEntries('hebrew', 1254)).first, contains('shape, create'));
      expect((await repo.fullEntries('greek', 26)).single, startsWith('ἀγάπη'));
      // λόγος quotes דָּבָר, which the source text had garbled into Greek letters.
      final logos = (await repo.fullEntries('greek', 3056)).single;
      expect(logos, contains('\u05d3\u05b8\u05bc\u05d1\u05b8\u05e8'));
      expect(logos, isNot(contains('γΘ')));
      expect(logos, contains('λέγω'));
      expect(await repo.fullEntries('latin', 1), isEmpty);
    });

    test('top Greek word by rank is ὁ (the article)', () async {
      final words = await repo.wordsByRank('greek', offset: 0, limit: 1);
      expect(words.first.rank, 1);
      expect(words.first.lemma, 'ὁ');
    });

    test('wordsByRank pages correctly with offset', () async {
      final firstTen = await repo.wordsByRank('greek', offset: 0, limit: 10);
      final nextTen = await repo.wordsByRank('greek', offset: 10, limit: 10);
      expect(firstTen, hasLength(10));
      expect(nextTen, hasLength(10));
      expect(firstTen.map((w) => w.strong), isNot(containsAll(nextTen.map((w) => w.strong))));
      expect(nextTen.first.rank, 11);
    });

    test('totalWordCount matches the known vocabulary sizes from Phase 0', () async {
      expect(await repo.totalWordCount('hebrew'), 8632);
      expect(await repo.totalWordCount('greek'), 5115);
    });

    test('totalWordCount(latin) matches the merged PROIEL+LatinCy corpus', () async {
      expect(await repo.totalWordCount('latin'), 14401);
    });

    test('top Latin word by rank is "et" ("and"), matching known corpus stats', () async {
      final words = await repo.wordsByRank('latin', offset: 0, limit: 1);
      expect(words, hasLength(1));
      expect(words.first.rank, 1);
      expect(words.first.lemma, 'et');
      expect(words.first.gloss, 'and');
    });

    test('wordByStrong resolves a known lemma', () async {
      final word = await repo.wordByStrong('greek', 2316); // θεός
      expect(word, isNotNull);
      expect(word!.lemma, 'θεός');
    });

    test('searchWords matches a lemma substring', () async {
      final results = await repo.searchWords('greek', 'θεός');
      expect(results, isNotEmpty);
      expect(results.first.lemma, 'θεός');
    });

    test('searchWords matches an English gloss substring (reverse lookup)', () async {
      final results = await repo.searchWords('latin', 'master');
      expect(results, isNotEmpty);
      expect(results.any((w) => w.lemma == 'dominus'), isTrue);
    });

    test('searchWords is scoped to the requested language', () async {
      final results = await repo.searchWords('hebrew', 'θεός');
      expect(results, isEmpty);
    });

    test('searchWords returns nothing for a blank query', () async {
      expect(await repo.searchWords('greek', '   '), isEmpty);
    });

    test('cumulativeCoverage(0) is 0 and grows monotonically with rank', () async {
      expect(await repo.cumulativeCoverage('greek', 0), 0);
      final at10 = await repo.cumulativeCoverage('greek', 10);
      final at100 = await repo.cumulativeCoverage('greek', 100);
      expect(at10, greaterThan(0));
      expect(at100, greaterThan(at10));
      expect(at100, lessThanOrEqualTo(100));
    });

    test('cumulativeCoverage at rank 1 matches that word\'s own cumulative_pct', () async {
      final topWord = (await repo.wordsByRank('hebrew', offset: 0, limit: 1)).first;
      final coverage = await repo.cumulativeCoverage('hebrew', 1);
      expect(coverage, closeTo(topWord.cumulativePct, 0.01));
    });

    test('randomParsingCandidate(hebrew) returns a real supported verb form with a verse reference', () async {
      final candidate = await repo.randomParsingCandidate('hebrew');
      expect(candidate, isNotNull);
      expect(candidate!.parsedForm.partOfSpeech, 'Verb');
      expect(candidate.surface, isNotEmpty);
      expect(candidate.reference, isNotEmpty);
      expect(candidate.parsedForm.categories, isNotEmpty);
      // Every category must be one this app actually teaches.
      const supportedNames = {'Stem', 'Aspect', 'Person', 'Gender', 'Number'};
      for (final c in candidate.parsedForm.categories) {
        expect(supportedNames, contains(c.name));
      }
    });

    test('randomParsingCandidate(greek) returns a real supported form with a verse reference', () async {
      final candidate = await repo.randomParsingCandidate('greek');
      expect(candidate, isNotNull);
      expect(candidate!.surface, isNotEmpty);
      expect(candidate.reference, isNotEmpty);
      expect(candidate.parsedForm.categories, isNotEmpty);
    });

    test('randomParsingCandidate returns varied words across repeated calls, not always the same one', () async {
      final seen = <String>{};
      for (var i = 0; i < 15; i++) {
        final candidate = await repo.randomParsingCandidate('greek');
        seen.add(candidate!.surface);
      }
      expect(seen.length, greaterThan(1));
    });

    test('randomParsingCandidate returns null for an unsupported language code', () async {
      expect(await repo.randomParsingCandidate('klingon'), isNull);
    });

    test('randomParsingCandidate(latin) returns a real supported form with a verse reference', () async {
      final candidate = await repo.randomParsingCandidate('latin');
      expect(candidate, isNotNull);
      expect(candidate!.surface, isNotEmpty);
      expect(candidate.reference, isNotEmpty);
      expect(candidate.parsedForm.categories, isNotEmpty);
    });

    test('randomParsingCandidate(hebrew) with a Stem filter only ever returns that stem', () async {
      for (var i = 0; i < 10; i++) {
        final candidate = await repo.randomParsingCandidate(
          'hebrew',
          filter: const ParsingFilter(categoryValues: {'Stem': {'Piel'}}),
        );
        expect(candidate, isNotNull);
        expect(
          candidate!.parsedForm.categories.firstWhere((c) => c.name == 'Stem').value,
          'Piel',
        );
      }
    });

    test('randomParsingCandidate returns null when the filter matches nothing in a few tries', () async {
      final candidate = await repo.randomParsingCandidate(
        'hebrew',
        filter: const ParsingFilter(categoryValues: {'Stem': {'Nonexistent Stem'}}),
      );
      expect(candidate, isNull);
    });

    test('verseAt(hebrew, 1) is Genesis 1:1, with "/" morpheme markers stripped for display', () async {
      // Deliberately not hardcoding a Hebrew Unicode literal here: niqqud
      // combining marks have more than one byte-identical-looking but
      // differently-ordered representation, so the robust check is against
      // the raw source data itself (with '/' removed), not a hand-typed copy.
      final rawRows = await db.rawQuery(
        "SELECT w.json FROM words w JOIN verse v ON v.id = w.verse_id WHERE v.text_id = 'heb' AND v.ord = 1",
      );
      final rawArr = jsonDecode(rawRows.first['json'] as String) as List;
      final expectedSurfaces = rawArr.map((item) => (item[0] as String).replaceAll('/', '')).toList();

      final verse = await repo.verseAt('hebrew', 1);
      expect(verse, isNotNull);
      expect(verse!.reference, 'Genesis 1:1');
      expect(verse.words.map((w) => w.surface).toList(), expectedSurfaces);
      expect(verse.words.every((w) => !w.surface.contains('/')), isTrue);
    });

    test('verseAt resolves the main Strong\'s number even for a fused prefix+word tag', () async {
      final verse = await repo.verseAt('hebrew', 1);
      // Word index 4 of Genesis 1:1 is "the heavens": tag "d/8064" (definite
      // article prefix fused onto Ncmpa H8064) — the main word's number
      // (8064), not some artifact of the fused tag, should come through.
      expect(verse!.words[4].strong, 8064);
    });

    test('verseAt(greek, 1) is Matthew 1:1', () async {
      final verse = await repo.verseAt('greek', 1);
      expect(verse, isNotNull);
      expect(verse!.reference, 'Matthew 1:1');
      expect(verse.words.first.surface, 'Βίβλος');
      expect(verse.words.first.strong, 976);
    });

    test('verseAt returns null past the end of the corpus', () async {
      final max = await repo.maxOrd('hebrew');
      expect(await repo.verseAt('hebrew', max + 1), isNull);
    });

    test('verseAt(latin, 1) is Genesis 1:1, from the LatinCy-tagged Old Testament', () async {
      final verse = await repo.verseAt('latin', 1);
      expect(verse, isNotNull);
      expect(verse!.reference, 'Genesis 1:1');
      expect(verse.words.first.surface, 'In');
      expect(verse.words.map((w) => w.surface), contains('creauit'));
    });

    test('maxOrd matches the known full verse counts for each language', () async {
      expect(await repo.maxOrd('hebrew'), 23144);
      expect(await repo.maxOrd('greek'), 7927);
      expect(await repo.maxOrd('latin'), 34837);
    });

    test('consecutive verses advance in reading order (ord 1, 2, 3 are Genesis 1:1-3)', () async {
      final v1 = await repo.verseAt('hebrew', 1);
      final v2 = await repo.verseAt('hebrew', 2);
      final v3 = await repo.verseAt('hebrew', 3);
      expect(v1!.reference, 'Genesis 1:1');
      expect(v2!.reference, 'Genesis 1:2');
      expect(v3!.reference, 'Genesis 1:3');
    });

    test('randomVerse returns a real verse with no more than maxWords words', () async {
      final verse = await repo.randomVerse('greek', maxWords: 10);
      expect(verse, isNotNull);
      expect(verse!.words.length, lessThanOrEqualTo(10));
      expect(verse.reference, isNotEmpty);
    });

    test('randomVerse returns null for an unsupported language code', () async {
      expect(await repo.randomVerse('klingon'), isNull);
    });
  });

  group('ProgressRepository (local-only review scheduling)', () {
    late Database db;
    late ProgressRepository repo;

    setUp(() async {
      db = await databaseFactory.openDatabase(inMemoryDatabasePath);
      await createProgressSchema(db);
      repo = ProgressRepository(db);
    });

    tearDown(() async => db.close());

    test('a brand-new word has no due entry until first graded', () async {
      final due = await repo.dueStrongs('greek');
      expect(due, isEmpty);
    });

    test('grading a word schedules it and records a review log entry', () async {
      final now = DateTime(2026, 1, 1);
      await repo.gradeWord('greek', 2316, Rating.good, now: now);

      expect(await repo.wordsIntroducedCount('greek'), 1);
      final counts = await repo.reviewCountsByDay();
      expect(counts['2026-01-01'], 1);
    });

    test('a word is not due again until its scheduled interval has passed', () async {
      final now = DateTime(2026, 1, 1);
      final result = await repo.gradeWord('greek', 2316, Rating.good, now: now);

      final tooSoon = now.add(const Duration(hours: 1));
      expect(await repo.dueStrongs('greek', now: tooSoon), isEmpty);

      final afterInterval = result.dueAt.add(const Duration(minutes: 1));
      expect(await repo.dueStrongs('greek', now: afterInterval), contains(2316));
    });

    test('repeated Good reviews lengthen the interval between reviews', () async {
      var now = DateTime(2026, 1, 1);
      final first = await repo.gradeWord('hebrew', 853, Rating.good, now: now);

      now = first.dueAt;
      final second = await repo.gradeWord('hebrew', 853, Rating.good, now: now);

      expect(second.nextInterval, greaterThan(first.nextInterval));
    });

    test('review counts by day accumulate across multiple words (heatmap data)', () async {
      final day1 = DateTime(2026, 3, 1, 9);
      final day2 = DateTime(2026, 3, 2, 9);
      await repo.gradeWord('greek', 2316, Rating.good, now: day1);
      await repo.gradeWord('greek', 3588, Rating.good, now: day1);
      await repo.gradeWord('hebrew', 853, Rating.good, now: day2);

      final counts = await repo.reviewCountsByDay();
      expect(counts['2026-03-01'], 2);
      expect(counts['2026-03-02'], 1);
    });

    test('newWordsIntroducedToday counts each word once, on the day it was first introduced', () async {
      final day1 = DateTime(2026, 4, 1, 9);
      final day2 = DateTime(2026, 4, 2, 9);

      await repo.gradeWord('greek', 2316, Rating.good, now: day1);
      await repo.gradeWord('greek', 3588, Rating.good, now: day1);
      expect(await repo.newWordsIntroducedToday('greek', now: day1), 2);

      // Re-reviewing an already-introduced word the next day shouldn't count
      // as a *new* introduction, even though it's a review that day.
      final secondReview = await repo.gradeWord('greek', 2316, Rating.again, now: day2);
      expect(await repo.newWordsIntroducedToday('greek', now: day2), 0);

      // Introducing a genuinely new word on day 2 does count.
      await repo.gradeWord('greek', 846, Rating.good, now: day2);
      expect(await repo.newWordsIntroducedToday('greek', now: day2), 1);

      // Sanity: the lapse on day 2 didn't change when word 2316 was introduced.
      expect(secondReview.memory.lapses, 1);
    });

    test('newWordsIntroducedToday is per-language', () async {
      final now = DateTime(2026, 5, 1);
      await repo.gradeWord('hebrew', 853, Rating.good, now: now);
      expect(await repo.newWordsIntroducedToday('hebrew', now: now), 1);
      expect(await repo.newWordsIntroducedToday('greek', now: now), 0);
    });

    test('introducedStrongs returns every word ever graded for a language, for reading-mode highlighting', () async {
      await repo.gradeWord('hebrew', 853, Rating.good);
      await repo.gradeWord('hebrew', 3068, Rating.good);
      await repo.gradeWord('greek', 3588, Rating.good);

      expect(await repo.introducedStrongs('hebrew'), {853, 3068});
      expect(await repo.introducedStrongs('greek'), {3588});
    });

    test('totalXp awards points for every vocab review and every correct parsing answer', () async {
      expect(await repo.totalXp(), 0);

      await repo.gradeWord('hebrew', 853, Rating.again); // still XP — reviewing is the habit
      await repo.gradeWord('hebrew', 853, Rating.good);
      expect(await repo.totalXp(), 2 * kReviewXp);

      await repo.logParsingAnswer('hebrew', true);
      await repo.logParsingAnswer('hebrew', false); // wrong answers earn no XP
      expect(await repo.totalXp(), 2 * kReviewXp + 1 * kCorrectParseXp);
    });

    test('activitiesToday counts vocab reviews and parsing answers together, only for today', () async {
      final today = DateTime(2026, 7, 1, 10);
      final yesterday = today.subtract(const Duration(days: 1));

      await repo.gradeWord('hebrew', 853, Rating.good, now: yesterday);
      await repo.gradeWord('hebrew', 3068, Rating.good, now: today);
      await repo.logParsingAnswer('greek', true, now: today);
      await repo.logParsingAnswer('greek', false, now: today);

      expect(await repo.activitiesToday(now: today), 3);
      expect(await repo.activitiesToday(now: yesterday), 1);
    });

    test('loadSettings returns defaults when nothing has been saved yet', () async {
      final settings = await repo.loadSettings();
      expect(settings.viewMode, ViewMode.dark);
      expect(settings.dailyGoal, 20);
    });

    test('saveSettings persists and round-trips every field', () async {
      await repo.saveSettings(const AppSettings(
        viewMode: ViewMode.paper,
        dailyGoal: 45,
        heatmapWeeks: 12,
        heatmapColorTheme: HeatmapColorTheme.blue,
        heatmapWeekStartsMonday: true,
        heatmapShowMonthLabels: true,
      ));

      final reloaded = await repo.loadSettings();
      expect(reloaded.viewMode, ViewMode.paper);
      expect(reloaded.dailyGoal, 45);
      expect(reloaded.heatmapWeeks, 12);
      expect(reloaded.heatmapColorTheme, HeatmapColorTheme.blue);
      expect(reloaded.heatmapWeekStartsMonday, true);
      expect(reloaded.heatmapShowMonthLabels, true);
    });

    test('saving settings twice overwrites rather than duplicating the row', () async {
      await repo.saveSettings(const AppSettings(dailyGoal: 10));
      await repo.saveSettings(const AppSettings(dailyGoal: 30));

      expect((await repo.loadSettings()).dailyGoal, 30);
    });

    test('addTextbook persists and listTextbooks returns it, sorted by title', () async {
      await repo.addTextbook(
        title: 'Zephyr Grammar',
        language: 'greek',
        format: TextbookFormat.epub,
        filePath: '/tmp/zephyr.epub',
      );
      await repo.addTextbook(
        title: 'Alpha Primer',
        author: 'A. Author',
        language: 'hebrew',
        format: TextbookFormat.pdf,
        filePath: '/tmp/alpha.pdf',
      );

      final books = await repo.listTextbooks();
      expect(books.map((b) => b.title), ['Alpha Primer', 'Zephyr Grammar']);
      expect(books.first.author, 'A. Author');
      expect(books.first.format, TextbookFormat.pdf);
      expect(books.first.language, 'hebrew');
    });

    test('saveReadingPosition updates only the matching textbook', () async {
      final book = await repo.addTextbook(
        title: 'Some Reader',
        language: 'latin',
        format: TextbookFormat.epub,
        filePath: '/tmp/some.epub',
      );

      await repo.saveReadingPosition(book.id, '3');

      final reloaded = (await repo.listTextbooks()).single;
      expect(reloaded.lastPosition, '3');
    });

    test('removeTextbook deletes it from the library', () async {
      final book = await repo.addTextbook(
        title: 'Gone Soon',
        language: 'general',
        format: TextbookFormat.pdf,
        filePath: '/tmp/gone.pdf',
      );

      await repo.removeTextbook(book.id);

      expect(await repo.listTextbooks(), isEmpty);
    });

    test('a brand-new concept has no due entry until first graded', () async {
      expect(await repo.dueConceptKeys('hebrew'), isEmpty);
      expect(await repo.conceptsIntroducedCount('hebrew'), 0);
    });

    test('grading a concept schedules it independently of the vocab deck', () async {
      final now = DateTime(2026, 1, 1);
      await repo.gradeConcept('hebrew', 'Stem:Piel', Rating.good, now: now);

      expect(await repo.conceptsIntroducedCount('hebrew'), 1);
      // Vocab deck untouched by a concept grade.
      expect(await repo.wordsIntroducedCount('hebrew'), 0);
    });

    test('a concept is not due again until its scheduled interval has passed', () async {
      final now = DateTime(2026, 1, 1);
      final result = await repo.gradeConcept('hebrew', 'Stem:Piel', Rating.good, now: now);

      expect(await repo.dueConceptKeys('hebrew', now: now), isEmpty);
      expect(await repo.dueConceptKeys('hebrew', now: result.dueAt.add(const Duration(minutes: 1))),
          contains('Stem:Piel'));
    });

    test('lessonsCompletedCount is 0 for a language with no completed lessons', () async {
      expect(await repo.lessonsCompletedCount('hebrew'), 0);
    });

    test('completeLesson advances the count and is per-language', () async {
      await repo.completeLesson('hebrew', 0);
      expect(await repo.lessonsCompletedCount('hebrew'), 1);
      expect(await repo.lessonsCompletedCount('greek'), 0);

      await repo.completeLesson('hebrew', 1);
      expect(await repo.lessonsCompletedCount('hebrew'), 2);
    });

    test('completeLesson is idempotent — re-finishing an earlier lesson never regresses progress', () async {
      await repo.completeLesson('hebrew', 2);
      expect(await repo.lessonsCompletedCount('hebrew'), 3);

      await repo.completeLesson('hebrew', 0);
      expect(await repo.lessonsCompletedCount('hebrew'), 3);
    });

    test('completeLesson records a timestamped entry in the completion log, once per real advance', () async {
      final before = DateTime.now().subtract(const Duration(seconds: 1));
      await repo.completeLesson('hebrew', 0);
      await repo.completeLesson('hebrew', 1);
      await repo.completeLesson('hebrew', 0); // no-op: already behind the recorded count

      final entries = await repo.lessonCompletionsSince('hebrew', before);
      expect(entries.length, 2);
    });

    test('lessonCompletionsSince only returns entries on/after the cutoff, and is per-language', () async {
      final cutoff = DateTime.now();
      await repo.completeLesson('greek', 0);

      expect(await repo.lessonCompletionsSince('greek', cutoff), hasLength(1));
      expect(await repo.lessonCompletionsSince('greek', cutoff.add(const Duration(days: 1))), isEmpty);
      expect(await repo.lessonCompletionsSince('latin', cutoff), isEmpty);
    });

    test('loadStudyPlan returns null when nothing has been saved yet', () async {
      expect(await repo.loadStudyPlan('hebrew'), isNull);
    });

    test('saveStudyPlan persists and round-trips a target-date plan', () async {
      final plan = StudyPlan.targetDate(targetBlockLabel: 'Year 2', targetDate: DateTime(2027, 6, 1));
      await repo.saveStudyPlan('hebrew', plan);

      final loaded = await repo.loadStudyPlan('hebrew');
      expect(loaded, isNotNull);
      expect(loaded!.mode, StudyPlanMode.targetDate);
      expect(loaded.targetBlockLabel, 'Year 2');
      expect(loaded.targetDate, DateTime(2027, 6, 1));
    });

    test('saveStudyPlan persists and round-trips a volume plan, and is per-language', () async {
      await repo.saveStudyPlan('greek', const StudyPlan.volume(lessonsPerWeek: 7));

      final greekPlan = await repo.loadStudyPlan('greek');
      expect(greekPlan!.mode, StudyPlanMode.volume);
      expect(greekPlan.lessonsPerWeek, 7);
      expect(await repo.loadStudyPlan('latin'), isNull);
    });

    test('saveStudyPlan with null clears a previously saved plan', () async {
      await repo.saveStudyPlan('hebrew', const StudyPlan.volume(lessonsPerWeek: 3));
      expect(await repo.loadStudyPlan('hebrew'), isNotNull);

      await repo.saveStudyPlan('hebrew', null);
      expect(await repo.loadStudyPlan('hebrew'), isNull);
    });

    test('exportProgressBackup / importProgressBackup round-trips everything it covers', () async {
      final now = DateTime(2026, 1, 1);
      await repo.gradeWord('greek', 2316, Rating.good, now: now);
      await repo.gradeConcept('hebrew', 'Stem:Piel', Rating.good, now: now);
      await repo.logParsingAnswer('latin', true, now: now);
      await repo.completeLesson('hebrew', 0);
      await repo.saveStudyPlan('hebrew', const StudyPlan.volume(lessonsPerWeek: 5));
      await repo.saveSettings(const AppSettings(dailyGoal: 42));

      final backup = await repo.exportProgressBackup();

      // A fresh, empty database restored from the backup should see
      // everything the original did. singleInstance: false, since sqflite
      // otherwise caches connections by path — and inMemoryDatabasePath is
      // the same literal path as the outer group's own `db`, which would
      // alias the two and make closing one close both.
      final freshDb = await databaseFactory.openDatabase(
        inMemoryDatabasePath,
        options: OpenDatabaseOptions(singleInstance: false),
      );
      await createProgressSchema(freshDb);
      final restored = ProgressRepository(freshDb);
      await restored.importProgressBackup(backup);

      expect(await restored.wordsIntroducedCount('greek'), 1);
      expect(await restored.conceptsIntroducedCount('hebrew'), 1);
      expect((await restored.loadSettings()).dailyGoal, 42);
      expect(await restored.lessonsCompletedCount('hebrew'), 1);
      final plan = await restored.loadStudyPlan('hebrew');
      expect(plan?.lessonsPerWeek, 5);

      await freshDb.close();
    });

    test('importProgressBackup replaces existing data rather than merging it', () async {
      await repo.gradeWord('greek', 2316, Rating.good);

      final emptyDb = await databaseFactory.openDatabase(
        inMemoryDatabasePath,
        options: OpenDatabaseOptions(singleInstance: false),
      );
      await createProgressSchema(emptyDb);
      final emptyBackup = await ProgressRepository(emptyDb).exportProgressBackup();
      await emptyDb.close();

      await repo.importProgressBackup(emptyBackup);
      expect(await repo.wordsIntroducedCount('greek'), 0);
    });
  });

  group('progress DB migration (v1 -> v2: adds introduced_at)', () {
    late String dbPath;

    setUp(() {
      dbPath = p.join(
        Directory.systemTemp.path,
        'progress_migration_test_${DateTime.now().microsecondsSinceEpoch}.db',
      );
    });

    tearDown(() async {
      final file = File(dbPath);
      if (await file.exists()) await file.delete();
    });

    test('existing v1 rows survive, and introduced_at is backfilled from last_reviewed_at', () async {
      // Simulate a real v1 install: the pre-migration schema, with no
      // version tracking, holding review history a real user would have.
      final v1 = await databaseFactory.openDatabase(dbPath);
      await v1.execute('''
        CREATE TABLE card_state (
          language TEXT NOT NULL,
          strong INTEGER NOT NULL,
          stability REAL NOT NULL,
          difficulty REAL NOT NULL,
          state INTEGER NOT NULL,
          reps INTEGER NOT NULL,
          lapses INTEGER NOT NULL,
          last_reviewed_at TEXT,
          due_at TEXT NOT NULL,
          PRIMARY KEY (language, strong)
        )
      ''');
      await v1.execute('''
        CREATE TABLE review_log (
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          language TEXT NOT NULL,
          strong INTEGER NOT NULL,
          rating INTEGER NOT NULL,
          reviewed_at TEXT NOT NULL
        )
      ''');
      await v1.insert('card_state', {
        'language': 'hebrew',
        'strong': 853,
        'stability': 5.2,
        'difficulty': 4.1,
        'state': CardState.review.index,
        'reps': 3,
        'lapses': 0,
        'last_reviewed_at': '2026-01-15T09:00:00.000',
        'due_at': '2026-01-20T09:00:00.000',
      });
      await v1.insert('review_log', {
        'language': 'hebrew',
        'strong': 853,
        'rating': Rating.good.index,
        'reviewed_at': '2026-01-15T09:00:00.000',
      });
      await v1.close();

      // Reopening at the current version is exactly what happens when a real
      // user upgrades the app without losing their device's local data.
      final migrated = await databaseFactory.openDatabase(
        dbPath,
        options: OpenDatabaseOptions(
          version: kProgressDbVersion,
          onCreate: onCreateProgressDb,
          onUpgrade: onUpgradeProgressDb,
        ),
      );
      final repo = ProgressRepository(migrated);

      // The pre-existing review history is untouched.
      final rows = await migrated.query('card_state', where: 'language = ? AND strong = ?', whereArgs: ['hebrew', 853]);
      expect(rows, hasLength(1));
      expect(rows.first['stability'], 5.2);
      expect(rows.first['reps'], 3);
      expect(await repo.wordsIntroducedCount('hebrew'), 1);

      // introduced_at exists now and was backfilled from the only date v1 had.
      expect(rows.first['introduced_at'], '2026-01-15T09:00:00.000');

      // The daily cap (the feature this migration exists to support) works
      // correctly on migrated data: re-reviewing this word today is not a
      // *new* introduction (it predates the cap entirely).
      expect(await repo.newWordsIntroducedToday('hebrew', now: DateTime(2026, 1, 15, 9)), 1);
      expect(await repo.newWordsIntroducedToday('hebrew', now: DateTime(2026, 3, 1)), 0);

      // And grading still works going forward post-migration.
      final result = await repo.gradeWord('hebrew', 853, Rating.good, now: DateTime(2026, 3, 1));
      expect(result.memory.reps, 4);

      await migrated.close();
    });

    test('a brand-new (post-migration-era) database skips migration and gets the latest schema directly', () async {
      final db = await databaseFactory.openDatabase(
        dbPath,
        options: OpenDatabaseOptions(
          version: kProgressDbVersion,
          onCreate: onCreateProgressDb,
          onUpgrade: onUpgradeProgressDb,
        ),
      );
      final repo = ProgressRepository(db);

      final result = await repo.gradeWord('greek', 3588, Rating.good, now: DateTime(2026, 6, 1));
      expect(result.memory.reps, 1);
      expect(await repo.newWordsIntroducedToday('greek', now: DateTime(2026, 6, 1)), 1);

      await db.close();
    });

    test('a v2 database (no parsing_log) upgrades cleanly and can log parsing answers afterward', () async {
      // Simulate a real v2 install: has introduced_at already, but predates
      // the parsing_log table entirely.
      final v2 = await databaseFactory.openDatabase(dbPath);
      await createProgressSchema(v2); // v2 and v3 share the same card_state/review_log shape
      await v2.execute('DROP TABLE parsing_log'); // ...except parsing_log, which v2 never had
      await v2.insert('card_state', {
        'language': 'greek',
        'strong': 3588,
        'stability': 2.4,
        'difficulty': 4.93,
        'state': CardState.review.index,
        'reps': 1,
        'lapses': 0,
        'introduced_at': '2026-02-01T09:00:00.000',
        'last_reviewed_at': '2026-02-01T09:00:00.000',
        'due_at': '2026-02-03T09:00:00.000',
      });
      await v2.close();

      final migrated = await databaseFactory.openDatabase(
        dbPath,
        options: OpenDatabaseOptions(
          version: kProgressDbVersion,
          onCreate: onCreateProgressDb,
          onUpgrade: onUpgradeProgressDb,
        ),
      );
      final repo = ProgressRepository(migrated);

      // Existing v2 data is untouched.
      expect(await repo.wordsIntroducedCount('greek'), 1);

      // The new table exists and actually works now (no review_log entry was
      // seeded above, only card_state, so XP here is parsing-only).
      await repo.logParsingAnswer('greek', true, now: DateTime(2026, 2, 2));
      expect(await repo.totalXp(), kCorrectParseXp);

      await migrated.close();
    });
  });
}
