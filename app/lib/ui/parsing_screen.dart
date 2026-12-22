import 'dart:math';

import 'package:flutter/material.dart';

import '../data/sources.dart';
import '../parsing/diacritics.dart';
import '../parsing/latin_morph_parser.dart';
import '../parsing/morph_parser.dart';
import 'script_keyboard.dart';

/// Pillar 2: parsing drills generated from real tagged forms.
///
/// Two modes, both grounded in words actually attested in the corpus, never
/// a hand-written question bank:
///  - Parse (the original mode): shown a real word, answer one multiple-
///    choice question per grammatical category that applies to it, graded
///    against the tag already on it.
///  - Produce: shown a word's meaning and target morphology (without its
///    surface form), pick which of several other real attested words is the
///    one matching that description — the mirror image of Parse. Since this
///    app has no morphological generator (only an analyzer for forms that
///    already occur in the corpus), "producing" a form means recognizing it
///    among real distractors rather than typing it from scratch.
class ParsingScreen extends StatefulWidget {
  final String language; // 'hebrew' | 'greek'
  final ParsingSource parsing;
  final VocabSource vocab;
  final ProgressStore progress;

  const ParsingScreen({
    super.key,
    required this.language,
    required this.parsing,
    required this.vocab,
    required this.progress,
  });

  @override
  State<ParsingScreen> createState() => _ParsingScreenState();
}

enum _DrillMode { parse, produce }

/// Produce mode's own sub-choice, per the user's "tiles for early learning,
/// typing for reinforcement" framing — a per-exercise toggle rather than a
/// global setting, so a learner can drop into typing mode the moment they're
/// ready without a trip to Settings.
enum _InputMode { tiles, type }

class _ParsingScreenState extends State<ParsingScreen> {
  _DrillMode _mode = _DrillMode.parse;
  _InputMode _inputMode = _InputMode.tiles;
  final _typedController = TextEditingController();

  ParsingCandidate? _candidate;
  bool _loading = true;
  int _categoryIndex = 0;
  String? _selectedAnswer;
  bool? _wasCorrect;
  int _correctCount = 0;
  int _wordsThisSession = 0;
  ParsingFilter _filter = const ParsingFilter();

  // Produce-mode state: the target word plus a handful of real distractor
  // forms, shown as "which of these matches?" once per word (no per-category
  // breakdown the way Parse mode has, since the whole point is identifying
  // the one form that matches the full description at once).
  List<ParsingCandidate>? _produceOptions;
  String? _produceGloss;

  @override
  void dispose() {
    _typedController.dispose();
    super.dispose();
  }

  bool get _isHebrew => widget.language == 'hebrew';
  Map<String, List<String>> get _optionsByCategory => switch (widget.language) {
        'hebrew' => kHebrewCategoryOptions,
        'latin' => kLatinCategoryOptions,
        _ => kGreekCategoryOptions,
      };

  @override
  void initState() {
    super.initState();
    _loadNext();
  }

  void _switchMode(_DrillMode mode) {
    if (mode == _mode) return;
    setState(() => _mode = mode);
    _loadNext();
  }

  void _switchInputMode(_InputMode mode) {
    if (mode == _inputMode) return;
    _typedController.clear();
    setState(() {
      _inputMode = mode;
      _selectedAnswer = null;
      _wasCorrect = null;
    });
  }

  Future<void> _loadNext() async {
    if (_mode == _DrillMode.parse) {
      await _loadNextParse();
    } else {
      await _loadNextProduce();
    }
  }

  Future<void> _loadNextParse() async {
    setState(() {
      _loading = true;
      _categoryIndex = 0;
      _selectedAnswer = null;
      _wasCorrect = null;
    });
    final candidate = await widget.parsing.randomParsingCandidate(widget.language, filter: _filter);
    setState(() {
      _candidate = candidate;
      _loading = false;
    });
  }

  /// Describes every category of [candidate.parsedForm] as one line, e.g.
  /// "Verb · Stem: Piel · Person: 3rd · Gender: Masculine · Number: Singular"
  /// — the "target morphology" a produce-mode question states up front.
  static String _describeForm(ParsingCandidate candidate) {
    final parts = [
      candidate.parsedForm.partOfSpeech,
      ...candidate.parsedForm.categories.map((c) => '${c.name}: ${c.value}'),
    ];
    return parts.join(' · ');
  }

