import 'dart:math';

import '../parsing/latin_morph_parser.dart';
import '../parsing/morph_parser.dart';
import '../srs/fsrs.dart';
import 'progress_repository.dart' show kCorrectParseXp, kReviewXp;
import 'sources.dart';
import 'study_plan.dart';
import 'vocab_word.dart';

/// Pure in-memory stand-ins for [VocabSource]/[ProgressStore], used only by
/// the web demo build (lib/demo_main.dart). sqflite doesn't run in a browser,
/// so this demo swaps in sample data purely to exercise the UI visually —
/// the real app (mobile/desktop) always uses the sqlite-backed repositories
/// in interlinear_repository.dart / progress_repository.dart, which are
/// covered by the integration tests in test/repository_test.dart against the
/// actual bundled corpus.
class DemoVocabSource implements VocabSource, ParsingSource, ReadingSource {
  // The real top-10 Hebrew and Greek words, verified against interlinear.db
  // in Phase 0 — not fabricated sample data, just hardcoded for the demo.
  static final _hebrew = [
    _w('hebrew', 853, 'אֵת', 'ʼêth', '(untranslated direct object marker)', 10978, 1),
    _w('hebrew', 3068, 'יְהֹוָה', 'Yᵉhôvâh', 'Jehovah, the LORD', 6521, 2),
    _w('hebrew', 5921, 'עַל', 'ʻal', 'above, upon, over, against', 5774, 3),
    _w('hebrew', 413, 'אֶל', 'ʼêl', 'to, toward, unto', 5510, 4),
    _w('hebrew', 834, 'אֲשֶׁר', 'ʼăsher', 'who, which, that', 5502, 5),
  ];

  static final _greek = [
    _w('greek', 3588, 'ὁ', 'ho', 'the, this, that', 19769, 1),
    _w('greek', 2532, 'καί', 'kaí', 'and, also, even', 8973, 2),
    _w('greek', 846, 'αὐτός', 'autós', 'he, she, it, self, same', 5546, 3),
    _w('greek', 4771, 'σύ', 'sý', 'thou, you', 2894, 4),
    _w('greek', 1161, 'δέ', 'dé', 'but, and, now, moreover', 2766, 5),
  ];

  // Top real Latin lemmas (and gloss text) verified against latin.db in
  // Phase 5 — see data_pipeline/latin/build_gloss.py's output.
  static final _latin = [
    _w('latin', 1, 'et', '', 'and', 50077, 1),
    _w('latin', 2, 'in', '', 'in, into, on, among, against', 33000, 2),
    _w('latin', 3, 'sum', '', 'to be, exist', 24000, 3),
    _w('latin', 6, 'dominus', '', 'a master, possessor, ruler, lord', 10000, 6),
    _w('latin', 8, 'non', '', 'not', 9000, 8),
  ];

  static VocabWord _w(String lang, int strong, String lemma, String translit, String gloss, int count, int rank) {
    return VocabWord(
      strong: strong,
      language: lang,
      lemma: lemma,
      transliteration: translit,
      gloss: gloss,
      rawCount: count,
      rank: rank,
      cumulativePct: rank * 3.5,
    );
  }

  List<VocabWord> _listFor(String language) => switch (language) {
        'hebrew' => _hebrew,
        'latin' => _latin,
        _ => _greek,
      };

  @override
  Future<int> totalWordCount(String language) async => _listFor(language).length;

  @override
  Future<VocabWord?> wordByStrong(String language, int strong) async {
    final list = _listFor(language);
    for (final w in list) {
      if (w.strong == strong) return w;
    }
    return null;
  }

  @override
  Future<List<VocabWord>> wordsByRank(String language, {required int offset, required int limit}) async {
    final list = _listFor(language);
    if (offset >= list.length) return [];
    return list.sublist(offset, (offset + limit).clamp(0, list.length));
  }

