import 'dart:math';

import 'package:flutter/material.dart';

import '../data/grammar_concepts.dart';
import '../data/sources.dart';
import '../data/vocab_word.dart';
import '../parsing/diacritics.dart';
import '../parsing/latin_morph_parser.dart';
import '../parsing/morph_parser.dart';
import '../srs/fsrs.dart';
import 'reading_screen.dart';
import 'script_keyboard.dart';

/// Phase 11: one lesson's content and completion flow. Dispatches by
/// [LessonSpec.kind] to one of three bodies below — each is a "curated front
/// door" into a pillar this app already has (vocab SRS, concept review,
/// reading), so finishing a lesson hands its words/concept/passage off to
/// that pillar's own persistent tracking rather than ending the story here.
class LessonScreen extends StatefulWidget {
  final String language;
  final LessonSpec spec;
  final VocabSource vocab;
  final ParsingSource parsing;
  final ReadingSource reading;
  final ProgressStore progress;

  const LessonScreen({
    super.key,
    required this.language,
    required this.spec,
    required this.vocab,
    required this.parsing,
    required this.reading,
    required this.progress,
  });

  @override
  State<LessonScreen> createState() => _LessonScreenState();
}

class _LessonScreenState extends State<LessonScreen> {
  Future<void> _finish() async {
    await widget.progress.completeLesson(widget.language, widget.spec.index);
    if (mounted) Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text('Lesson ${widget.spec.index + 1}: ${widget.spec.title}')),
      body: switch (widget.spec.kind) {
        LessonKind.vocab => _VocabLessonBody(
            language: widget.language,
            spec: widget.spec,
            vocab: widget.vocab,
            progress: widget.progress,
            onFinish: _finish,
          ),
        LessonKind.concept => _ConceptLessonBody(
            language: widget.language,
            spec: widget.spec,
            parsing: widget.parsing,
            progress: widget.progress,
            onFinish: _finish,
          ),
        LessonKind.grammar => _GrammarLessonBody(
            language: widget.language,
            spec: widget.spec,
            progress: widget.progress,
            onFinish: _finish,
          ),
        LessonKind.reading => _ReadingLessonBody(
            language: widget.language,
            spec: widget.spec,
            vocab: widget.vocab,
            reading: widget.reading,
            progress: widget.progress,
            onFinish: _finish,
          ),
      },
    );
  }
}

class _VocabLessonBody extends StatefulWidget {
  final String language;
  final LessonSpec spec;
  final VocabSource vocab;
  final ProgressStore progress;
  final Future<void> Function() onFinish;

  const _VocabLessonBody({
    required this.language,
    required this.spec,
    required this.vocab,
    required this.progress,
    required this.onFinish,
  });

  @override
  State<_VocabLessonBody> createState() => _VocabLessonBodyState();
}

/// Tiles (pick the gloss — recognition) vs Type (given the gloss, spell the
/// word — production) for the end-of-lesson quiz below, per the user's
/// "tiles for early learning, typing for reinforcement" framing. A
/// per-question toggle, not a global setting, so a learner can switch the
/// moment they feel ready.
enum _QuizInputMode { tiles, type }

class _VocabLessonBodyState extends State<_VocabLessonBody> {
  List<VocabWord>? _words;
  bool _finishing = false;

  // A short end-of-lesson check over a few of the words just shown —
  // reinforces immediate recall before a word enters the Review queue,
  // rather than being the only thing standing between "look these over" and
  // "finish lesson". Doesn't feed SRS grading itself (gradeWord below always
  // introduces every word at Rating.good); real retention tracking is
  // Review's job, this is just a quick check.
  List<VocabWord>? _quizWords;
  int _quizIndex = 0;
  String? _quizSelected;
  _QuizInputMode _quizInputMode = _QuizInputMode.tiles;
  final _typedController = TextEditingController();

