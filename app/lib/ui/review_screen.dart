import 'dart:math';

import 'package:flutter/material.dart';

import '../data/sources.dart';
import '../data/vocab_word.dart';
import '../parsing/latin_morph_parser.dart';
import '../parsing/morph_parser.dart';
import '../srs/fsrs.dart';

/// Why the review queue is empty right now — the UI needs to say something
/// different for "hit today's new-word cap" vs. "you've learned every word
/// in the corpus" (both only arise once there are no due reviews left).
enum EmptyQueueReason { dailyLimitReached, deckComplete }

/// Pillar 1 (+ Phase 10's concept review): two independent review decks under
/// one screen, each on its own FSRS schedule — "Vocab" (frequency-ordered
/// words, the original Phase 1 deck) and "Concepts" (grammar categories like
/// Hebrew stems or Greek tense/voice/mood, Phase 10's "review of concepts
/// separate from vocab"). Concepts are few and settle into long review
/// intervals quickly, so splitting them out keeps the fast-growing vocab
/// queue from burying them.
class ReviewScreen extends StatelessWidget {
  final String language; // 'hebrew' | 'greek' | 'latin'
  final VocabSource interlinear;
  final ParsingSource parsing;
  final ProgressStore progress;

  /// Cap on brand-new words introduced per calendar day, independent of how
  /// many due reviews there are — mirrors Anki's "new cards/day" limit, and
  /// avoids dumping the whole frequency list on a learner in one sitting.
  final int dailyNewWordLimit;

  const ReviewScreen({
    super.key,
    required this.language,
    required this.interlinear,
    required this.parsing,
    required this.progress,
    this.dailyNewWordLimit = 10,
  });

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: Text('${languageLabel(language)} review'),
          bottom: const TabBar(tabs: [Tab(text: 'Vocab'), Tab(text: 'Concepts')]),
        ),
        body: TabBarView(
          children: [
            _VocabReviewTab(
              language: language,
              interlinear: interlinear,
              progress: progress,
              dailyNewWordLimit: dailyNewWordLimit,
            ),
            _ConceptReviewTab(language: language, parsing: parsing, progress: progress),
          ],
        ),
      ),
    );
  }
}

class _VocabReviewTab extends StatefulWidget {
  final String language;
  final VocabSource interlinear;
  final ProgressStore progress;
  final int dailyNewWordLimit;

  const _VocabReviewTab({
    required this.language,
    required this.interlinear,
    required this.progress,
    required this.dailyNewWordLimit,
  });

  @override
  State<_VocabReviewTab> createState() => _VocabReviewTabState();
}