  @override
  Future<List<VocabWord>> searchWords(String language, String query, {int limit = 50}) async {
    final q = query.trim().toLowerCase();
    if (q.isEmpty) return [];
    return _listFor(language)
        .where((w) =>
            (w.lemma?.toLowerCase().contains(q) ?? false) ||
            (w.transliteration?.toLowerCase().contains(q) ?? false) ||
            (w.gloss?.toLowerCase().contains(q) ?? false))
        .take(limit)
        .toList();
  }

  @override
  Future<double> cumulativeCoverage(String language, int introducedCount) async {
    if (introducedCount <= 0) return 0;
    final list = _listFor(language);
    final clampedRank = introducedCount.clamp(1, list.length);
    return list[clampedRank - 1].cumulativePct;
  }

  // Real, verified parsing-drill examples (see test/morph_parser_test.dart)
  // — hardcoded for the demo since sqflite can't query the real corpus here.
  static final _hebrewParsing = [
    ParsingCandidate(surface: 'בָּרָא', reference: 'Genesis 1:1', parsedForm: parseHebrewVerb('HVqp3ms')!, strong: 1254),
    ParsingCandidate(surface: 'וַ/יֹּאמֶר', reference: 'Genesis 1:3', parsedForm: parseHebrewVerb('Vqw3ms')!, strong: 559),
    ParsingCandidate(surface: 'פְּרוּ', reference: 'Genesis 1:22', parsedForm: parseHebrewVerb('HVqv2mp')!, strong: 6509),
  ];
  static final _greekParsing = [
    ParsingCandidate(surface: 'ἐγέννησεν', reference: 'Matthew 1:2', parsedForm: parseGreekMorph('V-|3AAI-S--')!, strong: 1080),
    ParsingCandidate(surface: 'ἐξετάσατε', reference: 'Matthew 2:8', parsedForm: parseGreekMorph('V-|2AAD-P--')!, strong: 1833),
  ];
  // Real tagged examples pulled from latin.db (see test/latin_morph_parser_test.dart).
  static final _latinParsing = [
    ParsingCandidate(surface: 'genuit', reference: 'Matthew 1:2', parsedForm: parseLatinMorph('V-|3sria----i')!),
    ParsingCandidate(
      surface: 'creauit',
      reference: 'Genesis 1:1',
      parsedForm: parseLatinMorph(
        'VERB|Aspect=Perf|Mood=Ind|Number=Sing|Person=3|Tense=Past|VerbForm=Fin|Voice=Act',
      )!,
      strong: 10,
    ),
  ];

  @override
  Future<ParsingCandidate?> randomParsingCandidate(String language, {ParsingFilter? filter}) async {
    final list = switch (language) {
      'hebrew' => _hebrewParsing,
      'latin' => _latinParsing,
      _ => _greekParsing,
    };
    final matching = filter == null || filter.isEmpty
        ? list
        : list.where((c) => filter.matches(c.parsedForm)).toList();
    if (matching.isEmpty) return null;
    return matching[Random().nextInt(matching.length)];
  }

  // Real Genesis 1:1 / Matthew 1:1 word-by-word data, for the reading-mode
  // demo — matches what's actually in the bundled corpus.
  static final _hebrewPassage = [
    const ReadingVerse(ord: 1, reference: 'Genesis 1:1', words: [
      ReadingWord(surface: 'בְּרֵאשִׁית', strong: 7225, morph: 'HR/Ncfsa'),
      ReadingWord(surface: 'בָּרָא', strong: 1254, morph: 'HVqp3ms'),
      ReadingWord(surface: 'אֱלֹהִים', strong: 430, morph: 'HNcmpa'),
      ReadingWord(surface: 'אֵת', strong: 853, morph: 'HTo'),
      ReadingWord(surface: 'הַשָּׁמַיִם', strong: 8064, morph: 'HTd/Ncmpa'),
      ReadingWord(surface: 'וְאֵת', strong: 853, morph: 'HC/To'),
      ReadingWord(surface: 'הָאָרֶץ', strong: 776, morph: 'HTd/Ncbsa'),
    ]),
  ];
  static final _greekPassage = [
    const ReadingVerse(ord: 1, reference: 'Matthew 1:1', words: [
      ReadingWord(surface: 'Βίβλος', strong: 976, morph: 'N-|----NSF-'),
      ReadingWord(surface: 'γενέσεως', strong: 1078, morph: 'N-|----GSF-'),
      ReadingWord(surface: 'Ἰησοῦ', strong: 2424, morph: 'N-|----GSM-'),
      ReadingWord(surface: 'χριστοῦ', strong: 5547, morph: 'N-|----GSM-'),
      ReadingWord(surface: 'υἱοῦ', strong: 5207, morph: 'N-|----GSM-'),
      ReadingWord(surface: 'Δαυὶδ', strong: 1138, morph: 'N-|----GSM-'),
      ReadingWord(surface: 'υἱοῦ', strong: 5207, morph: 'N-|----GSM-'),
      ReadingWord(surface: 'Ἀβραάμ', strong: 11, morph: 'N-|----GSM-'),
    ]),
  ];

