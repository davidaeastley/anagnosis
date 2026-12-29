import 'package:flutter/material.dart';

import '../data/sources.dart';
import 'teach_passage_screen.dart';

/// Phase 9: pick a book and chapter directly, instead of only stepping
/// through the corpus one verse at a time via Previous/Next. Tapping a
/// chapter jumps straight into reading at its first verse; the school icon
/// routes through [TeachPassageScreen] first.
class PassageSelectorScreen extends StatefulWidget {
  final String language;

  /// The text being browsed (see [ReadingSource]); vocabulary stays under [language].
  final String corpus;
  final ReadingSource reading;
  final VocabSource vocab;
  final ProgressStore progress;

  const PassageSelectorScreen({
    super.key,
    required this.language,
    required this.corpus,
    required this.reading,
    required this.vocab,
    required this.progress,
  });

  @override
  State<PassageSelectorScreen> createState() => _PassageSelectorScreenState();
}

class _PassageSelectorScreenState extends State<PassageSelectorScreen> {
  List<BookInfo>? _books;

  @override
  void initState() {
    super.initState();
    widget.reading.listBooks(widget.corpus).then((books) {
      if (mounted) setState(() => _books = books);
    });
  }

  Future<void> _teachThenRead(ChapterInfo chapter) async {
    final ord = await Navigator.of(context).push<int>(
      MaterialPageRoute(
        builder: (_) => TeachPassageScreen(
          language: widget.language,
          corpus: widget.corpus,
          reading: widget.reading,
          vocab: widget.vocab,
          progress: widget.progress,
          firstOrd: chapter.firstOrd,
          lastOrd: chapter.lastOrd,
        ),
      ),
    );
    if (ord != null && mounted) Navigator.of(context).pop(ord);
  }

  @override
  Widget build(BuildContext context) {
    final books = _books;
    return Scaffold(
      appBar: AppBar(title: Text('${languageLabel(widget.corpus)} passages')),
      body: books == null
          ? const Center(child: CircularProgressIndicator())
          : ListView.builder(
              itemCount: books.length,
              itemBuilder: (context, i) {
                final book = books[i];
                return ExpansionTile(
                  title: Text(book.displayName),
                  children: [
                    for (final chapter in book.chapters)
                      ListTile(
                        title: Text('Chapter ${chapter.chapter}'),
                        onTap: () => Navigator.of(context).pop(chapter.firstOrd),
                        trailing: IconButton(
                          icon: const Icon(Icons.school_outlined),
                          tooltip: 'Teach me these words first',
                          onPressed: () => _teachThenRead(chapter),
                        ),
                      ),
                  ],
                );
              },
            ),
    );
  }
}
