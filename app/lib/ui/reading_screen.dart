import 'package:flutter/material.dart';

import '../data/sources.dart';
import '../data/vocab_word.dart';
import '../parsing/latin_morph_parser.dart';
import '../parsing/morph_parser.dart';
import 'dictionary_entry_screen.dart';
import 'passage_selector_screen.dart';
import 'verse_typing_screen.dart';

/// Pillar 3: graded extensive reading over the real interlinear text.
/// Continuous verse-by-verse reading with tap-for-gloss/parse, and
/// known-vs-new word highlighting driven by the learner's own Pillar 1 SRS
/// state. Phase 9 adds: jumping to a chosen book/chapter (instead of only
/// Previous/Next), an always-visible interlinear toggle, and a difficulty
/// badge per verse.
class ReadingScreen extends StatefulWidget {
  final String language; // 'hebrew' | 'greek'
  final ReadingSource reading;
  final VocabSource vocab;
  final ProgressStore progress;
  final int initialOrd;

  const ReadingScreen({
    super.key,
    required this.language,
    required this.reading,
    required this.vocab,
    required this.progress,
    this.initialOrd = 1,
  });

  @override
  State<ReadingScreen> createState() => _ReadingScreenState();
}

class _ReadingScreenState extends State<ReadingScreen> {
  late int _ord = widget.initialOrd;
  int _maxOrd = 1;
  ReadingVerse? _verse;
  Set<int> _known = {};
  Map<int, VocabWord> _vocabByStrong = {};
  bool _loading = true;
  bool _interlinearOn = false;
  bool _hasSeptuagint = false;
  bool _septuagint = false;

  bool get _isHebrew => widget.language == 'hebrew';

