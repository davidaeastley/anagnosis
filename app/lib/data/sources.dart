import '../parsing/latin_morph_parser.dart';
import '../parsing/morph_parser.dart';
import '../srs/fsrs.dart';
import 'grammar_concepts.dart';
import 'study_plan.dart';
import 'vocab_word.dart';

/// Every language this app currently teaches, in the order shown in the UI.
const List<String> kSupportedLanguages = ['hebrew', 'greek', 'latin'];

/// The Septuagint: a second Greek corpus for [ReadingSource], not a language of
/// its own — vocabulary and progress for it are still filed under 'greek'.
const String kSeptuagint = 'lxx';

/// Display name for a language code, e.g. for screen titles.
String languageLabel(String language) => switch (language) {
      'hebrew' => 'Hebrew',
      'greek' => 'Greek',
      'latin' => 'Latin',
      kSeptuagint => 'Septuagint',
      _ => language,
    };

/// One real, attested word form pulled from the corpus for a parsing drill —
/// never a hand-written question, always something actually written in the
/// text, graded against the morphology already tagged on it.
class ParsingCandidate {
  final String surface;
  final String reference; // e.g. "Genesis 1:1"
  final ParsedForm parsedForm;

  /// This word's Strong's number, if the corpus tagged one — doubles as the
  /// lemma key [VocabSource.wordByStrong] is keyed on, so a produce-mode
  /// drill can show the word's gloss alongside its target morphology. Null
  /// for a word the corpus didn't tag with a number (rare, but possible).
  final int? strong;

  const ParsingCandidate({
    required this.surface,
    required this.reference,
    required this.parsedForm,
    this.strong,
  });
}

/// A restriction on which attested words [ParsingSource.randomParsingCandidate]
/// may return — Phase 10's "choose what kinds of verbs you want to drill on"
/// filter. Both fields are empty by default (no restriction).
class ParsingFilter {
  /// If non-empty, only words whose [ParsedForm.partOfSpeech] is in this set.
  final Set<String> partsOfSpeech;

  /// If non-empty, only words that have a category by this name whose value
  /// is in the given set — e.g. {'Stem': {'Piel', 'Hiphil'}} restricts Hebrew
  /// drills to those two stems. A word with no category by that name at all
  /// (e.g. a noun, which has no "Stem") fails the filter once it's present.
  final Map<String, Set<String>> categoryValues;

  const ParsingFilter({this.partsOfSpeech = const {}, this.categoryValues = const {}});

  bool get isEmpty => partsOfSpeech.isEmpty && categoryValues.isEmpty;

  bool matches(ParsedForm form) {
    if (partsOfSpeech.isNotEmpty && !partsOfSpeech.contains(form.partOfSpeech)) return false;
    for (final entry in categoryValues.entries) {
      ParseCategory? found;
      for (final c in form.categories) {
        if (c.name == entry.key) {
          found = c;
          break;
        }
      }
      if (found == null || !entry.value.contains(found.value)) return false;
    }
    return true;
  }
}

/// Abstraction over "where parsing-drill candidates come from" — Pillar 2.
abstract class ParsingSource {
  /// A random attested word this parser supports (see morph_parser.dart for
  /// what's covered) matching [filter] if given, or null if none could be
  /// found in a reasonable number of attempts (shouldn't happen in practice
  /// for an unfiltered query — verbs are common — but a narrow filter, e.g. a
  /// rare stem, can legitimately turn up nothing).
  Future<ParsingCandidate?> randomParsingCandidate(String language, {ParsingFilter? filter});
}

/// One quizzable grammatical concept — a (category, value) pair, e.g. Hebrew
/// Stem=Piel or Greek Tense=Aorist — that Phase 10's concept review drills on
/// independently of any one vocabulary word. Reviewed on its own FSRS
/// schedule (see ProgressStore.gradeConcept), separate from vocab: concepts
/// are few and settle into long review intervals quickly, unlike the much
/// larger, constantly-growing vocab deck.
class ConceptInfo {
  final String category;
  final String value;
  const ConceptInfo(this.category, this.value);

