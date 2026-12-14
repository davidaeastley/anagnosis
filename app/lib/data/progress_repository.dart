import 'dart:convert';

import 'package:sqflite_common/sqlite_api.dart';

import '../srs/fsrs.dart';
import 'sources.dart';
import 'study_plan.dart';

/// XP awarded per vocab review (any rating) and per correct parsing answer —
/// see [ProgressRepository.totalXp].
const int kReviewXp = 10;
const int kCorrectParseXp = 10;

/// Bump this whenever card_state/review_log's shape changes, and add a step
/// to [onUpgradeProgressDb] to carry existing local progress forward. This is
/// someone's real review history — a local-only SRS store with no backend to
/// fall back on, so schema changes must never require wiping it.
const int kProgressDbVersion = 8;

/// Schema as of the current version — used only for a brand-new database.
/// An existing (older) database instead goes through [onUpgradeProgressDb],
/// which must arrive at this same shape incrementally.
const String kProgressSchema = '''
  CREATE TABLE IF NOT EXISTS card_state (
    language TEXT NOT NULL,
    strong INTEGER NOT NULL,
    stability REAL NOT NULL,
    difficulty REAL NOT NULL,
    state INTEGER NOT NULL,
    reps INTEGER NOT NULL,
    lapses INTEGER NOT NULL,
    introduced_at TEXT NOT NULL,
    last_reviewed_at TEXT,
    due_at TEXT NOT NULL,
    PRIMARY KEY (language, strong)
  );

  CREATE TABLE IF NOT EXISTS review_log (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    language TEXT NOT NULL,
    strong INTEGER NOT NULL,
    rating INTEGER NOT NULL,
    reviewed_at TEXT NOT NULL
  );

  CREATE TABLE IF NOT EXISTS parsing_log (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    language TEXT NOT NULL,
    correct INTEGER NOT NULL,
    answered_at TEXT NOT NULL
  );

  CREATE TABLE IF NOT EXISTS settings (
    key TEXT PRIMARY KEY,
    value TEXT NOT NULL
  );

  CREATE TABLE IF NOT EXISTS concept_state (
    language TEXT NOT NULL,
    concept_key TEXT NOT NULL,
    stability REAL NOT NULL,
    difficulty REAL NOT NULL,
    state INTEGER NOT NULL,
    reps INTEGER NOT NULL,
    lapses INTEGER NOT NULL,
    introduced_at TEXT NOT NULL,
    last_reviewed_at TEXT,
    due_at TEXT NOT NULL,
    PRIMARY KEY (language, concept_key)
  );

  CREATE TABLE IF NOT EXISTS textbooks (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    title TEXT NOT NULL,
    author TEXT,
    language TEXT NOT NULL,
    format TEXT NOT NULL,
    file_path TEXT NOT NULL,
    last_position TEXT
  );

  CREATE TABLE IF NOT EXISTS lesson_progress (
    language TEXT PRIMARY KEY,
    completed_count INTEGER NOT NULL
  );

  CREATE TABLE IF NOT EXISTS lesson_completion_log (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    language TEXT NOT NULL,
    lesson_index INTEGER NOT NULL,
    completed_at TEXT NOT NULL
  );

  CREATE INDEX IF NOT EXISTS idx_card_state_due ON card_state(due_at);
  CREATE INDEX IF NOT EXISTS idx_review_log_date ON review_log(reviewed_at);
  CREATE INDEX IF NOT EXISTS idx_parsing_log_date ON parsing_log(answered_at);
  CREATE INDEX IF NOT EXISTS idx_concept_state_due ON concept_state(due_at);
  CREATE INDEX IF NOT EXISTS idx_lesson_completion_log_date ON lesson_completion_log(language, completed_at);
''';

/// `onCreate`: fires for a brand-new database file. It ALSO runs the same
/// column-backfill as `onUpgrade` (see note below) — not just the plain
/// schema — because of a real sqflite gotcha: a database that already has
/// tables but was never opened with `version` tracking reads back as
/// `user_version == 0`, which looks identical to "brand new" from sqflite's
/// point of view. The very first time an app adds versioning to a database
/// it already shipped un-versioned, sqflite calls `onCreate`, not
/// `onUpgrade`, on every existing install — and `CREATE TABLE IF NOT EXISTS`
/// silently no-ops on the tables that already exist, so a naive onCreate
/// would leave real users' data on the old schema forever.
Future<void> onCreateProgressDb(Database db, int version) async {
  await createProgressSchema(db);
  await _ensureIntroducedAtColumn(db);
  await _ensureParsingLogTable(db);
  await _ensureSettingsTable(db);
  await _ensureConceptStateTable(db);
  await _ensureTextbooksTable(db);
  await _ensureLessonProgressTable(db);
  await _ensureLessonCompletionLogTable(db);
}

