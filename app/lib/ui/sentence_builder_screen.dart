import 'package:flutter/material.dart';

import '../data/sources.dart';

/// Duolingo-style word-order tile assembly: a real verse's words are
/// shuffled into tiles, and the learner taps them back into the attested
/// order. Deliberately reconstructs the verse's own word order rather than
/// translating from an English prompt — this app's bundled corpus has
/// per-word data (surface/strong/morph) but no verse-by-verse English
/// translation text to translate *from*, and reordering a real sentence
/// still teaches syntax directly without needing one.
///
/// Tiles-only by design (there's nothing to "type" here — the words already
/// exist, only their order is the puzzle); [ParsingScreen]'s produce drill
/// and the vocab lesson quiz are where this app's typed-answer mode lives.
class SentenceBuilderScreen extends StatefulWidget {
  final String language;
  final ReadingSource reading;

  const SentenceBuilderScreen({super.key, required this.language, required this.reading});

  @override
  State<SentenceBuilderScreen> createState() => _SentenceBuilderScreenState();
}

class _SentenceBuilderScreenState extends State<SentenceBuilderScreen> {
  ReadingVerse? _verse;
  bool _loading = true;
  int _versesThisSession = 0;

  /// The tile bank's current order (indices into _verse.words), and the
  /// order the learner has assembled so far — kept as original-word indices
  /// rather than surface strings so two identical words (e.g. repeated
  /// "and") never get confused with each other.
  List<int> _bank = [];
  List<int> _assembled = [];
  bool? _wasCorrect;

  bool get _isHebrew => widget.language == 'hebrew';

  @override
  void initState() {
    super.initState();
    _loadNext();
  }

  Future<void> _loadNext() async {
    setState(() {
      _loading = true;
      _wasCorrect = null;
      _assembled = [];
    });
    final verse = await widget.reading.randomVerse(widget.language);
    final indices = verse == null ? <int>[] : List<int>.generate(verse.words.length, (i) => i);
    // Keep reshuffling if it happens to land in the already-correct order —
    // not a real puzzle otherwise. Harmless for a 1-word edge case (loops
    // once and gives up).
    for (var attempt = 0; attempt < 5 && indices.length > 1; attempt++) {
      indices.shuffle();
      if (indices.asMap().entries.any((e) => e.key != e.value)) break;
    }
    if (mounted) setState(() {
      _verse = verse;
      _bank = indices;
      _loading = false;
    });
  }

  void _moveToAssembled(int wordIndex) {
    if (_wasCorrect == true) return;
    setState(() {
      _bank.remove(wordIndex);
      _assembled.add(wordIndex);
      _wasCorrect = null;
    });
  }

  void _moveToBank(int wordIndex) {
    if (_wasCorrect == true) return;
    setState(() {
      _assembled.remove(wordIndex);
      _bank.add(wordIndex);
      _wasCorrect = null;
    });
  }

  void _check() {
    final verse = _verse;
    if (verse == null || _assembled.length != verse.words.length) return;
    final correct = List.generate(_assembled.length, (i) => i);
    setState(() => _wasCorrect = _listEquals(_assembled, correct));
  }

  void _reset() {
    final verse = _verse;
    if (verse == null) return;
    setState(() {
      _bank = List<int>.generate(verse.words.length, (i) => i)..shuffle();
      _assembled = [];
      _wasCorrect = null;
    });
  }

  void _next() {
    setState(() => _versesThisSession++);
    _loadNext();
  }

  static bool _listEquals(List<int> a, List<int> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  @override
  Widget build(BuildContext context) {
    final verse = _verse;
    return Scaffold(
      appBar: AppBar(
        title: Text('${languageLabel(widget.language)} word order'),
        actions: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Center(child: Text('$_versesThisSession done')),
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : verse == null
              ? const Center(
                  child: Padding(
                    padding: EdgeInsets.all(24),
                    child: Text("Couldn't find a verse to build just now — try again.", textAlign: TextAlign.center),
                  ),
                )
              : _buildPuzzle(verse),
    );
  }

  Widget _buildPuzzle(ReadingVerse verse) {
    final allAssembled = _assembled.length == verse.words.length;
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(verse.reference, style: const TextStyle(color: Colors.grey)),
          const SizedBox(height: 4),
          Text('Put the words back in order', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 16),
          Container(
            width: double.infinity,
            constraints: const BoxConstraints(minHeight: 72),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              border: Border.all(color: Theme.of(context).colorScheme.outline),
              borderRadius: BorderRadius.circular(8),
              color: _wasCorrect == null
                  ? null
                  : (_wasCorrect! ? Colors.green.shade50 : Colors.red.shade50),
            ),
            child: Directionality(
              key: const Key('assembledTiles'),
              textDirection: _isHebrew ? TextDirection.rtl : TextDirection.ltr,
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final i in _assembled) _tile(verse.words[i].surface, () => _moveToBank(i)),
                ],
              ),
            ),
          ),
          if (_wasCorrect != null) ...[
            const SizedBox(height: 8),
            Text(
              _wasCorrect! ? 'Correct!' : 'Not quite — tap tiles to rearrange and check again.',
              style: TextStyle(
                color: _wasCorrect! ? Colors.green.shade700 : Colors.red.shade700,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
          const SizedBox(height: 24),
          Text('Tiles', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          Directionality(
            key: const Key('bankTiles'),
            textDirection: _isHebrew ? TextDirection.rtl : TextDirection.ltr,
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final i in _bank) _tile(verse.words[i].surface, () => _moveToAssembled(i)),
              ],
            ),
          ),
          const Spacer(),
          Row(
            children: [
              TextButton(onPressed: _reset, child: const Text('Reset')),
              const Spacer(),
              if (_wasCorrect == true)
                FilledButton(onPressed: _next, child: const Text('Next verse'))
              else
                FilledButton(
                  onPressed: allAssembled ? _check : null,
                  child: const Text('Check'),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _tile(String text, VoidCallback onTap) {
    return ActionChip(
      label: Text(text, style: const TextStyle(fontSize: 18)),
      onPressed: onTap,
    );
  }
}