  /// Stable identifier for storage, e.g. "Stem:Piel".
  String get key => '$category:$value';
  String get label => '$category: $value';

  @override
  bool operator ==(Object other) =>
      other is ConceptInfo && other.category == category && other.value == value;
  @override
  int get hashCode => Object.hash(category, value);
}

/// The fixed set of concepts quizzable for [language], in the order they're
/// introduced. Deliberately limited to each language's central "verb type"
/// system — Hebrew's stems; Greek/Latin's tense-voice-mood system — rather
/// than every quizzable category morph_parser.dart knows about, matching the
/// roadmap's "kinds of verbs" concept-review request.
List<ConceptInfo> conceptsForLanguage(String language) {
  switch (language) {
    case 'hebrew':
      return [for (final stem in kHebrewStems.values) ConceptInfo('Stem', stem)];
    case 'greek':
      return [
        for (final tense in kGreekCategoryOptions['Tense']!) ConceptInfo('Tense', tense),
        for (final voice in kGreekCategoryOptions['Voice']!) ConceptInfo('Voice', voice),
        for (final mood in kGreekCategoryOptions['Mood']!) ConceptInfo('Mood', mood),
      ];
    case 'latin':
      return [
        for (final tense in kLatinCategoryOptions['Tense']!) ConceptInfo('Tense', tense),
        for (final voice in kLatinCategoryOptions['Voice']!) ConceptInfo('Voice', voice),
        for (final mood in kLatinCategoryOptions['Mood']!) ConceptInfo('Mood', mood),
      ];
    default:
      return [];
  }
}

/// One word within a verse being read — surface form for display, plus
/// enough to look up its gloss/parse on tap. [strong] is the *main* word's
/// Strong's number even when the underlying tag combines a prefix morpheme
/// with it (e.g. Hebrew "b/7225"), since that's what's pedagogically useful
/// to show a reader; the raw [morph] tag is kept as-is for the parser.
class ReadingWord {
  final String surface;
  final int? strong;
  final String? morph;

  /// Dictionary form and ready-to-show parsing, for corpora (the Septuagint)
  /// that supply these instead of a [morph] tag.
  final String? lemma;
  final String? parsing;

  const ReadingWord({
    required this.surface,
    required this.strong,
    required this.morph,
    this.lemma,
    this.parsing,
  });
}

class ReadingVerse {
  final int ord;
  final String reference;
  final List<ReadingWord> words;
  const ReadingVerse({required this.ord, required this.reference, required this.words});
}

/// One chapter's position within the corpus's `ord` sequence — [firstOrd]
/// and [lastOrd] bound the range of verses belonging to it, so the reader
/// can jump straight to a chapter (Phase 9's passage selector) or pull every
/// word in it (Phase 9's "teach me this passage" flow) without a dedicated
/// SQL query per feature.
class ChapterInfo {
  final String chapter;
  final int firstOrd;
  final int lastOrd;
  const ChapterInfo({required this.chapter, required this.firstOrd, required this.lastOrd});
}

class BookInfo {
  final String code;
  final String displayName;
  final List<ChapterInfo> chapters;
  const BookInfo({required this.code, required this.displayName, required this.chapters});
}

/// Hebrew/Greek book codes, as stored in the bundled corpus's `verse.book`
/// column, to the display names readers expect — these are real abbreviated
/// codes (not full words), so unlike Latin's they can't be derived
/// mechanically from the code itself (see [bookDisplayName]).
const Map<String, String> kHebrewBookNames = {
  'gen': 'Genesis', 'exod': 'Exodus', 'lev': 'Leviticus', 'num': 'Numbers', 'deut': 'Deuteronomy',
  'josh': 'Joshua', 'judg': 'Judges', 'ruth': 'Ruth', '1sam': '1 Samuel', '2sam': '2 Samuel',
  '1kgs': '1 Kings', '2kgs': '2 Kings', '1chr': '1 Chronicles', '2chr': '2 Chronicles',
  'ezra': 'Ezra', 'neh': 'Nehemiah', 'esth': 'Esther', 'job': 'Job', 'ps': 'Psalms',
  'prov': 'Proverbs', 'eccl': 'Ecclesiastes', 'song': 'Song of Solomon', 'isa': 'Isaiah',
  'jer': 'Jeremiah', 'lam': 'Lamentations', 'ezek': 'Ezekiel', 'dan': 'Daniel', 'hos': 'Hosea',
  'joel': 'Joel', 'amos': 'Amos', 'obad': 'Obadiah', 'jonah': 'Jonah', 'mic': 'Micah',
  'nah': 'Nahum', 'hab': 'Habakkuk', 'zeph': 'Zephaniah', 'hag': 'Haggai', 'zech': 'Zechariah',
  'mal': 'Malachi',
};