Future<void> createProgressSchema(Database db) async {
  for (final statement in kProgressSchema.split(';')) {
    final trimmed = statement.trim();
    if (trimmed.isEmpty) continue;
    await db.execute(trimmed);
  }
}

/// `onUpgrade`: fires when a database's own tracked version is lower than
/// [newVersion] — the normal path once a device has been through this
/// migration once and the version number is actually being tracked.
Future<void> onUpgradeProgressDb(Database db, int oldVersion, int newVersion) async {
  await _ensureIntroducedAtColumn(db);
  await _ensureParsingLogTable(db);
  await _ensureSettingsTable(db);
  await _ensureConceptStateTable(db);
  await _ensureTextbooksTable(db);
  await _ensureLessonProgressTable(db);
  await _ensureLessonCompletionLogTable(db);
}

/// Adds `introduced_at` if `card_state` doesn't already have it, and
/// backfills existing rows — idempotent, so it's safe to call from both
/// onCreate and onUpgrade regardless of which one sqflite picks. v1 had no
/// such column (the daily new-word cap didn't exist yet), so existing cards
/// have no recorded introduction date; the best available estimate is their
/// most recent review. For a card reviewed since, this may undercount how
/// long it's actually been known, but it never *overcounts* today's
/// new-word total, which is the direction that matters for the cap.
Future<void> _ensureIntroducedAtColumn(Database db) async {
  final columns = await db.rawQuery('PRAGMA table_info(card_state)');
  final hasColumn = columns.any((c) => c['name'] == 'introduced_at');
  if (hasColumn) return;

  await db.execute('ALTER TABLE card_state ADD COLUMN introduced_at TEXT');
  await db.execute('''
    UPDATE card_state
    SET introduced_at = COALESCE(last_reviewed_at, due_at)
    WHERE introduced_at IS NULL
  ''');
}

/// v3 adds persistent parsing-drill history (Phase 2's drills only tracked
/// their score in on-screen session state until now) — needed so XP and the
/// daily goal can count parsing practice alongside vocab review, not just
/// whichever one happened to still be open.
Future<void> _ensureParsingLogTable(Database db) async {
  await db.execute('''
    CREATE TABLE IF NOT EXISTS parsing_log (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      language TEXT NOT NULL,
      correct INTEGER NOT NULL,
      answered_at TEXT NOT NULL
    )
  ''');
  await db.execute('CREATE INDEX IF NOT EXISTS idx_parsing_log_date ON parsing_log(answered_at)');
}

/// v4 adds the settings table (Phase 8: viewing mode, daily goal, heatmap
/// customization) — a single JSON row, not a column per setting, so future
/// settings don't each need their own migration.
Future<void> _ensureSettingsTable(Database db) async {
  await db.execute('''
    CREATE TABLE IF NOT EXISTS settings (
      key TEXT PRIMARY KEY,
      value TEXT NOT NULL
    )
  ''');
}

/// v5 adds concept review (Phase 10: grammar concepts — e.g. Hebrew stems,
/// Greek tense/voice/mood — reviewed on their own FSRS schedule, separate
/// from vocab review's much larger, constantly-growing word deck).
Future<void> _ensureConceptStateTable(Database db) async {
  await db.execute('''
    CREATE TABLE IF NOT EXISTS concept_state (
      language TEXT NOT NULL,
      concept_key TEXT NOT NULL,
      stability REAL NOT NULL,
      difficulty REAL NOT NULL,
      state INTEGER NOT NULL,
      reps INTEGER NOT NULL,
      lapses INTEGER NOT NULL,
      introduced_at TEXT NOT NULL,
      last_reviewed_at TEXT,
      due_at TEXT NOT NULL,
      PRIMARY KEY (language, concept_key)
    )
  ''');
  await db.execute('CREATE INDEX IF NOT EXISTS idx_concept_state_due ON concept_state(due_at)');
}