  bool get _isHebrew => widget.language == 'hebrew';
  bool get _quizDone => _quizWords == null || _quizIndex >= _quizWords!.length;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _typedController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final words = await widget.vocab.wordsByRank(
      widget.language,
      offset: widget.spec.vocabOffset!,
      limit: widget.spec.vocabCount!,
    );
    if (!mounted) return;
    setState(() {
      _words = words;
      _quizWords = (List<VocabWord>.of(words)..shuffle()).take(min(3, words.length)).toList();
    });
  }

  void _answerQuiz(VocabWord word, String choice) {
    if (_quizSelected != null) return;
    setState(() => _quizSelected = choice);
  }

  void _checkTypedQuiz(VocabWord word) {
    if (_quizSelected != null) return;
    setState(() => _quizSelected = _typedController.text);
  }

  void _switchQuizInputMode(_QuizInputMode mode) {
    if (mode == _quizInputMode) return;
    _typedController.clear();
    setState(() {
      _quizInputMode = mode;
      _quizSelected = null;
    });
  }

  void _nextQuiz() {
    _typedController.clear();
    setState(() {
      _quizIndex++;
      _quizSelected = null;
    });
  }

  Future<void> _finish() async {
    final words = _words;
    if (words == null) return;
    setState(() => _finishing = true);
    for (final word in words) {
      await widget.progress.gradeWord(widget.language, word.strong, Rating.good);
    }
    await widget.onFinish();
  }

  @override
  Widget build(BuildContext context) {
    final words = _words;
    if (words == null) return const Center(child: CircularProgressIndicator());

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 16, 24, 0),
          child: Text(
            _quizDone
                ? 'Look these over, then finish the lesson — they\'ll start showing up in '
                    'Review for spaced-repetition practice right away.'
                : 'Look these over, then answer a couple of quick checks before finishing.',
            style: const TextStyle(color: Colors.grey),
          ),
        ),
        Expanded(
          child: ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: words.length,
            itemBuilder: (context, i) {
              final word = words[i];
              return Card(
                child: ListTile(
                  leading: CircleAvatar(child: Text('${word.rank}')),
                  title: Directionality(
                    textDirection: _isHebrew ? TextDirection.rtl : TextDirection.ltr,
                    child: Text(word.lemma ?? '?', style: const TextStyle(fontSize: 20)),
                  ),
                  subtitle: Text('${word.transliteration ?? ''} — ${word.gloss ?? ''}'),
                ),
              );
            },
          ),
        ),
        if (!_quizDone) _buildQuiz(words),
        SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: FilledButton(
              onPressed: (!_quizDone || _finishing) ? null : _finish,
              child: const Padding(
                padding: EdgeInsets.symmetric(vertical: 12),
                child: Text('Finish lesson'),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildQuiz(List<VocabWord> allWords) {
    final quizWord = _quizWords![_quizIndex];

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
      child: Card(
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
        // Bounded + internally scrollable: the Type variant (full
        // ScriptKeyboard included) is taller than the Tiles variant, and
        // this card sits in a fixed (non-Expanded) slot of the surrounding
        // Column alongside the word list above it — without a cap here, a
        // small screen can overflow instead of just scrolling the card.
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxHeight: 320),
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text('Quick check ${_quizIndex + 1} of ${_quizWords!.length}',
                          style: Theme.of(context).textTheme.labelLarge),
                    ),
                    SegmentedButton<_QuizInputMode>(
                      segments: const [
                        ButtonSegment(value: _QuizInputMode.tiles, label: Text('Tiles')),
                        ButtonSegment(value: _QuizInputMode.type, label: Text('Type')),
                      ],
                      selected: {_quizInputMode},
                      onSelectionChanged: (s) => _switchQuizInputMode(s.first),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                if (_quizInputMode == _QuizInputMode.tiles)
                  _buildTilesQuiz(allWords, quizWord)
                else
                  _buildTypedQuiz(quizWord),
                if (_quizSelected != null) ...[
                  const SizedBox(height: 4),
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton(
                      onPressed: _nextQuiz,
                      child: Text(_quizIndex < _quizWords!.length - 1 ? 'Next check' : 'Done'),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// Recognition direction: shown the word, pick its meaning.
  Widget _buildTilesQuiz(List<VocabWord> allWords, VocabWord quizWord) {
    final distractorPool = allWords.where((w) => w.strong != quizWord.strong).toList()..shuffle();
    final options = <String>{
      quizWord.gloss ?? '',
      for (final w in distractorPool.take(3)) w.gloss ?? '',
    }.toList()
      ..shuffle(Random(Object.hash(quizWord.strong, _quizIndex)));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Directionality(
          textDirection: _isHebrew ? TextDirection.rtl : TextDirection.ltr,
          child: Text(quizWord.lemma ?? '?', style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold)),
        ),
        const SizedBox(height: 8),
        const Text('What does this word mean?'),
        const SizedBox(height: 8),
        for (final option in options)
          Card(
            color: _quizSelected == null
                ? null
                : option == (quizWord.gloss ?? '')
                    ? Colors.green.shade100
                    : option == _quizSelected
                        ? Colors.red.shade100
                        : null,
            child: ListTile(
              dense: true,
              title: Text(option),
              onTap: () => _answerQuiz(quizWord, option),
            ),
          ),
      ],
    );
  }

  /// Production direction: shown the meaning, spell the word — the "typing
  /// as reinforcement" half of the tiles/typing pair, using [ScriptKeyboard]
  /// so no OS keyboard layout is required, and graded leniently (diacritics
  /// ignored — see diacritics.dart) since getting niqqud/accents exactly
  /// right isn't the point of a vocabulary check.
  Widget _buildTypedQuiz(VocabWord quizWord) {
    final correct = _quizSelected != null && matchesLeniently(_quizSelected!, quizWord.lemma ?? '');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('"${quizWord.gloss ?? ''}"', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
        const SizedBox(height: 8),
        const Text('Type the word'),
        const SizedBox(height: 8),
        Directionality(
          textDirection: _isHebrew ? TextDirection.rtl : TextDirection.ltr,
          child: TextField(
            controller: _typedController,
            readOnly: true,
            showCursor: true,
            style: const TextStyle(fontSize: 22),
            decoration: const InputDecoration(border: OutlineInputBorder(), isDense: true),
          ),
        ),
        if (_quizSelected != null) ...[
          const SizedBox(height: 4),
          Text(
            correct ? 'Correct!' : 'Correct answer: ${quizWord.lemma ?? '?'}',
            style: TextStyle(
              color: correct ? Colors.green.shade700 : Colors.red.shade700,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
        const SizedBox(height: 8),
        if (_quizSelected == null) ...[
          ScriptKeyboard(language: widget.language, controller: _typedController),
          const SizedBox(height: 8),
          FilledButton(onPressed: () => _checkTypedQuiz(quizWord), child: const Text('Check')),
        ],
      ],
    );
  }
}

class _ConceptLessonBody extends StatefulWidget {
  final String language;
  final LessonSpec spec;
  final ParsingSource parsing;
  final ProgressStore progress;
  final Future<void> Function() onFinish;

  const _ConceptLessonBody({
    required this.language,
    required this.spec,
    required this.parsing,
    required this.progress,
    required this.onFinish,
  });

  @override
  State<_ConceptLessonBody> createState() => _ConceptLessonBodyState();
}

class _ConceptLessonBodyState extends State<_ConceptLessonBody> {
  ParsingCandidate? _candidate;
  bool _loadingDrill = false;
  String? _selectedAnswer;
  bool? _wasCorrect;

  bool get _isHebrew => widget.language == 'hebrew';
  ConceptInfo get _concept => widget.spec.concept!;

  List<String> get _options {
    final options = switch (widget.language) {
      'hebrew' => kHebrewCategoryOptions[_concept.category],
      'latin' => kLatinCategoryOptions[_concept.category],
      _ => kGreekCategoryOptions[_concept.category],
    };
    return options ?? [_concept.value];
  }

  Future<void> _startDrill() async {
    setState(() => _loadingDrill = true);
    final candidate = await widget.parsing.randomParsingCandidate(
      widget.language,
      filter: ParsingFilter(categoryValues: {_concept.category: {_concept.value}}),
    );
    if (mounted) setState(() {
      _candidate = candidate;
      _loadingDrill = false;
    });
  }

  void _answer(String choice) {
    if (_selectedAnswer != null) return;
    final correct = choice == _concept.value;
    setState(() {
      _selectedAnswer = choice;
      _wasCorrect = correct;
    });
    widget.progress.gradeConcept(widget.language, _concept.key, correct ? Rating.good : Rating.again);
  }

  @override
  Widget build(BuildContext context) {
    final candidate = _candidate;
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(_concept.label, style: Theme.of(context).textTheme.headlineSmall),
          const SizedBox(height: 12),
          Text(conceptCategoryBlurb(_concept.category)),
          const SizedBox(height: 16),
          Text('${_concept.category} options', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final option in _options)
                Chip(
                  label: Text(option),
                  backgroundColor: option == _concept.value
                      ? Theme.of(context).colorScheme.primaryContainer
                      : null,
                ),
            ],
          ),
          const SizedBox(height: 24),
          if (candidate == null) ...[
            if (_loadingDrill)
              const Center(child: CircularProgressIndicator())
            else
              Center(
                child: FilledButton(onPressed: _startDrill, child: const Text('Try it')),
              ),
          ] else ...[
            Text(candidate.reference, style: const TextStyle(color: Colors.grey)),
            const SizedBox(height: 8),
            Center(
              child: Directionality(
                textDirection: _isHebrew ? TextDirection.rtl : TextDirection.ltr,
                child: Text(candidate.surface, style: const TextStyle(fontSize: 40, fontWeight: FontWeight.bold)),
              ),
            ),
            const SizedBox(height: 16),
            Text('What is the ${_concept.category}?', style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 12),
            for (final option in (List<String>.of(_options)..shuffle(Random(Object.hash(candidate.surface, candidate.reference)))))
              Card(
                color: _selectedAnswer == null
                    ? null
                    : option == _concept.value
                        ? Colors.green.shade100
                        : option == _selectedAnswer
                            ? Colors.red.shade100
                            : null,
                child: ListTile(title: Text(option), onTap: () => _answer(option)),
              ),
            if (_selectedAnswer != null) ...[
              const SizedBox(height: 8),
              Text(
                _wasCorrect! ? 'Correct!' : 'Incorrect — correct answer is highlighted',
                style: TextStyle(
                  color: _wasCorrect! ? Colors.green.shade700 : Colors.red.shade700,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ],
          const SizedBox(height: 24),
          FilledButton(
            onPressed: _selectedAnswer == null ? null : widget.onFinish,
            child: const Text('Finish lesson'),
          ),
        ],
      ),
    );
  }
}

/// A hand-authored grammar/syntax concept (see grammar_concepts.dart) —
/// teaches via a short blurb and a couple of hand-picked examples, then asks
/// the learner to self-assess, feeding the same FSRS concept_state schedule
/// Phase 10's morphological concept review already uses (keyed by the
/// concept's namespaced [GrammarConcept.key] so it can never collide with an
/// existing ConceptInfo.key). If the concept also has a matching
/// [GrammarConcept.morphologicalDrill], a follow-on real-corpus parsing-drill
/// lesson is inserted right after it in the sequence (see lessonsForLanguage)
/// rather than duplicated here.
class _GrammarLessonBody extends StatefulWidget {
  final String language;
  final LessonSpec spec;
  final ProgressStore progress;
  final Future<void> Function() onFinish;

  const _GrammarLessonBody({
    required this.language,
    required this.spec,
    required this.progress,
    required this.onFinish,
  });

  @override
  State<_GrammarLessonBody> createState() => _GrammarLessonBodyState();
}

class _GrammarLessonBodyState extends State<_GrammarLessonBody> {
  bool? _gotIt;

  bool get _isHebrew => widget.language == 'hebrew';
  GrammarConcept get _concept => widget.spec.grammarConcept!;

  void _selfAssess(bool gotIt) {
    if (_gotIt != null) return;
    setState(() => _gotIt = gotIt);
    widget.progress.gradeConcept(widget.language, _concept.key, gotIt ? Rating.good : Rating.again);
  }

  @override
  Widget build(BuildContext context) {
    final concept = _concept;
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(concept.title, style: Theme.of(context).textTheme.headlineSmall),
          const SizedBox(height: 12),
          Text(concept.blurb),
          const SizedBox(height: 20),
          Text('Examples', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          for (final (target, gloss) in concept.examples)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Directionality(
                      textDirection: _isHebrew ? TextDirection.rtl : TextDirection.ltr,
                      child: Text(target, style: const TextStyle(fontSize: 20)),
                    ),
                    const SizedBox(height: 4),
                    Text(gloss, style: const TextStyle(color: Colors.grey)),
                  ],
                ),
              ),
            ),
          const SizedBox(height: 24),
          if (_gotIt == null) ...[
            Text('Did that make sense?', style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => _selfAssess(false),
                    child: const Text('Still fuzzy'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: FilledButton(
                    onPressed: () => _selfAssess(true),
                    child: const Text('Got it'),
                  ),
                ),
              ],
            ),
          ] else
            Text(
              _gotIt! ? 'Great — this will come back around in Review.' : 'No problem — it\'ll come back around sooner in Review.',
              style: TextStyle(color: _gotIt! ? Colors.green.shade700 : Colors.orange.shade800),
            ),
          const SizedBox(height: 24),
          FilledButton(
            onPressed: _gotIt == null ? null : widget.onFinish,
            child: const Text('Finish lesson'),
          ),
        ],
      ),
    );
  }
}