const Map<String, String> kGreekBookNames = {
  'matt': 'Matthew', 'mark': 'Mark', 'luke': 'Luke', 'john': 'John', 'acts': 'Acts',
  'rom': 'Romans', '1cor': '1 Corinthians', '2cor': '2 Corinthians', 'gal': 'Galatians',
  'eph': 'Ephesians', 'phil': 'Philippians', 'col': 'Colossians', '1thess': '1 Thessalonians',
  '2thess': '2 Thessalonians', '1tim': '1 Timothy', '2tim': '2 Timothy', 'titus': 'Titus',
  'phlm': 'Philemon', 'heb': 'Hebrews', 'jas': 'James', '1pet': '1 Peter', '2pet': '2 Peter',
  '1john': '1 John', '2john': '2 John', '3john': '3 John', 'jude': 'Jude', 'rev': 'Revelation',
};

/// Books the Septuagint has beyond the Hebrew canon.
const Map<String, String> kSeptuagintBookNames = {
  '1esd': '1 Esdras', 'tob': 'Tobit', 'jdt': 'Judith', 'addesth': 'Additions to Esther',
  'wis': 'Wisdom of Solomon', 'sir': 'Sirach', 'bar': 'Baruch', 'sg3': 'Song of the Three',
  'sus': 'Susanna', 'bel': 'Bel and the Dragon', 'prman': 'Prayer of Manasseh',
  '1macc': '1 Maccabees', '2macc': '2 Maccabees', '3macc': '3 Maccabees',
  '4macc': '4 Maccabees', 'ps151': 'Psalm 151',
};

/// [bookCode] as stored in `verse.book` -> a display name. Latin's codes are
/// already full words (e.g. "song_of_solomon"), so they're title-cased
/// mechanically rather than needing their own lookup table.
String bookDisplayName(String language, String bookCode) {
  final known = switch (language) {
    'hebrew' => kHebrewBookNames[bookCode],
    'greek' => kGreekBookNames[bookCode],
    kSeptuagint => kHebrewBookNames[bookCode] ?? kSeptuagintBookNames[bookCode],
    _ => null,
  };
  if (known != null) return known;
  return bookCode.split('_').map((w) => w.isEmpty ? w : '${w[0].toUpperCase()}${w.substring(1)}').join(' ');
}

enum PassageDifficulty { easy, medium, hard }

String passageDifficultyLabel(PassageDifficulty d) => switch (d) {
      PassageDifficulty.easy => 'Easy',
      PassageDifficulty.medium => 'Medium',
      PassageDifficulty.hard => 'Hard',
    };

/// A provisional reading-difficulty heuristic — the roadmap's "what should a
/// passage's level actually measure" question is still open (see the Open
/// decisions list), but a corpus-frequency-based default works without
/// needing any one learner's own progress data, unlike the known/new
/// highlighting reading mode already does. Buckets by the average frequency
/// rank of a verse's words: more common words (lower rank) read as easier.
PassageDifficulty passageDifficultyFromRanks(List<int> ranks) {
  if (ranks.isEmpty) return PassageDifficulty.easy;
  final avg = ranks.reduce((a, b) => a + b) / ranks.length;
  if (avg <= 500) return PassageDifficulty.easy;
  if (avg <= 2000) return PassageDifficulty.medium;
  return PassageDifficulty.hard;
}