  Future<void> _loadNextProduce() async {
    setState(() {
      _loading = true;
      _selectedAnswer = null;
      _wasCorrect = null;
      _produceOptions = null;
      _produceGloss = null;
    });

    final target = await widget.parsing.randomParsingCandidate(widget.language, filter: _filter);
    if (target == null) {
      setState(() {
        _candidate = null;
        _loading = false;
      });
      return;
    }

    final distractors = <ParsingCandidate>[];
    final seenSurfaces = {target.surface};
    for (var attempt = 0; attempt < 10 && distractors.length < 3; attempt++) {
      final other = await widget.parsing.randomParsingCandidate(widget.language, filter: _filter);
      if (other == null || seenSurfaces.contains(other.surface)) continue;
      seenSurfaces.add(other.surface);
      distractors.add(other);
    }

    String? gloss;
    if (target.strong != null) {
      // ParsedForm has no lemma field of its own — the word's Strong's
      // number doubles as the lemma key the vocab table is keyed on, so this
      // is the same lookup the vocab lesson/review screens already use.
      final word = await widget.vocab.wordByStrong(widget.language, target.strong!);
      gloss = word?.gloss;
    }

    final options = [target, ...distractors]..shuffle(Random(Object.hash(target.surface, target.reference)));
    _typedController.clear();
    setState(() {
      _candidate = target;
      _produceOptions = options;
      _produceGloss = gloss;
      _loading = false;
    });
  }

