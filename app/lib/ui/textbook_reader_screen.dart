import 'dart:io';

import 'package:epubx/epubx.dart' as epubx;
import 'package:flutter/material.dart';
import 'package:html/parser.dart' as html_parser;
import 'package:pdfx/pdfx.dart';

import '../data/sources.dart';

/// Phase 11's Textbooks reader: opens an imported EPUB or PDF from its local
/// copy in app storage and remembers where the learner left off. Dispatches
/// to one of two small format-specific bodies below rather than one combined
/// widget, since EPUB and PDF have nothing in common beyond "a file to page
/// through" — different parsers, different position bookmarks.
class TextbookReaderScreen extends StatelessWidget {
  final TextbookInfo textbook;
  final TextbookStore store;

  const TextbookReaderScreen({super.key, required this.textbook, required this.store});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(textbook.title, overflow: TextOverflow.ellipsis)),
      body: switch (textbook.format) {
        TextbookFormat.epub => _EpubReaderBody(textbook: textbook, store: store),
        TextbookFormat.pdf => _PdfReaderBody(textbook: textbook, store: store),
      },
    );
  }
}

/// One flattened, readable chapter — [epubx.EpubChapter] nests sub-chapters
/// arbitrarily deep, so this app flattens the whole tree once at load time
/// into a single linear sequence a reader can step through with Previous/Next,
/// same as [ReadingScreen]'s verse-by-verse navigation.
class _FlatChapter {
  final String title;
  final String plainText;
  const _FlatChapter({required this.title, required this.plainText});
}

class _EpubReaderBody extends StatefulWidget {
  final TextbookInfo textbook;
  final TextbookStore store;

  const _EpubReaderBody({required this.textbook, required this.store});

  @override
  State<_EpubReaderBody> createState() => _EpubReaderBodyState();
}

class _EpubReaderBodyState extends State<_EpubReaderBody> {
  List<_FlatChapter>? _chapters;
  String? _error;
  late int _index = int.tryParse(widget.textbook.lastPosition ?? '') ?? 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final bytes = await File(widget.textbook.filePath).readAsBytes();
      final book = await epubx.EpubReader.readBook(bytes);
      final flat = <_FlatChapter>[];
      void flatten(List<epubx.EpubChapter>? chapters) {
        if (chapters == null) return;
        for (final chapter in chapters) {
          final html = chapter.HtmlContent;
          final text = html == null ? '' : (html_parser.parse(html).body?.text ?? '').trim();
          if (text.isNotEmpty) {
            flat.add(_FlatChapter(title: chapter.Title?.trim().isNotEmpty == true ? chapter.Title!.trim() : 'Untitled section', plainText: text));
          }
          flatten(chapter.SubChapters);
        }
      }

      flatten(book.Chapters);
      if (!mounted) return;
      setState(() {
        _chapters = flat;
        _index = _index.clamp(0, flat.isEmpty ? 0 : flat.length - 1);
      });
    } catch (e) {
      if (mounted) setState(() => _error = '$e');
    }
  }

  void _goTo(int index) {
    final chapters = _chapters;
    if (chapters == null || index < 0 || index >= chapters.length) return;
    setState(() => _index = index);
    widget.store.saveReadingPosition(widget.textbook.id, '$index');
  }

  @override
  Widget build(BuildContext context) {
    final error = _error;
    if (error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text('Could not open this book: $error', textAlign: TextAlign.center),
        ),
      );
    }

    final chapters = _chapters;
    if (chapters == null) {
      return const Center(child: CircularProgressIndicator());
    }
    if (chapters.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text('No readable text found in this book.', textAlign: TextAlign.center),
        ),
      );
    }

    final chapter = chapters[_index];
    return Column(
      children: [
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(chapter.title, style: Theme.of(context).textTheme.titleLarge),
                const SizedBox(height: 16),
                Text(chapter.plainText, style: const TextStyle(fontSize: 16, height: 1.4)),
              ],
            ),
          ),
        ),
        SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                OutlinedButton(
                  onPressed: _index > 0 ? () => _goTo(_index - 1) : null,
                  child: const Text('Previous'),
                ),
                Text('${_index + 1} / ${chapters.length}'),
                OutlinedButton(
                  onPressed: _index < chapters.length - 1 ? () => _goTo(_index + 1) : null,
                  child: const Text('Next'),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _PdfReaderBody extends StatefulWidget {
  final TextbookInfo textbook;
  final TextbookStore store;

  const _PdfReaderBody({required this.textbook, required this.store});

  @override
  State<_PdfReaderBody> createState() => _PdfReaderBodyState();
}

class _PdfReaderBodyState extends State<_PdfReaderBody> {
  late final PdfController _controller = PdfController(
    document: PdfDocument.openFile(widget.textbook.filePath),
    initialPage: int.tryParse(widget.textbook.lastPosition ?? '') ?? 1,
  );

  void _onPageChanged(int page) {
    widget.store.saveReadingPosition(widget.textbook.id, '$page');
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return PdfView(
      controller: _controller,
      onPageChanged: _onPageChanged,
    );
  }
}