/// Abstraction over "where reading-mode passages come from" — Pillar 3. The
/// `language` argument names a corpus: a supported language, or [kSeptuagint].
abstract class ReadingSource {
  /// The verse at position [ord] (1-based, in canonical book order) for
  /// [language], or null past the end of the corpus.
  Future<ReadingVerse?> verseAt(String language, int ord);

  /// Total verse count for [language], so the UI knows when it's reached the end.
  Future<int> maxOrd(String language);

  /// Every book in [language]'s corpus, in canonical order, each with its
  /// chapters' ord ranges — the passage selector and "teach me this passage"
  /// (Phase 9) are both built from this.
  Future<List<BookInfo>> listBooks(String language);

  /// A random real verse with at most [maxWords] words, for the word-order
  /// tile-assembly drill (see sentence_builder_screen.dart) — short verses
  /// make a more approachable "put these tiles back in order" puzzle than an
  /// arbitrary one might. Falls back to whatever verse was last tried if
  /// nothing short enough turns up in a few attempts, rather than null,
  /// since every language has at least some verses.
  Future<ReadingVerse?> randomVerse(String language, {int maxWords = 10});
}

/// Abstraction over "where frequency-ranked words come from" so the UI layer
/// doesn't care whether it's talking to the real sqflite-backed repository
/// (mobile/desktop) or an in-memory stand-in (used for the web demo build,
/// since sqflite doesn't run in a browser).
abstract class VocabSource {
  Future<List<VocabWord>> wordsByRank(String language, {required int offset, required int limit});
  Future<VocabWord?> wordByStrong(String language, int strong);

  /// The full lexicon entries behind a word's one-line gloss: Brown-Driver-Briggs
  /// for Hebrew (homographs give several), Thayer for Greek, none for Latin.
  Future<List<String>> fullEntries(String language, int strong);
  Future<int> totalWordCount(String language);

  /// Free-text lookup across [language]'s vocabulary — matches a substring of
  /// the lemma, transliteration, or English gloss, so it doubles as a
  /// reverse (English -> Hebrew/Greek/Latin) dictionary search. Not limited
  /// to introduced words, unlike [BankScreen]'s other tabs: this is a plain
  /// reference lookup, independent of SRS state.
  Future<List<VocabWord>> searchWords(String language, String query, {int limit = 50});

  /// What % of the corpus's word occurrences are covered by the top
  /// [introducedCount] words by frequency rank — the "top N words cover X%
  /// of the text" stat BYU/Biblingo use to motivate frequency-first study.
  /// 0 if [introducedCount] is 0.
  Future<double> cumulativeCoverage(String language, int introducedCount);
}

/// The three viewing modes, matching Aletheia's own (see Phase 8's roadmap
/// note for the exact palette each one pulls from Aletheia's index.html).
enum ViewMode { dark, trueDark, paper }

/// Color themes for [ReviewHeatmap] — Anki-heatmap-add-on-style options,
/// same idea as the add-on's "heatmap color" setting.
enum HeatmapColorTheme { green, blue, purple }

/// Every user-adjustable setting this app has, loaded/saved as one unit —
/// a single row in local storage rather than a column per setting, so
/// adding another option later doesn't need its own migration.
class AppSettings {
  final ViewMode viewMode;
  final int dailyGoal;
  final int heatmapWeeks;
  final HeatmapColorTheme heatmapColorTheme;
  final bool heatmapWeekStartsMonday;
  final bool heatmapShowMonthLabels;

  /// Whether the "install a Hebrew/Greek keyboard" tutorial dialog (shown
  /// once on first launch) has already been dismissed — see
  /// keyboard_tutorial_dialog.dart.
  final bool hasSeenKeyboardTutorial;

  const AppSettings({
    this.viewMode = ViewMode.dark,
    this.dailyGoal = 20,
    this.heatmapWeeks = 20,
    this.heatmapColorTheme = HeatmapColorTheme.green,
    this.heatmapWeekStartsMonday = false,
    this.heatmapShowMonthLabels = false,
    this.hasSeenKeyboardTutorial = false,
  });