  /// What [ReadingSource] is asked for; vocabulary and progress stay under
  /// [ReadingScreen.language].
  String get _corpus => _septuagint ? kSeptuagint : widget.language;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final maxOrd = await widget.reading.maxOrd(_corpus);
    final hasSeptuagint = widget.language == 'greek' && await widget.reading.maxOrd(kSeptuagint) > 0;
    final known = await widget.progress.introducedStrongs(widget.language);
    final verse = await widget.reading.verseAt(_corpus, _ord);
    final vocabByStrong = await _loadVocabFor(verse);
    if (!mounted) return;
    setState(() {
      _maxOrd = maxOrd;
      _hasSeptuagint = hasSeptuagint;
      _known = known;
      _verse = verse;
      _vocabByStrong = vocabByStrong;
      _loading = false;
    });
  }

  Future<Map<int, VocabWord>> _loadVocabFor(ReadingVerse? verse) async {
    if (verse == null) return {};
    final result = <int, VocabWord>{};
    for (final word in verse.words) {
      final strong = word.strong;
      if (strong == null || result.containsKey(strong)) continue;
      final vocabWord = await widget.vocab.wordByStrong(widget.language, strong);
      if (vocabWord != null) result[strong] = vocabWord;
    }
    return result;
  }

  Future<void> _goTo(int ord) async {
    if (ord < 1 || ord > _maxOrd) return;
    setState(() {
      _loading = true;
      _ord = ord;
    });
    final verse = await widget.reading.verseAt(_corpus, ord);
    final vocabByStrong = await _loadVocabFor(verse);
    if (!mounted) return;
    setState(() {
      _verse = verse;
      _vocabByStrong = vocabByStrong;
      _loading = false;
    });
  }

  void _switchCorpus(bool septuagint) {
    if (septuagint == _septuagint) return;
    _septuagint = septuagint;
    _ord = 1;
    _load();
  }

  Future<void> _openPassageSelector() async {
    final ord = await Navigator.of(context).push<int>(
      MaterialPageRoute(
        builder: (_) => PassageSelectorScreen(
          language: widget.language,
          corpus: _corpus,
          reading: widget.reading,
          vocab: widget.vocab,
          progress: widget.progress,
        ),
      ),
    );
    if (ord != null) _goTo(ord);
  }

  Future<void> _showWordDetail(ReadingWord word) async {
    final strong = word.strong;
    final vocabWord = strong == null ? null : _vocabByStrong[strong];
    final parsed = word.morph == null
        ? null
        : switch (widget.language) {
            'hebrew' => parseHebrewVerb(word.morph!.split('/').last),
            'latin' => parseLatinMorph(word.morph!),
            _ => parseGreekMorph(word.morph!),
          };

    if (!mounted) return;
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (context) => SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(24, 24, 24, 24 + MediaQuery.viewPaddingOf(context).bottom),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Directionality(
                textDirection: _isHebrew ? TextDirection.rtl : TextDirection.ltr,
                child: Text(word.surface, style: const TextStyle(fontSize: 36, fontWeight: FontWeight.bold)),
              ),
            ),
            const SizedBox(height: 16),
            if (vocabWord != null) ...[
              Text(vocabWord.transliteration ?? '', style: const TextStyle(fontStyle: FontStyle.italic, fontSize: 18)),
              const SizedBox(height: 4),
              Text(vocabWord.gloss ?? '', style: const TextStyle(fontSize: 16)),
              const SizedBox(height: 4),
              Text('Rank #${vocabWord.rank} by frequency', style: const TextStyle(color: Colors.grey)),
              FullEntryButton(vocab: widget.vocab, word: vocabWord),
            ] else
              const Text('No vocabulary entry found for this word.', style: TextStyle(color: Colors.grey)),
            if (word.lemma != null) ...[
              const SizedBox(height: 8),
              Text('Dictionary form: ${word.lemma}', style: const TextStyle(fontSize: 18)),
            ],
            if (word.parsing != null) ...[
              const SizedBox(height: 4),
              Text(word.parsing!, style: const TextStyle(fontSize: 16)),
            ],
            if (parsed != null) ...[
              const Divider(height: 32),
              Text('${parsed.partOfSpeech} parse', style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final c in parsed.categories) Chip(label: Text('${c.name}: ${c.value}')),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('${languageLabel(widget.language)} reading'),
        actions: [
          IconButton(
            icon: Icon(_interlinearOn ? Icons.subject : Icons.subject_outlined),
            tooltip: _interlinearOn ? 'Hide interlinear' : 'Show interlinear',
            onPressed: () => setState(() => _interlinearOn = !_interlinearOn),
          ),
          IconButton(
            icon: const Icon(Icons.menu_book_outlined),
            tooltip: 'Go to passage',
            onPressed: _openPassageSelector,
          ),
          if (_verse != null)
            IconButton(
              icon: const Icon(Icons.keyboard_outlined),
              tooltip: 'Type out this verse',
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => VerseTypingScreen(
                    language: widget.language,
                    verse: _verse!,
                    vocabByStrong: _vocabByStrong,
                  ),
                ),
              ),
            ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                if (_hasSeptuagint)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(24, 16, 24, 0),
                    child: SegmentedButton<bool>(
                      segments: const [
                        ButtonSegment(value: false, label: Text('New Testament')),
                        ButtonSegment(value: true, label: Text('Septuagint')),
                      ],
                      selected: {_septuagint},
                      onSelectionChanged: (s) => _switchCorpus(s.first),
                    ),
                  ),
                Expanded(
                  child: _verse == null
                      ? const Center(child: Text('Verse not found.'))
                      : _buildVerse(_verse!),
                ),
              ],
            ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              OutlinedButton(
                onPressed: _ord > 1 ? () => _goTo(_ord - 1) : null,
                child: const Text('Previous'),
              ),
              Text('$_ord / $_maxOrd'),
              OutlinedButton(
                onPressed: _ord < _maxOrd ? () => _goTo(_ord + 1) : null,
                child: const Text('Next'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildVerse(ReadingVerse verse) {
    final difficulty = passageDifficultyFromRanks([for (final w in _vocabByStrong.values) w.rank]);
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(verse.reference, style: const TextStyle(color: Colors.grey, fontSize: 16)),
              const SizedBox(width: 8),
              _difficultyChip(difficulty),
            ],
          ),
          const SizedBox(height: 8),
          _legend(),
          const SizedBox(height: 16),
          Directionality(
            textDirection: _isHebrew ? TextDirection.rtl : TextDirection.ltr,
            child: Wrap(
              spacing: 6,
              runSpacing: 10,
              alignment: _isHebrew ? WrapAlignment.end : WrapAlignment.start,
              children: [
                for (final word in verse.words) _wordChip(word),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _difficultyChip(PassageDifficulty difficulty) {
    final color = switch (difficulty) {
      PassageDifficulty.easy => Colors.green,
      PassageDifficulty.medium => Colors.orange,
      PassageDifficulty.hard => Colors.red,
    };
    return Chip(
      label: Text(passageDifficultyLabel(difficulty), style: const TextStyle(fontSize: 11)),
      backgroundColor: color.withValues(alpha: 0.15),
      labelStyle: TextStyle(color: color.withValues(alpha: 0.9)),
      padding: EdgeInsets.zero,
      visualDensity: VisualDensity.compact,
      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
    );
  }

  Widget _legend() {
    return Row(
      children: [
        _legendDot(Colors.green.shade200, 'Known'),
        const SizedBox(width: 16),
        _legendDot(Colors.grey.shade200, 'New'),
      ],
    );
  }

  Widget _legendDot(Color color, String label) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(width: 12, height: 12, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
        const SizedBox(width: 4),
        Text(label, style: const TextStyle(fontSize: 12, color: Colors.grey)),
      ],
    );
  }

  Widget _wordChip(ReadingWord word) {
    final known = word.strong != null && _known.contains(word.strong);
    final vocabWord = word.strong == null ? null : _vocabByStrong[word.strong];
    return InkWell(
      onTap: () => _showWordDetail(word),
      borderRadius: BorderRadius.circular(6),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: known ? Colors.green.shade100 : Colors.grey.shade100,
          borderRadius: BorderRadius.circular(6),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Text(word.surface, style: const TextStyle(fontSize: 26, color: Colors.black)),
            if (_interlinearOn) ...[
              const SizedBox(height: 2),
              Text(
                vocabWord?.transliteration ?? word.lemma ?? '',
                style: const TextStyle(fontSize: 11, fontStyle: FontStyle.italic, color: Colors.black54),
              ),
              Text(
                vocabWord?.gloss ?? '',
                style: const TextStyle(fontSize: 11, color: Colors.black54),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ],
        ),
      ),
    );
  }
}
