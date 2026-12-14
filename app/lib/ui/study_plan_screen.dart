import 'package:flutter/material.dart';

import '../data/grammar_concepts.dart';
import '../data/sources.dart';
import '../data/study_plan.dart';

/// Phase 12: lets the learner set one of two kinds of plan for [language]
/// and see how they're tracking against it — see study_plan.dart for why
/// there are two tracks instead of one.
class StudyPlanScreen extends StatefulWidget {
  final String language;
  final ProgressStore progress;

  const StudyPlanScreen({super.key, required this.language, required this.progress});

  @override
  State<StudyPlanScreen> createState() => _StudyPlanScreenState();
}

class _StudyPlanScreenState extends State<StudyPlanScreen> {
  bool _loading = true;
  StudyPlanMode _mode = StudyPlanMode.volume;
  String? _targetBlockLabel;
  DateTime? _targetDate;
  int _lessonsPerWeek = 5;

  StudyPlan? _savedPlan;
  StudyPlanProgress? _computedProgress;

  List<String> get _blockLabels => (kLessonBlocks[widget.language] ?? const []).map((b) => b.$2).toList();

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final plan = await widget.progress.loadStudyPlan(widget.language);
    if (plan != null) {
      _mode = plan.mode;
      _targetBlockLabel = plan.targetBlockLabel;
      _targetDate = plan.targetDate;
      _lessonsPerWeek = plan.lessonsPerWeek ?? 5;
    } else {
      _targetBlockLabel = _blockLabels.isNotEmpty ? _blockLabels.last : null;
    }
    _savedPlan = plan;
    await _recompute();
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _recompute() async {
    final plan = _savedPlan;
    if (plan == null) {
      _computedProgress = null;
      return;
    }
    final completed = await widget.progress.lessonsCompletedCount(widget.language);
    final now = DateTime.now();
    switch (plan.mode) {
      case StudyPlanMode.targetDate:
        final targetIndex = lessonIndexWhereBlockBegins(widget.language, plan.targetBlockLabel!);
        final recent = await widget.progress.lessonCompletionsSince(widget.language, now.subtract(const Duration(days: 14)));
        _computedProgress = computeStudyPlanProgress(
          plan: plan,
          lessonsCompleted: completed,
          targetLessonIndex: targetIndex,
          recentCompletions: recent,
          now: now,
        );
      case StudyPlanMode.volume:
        final startOfWeek = DateTime(now.year, now.month, now.day).subtract(Duration(days: now.weekday - 1));
        final thisWeek = await widget.progress.lessonCompletionsSince(widget.language, startOfWeek);
        _computedProgress = computeStudyPlanProgress(
          plan: plan,
          lessonsCompleted: completed,
          completionsThisWeek: thisWeek.length,
          now: now,
        );
    }
  }