  AppSettings copyWith({
    ViewMode? viewMode,
    int? dailyGoal,
    int? heatmapWeeks,
    HeatmapColorTheme? heatmapColorTheme,
    bool? heatmapWeekStartsMonday,
    bool? heatmapShowMonthLabels,
    bool? hasSeenKeyboardTutorial,
  }) {
    return AppSettings(
      viewMode: viewMode ?? this.viewMode,
      dailyGoal: dailyGoal ?? this.dailyGoal,
      heatmapWeeks: heatmapWeeks ?? this.heatmapWeeks,
      heatmapColorTheme: heatmapColorTheme ?? this.heatmapColorTheme,
      heatmapWeekStartsMonday: heatmapWeekStartsMonday ?? this.heatmapWeekStartsMonday,
      heatmapShowMonthLabels: heatmapShowMonthLabels ?? this.heatmapShowMonthLabels,
      hasSeenKeyboardTutorial: hasSeenKeyboardTutorial ?? this.hasSeenKeyboardTutorial,
    );
  }

  Map<String, Object?> toJson() => {
        'viewMode': viewMode.name,
        'dailyGoal': dailyGoal,
        'heatmapWeeks': heatmapWeeks,
        'heatmapColorTheme': heatmapColorTheme.name,
        'heatmapWeekStartsMonday': heatmapWeekStartsMonday,
        'heatmapShowMonthLabels': heatmapShowMonthLabels,
        'hasSeenKeyboardTutorial': hasSeenKeyboardTutorial,
      };

  factory AppSettings.fromJson(Map<String, Object?> json) {
    const defaults = AppSettings();
    return AppSettings(
      viewMode: ViewMode.values.firstWhere(
        (v) => v.name == json['viewMode'],
        orElse: () => defaults.viewMode,
      ),
      dailyGoal: json['dailyGoal'] as int? ?? defaults.dailyGoal,
      heatmapWeeks: json['heatmapWeeks'] as int? ?? defaults.heatmapWeeks,
      heatmapColorTheme: HeatmapColorTheme.values.firstWhere(
        (v) => v.name == json['heatmapColorTheme'],
        orElse: () => defaults.heatmapColorTheme,
      ),
      heatmapWeekStartsMonday: json['heatmapWeekStartsMonday'] as bool? ?? defaults.heatmapWeekStartsMonday,
      heatmapShowMonthLabels: json['heatmapShowMonthLabels'] as bool? ?? defaults.heatmapShowMonthLabels,
      hasSeenKeyboardTutorial: json['hasSeenKeyboardTutorial'] as bool? ?? defaults.hasSeenKeyboardTutorial,
    );
  }
}

/// Abstraction over settings storage — Phase 8. Local-only, same as
/// everything else in this app.
abstract class SettingsStore {
  Future<AppSettings> loadSettings();
  Future<void> saveSettings(AppSettings settings);
}

/// Abstraction over local review-progress storage, for the same reason.
abstract class ProgressStore {
  Future<List<int>> dueStrongs(String language, {DateTime? now, int limit = 50});
  Future<ReviewResult> gradeWord(String language, int strong, Rating rating, {DateTime? now});
  Future<int> wordsIntroducedCount(String language);
  Future<int> newWordsIntroducedToday(String language, {DateTime? now});
  Future<Map<String, int>> reviewCountsByDay();

  /// Every Strong's number the learner has ever introduced for [language] —
  /// bulk, not per-word, so reading mode can highlight a whole verse's worth
  /// of known-vs-new words with one query instead of one per word.
  Future<Set<int>> introducedStrongs(String language);

  /// Pillar 4 (gamification): records one parsing-drill answer, right vs
  /// wrong, so XP and the daily goal can count parsing practice persistently
  /// — Phase 2 shipped before this existed and only tracked score in
  /// on-screen session state.
  Future<void> logParsingAnswer(String language, bool correct, {DateTime? now});

  /// Total XP across both activity streams (vocab review + parsing) — see
  /// ProgressRepository.totalXp for the exact point values.
  Future<int> totalXp();