  Future<void> _openFilter() async {
    final result = await showModalBottomSheet<ParsingFilter>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _ParsingFilterSheet(language: widget.language, current: _filter),
    );
    if (result != null) {
      setState(() => _filter = result);
      _loadNext();
    }
  }

  Future<void> _clearFilter() async {
    setState(() => _filter = const ParsingFilter());
    _loadNext();
  }

  void _answerParse(String choice) {
    if (_selectedAnswer != null) return; // already answered this one
    final correctValue = _candidate!.parsedForm.categories[_categoryIndex].value;
    final correct = choice == correctValue;
    setState(() {
      _selectedAnswer = choice;
      _wasCorrect = correct;
      if (correct) _correctCount++;
    });
    widget.progress.logParsingAnswer(widget.language, correct);
  }

  void _nextParse() {
    final categories = _candidate!.parsedForm.categories;
    if (_categoryIndex < categories.length - 1) {
      setState(() {
        _categoryIndex++;
        _selectedAnswer = null;
        _wasCorrect = null;
      });
    } else {
      setState(() => _wordsThisSession++);
      _loadNext();
    }
  }

  void _answerProduce(String surface) {
    if (_selectedAnswer != null) return;
    final correct = surface == _candidate!.surface;
    setState(() {
      _selectedAnswer = surface;
      _wasCorrect = correct;
      if (correct) _correctCount++;
    });
    widget.progress.logParsingAnswer(widget.language, correct);
  }

  void _nextProduce() {
    setState(() => _wordsThisSession++);
    _loadNext();
  }

  void _checkTyped() {
    if (_selectedAnswer != null) return;
    final typed = _typedController.text;
    final correct = matchesLeniently(typed, _candidate!.surface);
    setState(() {
      _selectedAnswer = typed; // marks this question as answered
      _wasCorrect = correct;
      if (correct) _correctCount++;
    });
    widget.progress.logParsingAnswer(widget.language, correct);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('${languageLabel(widget.language)} parsing'),
        actions: [
          IconButton(
            icon: Icon(_filter.isEmpty ? Icons.filter_list : Icons.filter_list_alt),
            tooltip: 'Choose what kinds of words to drill',
            onPressed: _openFilter,
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Center(child: Text('$_wordsThisSession words · $_correctCount correct')),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 16, 24, 0),
            child: SegmentedButton<_DrillMode>(
              segments: const [
                ButtonSegment(value: _DrillMode.parse, label: Text('Parse'), icon: Icon(Icons.quiz_outlined)),
                ButtonSegment(value: _DrillMode.produce, label: Text('Produce'), icon: Icon(Icons.edit_outlined)),
              ],
              selected: {_mode},
              onSelectionChanged: (s) => _switchMode(s.first),
            ),
          ),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : _candidate == null
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                _filter.isEmpty
                                    ? "Couldn't find a parseable word just now — try again."
                                    : "No attested word matches this filter right now.",
                                textAlign: TextAlign.center,
                              ),
                              if (!_filter.isEmpty) ...[
                                const SizedBox(height: 16),
                                OutlinedButton(onPressed: _clearFilter, child: const Text('Clear filter')),
                              ],
                            ],
                          ),
                        ),
                      )
                    : _mode == _DrillMode.parse
                        ? _buildDrill(_candidate!)
                        : _buildProduceDrill(_candidate!),
          ),
        ],
      ),
    );
  }

  /// Produce mode: states the target word's gloss and full morphology, then
  /// asks for the matching surface form — either picked from real attested
  /// tiles, or typed from scratch via [ScriptKeyboard] and graded leniently
  /// (diacritics ignored; see diacritics.dart) — the surface form itself
  /// stays hidden until answered either way.
  Widget _buildProduceDrill(ParsingCandidate target) {
    final options = _produceOptions;
    if (options == null) return const Center(child: CircularProgressIndicator());

    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text(target.reference, style: const TextStyle(color: Colors.grey))),
              SegmentedButton<_InputMode>(
                segments: const [
                  ButtonSegment(value: _InputMode.tiles, label: Text('Tiles')),
                  ButtonSegment(value: _InputMode.type, label: Text('Type')),
                ],
                selected: {_inputMode},
                onSelectionChanged: (s) => _switchInputMode(s.first),
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (_produceGloss != null && _produceGloss!.isNotEmpty) ...[
            Text('"${_produceGloss!}"', style: Theme.of(context).textTheme.headlineSmall),
            const SizedBox(height: 8),
          ],
          Text(_describeForm(target), style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 24),
          Expanded(
            child: _inputMode == _InputMode.tiles
                ? _buildProduceTiles(options, target.surface)
                : _buildProduceTyped(target.surface),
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
                FilledButton(onPressed: _nextProduce, child: const Text('Next word')),
              ],
            ),
        ],
      ),
    );
  }

  Widget _buildProduceTiles(List<ParsingCandidate> options, String correctSurface) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Which form matches?', style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 16),
        Expanded(
          child: ListView(
            children: [for (final option in options) _produceOptionTile(option, correctSurface)],
          ),
        ),
      ],
    );
  }

  Widget _buildProduceTyped(String correctSurface) {
    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Type the form', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 16),
          Directionality(
            textDirection: _isHebrew ? TextDirection.rtl : TextDirection.ltr,
            child: TextField(
              controller: _typedController,
              readOnly: true, // input comes only from ScriptKeyboard below
              showCursor: true,
              style: const TextStyle(fontSize: 28),
              decoration: const InputDecoration(border: OutlineInputBorder()),
            ),
          ),
          if (_selectedAnswer != null && !_wasCorrect!) ...[
            const SizedBox(height: 8),
            Directionality(
              textDirection: _isHebrew ? TextDirection.rtl : TextDirection.ltr,
              child: Text('Correct answer: $correctSurface', style: TextStyle(color: Colors.green.shade700)),
            ),
          ],
          const SizedBox(height: 16),
          if (_selectedAnswer == null) ...[
            ScriptKeyboard(language: widget.language, controller: _typedController),
            const SizedBox(height: 16),
            FilledButton(onPressed: _checkTyped, child: const Text('Check')),
          ],
        ],
      ),
    );
  }

  Widget _produceOptionTile(ParsingCandidate option, String correctSurface) {
    Color? color;
    if (_selectedAnswer != null) {
      if (option.surface == correctSurface) {
        color = Colors.green.shade100;
      } else if (option.surface == _selectedAnswer) {
        color = Colors.red.shade100;
      }
    }
    return Card(
      color: color,
      child: ListTile(
        title: Directionality(
          textDirection: _isHebrew ? TextDirection.rtl : TextDirection.ltr,
          child: Text(option.surface, style: const TextStyle(fontSize: 22)),
        ),
        onTap: () => _answerProduce(option.surface),
      ),
    );
  }

  Widget _buildDrill(ParsingCandidate candidate) {
    final category = candidate.parsedForm.categories[_categoryIndex];
    final options = List<String>.of(_optionsByCategory[category.name] ?? [category.value])
      ..shuffle(_optionsSeed(candidate, category.name));

    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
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
          const SizedBox(height: 8),
          Center(
            child: Text(
              '${candidate.parsedForm.partOfSpeech} · question ${_categoryIndex + 1} of '
              '${candidate.parsedForm.categories.length}',
              style: const TextStyle(color: Colors.grey),
            ),
          ),
          const SizedBox(height: 24),
          Text('What is the ${category.name}?', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 16),
          Expanded(
            child: ListView(
              children: [
                for (final option in options) _optionTile(option, category.value),
              ],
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
                FilledButton(
                  onPressed: _nextParse,
                  child: Text(
                    _categoryIndex < candidate.parsedForm.categories.length - 1
                        ? 'Next question'
                        : 'Next word',
                  ),
                ),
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
      child: ListTile(
        title: Text(option),
        onTap: () => _answerParse(option),
      ),
    );
  }

  /// Deterministic per-question shuffle (seeded from the word+category) so
  /// the option order doesn't jump around if the widget rebuilds mid-question.
  Random _optionsSeed(ParsingCandidate candidate, String categoryName) =>
      Random(Object.hash(candidate.surface, candidate.reference, categoryName));
}

