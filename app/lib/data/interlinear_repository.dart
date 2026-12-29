import 'dart:convert';
import 'dart:math';

import 'package:sqflite_common/sqlite_api.dart';

import '../parsing/latin_morph_parser.dart';
import '../parsing/morph_parser.dart';
import 'sources.dart';
import 'vocab_word.dart';

const Map<String, String> _textIdByLanguage = {
  'hebrew': 'heb',
  'greek': 'grk',
  'latin': 'latin_vulgate',
};

/// Read-only access to the bundled `interlinear.db` asset (words, verse,
/// word_frequency — see data_pipeline/build_data.py for how
/// it's built). Takes an already-opened [Database] so it can be tested with
/// sqflite_common_ffi against a real copy of the file, with no device needed.
class InterlinearRepository implements VocabSource, ParsingSource, ReadingSource {
  final Database db;

  /// The separate Septuagint asset (see data_pipeline/build_lxx.py), read
  /// through the [ReadingSource] methods as [kSeptuagint].
  final Database? septuagint;

  /// The full-entry dictionaries (see data_pipeline/build_dictionaries.py).
  final Database? dictionaries;

  const InterlinearRepository(this.db, {this.septuagint, this.dictionaries});

  @override
  Future<List<String>> fullEntries(String language, int strong) async {
    final rows = await dictionaries?.query(
      'entry',
      columns: ['body'],
      where: 'language = ? AND strong = ?',
      whereArgs: [language, strong],
      orderBy: 'ord',
    );
    return [for (final row in rows ?? const <Map<String, Object?>>[]) row['body'] as String];
  }

  /// Where the reading methods find [language]'s verses, or null if nowhere.
  (Database, String)? _corpus(String language) {
    if (language == kSeptuagint) {
      final lxx = septuagint;
      return lxx == null ? null : (lxx, kSeptuagint);
    }
    final textId = _textIdByLanguage[language];
    return textId == null ? null : (db, textId);
  }

  @override

  /// The next [limit] words a learner hasn't seen yet, in frequency order
  /// (most common first) — the core of the frequency-ordered curriculum.
  Future<List<VocabWord>> wordsByRank(
    String language, {
    required int offset,
    required int limit,
  }) async {
    final rows = await db.query(
      'word_frequency',
      where: 'language = ?',
      whereArgs: [language],
      orderBy: 'rank ASC',
      offset: offset,
      limit: limit,
    );
    return rows.map(VocabWord.fromMap).toList();
  }