  /// How many vocab reviews + parsing answers happened on [now]'s calendar
  /// day, combined — the number the daily-goal progress bar tracks against.
  Future<int> activitiesToday({DateTime? now});

  /// Grades a review for grammatical concept [conceptKey] (see
  /// [ConceptInfo.key]) — Phase 10's concept review, scheduled on its own
  /// FSRS card independent of any vocab word's schedule.
  Future<ReviewResult> gradeConcept(String language, String conceptKey, Rating rating, {DateTime? now});

  /// Concept keys due for review (or never reviewed and already introduced)
  /// at [now].
  Future<List<String>> dueConceptKeys(String language, {DateTime? now, int limit = 50});

  /// How many concepts have been introduced so far for [language] — the
  /// index into [conceptsForLanguage]'s catalog order for "what's next".
  Future<int> conceptsIntroducedCount(String language);

  /// How many lessons (see [lessonsForLanguage]) the learner has completed,
  /// in strict sequence, for [language] — Phase 11's "locked sequential"
  /// curriculum. Lesson N is unlocked once this is >= N.
  Future<int> lessonsCompletedCount(String language);

  /// Marks [lessonIndex] (0-based) complete — a no-op if it's already behind
  /// the recorded count, so re-opening a finished lesson can't move progress
  /// backwards.
  Future<void> completeLesson(String language, int lessonIndex);

  /// Phase 12: the learner's active study plan for [language], or null if
  /// they haven't set one. Passing null to [saveStudyPlan] clears it.
  Future<StudyPlan?> loadStudyPlan(String language);
  Future<void> saveStudyPlan(String language, StudyPlan? plan);

  /// Every lesson-completion timestamp for [language] on or after [since] —
  /// the raw data Phase 12's pacing math (see computeStudyPlanProgress) is
  /// built from. Distinct from [lessonsCompletedCount], which only tracks
  /// the current total, not when each one happened.
  Future<List<DateTime>> lessonCompletionsSince(String language, DateTime since);

  /// Every review/lesson record this app keeps locally — vocab and concept
  /// SRS state, review/parsing history, settings, and lesson progress —
  /// serialized to a single pasteable JSON string. Deliberately excludes
  /// [TextbookStore]'s imported files: their [TextbookInfo.filePath] points
  /// into this device's private storage, so a path copied to another device
  /// would be meaningless (or worse, collide with something unrelated there).
  Future<String> exportProgressBackup();

  /// Replaces every table [exportProgressBackup] covers with the contents of
  /// [json] (previously produced by that same method) — a full overwrite, not
  /// a merge, so this is the "restore on a new device" / "undo a mistake"
  /// path, not something to run casually.
  Future<void> importProgressBackup(String json);
}

// ---------------------------------------------------------------------------
// Phase 11: Learning modules — a graded lesson sequence assembled entirely
// from data this app already has (frequency-ranked vocab, the concept
// catalog, the reading corpus), not a separate hand-authored content bank.
// Each lesson is a "curated front door": completing it introduces its words
// into Pillar 1's vocab SRS or its concept into Pillar 2/10's concept review
// (see ProgressStore.gradeWord/gradeConcept) so retention keeps happening in
// the existing Review tab rather than the lesson being a one-off quiz. This
// design — and the competitor apps/textbooks it's based on — was worked out
// with the user before implementation; see the Phase 11 planning discussion.
// ---------------------------------------------------------------------------

enum LessonKind { vocab, concept, grammar, reading }

/// One step in a language's lesson sequence. Pure data — no async lookups —
/// so the whole catalog for a language can be built synchronously; screens
/// resolve the actual words/concept/passage lazily when a lesson is opened.
class LessonSpec {
  final int index; // 0-based position in the language's lesson sequence
  final LessonKind kind;
  final int? vocabOffset; // vocab lessons: offset into wordsByRank
  final int? vocabCount; // vocab lessons: how many words
  final ConceptInfo? concept; // concept lessons (morphological parsing drill)
  final GrammarConcept? grammarConcept; // grammar lessons (see grammar_concepts.dart)
  final String? readingReference; // reading lessons: canonical reference, e.g. "Genesis 1"