class _ReadingLessonBody extends StatefulWidget {
  final String language;
  final LessonSpec spec;
  final VocabSource vocab;
  final ReadingSource reading;
  final ProgressStore progress;
  final Future<void> Function() onFinish;

  const _ReadingLessonBody({
    required this.language,
    required this.spec,
    required this.vocab,
    required this.reading,
    required this.progress,
    required this.onFinish,
  });

  @override
  State<_ReadingLessonBody> createState() => _ReadingLessonBodyState();
}

class _ReadingLessonBodyState extends State<_ReadingLessonBody> {
  ChapterInfo? _chapter;
  String? _bookName;
  bool _loading = true;

  /// The hand-authored milestone data for this checkpoint (source + note),
  /// matched by reference string against the catalog in grammar_concepts.dart
  /// — the same canonical ref [LessonSpec.readingReference] already carries.
  ReadingMilestone? get _milestone {
    for (final m in readingMilestonesForLanguage(widget.language)) {
      if (m.reference == widget.spec.readingReference) return m;
    }
    return null;
  }

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final reference = widget.spec.readingReference ?? '';
    final lastSpace = reference.lastIndexOf(' ');
    final wantedBook = (lastSpace == -1 ? reference : reference.substring(0, lastSpace)).trim();
    final wantedChapter = lastSpace == -1 ? null : reference.substring(lastSpace + 1).trim();

