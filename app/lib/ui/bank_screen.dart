import 'package:flutter/material.dart';

import '../data/sources.dart';
import '../data/vocab_word.dart';
import 'dictionary_entry_screen.dart';

/// A browsable vocabulary bank for one language — separate from the SRS
/// review queue (ReviewScreen) and the graded parsing drills. Three views:
/// words not yet introduced, words already introduced, and the full
/// frequency-ranked list to study from directly (the BYU/Biblingo "look at
/// the word list yourself" option, not just algorithm-driven review).
class BankScreen extends StatefulWidget {
  final String language;
  final VocabSource interlinear;
  final ProgressStore progress;

  const BankScreen({
    super.key,
    required this.language,
    required this.interlinear,
    required this.progress,
  });

  @override
  State<BankScreen> createState() => _BankScreenState();
}

class _BankScreenState extends State<BankScreen> with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  bool _isHebrew = false;

  @override
  void initState() {
    super.initState();
    _isHebrew = widget.language == 'hebrew';
    _tabController = TabController(length: 4, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('${languageLabel(widget.language)} bank'),
        bottom: TabBar(
          controller: _tabController,
          tabs: const [
            Tab(text: 'New words'),
            Tab(text: 'Known words'),
            Tab(text: 'Frequency list'),
            Tab(text: 'Dictionary'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          _NewWordsList(language: widget.language, interlinear: widget.interlinear, progress: widget.progress, isHebrew: _isHebrew),
          _KnownWordsList(language: widget.language, interlinear: widget.interlinear, progress: widget.progress, isHebrew: _isHebrew),
          _FrequencyList(language: widget.language, interlinear: widget.interlinear, isHebrew: _isHebrew),
          _DictionarySearch(language: widget.language, interlinear: widget.interlinear, isHebrew: _isHebrew),
        ],
      ),
    );
  }
}

class _NewWordsList extends StatefulWidget {
  final String language;
  final VocabSource interlinear;
  final ProgressStore progress;
  final bool isHebrew;

  const _NewWordsList({
    required this.language,
    required this.interlinear,
    required this.progress,
    required this.isHebrew,
  });

  @override
  State<_NewWordsList> createState() => _NewWordsListState();
}

class _NewWordsListState extends State<_NewWordsList> {
  List<VocabWord>? _words;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final introduced = await widget.progress.wordsIntroducedCount(widget.language);
    final words = await widget.interlinear.wordsByRank(widget.language, offset: introduced, limit: 50);
    if (mounted) setState(() => _words = words);
  }

  @override
  Widget build(BuildContext context) {
    final words = _words;
    if (words == null) return const Center(child: CircularProgressIndicator());
    if (words.isEmpty) {
      return const Center(child: Text("You've introduced every word in this list."));
    }
    return _WordListView(words: words, vocab: widget.interlinear, isHebrew: widget.isHebrew);
  }
}

class _KnownWordsList extends StatefulWidget {
  final String language;
  final VocabSource interlinear;
  final ProgressStore progress;
  final bool isHebrew;

  const _KnownWordsList({
    required this.language,
    required this.interlinear,
    required this.progress,
    required this.isHebrew,
  });

  @override
  State<_KnownWordsList> createState() => _KnownWordsListState();
}

class _KnownWordsListState extends State<_KnownWordsList> {
  List<VocabWord>? _words;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final strongs = await widget.progress.introducedStrongs(widget.language);
    final words = <VocabWord>[];
    for (final strong in strongs) {
      final word = await widget.interlinear.wordByStrong(widget.language, strong);
      if (word != null) words.add(word);
    }
    words.sort((a, b) => a.rank.compareTo(b.rank));
    if (mounted) setState(() => _words = words);
  }

  @override
  Widget build(BuildContext context) {
    final words = _words;
    if (words == null) return const Center(child: CircularProgressIndicator());
    if (words.isEmpty) {
      return const Center(child: Text("No words introduced yet — they'll show up here once you start reviewing."));
    }
    return _WordListView(words: words, vocab: widget.interlinear, isHebrew: widget.isHebrew);
  }
}

class _FrequencyList extends StatefulWidget {
  final String language;
  final VocabSource interlinear;
  final bool isHebrew;

  const _FrequencyList({required this.language, required this.interlinear, required this.isHebrew});

  @override
  State<_FrequencyList> createState() => _FrequencyListState();
}

class _FrequencyListState extends State<_FrequencyList> {
  static const _pageSize = 50;
  final List<VocabWord> _words = [];
  bool _loading = true;
  bool _hasMore = true;
  int? _totalWordCount;
  double? _fullCoverage;

  @override
  void initState() {
    super.initState();
    _loadStats();
    _loadMore();
  }

  /// Total vocabulary size and the coverage the *entire* list reaches — the
  /// "this many words, covering this much of the text" milestone banner
  /// GrecPat/LatPat's vocab tabs show (their "9000 mots" / "14293 mots"
  /// tiers), grounded in this app's own frequency data rather than a
  /// separately curated tier list.
  Future<void> _loadStats() async {
    final total = await widget.interlinear.totalWordCount(widget.language);
    final coverage = await widget.interlinear.cumulativeCoverage(widget.language, total);
    if (mounted) setState(() {
      _totalWordCount = total;
      _fullCoverage = coverage;
    });
  }