  const LessonSpec._({
    required this.index,
    required this.kind,
    this.vocabOffset,
    this.vocabCount,
    this.concept,
    this.grammarConcept,
    this.readingReference,
  });

  const LessonSpec.vocab({required int index, required int vocabOffset, required int vocabCount})
      : this._(index: index, kind: LessonKind.vocab, vocabOffset: vocabOffset, vocabCount: vocabCount);

  const LessonSpec.concept({required int index, required ConceptInfo concept})
      : this._(index: index, kind: LessonKind.concept, concept: concept);

  const LessonSpec.grammar({required int index, required GrammarConcept grammarConcept})
      : this._(index: index, kind: LessonKind.grammar, grammarConcept: grammarConcept);

  const LessonSpec.reading({required int index, required String readingReference})
      : this._(index: index, kind: LessonKind.reading, readingReference: readingReference);

  String get title => switch (kind) {
        LessonKind.vocab => 'New words',
        LessonKind.concept => concept!.label,
        LessonKind.grammar => grammarConcept!.title,
        LessonKind.reading => 'Reading checkpoint',
      };
}

/// How many new words each vocab lesson introduces.
const int kWordsPerVocabLesson = 12;

/// Builds [language]'s full lesson sequence from the hand-authored
/// [grammarConceptsForLanguage] catalog and [readingMilestonesForLanguage]
/// checkpoints, grounded in the library's own textbook pacing and the live
/// word-frequency coverage curve (see grammar_concepts.dart): vocab lessons
/// run until the learner's cumulative vocab offset reaches a concept's
/// [GrammarConcept.minVocabRank] or a milestone's [ReadingMilestone.afterVocabRank],
/// at which point that grammar/reading lesson is inserted — so a concept is
/// never introduced before its examples are actually legible. A concept with
/// a matching [GrammarConcept.morphologicalDrill] also gets a concept-review
/// lesson immediately after, reusing Phase 10's real-corpus parsing drill.
List<LessonSpec> lessonsForLanguage(String language) {
  final grammarConcepts = grammarConceptsForLanguage(language);
  final milestones = readingMilestonesForLanguage(language);
  final lessons = <LessonSpec>[];
  var vocabOffset = 0;

  // Merge grammar concepts and reading milestones into one threshold-ordered
  // queue so both interleave correctly against the single running vocab
  // offset, rather than treating them as two independent passes. The
  // original-order tiebreaker keeps this deterministic for entries sharing
  // the same threshold (Dart's List.sort isn't guaranteed stable) — grammar
  // concepts win ties over reading milestones, and otherwise each catalog's
  // own authored order is preserved.
  final pending = <(int threshold, int tiebreak, void Function() insert)>[
    for (var i = 0; i < grammarConcepts.length; i++)
      (
        grammarConcepts[i].minVocabRank,
        i,
        () {
          final c = grammarConcepts[i];
          lessons.add(LessonSpec.grammar(index: lessons.length, grammarConcept: c));
          final drill = c.morphologicalDrill;
          if (drill != null) {
            lessons.add(LessonSpec.concept(index: lessons.length, concept: drill));
          }
        }
      ),
    for (var i = 0; i < milestones.length; i++)
      (
        milestones[i].afterVocabRank,
        grammarConcepts.length + i,
        () => lessons.add(LessonSpec.reading(index: lessons.length, readingReference: milestones[i].reference)),
      ),
  ]..sort((a, b) => a.$1 != b.$1 ? a.$1.compareTo(b.$1) : a.$2.compareTo(b.$2));

  for (final (threshold, _, insert) in pending) {
    while (vocabOffset < threshold) {
      lessons.add(LessonSpec.vocab(
        index: lessons.length,
        vocabOffset: vocabOffset,
        vocabCount: kWordsPerVocabLesson,
      ));
      vocabOffset += kWordsPerVocabLesson;
    }
    insert();
  }

  return lessons;
}