    final books = await widget.reading.listBooks(widget.language);
    BookInfo? book;
    for (final b in books) {
      if (b.displayName.toLowerCase() == wantedBook.toLowerCase()) {
        book = b;
        break;
      }
    }
    final chapter = book == null
        ? null
        : (wantedChapter == null
            ? (book.chapters.isEmpty ? null : book.chapters.first)
            : book.chapters.firstWhere((c) => c.chapter == wantedChapter, orElse: () => book!.chapters.first));

    if (mounted) setState(() {
      _bookName = book?.displayName;
      _chapter = chapter;
      _loading = false;
    });
  }

  Future<void> _startReading() async {
    final chapter = _chapter;
    if (chapter == null) return;
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ReadingScreen(
          language: widget.language,
          reading: widget.reading,
          vocab: widget.vocab,
          progress: widget.progress,
          initialOrd: chapter.firstOrd,
        ),
      ),
    );
    await widget.onFinish();
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Center(child: CircularProgressIndicator());
    final chapter = _chapter;
    final bookName = _bookName;
    if (chapter == null || bookName == null) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text('No passage available for this checkpoint yet.', textAlign: TextAlign.center),
        ),
      );
    }

    final milestone = _milestone;

    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            const Icon(Icons.menu_book_outlined, size: 56, color: Colors.grey),
            const SizedBox(height: 16),
            Text(
              'Reading checkpoint',
              style: Theme.of(context).textTheme.headlineSmall,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text(
              'Put what you\'ve learned to use reading $bookName, chapter ${chapter.chapter} — '
              'tap a word for its gloss and parse as you go.',
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.grey),
            ),
            if (milestone != null) ...[
              const SizedBox(height: 16),
              Text(
                'From ${milestone.sourceRef}',
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.grey, fontStyle: FontStyle.italic),
              ),
              if (milestone.note != null) ...[
                const SizedBox(height: 12),
                Card(
                  color: Theme.of(context).colorScheme.surfaceContainerHighest,
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(Icons.lightbulb_outline, size: 20),
                        const SizedBox(width: 12),
                        Expanded(child: Text(milestone.note!)),
                      ],
                    ),
                  ),
                ),
              ],
            ],
            const SizedBox(height: 24),
            FilledButton(onPressed: _startReading, child: const Text('Start reading')),
          ],
        ),
      ),
    );
  }
}