  Future<void> _loadMore() async {
    setState(() => _loading = true);
    final next = await widget.interlinear.wordsByRank(widget.language, offset: _words.length, limit: _pageSize);
    if (!mounted) return;
    setState(() {
      _words.addAll(next);
      _hasMore = next.length == _pageSize;
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final total = _totalWordCount;
    final coverage = _fullCoverage;
    return ListView.builder(
      itemCount: _words.length + 2,
      itemBuilder: (context, index) {
        if (index == 0) {
          return Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
            child: Text(
              total == null
                  ? 'Loading vocabulary size…'
                  : '$total words total · covers ${coverage?.toStringAsFixed(1) ?? '?'}% of the corpus\'s word occurrences',
              style: TextStyle(color: Theme.of(context).colorScheme.outline),
            ),
          );
        }
        final wordIndex = index - 1;
        if (wordIndex == _words.length) {
          if (!_hasMore) return const SizedBox.shrink();
          return Padding(
            padding: const EdgeInsets.all(16),
            child: Center(
              child: _loading
                  ? const CircularProgressIndicator()
                  : OutlinedButton(onPressed: _loadMore, child: const Text('Load more')),
            ),
          );
        }
        return _WordTile(word: _words[wordIndex], vocab: widget.interlinear, isHebrew: widget.isHebrew);
      },
    );
  }
}

/// A standalone dictionary lookup, independent of SRS/introduced state —
/// search any word in [language]'s vocabulary by lemma, transliteration, or
/// English gloss (so it doubles as a reverse English -> target-language
/// search), the way GrecPat/LatPat's "Dictionnaire" tab does.
class _DictionarySearch extends StatefulWidget {
  final String language;
  final VocabSource interlinear;
  final bool isHebrew;

  const _DictionarySearch({required this.language, required this.interlinear, required this.isHebrew});

  @override
  State<_DictionarySearch> createState() => _DictionarySearchState();
}

class _DictionarySearchState extends State<_DictionarySearch> {
  final _controller = TextEditingController();
  List<VocabWord>? _results;
  bool _searching = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _search(String query) async {
    if (query.trim().isEmpty) {
      setState(() => _results = null);
      return;
    }
    setState(() => _searching = true);
    final results = await widget.interlinear.searchWords(widget.language, query);
    if (mounted) setState(() {
      _results = results;
      _searching = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final results = _results;
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(16),
          child: TextField(
            controller: _controller,
            onChanged: _search,
            decoration: const InputDecoration(
              prefixIcon: Icon(Icons.search),
              border: OutlineInputBorder(),
              hintText: 'Search by word or English meaning…',
            ),
          ),
        ),
        Expanded(
          child: _searching
              ? const Center(child: CircularProgressIndicator())
              : results == null
                  ? const Center(
                      child: Padding(
                        padding: EdgeInsets.all(24),
                        child: Text(
                          'Type a word in this language, or an English meaning, to look it up — '
                          'not limited to words you\'ve already introduced.',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: Colors.grey),
                        ),
                      ),
                    )
                  : results.isEmpty
                      ? const Center(child: Text('No matches.'))
                      : _WordListView(words: results, vocab: widget.interlinear, isHebrew: widget.isHebrew),
        ),
      ],
    );
  }
}

class _WordListView extends StatelessWidget {
  final List<VocabWord> words;
  final VocabSource vocab;
  final bool isHebrew;

  const _WordListView({required this.words, required this.vocab, required this.isHebrew});

  @override
  Widget build(BuildContext context) {
    return ListView.builder(
      itemCount: words.length,
      itemBuilder: (context, index) => _WordTile(word: words[index], vocab: vocab, isHebrew: isHebrew),
    );
  }
}

class _WordTile extends StatelessWidget {
  final VocabWord word;
  final VocabSource vocab;
  final bool isHebrew;

  const _WordTile({required this.word, required this.vocab, required this.isHebrew});

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: CircleAvatar(child: Text('${word.rank}')),
      title: Directionality(
        textDirection: isHebrew ? TextDirection.rtl : TextDirection.ltr,
        child: Text(word.lemma ?? '?', style: const TextStyle(fontSize: 20)),
      ),
      subtitle: Text(word.gloss ?? '', maxLines: 1, overflow: TextOverflow.ellipsis),
      trailing: Text(word.transliteration ?? '', style: const TextStyle(fontStyle: FontStyle.italic)),
      onTap: () => _showDetail(context),
    );
  }

  void _showDetail(BuildContext context) {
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
                textDirection: isHebrew ? TextDirection.rtl : TextDirection.ltr,
                child: Text(word.lemma ?? '?', style: const TextStyle(fontSize: 40, fontWeight: FontWeight.bold)),
              ),
            ),
            const SizedBox(height: 8),
            Center(
              child: Text(word.transliteration ?? '', style: const TextStyle(fontSize: 18, fontStyle: FontStyle.italic)),
            ),
            const SizedBox(height: 16),
            Text(word.gloss ?? '', style: const TextStyle(fontSize: 16)),
            const SizedBox(height: 16),
            Text(
              'Rank #${word.rank} by frequency · ${word.rawCount} occurrences · '
              '${word.cumulativePct.toStringAsFixed(1)}% cumulative coverage',
              style: const TextStyle(color: Colors.grey),
            ),
            FullEntryButton(vocab: vocab, word: word),
          ],
        ),
      ),
    );
  }
}