  @override
  Future<VocabWord?> wordByStrong(String language, int strong) async {
    final rows = await db.query(
      'word_frequency',
      where: 'language = ? AND strong = ?',
      whereArgs: [language, strong],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return VocabWord.fromMap(rows.first);
  }

  @override
  Future<List<VocabWord>> searchWords(String language, String query, {int limit = 50}) async {
    final q = query.trim();
    if (q.isEmpty) return [];
    final like = '%$q%';
    final rows = await db.query(
      'word_frequency',
      where: 'language = ? AND (lemma LIKE ? OR transliteration LIKE ? OR gloss LIKE ?)',
      whereArgs: [language, like, like, like],
      orderBy: 'rank ASC',
      limit: limit,
    );
    return rows.map(VocabWord.fromMap).toList();
  }

  @override
  Future<int> totalWordCount(String language) async {
    final result = await db.rawQuery(
      'SELECT COUNT(*) as c FROM word_frequency WHERE language = ?',
      [language],
    );
    return result.first['c'] as int;
  }

  @override
  Future<double> cumulativeCoverage(String language, int introducedCount) async {
    if (introducedCount <= 0) return 0;
    final rows = await db.query(
      'word_frequency',
      columns: ['cumulative_pct'],
      where: 'language = ? AND rank = ?',
      whereArgs: [language, introducedCount],
      limit: 1,
    );
    if (rows.isEmpty) return 0;
    return (rows.first['cumulative_pct'] as num).toDouble();
  }

  /// Pulls a batch of random verses and tries to find a word in them this
  /// app's morph parser supports (see morph_parser.dart) — most batches will
  /// have several, since verbs are common, but a few retries guards against
  /// an unlucky all-function-words batch.
  @override
  Future<ParsingCandidate?> randomParsingCandidate(String language, {ParsingFilter? filter}) async {
    final textId = _textIdByLanguage[language];
    if (textId == null) return null;

    for (var attempt = 0; attempt < 5; attempt++) {
      final rows = await db.rawQuery(
        '''
        SELECT w.json AS json, v.ref AS ref
        FROM words w JOIN verse v ON v.id = w.verse_id
        WHERE v.text_id = ?
        ORDER BY RANDOM() LIMIT 25
        ''',
        [textId],
      );

      final candidates = <ParsingCandidate>[];
      for (final row in rows) {
        final arr = jsonDecode(row['json'] as String) as List<dynamic>;
        final ref = (row['ref'] as String?) ?? '';
        for (final item in arr) {
          if (item is! List || item.length < 3) continue;
          final surface = (item[0] as String).replaceAll('/', '');
          final strongRaw = item[1] as String?;
          final morph = item[2] as String?;
          if (morph == null) continue;

          final parsed = switch (language) {
            'hebrew' => parseHebrewVerb(morph.split('/').last),
            'latin' => parseLatinMorph(morph),
            _ => parseGreekMorph(morph),
          };
          if (parsed != null && (filter == null || filter.matches(parsed))) {
            candidates.add(ParsingCandidate(
              surface: surface,
              reference: ref,
              parsedForm: parsed,
              strong: _mainStrong(strongRaw),
            ));
          }
        }
      }

      if (candidates.isNotEmpty) {
        return candidates[Random().nextInt(candidates.length)];
      }
    }
    return null;
  }

  @override
  Future<ReadingVerse?> verseAt(String language, int ord) async {
    final corpus = _corpus(language);
    if (corpus == null) return null;
    final (source, textId) = corpus;

    final rows = await source.rawQuery(
      '''
      SELECT w.json AS json, v.ref AS ref
      FROM verse v JOIN words w ON w.verse_id = v.id
      WHERE v.text_id = ? AND v.ord = ?
      LIMIT 1
      ''',
      [textId, ord],
    );
    if (rows.isEmpty) return null;

    final arr = jsonDecode(rows.first['json'] as String) as List<dynamic>;
    final ref = (rows.first['ref'] as String?) ?? '';
    if (language == kSeptuagint) {
      return ReadingVerse(ord: ord, reference: ref, words: await _septuagintWords(source, arr));
    }

    final words = <ReadingWord>[];
    for (final item in arr) {
      if (item is! List || item.isEmpty) continue;
      final surface = (item[0] as String).replaceAll('/', '');
      final strongRaw = item.length > 1 ? item[1] as String? : null;
      final morph = item.length > 2 ? item[2] as String? : null;
      words.add(ReadingWord(surface: surface, strong: _mainStrong(strongRaw), morph: morph));
    }

    return ReadingVerse(ord: ord, reference: ref, words: words);
  }

  /// Septuagint words are stored as [surface, lemma, strong, parsing code].
  Future<List<ReadingWord>> _septuagintWords(Database source, List<dynamic> items) async {
    final codes = {for (final item in items) (item as List<dynamic>)[3] as int};
    final rows = await source.query('parsing', where: 'code IN (${codes.join(',')})');
    final labels = {for (final row in rows) row['code'] as int: row['label'] as String};
    return [
      for (final item in items.cast<List<dynamic>>())
        ReadingWord(
          surface: item[0] as String,
          lemma: item[1] as String?,
          strong: item[2] as int?,
          morph: null,
          parsing: labels[item[3] as int],
        ),
    ];
  }

  @override
  Future<int> maxOrd(String language) async {
    final corpus = _corpus(language);
    if (corpus == null) return 0;
    final (source, textId) = corpus;
    final result = await source.rawQuery(
      'SELECT MAX(ord) AS m FROM verse WHERE text_id = ?',
      [textId],
    );
    return (result.first['m'] as int?) ?? 0;
  }

  @override
  Future<List<BookInfo>> listBooks(String language) async {
    final corpus = _corpus(language);
    if (corpus == null) return [];
    final (source, textId) = corpus;

    final rows = await source.rawQuery(
      '''
      SELECT book, chapter, MIN(ord) AS first_ord, MAX(ord) AS last_ord
      FROM verse WHERE text_id = ?
      GROUP BY book, chapter
      ORDER BY first_ord ASC
      ''',
      [textId],
    );

    final chaptersByBook = <String, List<ChapterInfo>>{};
    for (final row in rows) {
      final book = row['book'] as String;
      chaptersByBook.putIfAbsent(book, () => []).add(ChapterInfo(
            chapter: row['chapter'] as String,
            firstOrd: row['first_ord'] as int,
            lastOrd: row['last_ord'] as int,
          ));
    }

    return [
      for (final entry in chaptersByBook.entries)
        BookInfo(code: entry.key, displayName: bookDisplayName(language, entry.key), chapters: entry.value),
    ];
  }

  @override
  Future<ReadingVerse?> randomVerse(String language, {int maxWords = 10}) async {
    final max = await maxOrd(language);
    if (max == 0) return null;

    ReadingVerse? lastSeen;
    for (var attempt = 0; attempt < 25; attempt++) {
      final verse = await verseAt(language, Random().nextInt(max) + 1);
      if (verse == null) continue;
      lastSeen = verse;
      if (verse.words.length >= 3 && verse.words.length <= maxWords) return verse;
    }
    return lastSeen;
  }

  /// A word's `strong` field is a single number ("2316") or a prefix+main
  /// pair joined by '/' ("b/7225") when a morpheme like a preposition is
  /// fused onto it — the main word's number is always the last segment, and
  /// the one worth looking up a gloss for.
  static int? _mainStrong(String? raw) {
    if (raw == null) return null;
    final lastSegment = raw.split('/').last;
    final digitsOnly = RegExp(r'\d+').firstMatch(lastSegment)?.group(0);
    return digitsOnly == null ? null : int.tryParse(digitsOnly);
  }
}