  Future<void> _save() async {
    final plan = switch (_mode) {
      StudyPlanMode.targetDate => _targetBlockLabel == null || _targetDate == null
          ? null
          : StudyPlan.targetDate(targetBlockLabel: _targetBlockLabel!, targetDate: _targetDate!),
      StudyPlanMode.volume => StudyPlan.volume(lessonsPerWeek: _lessonsPerWeek),
    };
    if (plan == null) return;
    await widget.progress.saveStudyPlan(widget.language, plan);
    _savedPlan = plan;
    await _recompute();
    if (mounted) setState(() {});
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _targetDate ?? DateTime.now().add(const Duration(days: 90)),
      firstDate: DateTime.now(),
      lastDate: DateTime.now().add(const Duration(days: 365 * 5)),
    );
    if (picked != null) setState(() => _targetDate = picked);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text('${languageLabel(widget.language)} study plan')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Preparing for something with a deadline, or just want to keep up a steady habit? '
                    'Pick whichever fits.',
                    style: TextStyle(color: Theme.of(context).colorScheme.outline),
                  ),
                  const SizedBox(height: 16),
                  SegmentedButton<StudyPlanMode>(
                    segments: const [
                      ButtonSegment(value: StudyPlanMode.volume, label: Text('Weekly habit'), icon: Icon(Icons.repeat)),
                      ButtonSegment(value: StudyPlanMode.targetDate, label: Text('Target date'), icon: Icon(Icons.flag_outlined)),
                    ],
                    selected: {_mode},
                    onSelectionChanged: (s) => setState(() => _mode = s.first),
                  ),
                  const SizedBox(height: 24),
                  if (_mode == StudyPlanMode.volume) _volumeForm(context) else _targetDateForm(context),
                  const SizedBox(height: 16),
                  FilledButton(onPressed: _save, child: const Text('Save plan')),
                  if (_computedProgress != null) ...[
                    const SizedBox(height: 32),
                    _progressCard(context, _computedProgress!),
                  ],
                ],
              ),
            ),
    );
  }

  Widget _volumeForm(BuildContext context) {
    return Row(
      children: [
        const Text('Lessons per week:'),
        Expanded(
          child: Slider(
            value: _lessonsPerWeek.toDouble(),
            min: 1,
            max: 30,
            divisions: 29,
            label: '$_lessonsPerWeek',
            onChanged: (v) => setState(() => _lessonsPerWeek = v.round()),
          ),
        ),
        Text('$_lessonsPerWeek', style: Theme.of(context).textTheme.titleMedium),
      ],
    );
  }

  Widget _targetDateForm(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Reach:', style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 8),
        DropdownButton<String>(
          value: _targetBlockLabel,
          isExpanded: true,
          items: [for (final label in _blockLabels) DropdownMenuItem(value: label, child: Text(label))],
          onChanged: (v) => setState(() => _targetBlockLabel = v),
        ),
        const SizedBox(height: 16),
        Text('By:', style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 8),
        OutlinedButton.icon(
          onPressed: _pickDate,
          icon: const Icon(Icons.calendar_today_outlined),
          label: Text(_targetDate == null ? 'Pick a date' : '${_targetDate!.year}-${_targetDate!.month.toString().padLeft(2, '0')}-${_targetDate!.day.toString().padLeft(2, '0')}'),
        ),
      ],
    );
  }

  Widget _progressCard(BuildContext context, StudyPlanProgress p) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: switch (p.mode) {
            StudyPlanMode.targetDate => [
                Text('${p.lessonsRemaining} lessons to go, ${p.daysRemaining} days left'),
                const SizedBox(height: 8),
                Text('Need about ${p.requiredLessonsPerWeek!.isFinite ? p.requiredLessonsPerWeek!.toStringAsFixed(1) : '∞'}/week — '
                    'you\'re averaging ${p.actualLessonsPerWeek!.toStringAsFixed(1)}/week recently'),
                const SizedBox(height: 8),
                Row(children: [
                  Icon(p.onTrack! ? Icons.check_circle : Icons.warning_amber, color: p.onTrack! ? Colors.green : Colors.orange),
                  const SizedBox(width: 8),
                  Text(p.onTrack! ? 'On track' : 'Behind pace'),
                ]),
              ],
            StudyPlanMode.volume => [
                Text('${p.completionsThisWeek}/${p.weeklyTarget} lessons this week'),
                const SizedBox(height: 8),
                LinearProgressIndicator(
                  value: p.weeklyTarget! > 0 ? (p.completionsThisWeek! / p.weeklyTarget!).clamp(0, 1).toDouble() : 0,
                ),
                const SizedBox(height: 8),
                Row(children: [
                  Icon(p.metThisWeek! ? Icons.check_circle : Icons.schedule, color: p.metThisWeek! ? Colors.green : null),
                  const SizedBox(width: 8),
                  Text(p.metThisWeek! ? 'Goal met for this week' : 'Keep going this week'),
                ]),
              ],
          },
        ),
      ),
    );
  }
}