  static final _latinPassage = [
    const ReadingVerse(ord: 1, reference: 'Genesis 1:1', words: [
      ReadingWord(surface: 'In', strong: 2, morph: 'ADP|'),
      ReadingWord(surface: 'principio', strong: 9, morph: 'NOUN|Case=Abl|Gender=Neut|Number=Sing'),
      ReadingWord(
        surface: 'creauit',
        strong: 10,
        morph: 'VERB|Aspect=Perf|Mood=Ind|Number=Sing|Person=3|Tense=Past|VerbForm=Fin|Voice=Act',
      ),
      ReadingWord(surface: 'Deus', strong: 6, morph: 'NOUN|Case=Nom|Gender=Masc|Number=Sing'),
      ReadingWord(surface: 'caelum', strong: 11, morph: 'NOUN|Case=Acc|Gender=Neut|Number=Sing'),
      ReadingWord(surface: 'et', strong: 1, morph: 'CCONJ|'),
      ReadingWord(surface: 'terram', strong: 12, morph: 'NOUN|Case=Acc|Gender=Fem|Number=Sing'),
    ]),
  ];

  static final _septuagintPassage = [
    const ReadingVerse(ord: 1, reference: 'Genesis 1:1', words: [
      ReadingWord(surface: 'ἐν', strong: 1722, morph: null, lemma: 'ἐν', parsing: 'preposition'),
      ReadingWord(
        surface: 'ἐποίησεν',
        strong: 4160,
        morph: null,
        lemma: 'ποιέω',
        parsing: 'verb: aorist indicative active 3rd singular',
      ),
    ]),
  ];

  @override
  Future<List<String>> fullEntries(String language, int strong) async =>
      language == 'hebrew' && strong == 853 ? ['Sample full entry for the object marker.'] : [];

  List<ReadingVerse> _passageFor(String language) => switch (language) {
        kSeptuagint => _septuagintPassage,
        'hebrew' => _hebrewPassage,
        'latin' => _latinPassage,
        _ => _greekPassage,
      };

  @override
  Future<ReadingVerse?> verseAt(String language, int ord) async {
    final list = _passageFor(language);
    if (ord < 1 || ord > list.length) return null;
    return list[ord - 1];
  }

  @override
  Future<int> maxOrd(String language) async => _passageFor(language).length;

  @override
  Future<ReadingVerse?> randomVerse(String language, {int maxWords = 10}) async {
    final verses = _passageFor(language);
    return verses.isEmpty ? null : verses.first;
  }

  @override
  Future<List<BookInfo>> listBooks(String language) async {
    final verses = _passageFor(language);
    if (verses.isEmpty) return [];
    // The demo only bundles one sample verse per language — a single
    // one-chapter "book" is enough to exercise the passage selector's UI.
    return [
      BookInfo(
        code: 'demo',
        displayName: verses.first.reference.split(' ').sublist(0, verses.first.reference.split(' ').length - 1).join(' '),
        chapters: [ChapterInfo(chapter: '1', firstOrd: 1, lastOrd: verses.length)],
      ),
    ];
  }
}