class _VocabReviewTabState extends State<_VocabReviewTab> {
  VocabWord? _current;
  EmptyQueueReason? _emptyReason;
  bool _revealed = false;
  int _reviewedThisSession = 0;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadNext();
  }

  Future<void> _loadNext() async {
    setState(() {
      _loading = true;
      _revealed = false;
    });

    // Due reviews take priority over introducing new words.
    final due = await widget.progress.dueStrongs(widget.language, limit: 1);
    VocabWord? next;
    EmptyQueueReason? reason;

    if (due.isNotEmpty) {
      next = await widget.interlinear.wordByStrong(widget.language, due.first);
    } else {
      final newToday = await widget.progress.newWordsIntroducedToday(widget.language);
      if (newToday >= widget.dailyNewWordLimit) {
        reason = EmptyQueueReason.dailyLimitReached;
      } else {
        final introduced = await widget.progress.wordsIntroducedCount(widget.language);
        final candidates = await widget.interlinear.wordsByRank(
          widget.language,
          offset: introduced,
          limit: 1,
        );
        if (candidates.isEmpty) {
          reason = EmptyQueueReason.deckComplete;
        } else {
          next = candidates.first;
        }
      }
    }

    setState(() {
      _current = next;
      _emptyReason = next == null ? reason : null;
      _loading = false;
    });
  }

  Future<void> _grade(Rating rating) async {
    final word = _current;
    if (word == null) return;
    await widget.progress.gradeWord(widget.language, word.strong, rating);
    setState(() => _reviewedThisSession++);
    await _loadNext();
  }

  @override
  Widget build(BuildContext context) {
    final isHebrew = widget.language == 'hebrew';
    return Scaffold(
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _current == null
              ? Center(child: Text(_emptyMessage()))
              : _buildCard(_current!, isHebrew),
      // Pinned to a fixed spot regardless of how long the gloss text is —
      // both so grading is a predictable, muscle-memory tap target (same
      // reasoning Anki's own reviewer uses) and so "Reveal" doesn't jump
      // around depending on content length either.
      bottomNavigationBar: _loading || _current == null
          ? null
          : SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: _revealed
                    ? _GradeRow(onGrade: _grade)
                    : FilledButton(
                        onPressed: () => setState(() => _revealed = true),
                        child: const Padding(
                          padding: EdgeInsets.symmetric(vertical: 16),
                          child: Text('Reveal'),
                        ),
                      ),
              ),
            ),
    );
  }

  String _emptyMessage() {
    switch (_emptyReason) {
      case EmptyQueueReason.dailyLimitReached:
        return "All caught up — you've hit today's new-word limit "
            '(${widget.dailyNewWordLimit}). Come back tomorrow for more.';
      case EmptyQueueReason.deckComplete:
        return "You've learned every word in this list — nothing left to introduce.";
      case null:
        return 'All caught up — nothing due right now.';
    }
  }

  Widget _buildCard(VocabWord word, bool isHebrew) {
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Text('$_reviewedThisSession today', style: const TextStyle(color: Colors.grey)),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Text('Rank #${word.rank}', style: const TextStyle(color: Colors.grey)),
                const SizedBox(height: 24),
                Directionality(
                  textDirection: isHebrew ? TextDirection.rtl : TextDirection.ltr,
                  child: Text(
                    word.lemma ?? '?',
                    style: const TextStyle(fontSize: 56, fontWeight: FontWeight.bold),
                    textAlign: TextAlign.center,
                  ),
                ),
                const SizedBox(height: 32),
                if (_revealed) ...[
                  Text(
                    word.transliteration ?? '',
                    style: const TextStyle(fontSize: 20, fontStyle: FontStyle.italic),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    word.gloss ?? '',
                    style: const TextStyle(fontSize: 16),
                    textAlign: TextAlign.center,
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _GradeRow extends StatelessWidget {
  final void Function(Rating) onGrade;

  const _GradeRow({required this.onGrade});

  @override
  Widget build(BuildContext context) {
    final buttons = [
      (Rating.again, 'Again', Colors.red),
      (Rating.hard, 'Hard', Colors.orange),
      (Rating.good, 'Good', Colors.green),
      (Rating.easy, 'Easy', Colors.blue),
    ];
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
      children: [
        for (final (rating, label, color) in buttons)
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: color, foregroundColor: Colors.white),
            onPressed: () => onGrade(rating),
            child: Text(label),
          ),
      ],
    );
  }
}

/// Phase 10's concept review: instead of a vocab word, the "card" is a
/// grammar concept (e.g. Hebrew Stem=Piel) drawn from [conceptsForLanguage].
/// Each round pulls a real attested word exhibiting that concept (reusing
/// Pillar 2's [ParsingSource.randomParsingCandidate] with a one-category
/// filter) and asks the one matching-category question, self-graded by
/// correctness (right answer -> Rating.good, wrong -> Rating.again) rather
/// than Anki-style self-assessment, since whether the answer was right is
/// already known.
class _ConceptReviewTab extends StatefulWidget {
  final String language;
  final ParsingSource parsing;
  final ProgressStore progress;

  const _ConceptReviewTab({required this.language, required this.parsing, required this.progress});

  @override
  State<_ConceptReviewTab> createState() => _ConceptReviewTabState();
}

class _ConceptReviewTabState extends State<_ConceptReviewTab> {
  ConceptInfo? _concept;
  ParsingCandidate? _candidate;
  String? _emptyMessage;
  bool _loading = true;
  String? _selectedAnswer;
  bool? _wasCorrect;
  int _reviewedThisSession = 0;

  bool get _isHebrew => widget.language == 'hebrew';

  @override
  void initState() {
    super.initState();
    _loadNext();
  }

