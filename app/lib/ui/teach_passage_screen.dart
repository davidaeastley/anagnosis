import 'package:flutter/material.dart';

import '../data/sources.dart';
import '../data/vocab_word.dart';

/// Phase 9's "teach me this passage" flow: before reading a chosen chapter,
/// show every distinct word that appears in it — gloss included, known words
/// marked — so the learner meets the vocabulary before meeting it in context.
/// Pops with [firstOrd] once the learner is ready to read, for
/// PassageSelectorScreen to bubble up to the reading screen underneath it.
class TeachPassageScreen extends StatefulWidget {
  final String language;
  final String corpus;
  final ReadingSource reading;
  final VocabSource vocab;
  final ProgressStore progress;
  final int firstOrd;
  final int lastOrd;

  const TeachPassageScreen({
    super.key,
    required this.language,
    required this.corpus,
    required this.reading,
    required this.vocab,
    required this.progress,
    required this.firstOrd,
    required this.lastOrd,
  });

  @override
  State<TeachPassageScreen> createState() => _TeachPassageScreenState();
}

class _TeachPassageScreenState extends State<TeachPassageScreen> {
  List<VocabWord>? _words;
  Set<int> _known = {};
  bool get _isHebrew => widget.language == 'hebrew';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final strongs = <int>{};
    for (var ord = widget.firstOrd; ord <= widget.lastOrd; ord++) {
      final verse = await widget.reading.verseAt(widget.corpus, ord);
      if (verse == null) continue;
      for (final word in verse.words) {
        if (word.strong != null) strongs.add(word.strong!);
      }
    }
    final known = await widget.progress.introducedStrongs(widget.language);
    final words = <VocabWord>[];
    for (final strong in strongs) {
      final word = await widget.vocab.wordByStrong(widget.language, strong);
      if (word != null) words.add(word);
    }
    words.sort((a, b) => a.rank.compareTo(b.rank));
    if (mounted) {
      setState(() {
        _words = words;
        _known = known;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final words = _words;
    return Scaffold(
      appBar: AppBar(title: const Text('Words in this passage')),
      body: words == null
          ? const Center(child: CircularProgressIndicator())
          : ListView.builder(
              itemCount: words.length,
              itemBuilder: (context, i) {
                final word = words[i];
                final isKnown = _known.contains(word.strong);
                return ListTile(
                  leading: CircleAvatar(
                    backgroundColor: isKnown ? Colors.green.shade100 : Colors.grey.shade200,
                    child: Icon(isKnown ? Icons.check : Icons.fiber_new, color: Colors.black54, size: 18),
                  ),
                  title: Directionality(
                    textDirection: _isHebrew ? TextDirection.rtl : TextDirection.ltr,
                    child: Text(word.lemma ?? '?', style: const TextStyle(fontSize: 18)),
                  ),
                  subtitle: Text(word.gloss ?? '', maxLines: 1, overflow: TextOverflow.ellipsis),
                );
              },
            ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: FilledButton(
            onPressed: () => Navigator.of(context).pop(widget.firstOrd),
            child: const Padding(
              padding: EdgeInsets.symmetric(vertical: 12),
              child: Text('Start reading'),
            ),
          ),
        ),
      ),
    );
  }
}
