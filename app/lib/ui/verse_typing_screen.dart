import 'package:flutter/material.dart';

import '../data/sources.dart';
import '../data/vocab_word.dart';
import '../parsing/diacritics.dart';
import 'script_keyboard.dart';

/// Full-verse typing practice — the "typing as reinforcement" counterpart to
/// [ReadingScreen]'s tap-for-gloss reading mode, for a learner who wants to
/// produce a whole verse from memory rather than just recognize it. Steps
/// through the verse's words one at a time: each word's English gloss (if
/// known) is shown as a prompt, and the learner types the Hebrew/Greek/Latin
/// word via [ScriptKeyboard], graded leniently (diacritics ignored — see
/// diacritics.dart). Deliberately word-by-word rather than one long typed
/// line: grading a whole verse as a single string would make one typo
/// anywhere mask every other word's correctness.
class VerseTypingScreen extends StatefulWidget {
  final String language;
  final ReadingVerse verse;
  final Map<int, VocabWord> vocabByStrong;

  const VerseTypingScreen({
    super.key,
    required this.language,
    required this.verse,
    required this.vocabByStrong,
  });

  @override
  State<VerseTypingScreen> createState() => _VerseTypingScreenState();
}

class _VerseTypingScreenState extends State<VerseTypingScreen> {
  final _controller = TextEditingController();
  int _wordIndex = 0;
  int _correctCount = 0;
  bool? _wasCorrect;

  bool get _isHebrew => widget.language == 'hebrew';
  bool get _done => _wordIndex >= widget.verse.words.length;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _check() {
    if (_wasCorrect != null) return;
    final word = widget.verse.words[_wordIndex];
    final correct = matchesLeniently(_controller.text, word.surface);
    setState(() {
      _wasCorrect = correct;
      if (correct) _correctCount++;
    });
  }

  void _next() {
    _controller.clear();
    setState(() {
      _wordIndex++;
      _wasCorrect = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text('Type: ${widget.verse.reference}')),
      body: _done ? _buildSummary() : _buildWord(),
    );
  }

  Widget _buildSummary() {
    final total = widget.verse.words.length;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              _correctCount == total ? Icons.celebration_outlined : Icons.check_circle_outline,
              size: 56,
              color: Colors.green,
            ),
            const SizedBox(height: 16),
            Text('$_correctCount / $total words correct', style: Theme.of(context).textTheme.headlineSmall),
            const SizedBox(height: 24),
            FilledButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Done')),
          ],
        ),
      ),
    );
  }

  Widget _buildWord() {
    final word = widget.verse.words[_wordIndex];
    final gloss = word.strong == null ? null : widget.vocabByStrong[word.strong]?.gloss;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Word ${_wordIndex + 1} of ${widget.verse.words.length}',
            style: const TextStyle(color: Colors.grey),
          ),
          const SizedBox(height: 8),
          if (gloss != null && gloss.isNotEmpty)
            Text('"$gloss"', style: Theme.of(context).textTheme.headlineSmall)
          else
            Text('(no gloss available — type from memory)', style: Theme.of(context).textTheme.bodyMedium),
          const SizedBox(height: 16),
          Directionality(
            textDirection: _isHebrew ? TextDirection.rtl : TextDirection.ltr,
            child: TextField(
              controller: _controller,
              readOnly: true,
              showCursor: true,
              style: const TextStyle(fontSize: 26),
              decoration: const InputDecoration(border: OutlineInputBorder()),
            ),
          ),
          if (_wasCorrect != null) ...[
            const SizedBox(height: 8),
            Directionality(
              textDirection: _isHebrew ? TextDirection.rtl : TextDirection.ltr,
              child: Text(
                _wasCorrect! ? 'Correct!' : 'Correct answer: ${word.surface}',
                style: TextStyle(
                  color: _wasCorrect! ? Colors.green.shade700 : Colors.red.shade700,
                  fontWeight: FontWeight.bold,
                  fontSize: 16,
                ),
              ),
            ),
          ],
          const SizedBox(height: 16),
          if (_wasCorrect == null) ...[
            ScriptKeyboard(language: widget.language, controller: _controller),
            const SizedBox(height: 16),
            FilledButton(onPressed: _check, child: const Text('Check')),
          ] else
            FilledButton(
              onPressed: _next,
              child: Text(_wordIndex < widget.verse.words.length - 1 ? 'Next word' : 'Finish'),
            ),
        ],
      ),
    );
  }
}