class DemoTextbookStore implements TextbookStore {
  final List<TextbookInfo> _books = [];
  int _nextId = 1;

  @override
  Future<List<TextbookInfo>> listTextbooks() async => List.of(_books);

  @override
  Future<TextbookInfo> addTextbook({
    required String title,
    String? author,
    required String language,
    required TextbookFormat format,
    required String filePath,
  }) async {
    final book = TextbookInfo(
      id: _nextId++,
      title: title,
      author: author,
      language: language,
      format: format,
      filePath: filePath,
    );
    _books.add(book);
    return book;
  }

  @override
  Future<void> removeTextbook(int id) async {
    _books.removeWhere((b) => b.id == id);
  }

  @override
  Future<void> saveReadingPosition(int id, String position) async {
    final index = _books.indexWhere((b) => b.id == id);
    if (index != -1) _books[index] = _books[index].copyWith(lastPosition: position);
  }
}

class DemoSettingsStore implements SettingsStore {
  AppSettings _settings = const AppSettings();

  @override
  Future<AppSettings> loadSettings() async => _settings;

  @override
  Future<void> saveSettings(AppSettings settings) async => _settings = settings;
}

class DemoProgressStore implements ProgressStore {
  final Map<String, CardMemory> _memory = {};
  final Map<String, DateTime> _lastReviewed = {};
  final Map<String, DateTime> _introducedAt = {};
  final Map<String, DateTime> _dueAt = {};
  final Map<String, int> _reviewCounts = {};
  final Fsrs _fsrs = const Fsrs();

  String _key(String language, int strong) => '$language:$strong';
  String _dayKey(DateTime d) => DateTime(d.year, d.month, d.day).toIso8601String().substring(0, 10);

  @override
  Future<List<int>> dueStrongs(String language, {DateTime? now, int limit = 50}) async {
    final at = now ?? DateTime.now();
    final due = <int>[];
    _dueAt.forEach((key, dueAt) {
      final parts = key.split(':');
      if (parts[0] == language && !dueAt.isAfter(at)) {
        due.add(int.parse(parts[1]));
      }
    });
    return due.take(limit).toList();
  }

  @override
  Future<ReviewResult> gradeWord(String language, int strong, Rating rating, {DateTime? now}) async {
    final at = now ?? DateTime.now();
    final key = _key(language, strong);
    final existing = _memory[key] ?? CardMemory.fresh();
    final last = _lastReviewed[key];
    final elapsedDays = last == null ? 0.0 : at.difference(last).inHours / 24.0;

    final result = _fsrs.grade(existing, rating, elapsedDays: elapsedDays, now: at);

    _memory[key] = result.memory;
    _lastReviewed[key] = at;
    _introducedAt.putIfAbsent(key, () => at);
    _dueAt[key] = result.dueAt;

    final dayKey = _dayKey(at);
    _reviewCounts[dayKey] = (_reviewCounts[dayKey] ?? 0) + 1;

    return result;
  }

  @override
  Future<Map<String, int>> reviewCountsByDay() async => Map.of(_reviewCounts);

  @override
  Future<int> wordsIntroducedCount(String language) async {
    return _memory.keys.where((k) => k.startsWith('$language:')).length;
  }

  String _dayKeyOf(DateTime d) => DateTime(d.year, d.month, d.day).toIso8601String().substring(0, 10);

  @override
  Future<int> newWordsIntroducedToday(String language, {DateTime? now}) async {
    final at = now ?? DateTime.now();
    final today = _dayKeyOf(at);
    return _introducedAt.entries
        .where((e) => e.key.startsWith('$language:') && _dayKeyOf(e.value) == today)
        .length;
  }

  @override
  Future<Set<int>> introducedStrongs(String language) async {
    return _memory.keys
        .where((k) => k.startsWith('$language:'))
        .map((k) => int.parse(k.split(':')[1]))
        .toSet();
  }

  final List<({bool correct, DateTime at})> _parsingLog = [];

  @override
  Future<void> logParsingAnswer(String language, bool correct, {DateTime? now}) async {
    _parsingLog.add((correct: correct, at: now ?? DateTime.now()));
  }