/// Phase 10: "the parsing drill needs to have selection for what kinds of
/// verbs you want to see or be tested on" — a checkbox filter over the
/// grammatical dimensions this app's parser already decodes. Hebrew only
/// ever parses verbs, so its one filterable dimension (Stem) already *is*
/// "kind of verb"; Greek/Latin's parser covers every part of speech, so they
/// get a part-of-speech filter plus Tense/Voice (meaningful once Verb is
/// among the parts of speech being drilled).
class _ParsingFilterSheet extends StatefulWidget {
  final String language;
  final ParsingFilter current;

  const _ParsingFilterSheet({required this.language, required this.current});

  @override
  State<_ParsingFilterSheet> createState() => _ParsingFilterSheetState();
}

class _ParsingFilterSheetState extends State<_ParsingFilterSheet> {
  late final Set<String> _stems = Set.of(widget.current.categoryValues['Stem'] ?? const {});
  late final Set<String> _partsOfSpeech = Set.of(widget.current.partsOfSpeech);
  late final Set<String> _tenses = Set.of(widget.current.categoryValues['Tense'] ?? const {});
  late final Set<String> _voices = Set.of(widget.current.categoryValues['Voice'] ?? const {});

  bool get _isHebrew => widget.language == 'hebrew';

  List<String> get _partOfSpeechOptions => widget.language == 'latin'
      ? {...kLatinPartsOfSpeechProiel.values, ...kLatinPartsOfSpeechLatincy.values}.toList()
      : kGreekPartsOfSpeech.values.toSet().toList();

  List<String> get _tenseOptions =>
      widget.language == 'latin' ? kLatinCategoryOptions['Tense']! : kGreekCategoryOptions['Tense']!;

  List<String> get _voiceOptions =>
      widget.language == 'latin' ? kLatinCategoryOptions['Voice']! : kGreekCategoryOptions['Voice']!;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.only(
          left: 24,
          right: 24,
          top: 24,
          bottom: 24 + MediaQuery.of(context).viewInsets.bottom,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Drill filter', style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 4),
            const Text(
              'Leave everything unchecked to drill every form.',
              style: TextStyle(color: Colors.grey),
            ),
            const SizedBox(height: 16),
            Flexible(
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: _isHebrew
                      ? [
                          Text('Stem', style: Theme.of(context).textTheme.titleMedium),
                          const SizedBox(height: 8),
                          _checks(kHebrewStems.values.toSet().toList(), _stems),
                        ]
                      : [
                          Text('Part of speech', style: Theme.of(context).textTheme.titleMedium),
                          const SizedBox(height: 8),
                          _checks(_partOfSpeechOptions, _partsOfSpeech),
                          const SizedBox(height: 16),
                          Text('Tense (verbs only)', style: Theme.of(context).textTheme.titleMedium),
                          const SizedBox(height: 8),
                          _checks(_tenseOptions, _tenses),
                          const SizedBox(height: 16),
                          Text('Voice (verbs only)', style: Theme.of(context).textTheme.titleMedium),
                          const SizedBox(height: 8),
                          _checks(_voiceOptions, _voices),
                        ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton(
                  onPressed: () => Navigator.of(context).pop(const ParsingFilter()),
                  child: const Text('Clear'),
                ),
                const SizedBox(width: 8),
                FilledButton(
                  onPressed: () => Navigator.of(context).pop(ParsingFilter(
                    partsOfSpeech: _partsOfSpeech,
                    categoryValues: {
                      if (_stems.isNotEmpty) 'Stem': _stems,
                      if (_tenses.isNotEmpty) 'Tense': _tenses,
                      if (_voices.isNotEmpty) 'Voice': _voices,
                    },
                  )),
                  child: const Text('Apply'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _checks(List<String> options, Set<String> selected) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final option in options)
          FilterChip(
            label: Text(option),
            selected: selected.contains(option),
            onSelected: (on) => setState(() {
              if (on) {
                selected.add(option);
              } else {
                selected.remove(option);
              }
            }),
          ),
      ],
    );
  }
}
