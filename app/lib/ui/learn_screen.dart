import 'package:flutter/material.dart';

import '../data/grammar_concepts.dart';
import '../data/sources.dart';
import 'lesson_screen.dart';
import 'parsing_screen.dart';
import 'sentence_builder_screen.dart';
import 'study_plan_screen.dart';

/// Phase 11: the graded lesson sequence — this app's main "Learn" feature.
/// Shows every lesson from [lessonsForLanguage], locked in strict sequence:
/// lesson N is open only once [ProgressStore.lessonsCompletedCount] has
/// reached N (the user's "locked sequential" decision). Free-practice
/// parsing drills remain available via the AppBar action for anyone who
/// wants ad-hoc practice outside the curriculum.
class LearnScreen extends StatefulWidget {
  final String language;
  final VocabSource vocab;
  final ParsingSource parsing;
  final ReadingSource reading;
  final ProgressStore progress;

  const LearnScreen({
    super.key,
    required this.language,
    required this.vocab,
    required this.parsing,
    required this.reading,
    required this.progress,
  });

  @override
  State<LearnScreen> createState() => _LearnScreenState();
}

class _LearnScreenState extends State<LearnScreen> {
  late final List<LessonSpec> _lessons = lessonsForLanguage(widget.language);
  int _completedCount = 0;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final count = await widget.progress.lessonsCompletedCount(widget.language);
    if (mounted) setState(() {
      _completedCount = count;
      _loading = false;
    });
  }

  Future<void> _openLesson(LessonSpec spec) async {
    final result = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => LessonScreen(
          language: widget.language,
          spec: spec,
          vocab: widget.vocab,
          parsing: widget.parsing,
          reading: widget.reading,
          progress: widget.progress,
        ),
      ),
    );
    if (result == true) _load();
  }

  IconData _iconFor(LessonKind kind) => switch (kind) {
        LessonKind.vocab => Icons.style_outlined,
        LessonKind.concept => Icons.auto_stories_outlined,
        LessonKind.grammar => Icons.menu_book_outlined,
        LessonKind.reading => Icons.menu_book_outlined,
      };

  /// Groups [_lessons] under the Foundations/Year-1/Year-2/Year-3+ block
  /// labels from [kLessonBlocks], by replaying the same running vocab-offset
  /// [lessonsForLanguage] itself advances — a lesson's block is whichever
  /// one contains the learner's cumulative vocab offset at the point this
  /// lesson appears in the sequence, so this always matches the sequence
  /// without needing a rank stored on LessonSpec itself.
  List<(String label, List<(int lessonIndex, LessonSpec spec)> lessons)> _groupedByBlock() {
    final groups = <String, List<(int, LessonSpec)>>{};
    final order = <String>[];
    var runningOffset = 0;
    for (var i = 0; i < _lessons.length; i++) {
      final spec = _lessons[i];
      final label = lessonBlockLabel(widget.language, runningOffset);
      if (!groups.containsKey(label)) {
        groups[label] = [];
        order.add(label);
      }
      groups[label]!.add((i, spec));
      if (spec.kind == LessonKind.vocab) runningOffset += spec.vocabCount!;
    }
    return [for (final label in order) (label, groups[label]!)];
  }

  @override
  Widget build(BuildContext context) {
    final blocks = _loading ? const <(String, List<(int, LessonSpec)>)>[] : _groupedByBlock();

    return Scaffold(
      appBar: AppBar(
        title: Text('${languageLabel(widget.language)} learn'),
        actions: [
          IconButton(
            icon: const Icon(Icons.flag_outlined),
            tooltip: 'Study plan',
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => StudyPlanScreen(language: widget.language, progress: widget.progress),
              ),
            ),
          ),
          IconButton(
            icon: const Icon(Icons.fitness_center),
            tooltip: 'Free practice: parsing drills',
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => ParsingScreen(
                  language: widget.language,
                  parsing: widget.parsing,
                  vocab: widget.vocab,
                  progress: widget.progress,
                ),
              ),
            ),
          ),
          IconButton(
            icon: const Icon(Icons.view_week_outlined),
            tooltip: 'Free practice: word order',
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => SentenceBuilderScreen(language: widget.language, reading: widget.reading),
              ),
            ),
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                for (final (label, lessons) in blocks) ...[
                  Padding(
                    padding: const EdgeInsets.fromLTRB(4, 16, 4, 8),
                    child: Row(
                      children: [
                        Text(label, style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
                        const SizedBox(width: 8),
                        Text(
                          '${lessons.where((l) => l.$1 < _completedCount).length}/${lessons.length}',
                          style: TextStyle(color: Theme.of(context).colorScheme.outline),
                        ),
                      ],
                    ),
                  ),
                  for (final (i, spec) in lessons) _lessonCard(context, i, spec),
                ],
              ],
            ),
    );
  }

  Widget _lessonCard(BuildContext context, int i, LessonSpec spec) {
    final isCompleted = i < _completedCount;
    final isUnlocked = i <= _completedCount;

    return Card(
      color: isCompleted
          ? Theme.of(context).colorScheme.surfaceContainerHighest
          : isUnlocked
              ? Theme.of(context).colorScheme.primaryContainer
              : null,
      child: ListTile(
        leading: Icon(
          isCompleted ? Icons.check_circle : (isUnlocked ? _iconFor(spec.kind) : Icons.lock_outline),
          color: isCompleted ? Colors.green : null,
        ),
        title: Text('${i + 1}. ${spec.title}'),
        enabled: isUnlocked,
        onTap: isUnlocked ? () => _openLesson(spec) : null,
      ),
    );
  }
}
