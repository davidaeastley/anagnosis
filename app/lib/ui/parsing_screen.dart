import 'dart:math';

import 'package:flutter/material.dart';

import '../data/sources.dart';
import '../parsing/latin_morph_parser.dart';
import '../parsing/morph_parser.dart';

/// Pillar 2: parsing drills generated from real tagged forms. Each round
/// pulls one attested word from the corpus (randomParsingCandidate), then
/// asks one multiple-choice question per grammatical category that actually
/// applies to that word — graded against the tag already on it, never a
/// hand-written question bank.
class ParsingScreen extends StatefulWidget {
  final String language; // 'hebrew' | 'greek'
  final ParsingSource parsing;
  final ProgressStore progress;

  const ParsingScreen({
    super.key,
    required this.language,
    required this.parsing,
    required this.progress,
  });

  @override
  State<ParsingScreen> createState() => _ParsingScreenState();
}

class _ParsingScreenState extends State<ParsingScreen> {
  ParsingCandidate? _candidate;
  bool _loading = true;
  int _categoryIndex = 0;
  String? _selectedAnswer;
  bool? _wasCorrect;
  int _correctCount = 0;
  int _wordsThisSession = 0;
  ParsingFilter _filter = const ParsingFilter();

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

  Future<void> _loadNext() async {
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

  void _answer(String choice) {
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

  void _next() {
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
      body: _loading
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
              : _buildDrill(_candidate!),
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
                  onPressed: _next,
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
        onTap: () => _answer(option),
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
