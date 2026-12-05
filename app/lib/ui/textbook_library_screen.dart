import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../data/sources.dart';
import 'textbook_reader_screen.dart';

/// Phase 11: "a new section for textbooks and textbook reading." Lists the
/// user's imported study resources (grammars, vocab guides, readers — their
/// own copies, picked from their device) and opens them in-app. Deliberately
/// does not ship any textbook content itself: these are the user's personally
/// owned, copyrighted books, copied once into this app's private storage on
/// import rather than bundled into the repo/assets.
class TextbookLibraryScreen extends StatefulWidget {
  final TextbookStore store;

  const TextbookLibraryScreen({super.key, required this.store});

  @override
  State<TextbookLibraryScreen> createState() => _TextbookLibraryScreenState();
}

class _TextbookLibraryScreenState extends State<TextbookLibraryScreen> {
  List<TextbookInfo>? _books;
  bool _importing = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final books = await widget.store.listTextbooks();
    if (mounted) setState(() => _books = books);
  }

  Future<void> _import() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['epub', 'pdf'],
    );
    final picked = result?.files.single;
    if (picked?.path == null) return;

    final sourcePath = picked!.path!;
    final extension = p.extension(sourcePath).toLowerCase();
    final format = extension == '.pdf' ? TextbookFormat.pdf : TextbookFormat.epub;
    final suggestedTitle = p.basenameWithoutExtension(sourcePath);

    if (!mounted) return;
    final details = await showDialog<_ImportDetails>(
      context: context,
      builder: (_) => _ImportDetailsDialog(suggestedTitle: suggestedTitle),
    );
    if (details == null) return;

    setState(() => _importing = true);
    try {
      final docsDir = await getApplicationDocumentsDirectory();
      final textbooksDir = Directory(p.join(docsDir.path, 'textbooks'));
      await textbooksDir.create(recursive: true);
      final destPath = p.join(
        textbooksDir.path,
        '${DateTime.now().millisecondsSinceEpoch}$extension',
      );
      await File(sourcePath).copy(destPath);

      await widget.store.addTextbook(
        title: details.title,
        author: details.author.isEmpty ? null : details.author,
        language: details.language,
        format: format,
        filePath: destPath,
      );
      await _load();
    } finally {
      if (mounted) setState(() => _importing = false);
    }
  }

  Future<void> _remove(TextbookInfo book) async {
    await widget.store.removeTextbook(book.id);
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    final books = _books;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Textbooks'),
        actions: [
          IconButton(
            icon: _importing
                ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                : const Icon(Icons.add),
            tooltip: 'Import a book (EPUB or PDF)',
            onPressed: _importing ? null : _import,
          ),
        ],
      ),
      body: books == null
          ? const Center(child: CircularProgressIndicator())
          : books.isEmpty
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.menu_book_outlined, size: 56, color: Colors.grey),
                        const SizedBox(height: 16),
                        const Text(
                          'No textbooks yet',
                          style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(height: 8),
                        const Text(
                          'Import a grammar, vocabulary guide, or reader (EPUB or PDF) from your '
                          'device to read it here.',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: Colors.grey),
                        ),
                        const SizedBox(height: 16),
                        OutlinedButton.icon(
                          onPressed: _importing ? null : _import,
                          icon: const Icon(Icons.add),
                          label: const Text('Import a book'),
                        ),
                      ],
                    ),
                  ),
                )
              : ListView.builder(
                  itemCount: books.length,
                  itemBuilder: (context, i) {
                    final book = books[i];
                    return ListTile(
                      leading: Icon(
                        book.format == TextbookFormat.pdf
                            ? Icons.picture_as_pdf_outlined
                            : Icons.menu_book_outlined,
                      ),
                      title: Text(book.title),
                      subtitle: Text([
                        if (book.author != null) book.author!,
                        if (book.language != 'general') languageLabel(book.language),
                      ].join(' · ')),
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => TextbookReaderScreen(textbook: book, store: widget.store),
                        ),
                      ),
                      trailing: IconButton(
                        icon: const Icon(Icons.delete_outline),
                        tooltip: 'Remove from library',
                        onPressed: () => _remove(book),
                      ),
                    );
                  },
                ),
    );
  }
}

class _ImportDetails {
  final String title;
  final String author;
  final String language;
  const _ImportDetails({required this.title, required this.author, required this.language});
}

class _ImportDetailsDialog extends StatefulWidget {
  final String suggestedTitle;
  const _ImportDetailsDialog({required this.suggestedTitle});

  @override
  State<_ImportDetailsDialog> createState() => _ImportDetailsDialogState();
}

class _ImportDetailsDialogState extends State<_ImportDetailsDialog> {
  late final TextEditingController _title = TextEditingController(text: widget.suggestedTitle);
  final TextEditingController _author = TextEditingController();
  String _language = 'general';

  @override
  void dispose() {
    _title.dispose();
    _author.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Add to library'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(controller: _title, decoration: const InputDecoration(labelText: 'Title')),
          const SizedBox(height: 12),
          TextField(controller: _author, decoration: const InputDecoration(labelText: 'Author (optional)')),
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(
            value: _language,
            decoration: const InputDecoration(labelText: 'Language'),
            items: [
              const DropdownMenuItem(value: 'general', child: Text('General / reference')),
              for (final language in kSupportedLanguages)
                DropdownMenuItem(value: language, child: Text(languageLabel(language))),
            ],
            onChanged: (value) => setState(() => _language = value ?? 'general'),
          ),
        ],
      ),
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Cancel')),
        FilledButton(
          onPressed: () {
            final title = _title.text.trim();
            Navigator.of(context).pop(
              _ImportDetails(
                title: title.isEmpty ? 'Untitled' : title,
                author: _author.text.trim(),
                language: _language,
              ),
            );
          },
          child: const Text('Add'),
        ),
      ],
    );
  }
}
