import 'package:flutter/material.dart';

import '../data/sources.dart';
import '../data/vocab_word.dart';

/// Opens [word]'s full lexicon entry. Renders nothing for Latin, which has no
/// full-entry dictionary bundled.
class FullEntryButton extends StatelessWidget {
  final VocabSource vocab;
  final VocabWord word;

  const FullEntryButton({super.key, required this.vocab, required this.word});

  @override
  Widget build(BuildContext context) {
    if (word.language == 'latin') return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: OutlinedButton.icon(
        icon: const Icon(Icons.auto_stories_outlined),
        label: const Text('Full dictionary entry'),
        onPressed: () => Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => DictionaryEntryScreen(vocab: vocab, word: word)),
        ),
      ),
    );
  }
}

class DictionaryEntryScreen extends StatefulWidget {
  final VocabSource vocab;
  final VocabWord word;

  const DictionaryEntryScreen({super.key, required this.vocab, required this.word});

  @override
  State<DictionaryEntryScreen> createState() => _DictionaryEntryScreenState();
}

class _DictionaryEntryScreenState extends State<DictionaryEntryScreen> {
  late final Future<List<String>> _entries = widget.vocab.fullEntries(widget.word.language, widget.word.strong);

  @override
  Widget build(BuildContext context) {
    final isHebrew = widget.word.language == 'hebrew';
    return Scaffold(
      appBar: AppBar(title: Text(isHebrew ? 'Brown-Driver-Briggs' : 'Thayer\'s lexicon')),
      body: FutureBuilder<List<String>>(
        future: _entries,
        builder: (context, snapshot) {
          final entries = snapshot.data;
          if (entries == null) return const Center(child: CircularProgressIndicator());
          if (entries.isEmpty) return const Center(child: Text('No full entry for this word.'));
          return SafeArea(
            child: ListView.separated(
              padding: const EdgeInsets.all(24),
              itemCount: entries.length,
              separatorBuilder: (_, __) => const Divider(height: 32),
              itemBuilder: (context, i) => SelectableText(entries[i], style: const TextStyle(fontSize: 16, height: 1.5)),
            ),
          );
        },
      ),
    );
  }
}
