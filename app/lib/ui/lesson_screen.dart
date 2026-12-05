import 'dart:math';

import 'package:flutter/material.dart';

import '../data/grammar_concepts.dart';
import '../data/sources.dart';
import '../data/vocab_word.dart';
import '../parsing/latin_morph_parser.dart';
import '../parsing/morph_parser.dart';
import '../srs/fsrs.dart';
import 'reading_screen.dart';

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

class _VocabLessonBodyState extends State<_VocabLessonBody> {
  List<VocabWord>? _words;
  bool _finishing = false;

  bool get _isHebrew => widget.language == 'hebrew';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final words = await widget.vocab.wordsByRank(
      widget.language,
      offset: widget.spec.vocabOffset!,
      limit: widget.spec.vocabCount!,
    );
    if (mounted) setState(() => _words = words);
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
        const Padding(
          padding: EdgeInsets.fromLTRB(24, 16, 24, 0),
          child: Text(
            'Look these over, then finish the lesson — they\'ll start showing up in '
            'Review for spaced-repetition practice right away.',
            style: TextStyle(color: Colors.grey),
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
        SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: FilledButton(
              onPressed: _finishing ? null : _finish,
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

    return Padding(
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
          const SizedBox(height: 24),
          FilledButton(onPressed: _startReading, child: const Text('Start reading')),
        ],
      ),
    );
  }
}