/// v6 adds the Textbooks library (Phase 11): metadata + reading position for
/// EPUB/PDF study resources the user imports from their own device storage.
/// The file bytes themselves live in plain app storage, never this table.
Future<void> _ensureTextbooksTable(Database db) async {
  await db.execute('''
    CREATE TABLE IF NOT EXISTS textbooks (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      title TEXT NOT NULL,
      author TEXT,
      language TEXT NOT NULL,
      format TEXT NOT NULL,
      file_path TEXT NOT NULL,
      last_position TEXT
    )
  ''');
}

/// v7 adds locked-sequential lesson progress (Phase 11): one row per
/// language, tracking how many lessons (see lessonsForLanguage) have been
/// completed in order.
Future<void> _ensureLessonProgressTable(Database db) async {
  await db.execute('''
    CREATE TABLE IF NOT EXISTS lesson_progress (
      language TEXT PRIMARY KEY,
      completed_count INTEGER NOT NULL
    )
  ''');
}

/// v8 adds a timestamped lesson-completion log (Phase 12): unlike
/// lesson_progress's single running count, this records *when* each lesson
/// was finished — the raw material study-plan pacing math needs (recent
/// completions/week) that a bare count can't answer.
Future<void> _ensureLessonCompletionLogTable(Database db) async {
  await db.execute('''
    CREATE TABLE IF NOT EXISTS lesson_completion_log (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      language TEXT NOT NULL,
      lesson_index INTEGER NOT NULL,
      completed_at TEXT NOT NULL
    )
  ''');
  await db.execute(
    'CREATE INDEX IF NOT EXISTS idx_lesson_completion_log_date ON lesson_completion_log(language, completed_at)',
  );
}

/// Local-only progress store: card scheduling state (one row per word the
/// learner has ever reviewed) and a review log (one row per review, used for
/// the Anki-heatmap-style streak view). Never leaves the device — no backend,
/// per the standalone/local-only decision.
class ProgressRepository implements ProgressStore, SettingsStore, TextbookStore {
  final Database db;
  final Fsrs fsrs;

  ProgressRepository(this.db, {this.fsrs = const Fsrs()});

  static const String _settingsKey = 'app_settings';

  @override
  Future<AppSettings> loadSettings() async {
    final rows = await db.query('settings', where: 'key = ?', whereArgs: [_settingsKey], limit: 1);
    if (rows.isEmpty) return const AppSettings();
    final json = jsonDecode(rows.first['value'] as String) as Map<String, Object?>;
    return AppSettings.fromJson(json);
  }