/// The 0-based lesson index at which [blockLabel] (see [kLessonBlocks])
/// begins in [language]'s lesson sequence — e.g. "reach Year 2" (Phase 12's
/// target-date study plans) means "complete every lesson before this index."
/// Replays the same running vocab offset [lessonsForLanguage] itself
/// advances through (same technique as learn_screen.dart's block grouping),
/// so this can never drift out of sync with the real sequence. Returns the
/// total lesson count if [blockLabel] never starts for this language (e.g. a
/// stale label from an older block catalog).
int lessonIndexWhereBlockBegins(String language, String blockLabel) {
  final lessons = lessonsForLanguage(language);
  var runningOffset = 0;
  for (var i = 0; i < lessons.length; i++) {
    if (lessonBlockLabel(language, runningOffset) == blockLabel) return i;
    final spec = lessons[i];
    if (spec.kind == LessonKind.vocab) runningOffset += spec.vocabCount!;
  }
  return lessons.length;
}

/// A short, hand-written (never textbook-copied) orientation sentence for a
/// concept lesson's grammar category — enough context to attempt the drill,
/// not a grammar-reference substitute.
String conceptCategoryBlurb(String category) => switch (category) {
      'Stem' => 'Hebrew verbs change meaning by "stem" — the same root can mean something different, '
          'or add a causative/passive/reflexive sense, depending on which stem it\'s conjugated in.',
      'Tense' => 'Tense marks when (and how completed) the action is — present, future, a one-time '
          'past action (aorist), an ongoing past action (imperfect), and so on.',
      'Voice' => 'Voice marks who does the action: active (the subject does it), passive (the subject '
          'receives it), or middle (the subject acts on/for itself).',
      'Mood' => 'Mood marks how the verb relates to reality: a plain statement (indicative), a command '
          '(imperative), a possibility or wish (subjunctive/optative), or a non-finite form '
          '(infinitive/participle).',
      _ => 'This category describes one aspect of the word\'s grammatical form.',
    };

/// File formats the Textbooks library (Phase 11) can render. Detected from
/// the imported file's extension at import time, not guessed at open time.
enum TextbookFormat { epub, pdf }

/// One textbook/resource the learner has imported into the app's local
/// library — Phase 11's "new section for textbooks and textbook reading".
/// Deliberately NOT bundled into the app's own assets: these are the user's
/// own, personally-owned copyrighted study resources (Mounce, Pratico, etc.),
/// copied once into this app's private storage on import rather than shipped
/// in the repo, so nothing proprietary ends up in source control or any
/// future public build of this app.
class TextbookInfo {
  final int id;
  final String title;
  final String? author;
  final String language; // one of kSupportedLanguages, or 'general'
  final TextbookFormat format;

  /// Path to the imported copy inside this app's own private storage —
  /// never the original path the user picked it from.
  final String filePath;

  /// Last reading position: an EPUB chapter/href+scroll offset or a PDF page
  /// number, opaque to everything except the matching reader screen — stored
  /// as a plain string so the two formats don't need a shared position type.
  final String? lastPosition;

  const TextbookInfo({
    required this.id,
    required this.title,
    this.author,
    required this.language,
    required this.format,
    required this.filePath,
    this.lastPosition,
  });

  TextbookInfo copyWith({String? lastPosition}) => TextbookInfo(
        id: id,
        title: title,
        author: author,
        language: language,
        format: format,
        filePath: filePath,
        lastPosition: lastPosition ?? this.lastPosition,
      );
}

/// Abstraction over the Textbooks library's local storage — import metadata
/// and reading-position bookmarks, Phase 11. The actual file bytes live in
/// plain app storage (see [TextbookInfo.filePath]), not in this store.
abstract class TextbookStore {
  Future<List<TextbookInfo>> listTextbooks();

  Future<TextbookInfo> addTextbook({
    required String title,
    String? author,
    required String language,
    required TextbookFormat format,
    required String filePath,
  });

  Future<void> removeTextbook(int id);

  Future<void> saveReadingPosition(int id, String position);
}