  Future<void> _loadNext() async {
    setState(() {
      _loading = true;
      _selectedAnswer = null;
      _wasCorrect = null;
    });

    final catalog = conceptsForLanguage(widget.language);
    if (catalog.isEmpty) {
      setState(() {
        _loading = false;
        _concept = null;
        _candidate = null;
        _emptyMessage = 'No grammar concepts are defined for this language yet.';
      });
      return;
    }

    final dueKeys = await widget.progress.dueConceptKeys(widget.language, limit: 1);
    ConceptInfo concept;
    if (dueKeys.isNotEmpty) {
      concept = catalog.firstWhere((c) => c.key == dueKeys.first, orElse: () => catalog.first);
    } else {
      final introduced = await widget.progress.conceptsIntroducedCount(widget.language);
      if (introduced >= catalog.length) {
        setState(() {
          _loading = false;
          _concept = null;
          _candidate = null;
          _emptyMessage =
              "You've introduced every grammar concept tracked for this language — nothing due right now.";
        });
        return;
      }
      concept = catalog[introduced];
    }

    final candidate = await widget.parsing.randomParsingCandidate(
      widget.language,
      filter: ParsingFilter(categoryValues: {concept.category: {concept.value}}),
    );

    setState(() {
      _concept = concept;
      _candidate = candidate;
      _loading = false;
      _emptyMessage =
          candidate == null ? 'No attested example of ${concept.label} found in the corpus right now.' : null;
    });
  }

  void _answer(String choice) {
    final concept = _concept;
    if (concept == null || _selectedAnswer != null) return;
    final correct = choice == concept.value;
    setState(() {
      _selectedAnswer = choice;
      _wasCorrect = correct;
    });
    widget.progress.gradeConcept(widget.language, concept.key, correct ? Rating.good : Rating.again);
  }

  void _next() {
    setState(() => _reviewedThisSession++);
    _loadNext();
  }

  List<String> _optionsFor(String category) {
    final options = switch (widget.language) {
      'hebrew' => kHebrewCategoryOptions[category],
      'latin' => kLatinCategoryOptions[category],
      _ => kGreekCategoryOptions[category],
    };
    return options ?? [];
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : (_concept == null || _candidate == null)
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text(_emptyMessage ?? 'All caught up.', textAlign: TextAlign.center),
                  ),
                )
              : _buildDrill(_concept!, _candidate!),
    );
  }

  Widget _buildDrill(ConceptInfo concept, ParsingCandidate candidate) {
    final options = List<String>.of(_optionsFor(concept.category))
      ..shuffle(Random(Object.hash(candidate.surface, candidate.reference, concept.key)));

    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Align(
            alignment: Alignment.centerRight,
            child: Text('$_reviewedThisSession today', style: const TextStyle(color: Colors.grey)),
          ),
          const SizedBox(height: 8),
          Text(candidate.reference, style: const TextStyle(color: Colors.grey)),
          const SizedBox(height: 8),
          Center(
            child: Directionality(
              textDirection: _isHebrew ? TextDirection.rtl : TextDirection.ltr,
              child: Text(
                candidate.surface,
                style: const TextStyle(fontSize: 48, fontWeight: FontWeight.bold),
                textAlign: TextAlign.center,
              ),
            ),
          ),
          const SizedBox(height: 24),
          Text('What is the ${concept.category}?', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 16),
          Expanded(
            child: ListView(
              children: [for (final option in options) _optionTile(option, concept.value)],
            ),
          ),
          if (_selectedAnswer != null)
            Row(
              children: [
                Expanded(
                  child: Text(
                    _wasCorrect! ? 'Correct!' : 'Incorrect — correct answer is highlighted',
                    style: TextStyle(
                      color: _wasCorrect! ? Colors.green.shade700 : Colors.red.shade700,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                FilledButton(onPressed: _next, child: const Text('Next concept')),
              ],
            ),
        ],
      ),
    );
  }

  Widget _optionTile(String option, String correctValue) {
    Color? color;
    if (_selectedAnswer != null) {
      if (option == correctValue) {
        color = Colors.green.shade100;
      } else if (option == _selectedAnswer) {
        color = Colors.red.shade100;
      }
    }
    return Card(
      color: color,
      child: ListTile(title: Text(option), onTap: () => _answer(option)),
    );
  }
}