  @override
  Future<void> saveSettings(AppSettings settings) async {
    await db.insert(
      'settings',
      {'key': _settingsKey, 'value': jsonEncode(settings.toJson())},
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<CardMemory?> _loadMemory(String language, int strong) async {
    final rows = await db.query(
      'card_state',
      where: 'language = ? AND strong = ?',
      whereArgs: [language, strong],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    final row = rows.first;
    return CardMemory(
      stability: row['stability'] as double,
      difficulty: row['difficulty'] as double,
      state: CardState.values[row['state'] as int],
      reps: row['reps'] as int,
      lapses: row['lapses'] as int,
    );
  }

  Future<DateTime?> _lastReviewedAt(String language, int strong) async {
    final rows = await db.query(
      'card_state',
      columns: ['last_reviewed_at'],
      where: 'language = ? AND strong = ?',
      whereArgs: [language, strong],
      limit: 1,
    );
    if (rows.isEmpty || rows.first['last_reviewed_at'] == null) return null;
    return DateTime.parse(rows.first['last_reviewed_at'] as String);
  }

  /// The date this card was first introduced, if it already exists —
  /// preserved across re-grades so "new words introduced today" only counts
  /// a word once, on the day it was actually first shown.
  Future<DateTime?> _introducedAt(String language, int strong) async {
    final rows = await db.query(
      'card_state',
      columns: ['introduced_at'],
      where: 'language = ? AND strong = ?',
      whereArgs: [language, strong],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    // Defensive: a migration backfills this for every existing row, but if
    // some row somehow still has no value, fall through to the
    // "treat as introduced right now" default in gradeWord rather than throw.
    final value = rows.first['introduced_at'] as String?;
    return value == null ? null : DateTime.parse(value);
  }

  /// Grades a review for the given word and persists the resulting schedule.
  @override
  Future<ReviewResult> gradeWord(
    String language,
    int strong,
    Rating rating, {
    DateTime? now,
  }) async {
    final at = now ?? DateTime.now();
    final existing = await _loadMemory(language, strong);
    final lastReviewed = await _lastReviewedAt(language, strong);
    final introducedAt = await _introducedAt(language, strong) ?? at;

    final elapsedDays = lastReviewed == null
        ? 0.0
        : at.difference(lastReviewed).inHours / 24.0;

    final result = fsrs.grade(
      existing ?? CardMemory.fresh(),
      rating,
      elapsedDays: elapsedDays,
      now: at,
    );

    await db.insert(
      'card_state',
      {
        'language': language,
        'strong': strong,
        'stability': result.memory.stability,
        'difficulty': result.memory.difficulty,
        'state': result.memory.state.index,
        'reps': result.memory.reps,
        'lapses': result.memory.lapses,
        'introduced_at': introducedAt.toIso8601String(),
        'last_reviewed_at': at.toIso8601String(),
        'due_at': result.dueAt.toIso8601String(),
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );

    await db.insert('review_log', {
      'language': language,
      'strong': strong,
      'rating': rating.index,
      'reviewed_at': at.toIso8601String(),
    });

    return result;
  }

  /// Words due for review (or never reviewed and already introduced) at [now].
  @override
  Future<List<int>> dueStrongs(String language, {DateTime? now, int limit = 50}) async {
    final at = now ?? DateTime.now();
    final rows = await db.query(
      'card_state',
      columns: ['strong'],
      where: 'language = ? AND due_at <= ?',
      whereArgs: [language, at.toIso8601String()],
      orderBy: 'due_at ASC',
      limit: limit,
    );
    return rows.map((r) => r['strong'] as int).toList();
  }

  @override
  Future<int> wordsIntroducedCount(String language) async {
    final result = await db.rawQuery(
      'SELECT COUNT(*) as c FROM card_state WHERE language = ?',
      [language],
    );
    return result.first['c'] as int;
  }

  /// How many *new* words (first-ever introduction, not reviews of existing
  /// ones) were introduced on [now]'s calendar day — the basis for the daily
  /// new-word cap, same idea as Anki's "new cards/day" limit.
  @override
  Future<int> newWordsIntroducedToday(String language, {DateTime? now}) async {
    final at = now ?? DateTime.now();
    final dayPrefix = at.toIso8601String().substring(0, 10);
    final result = await db.rawQuery(
      '''
      SELECT COUNT(*) as c FROM card_state
      WHERE language = ? AND substr(introduced_at, 1, 10) = ?
      ''',
      [language, dayPrefix],
    );
    return result.first['c'] as int;
  }

  /// Review counts per calendar day (UTC date string 'YYYY-MM-DD'), for the
  /// Anki-heatmap-style streak view.
  @override
  Future<Map<String, int>> reviewCountsByDay() async {
    final rows = await db.rawQuery('''
      SELECT substr(reviewed_at, 1, 10) AS day, COUNT(*) AS c
      FROM review_log
      GROUP BY day
    ''');
    return {
      for (final row in rows) row['day'] as String: row['c'] as int,
    };
  }

  @override
  Future<Set<int>> introducedStrongs(String language) async {
    final rows = await db.query(
      'card_state',
      columns: ['strong'],
      where: 'language = ?',
      whereArgs: [language],
    );
    return rows.map((r) => r['strong'] as int).toSet();
  }

  @override
  Future<void> logParsingAnswer(String language, bool correct, {DateTime? now}) async {
    await db.insert('parsing_log', {
      'language': language,
      'correct': correct ? 1 : 0,
      'answered_at': (now ?? DateTime.now()).toIso8601String(),
    });
  }

  Future<int> _countOf(String sql, [List<Object?>? args]) async {
    final rows = await db.rawQuery(sql, args);
    return rows.first.values.first as int;
  }

  /// Total XP: [kReviewXp] per vocab review graded (reviewing itself is the
  /// valuable habit, regardless of grade) plus [kCorrectParseXp] per correct
  /// parsing answer — a second activity stream, so a learner leaning on
  /// Pillar 2 isn't penalized next to one leaning on Pillar 1.
  @override
  Future<int> totalXp() async {
    final reviewCount = await _countOf('SELECT COUNT(*) FROM review_log');
    final correctParses = await _countOf('SELECT COUNT(*) FROM parsing_log WHERE correct = 1');
    return reviewCount * kReviewXp + correctParses * kCorrectParseXp;
  }

  @override
  Future<int> activitiesToday({DateTime? now}) async {
    final dayPrefix = (now ?? DateTime.now()).toIso8601String().substring(0, 10);
    final reviews = await _countOf(
      "SELECT COUNT(*) FROM review_log WHERE substr(reviewed_at, 1, 10) = ?",
      [dayPrefix],
    );
    final parses = await _countOf(
      "SELECT COUNT(*) FROM parsing_log WHERE substr(answered_at, 1, 10) = ?",
      [dayPrefix],
    );
    return reviews + parses;
  }

  Future<CardMemory?> _loadConceptMemory(String language, String conceptKey) async {
    final rows = await db.query(
      'concept_state',
      where: 'language = ? AND concept_key = ?',
      whereArgs: [language, conceptKey],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    final row = rows.first;
    return CardMemory(
      stability: row['stability'] as double,
      difficulty: row['difficulty'] as double,
      state: CardState.values[row['state'] as int],
      reps: row['reps'] as int,
      lapses: row['lapses'] as int,
    );
  }

  Future<DateTime?> _lastConceptReviewedAt(String language, String conceptKey) async {
    final rows = await db.query(
      'concept_state',
      columns: ['last_reviewed_at'],
      where: 'language = ? AND concept_key = ?',
      whereArgs: [language, conceptKey],
      limit: 1,
    );
    if (rows.isEmpty || rows.first['last_reviewed_at'] == null) return null;
    return DateTime.parse(rows.first['last_reviewed_at'] as String);
  }

  Future<DateTime?> _conceptIntroducedAt(String language, String conceptKey) async {
    final rows = await db.query(
      'concept_state',
      columns: ['introduced_at'],
      where: 'language = ? AND concept_key = ?',
      whereArgs: [language, conceptKey],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    final value = rows.first['introduced_at'] as String?;
    return value == null ? null : DateTime.parse(value);
  }

  /// Grades a review for the given grammar concept and persists the
  /// resulting schedule — same FSRS machinery as [gradeWord], keyed by
  /// concept string instead of Strong's number.
  @override
  Future<ReviewResult> gradeConcept(
    String language,
    String conceptKey,
    Rating rating, {
    DateTime? now,
  }) async {
    final at = now ?? DateTime.now();
    final existing = await _loadConceptMemory(language, conceptKey);
    final lastReviewed = await _lastConceptReviewedAt(language, conceptKey);
    final introducedAt = await _conceptIntroducedAt(language, conceptKey) ?? at;

    final elapsedDays = lastReviewed == null
        ? 0.0
        : at.difference(lastReviewed).inHours / 24.0;

    final result = fsrs.grade(
      existing ?? CardMemory.fresh(),
      rating,
      elapsedDays: elapsedDays,
      now: at,
    );

    await db.insert(
      'concept_state',
      {
        'language': language,
        'concept_key': conceptKey,
        'stability': result.memory.stability,
        'difficulty': result.memory.difficulty,
        'state': result.memory.state.index,
        'reps': result.memory.reps,
        'lapses': result.memory.lapses,
        'introduced_at': introducedAt.toIso8601String(),
        'last_reviewed_at': at.toIso8601String(),
        'due_at': result.dueAt.toIso8601String(),
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );

    return result;
  }

  @override
  Future<List<String>> dueConceptKeys(String language, {DateTime? now, int limit = 50}) async {
    final at = now ?? DateTime.now();
    final rows = await db.query(
      'concept_state',
      columns: ['concept_key'],
      where: 'language = ? AND due_at <= ?',
      whereArgs: [language, at.toIso8601String()],
      orderBy: 'due_at ASC',
      limit: limit,
    );
    return rows.map((r) => r['concept_key'] as String).toList();
  }

  @override
  Future<int> conceptsIntroducedCount(String language) async {
    final result = await db.rawQuery(
      'SELECT COUNT(*) as c FROM concept_state WHERE language = ?',
      [language],
    );
    return result.first['c'] as int;
  }

  @override
  Future<List<TextbookInfo>> listTextbooks() async {
    final rows = await db.query('textbooks', orderBy: 'title ASC');
    return rows.map(_textbookFromRow).toList();
  }

  @override
  Future<TextbookInfo> addTextbook({
    required String title,
    String? author,
    required String language,
    required TextbookFormat format,
    required String filePath,
  }) async {
    final id = await db.insert('textbooks', {
      'title': title,
      'author': author,
      'language': language,
      'format': format.name,
      'file_path': filePath,
      'last_position': null,
    });
    return TextbookInfo(
      id: id,
      title: title,
      author: author,
      language: language,
      format: format,
      filePath: filePath,
    );
  }

  @override
  Future<void> removeTextbook(int id) async {
    await db.delete('textbooks', where: 'id = ?', whereArgs: [id]);
  }

  @override
  Future<void> saveReadingPosition(int id, String position) async {
    await db.update(
      'textbooks',
      {'last_position': position},
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  TextbookInfo _textbookFromRow(Map<String, Object?> row) {
    return TextbookInfo(
      id: row['id'] as int,
      title: row['title'] as String,
      author: row['author'] as String?,
      language: row['language'] as String,
      format: TextbookFormat.values.byName(row['format'] as String),
      filePath: row['file_path'] as String,
      lastPosition: row['last_position'] as String?,
    );
  }

  @override
  Future<int> lessonsCompletedCount(String language) async {
    final rows = await db.query(
      'lesson_progress',
      columns: ['completed_count'],
      where: 'language = ?',
      whereArgs: [language],
      limit: 1,
    );
    if (rows.isEmpty) return 0;
    return rows.first['completed_count'] as int;
  }

  @override
  Future<void> completeLesson(String language, int lessonIndex) async {
    final current = await lessonsCompletedCount(language);
    final next = lessonIndex + 1;
    if (next <= current) return;
    await db.insert(
      'lesson_progress',
      {'language': language, 'completed_count': next},
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
    await db.insert('lesson_completion_log', {
      'language': language,
      'lesson_index': lessonIndex,
      'completed_at': DateTime.now().toIso8601String(),
    });
  }

  String _studyPlanSettingsKey(String language) => 'study_plan_$language';

  @override
  Future<StudyPlan?> loadStudyPlan(String language) async {
    final rows = await db.query(
      'settings',
      where: 'key = ?',
      whereArgs: [_studyPlanSettingsKey(language)],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    final json = jsonDecode(rows.first['value'] as String) as Map<String, Object?>;
    return StudyPlan.fromJson(json);
  }

  @override
  Future<void> saveStudyPlan(String language, StudyPlan? plan) async {
    final key = _studyPlanSettingsKey(language);
    if (plan == null) {
      await db.delete('settings', where: 'key = ?', whereArgs: [key]);
      return;
    }
    await db.insert(
      'settings',
      {'key': key, 'value': jsonEncode(plan.toJson())},
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  @override
  Future<List<DateTime>> lessonCompletionsSince(String language, DateTime since) async {
    final rows = await db.query(
      'lesson_completion_log',
      columns: ['completed_at'],
      where: 'language = ? AND completed_at >= ?',
      whereArgs: [language, since.toIso8601String()],
    );
    return rows.map((r) => DateTime.parse(r['completed_at'] as String)).toList();
  }

  /// Tables covered by [exportProgressBackup]/[importProgressBackup] —
  /// everything this app tracks locally except `textbooks` (see
  /// [exportProgressBackup]'s doc comment for why that one's excluded).
  static const List<String> _backupTables = [
    'card_state',
    'review_log',
    'parsing_log',
    'settings',
    'concept_state',
    'lesson_progress',
    'lesson_completion_log',
  ];

  @override
  Future<String> exportProgressBackup() async {
    final tables = <String, List<Map<String, Object?>>>{};
    for (final table in _backupTables) {
      tables[table] = await db.query(table);
    }
    return jsonEncode({'version': kProgressDbVersion, 'tables': tables});
  }

  @override
  Future<void> importProgressBackup(String json) async {
    final decoded = jsonDecode(json) as Map<String, Object?>;
    final tables = decoded['tables'] as Map<String, Object?>? ?? {};
    await db.transaction((txn) async {
      for (final table in _backupTables) {
        final rows = tables[table] as List<dynamic>?;
        if (rows == null) continue;
        await txn.delete(table);
        for (final row in rows) {
          await txn.insert(table, Map<String, Object?>.from(row as Map));
        }
      }
    });
  }
}