  @override
  Future<int> totalXp() async {
    final reviewCount = _reviewCounts.values.fold(0, (a, b) => a + b);
    final correctParses = _parsingLog.where((p) => p.correct).length;
    return reviewCount * kReviewXp + correctParses * kCorrectParseXp;
  }

  @override
  Future<int> activitiesToday({DateTime? now}) async {
    final today = _dayKeyOf(now ?? DateTime.now());
    final reviews = _reviewCounts[today] ?? 0;
    final parses = _parsingLog.where((p) => _dayKeyOf(p.at) == today).length;
    return reviews + parses;
  }

  final Map<String, CardMemory> _conceptMemory = {};
  final Map<String, DateTime> _conceptLastReviewed = {};
  final Map<String, DateTime> _conceptIntroducedAt = {};
  final Map<String, DateTime> _conceptDueAt = {};

  String _conceptStoreKey(String language, String conceptKey) => '$language:$conceptKey';

  @override
  Future<ReviewResult> gradeConcept(String language, String conceptKey, Rating rating, {DateTime? now}) async {
    final at = now ?? DateTime.now();
    final key = _conceptStoreKey(language, conceptKey);
    final existing = _conceptMemory[key] ?? CardMemory.fresh();
    final last = _conceptLastReviewed[key];
    final elapsedDays = last == null ? 0.0 : at.difference(last).inHours / 24.0;

    final result = _fsrs.grade(existing, rating, elapsedDays: elapsedDays, now: at);

    _conceptMemory[key] = result.memory;
    _conceptLastReviewed[key] = at;
    _conceptIntroducedAt.putIfAbsent(key, () => at);
    _conceptDueAt[key] = result.dueAt;

    return result;
  }

  @override
  Future<List<String>> dueConceptKeys(String language, {DateTime? now, int limit = 50}) async {
    final at = now ?? DateTime.now();
    final due = <String>[];
    _conceptDueAt.forEach((key, dueAt) {
      final parts = key.split(':');
      if (parts[0] == language && !dueAt.isAfter(at)) {
        due.add(parts.sublist(1).join(':'));
      }
    });
    return due.take(limit).toList();
  }

  @override
  Future<int> conceptsIntroducedCount(String language) async {
    return _conceptMemory.keys.where((k) => k.startsWith('$language:')).length;
  }

  final Map<String, int> _lessonsCompleted = {};
  final List<({String language, int lessonIndex, DateTime at})> _lessonCompletionLog = [];

  @override
  Future<int> lessonsCompletedCount(String language) async => _lessonsCompleted[language] ?? 0;

  @override
  Future<void> completeLesson(String language, int lessonIndex) async {
    final current = _lessonsCompleted[language] ?? 0;
    final next = lessonIndex + 1;
    if (next > current) {
      _lessonsCompleted[language] = next;
      _lessonCompletionLog.add((language: language, lessonIndex: lessonIndex, at: DateTime.now()));
    }
  }

  final Map<String, StudyPlan?> _studyPlans = {};

  @override
  Future<StudyPlan?> loadStudyPlan(String language) async => _studyPlans[language];

  @override
  Future<void> saveStudyPlan(String language, StudyPlan? plan) async {
    _studyPlans[language] = plan;
  }

  @override
  Future<List<DateTime>> lessonCompletionsSince(String language, DateTime since) async {
    return _lessonCompletionLog
        .where((e) => e.language == language && !e.at.isBefore(since))
        .map((e) => e.at)
        .toList();
  }

  // The web demo's progress lives only in page memory anyway (there's no
  // real device storage behind it to back up) — these exist only so
  // DemoProgressStore satisfies ProgressStore, never actually reachable from
  // the demo's own UI.
  @override
  Future<String> exportProgressBackup() async =>
      throw UnsupportedError('Backup export is not available in the web demo.');

  @override
  Future<void> importProgressBackup(String json) async =>
      throw UnsupportedError('Backup import is not available in the web demo.');
}
