import 'package:flutter/material.dart';

import '../data/sources.dart';
import '../gamification/levels.dart';
import 'credits_screen.dart';
import 'heatmap.dart';
import 'keyboard_tutorial_dialog.dart';
import 'settings_screen.dart';

/// Pillar overview dashboard — streak, level/XP, daily goal, review history,
/// and each language's progress. Tapping a language card just selects it
/// (via [onSelectLanguage]); Learn/Review/Bank/Read are reached through the
/// app's bottom navigation (see app_shell.dart), not launched from here —
/// Home is a dashboard, not an action launcher.
class HomeScreen extends StatefulWidget {
  final VocabSource interlinear;
  final ProgressStore progress;
  final ParsingSource parsing;
  final ReadingSource reading;
  final String? selectedLanguage;
  final void Function(String language)? onSelectLanguage;
  final AppSettings settings;
  final void Function(AppSettings) onSettingsChanged;

  const HomeScreen({
    super.key,
    required this.interlinear,
    required this.progress,
    required this.parsing,
    required this.reading,
    this.selectedLanguage,
    this.onSelectLanguage,
    this.settings = const AppSettings(),
    required this.onSettingsChanged,
  });

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _LanguageProgress {
  final int introduced;
  final int total;
  final double coveragePct;
  const _LanguageProgress({required this.introduced, required this.total, required this.coveragePct});
}

class _HomeScreenState extends State<HomeScreen> {
  Map<String, int> _counts = {};
  final Map<String, _LanguageProgress> _progressByLanguage = {};
  int _xp = 0;
  int _activitiesToday = 0;

  @override
  void initState() {
    super.initState();
    _refresh();
    if (!widget.settings.hasSeenKeyboardTutorial) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _showKeyboardTutorial());
    }
  }

  Future<void> _showKeyboardTutorial() async {
    if (!mounted) return;
    await showKeyboardTutorialDialog(context);
    widget.onSettingsChanged(widget.settings.copyWith(hasSeenKeyboardTutorial: true));
  }

  Future<void> _refresh() async {
    final counts = await widget.progress.reviewCountsByDay();
    final progressByLanguage = <String, _LanguageProgress>{};
    for (final language in kSupportedLanguages) {
      progressByLanguage[language] = await _loadProgress(language);
    }
    final xp = await widget.progress.totalXp();
    final activitiesToday = await widget.progress.activitiesToday();
    if (mounted) {
      setState(() {
        _counts = counts;
        _progressByLanguage
          ..clear()
          ..addAll(progressByLanguage);
        _xp = xp;
        _activitiesToday = activitiesToday;
      });
    }
  }

  Future<_LanguageProgress> _loadProgress(String language) async {
    final introduced = await widget.progress.wordsIntroducedCount(language);
    final total = await widget.interlinear.totalWordCount(language);
    final coverage = await widget.interlinear.cumulativeCoverage(language, introduced);
    return _LanguageProgress(introduced: introduced, total: total, coveragePct: coverage);
  }

  @override
  Widget build(BuildContext context) {
    final streak = currentStreak(_counts);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Anagnosis'),
        actions: [
          IconButton(
            icon: const Icon(Icons.settings_outlined),
            tooltip: 'Settings',
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => SettingsScreen(
                  settings: widget.settings,
                  onChanged: widget.onSettingsChanged,
                  progress: widget.progress,
                ),
              ),
            ),
          ),
          IconButton(
            icon: const Icon(Icons.info_outline),
            tooltip: 'Credits & licenses',
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const CreditsScreen()),
            ),
          ),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.local_fire_department,
                    color: streak > 0 ? Colors.orange : Colors.grey),
                const SizedBox(width: 8),
                Text('$streak day streak', style: const TextStyle(fontSize: 18)),
              ],
            ),
            const SizedBox(height: 16),
            _GamificationBar(xp: _xp, activitiesToday: _activitiesToday, dailyGoal: widget.settings.dailyGoal),
            const SizedBox(height: 16),
            const Text('Review history', style: TextStyle(color: Colors.grey)),
            const SizedBox(height: 8),
            ReviewHeatmap(
              counts: _counts,
              weeksToShow: widget.settings.heatmapWeeks,
              colorTheme: widget.settings.heatmapColorTheme,
              weekStartsMonday: widget.settings.heatmapWeekStartsMonday,
              showMonthLabels: widget.settings.heatmapShowMonthLabels,
            ),
            const SizedBox(height: 32),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final language in kSupportedLanguages) ...[
                  if (language != kSupportedLanguages.first) const SizedBox(width: 16),
                  Expanded(
                    child: _LanguageCard(
                      label: languageLabel(language),
                      progress: _progressByLanguage[language],
                      selected: widget.selectedLanguage == language,
                      onTap: widget.onSelectLanguage == null ? null : () => widget.onSelectLanguage!(language),
                    ),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Pillar 4: level/XP (a running record of every review + correct parse
/// answer, never a replacement for the SRS core) and today's progress toward
/// the daily goal — the same "did I do my practice today" signal the streak
/// tracks, shown as a number instead of a calendar cell.
class _GamificationBar extends StatelessWidget {
  final int xp;
  final int activitiesToday;
  final int dailyGoal;

  const _GamificationBar({required this.xp, required this.activitiesToday, required this.dailyGoal});

  @override
  Widget build(BuildContext context) {
    final level = levelForXp(xp);
    final progress = levelProgress(xp);
    final goalProgress = (activitiesToday / dailyGoal).clamp(0.0, 1.0);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text('Level $level', style: const TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(width: 8),
            Expanded(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: LinearProgressIndicator(value: progress, minHeight: 6),
              ),
            ),
            const SizedBox(width: 8),
            Text('$xp XP', style: const TextStyle(color: Colors.grey)),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            const Text('Daily goal', style: TextStyle(color: Colors.grey)),
            const SizedBox(width: 8),
            Expanded(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: LinearProgressIndicator(
                  value: goalProgress,
                  minHeight: 6,
                  color: goalProgress >= 1.0 ? Colors.green : null,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Text('$activitiesToday / $dailyGoal', style: const TextStyle(color: Colors.grey)),
          ],
        ),
      ],
    );
  }
}

class _LanguageCard extends StatelessWidget {
  final String label;
  final _LanguageProgress? progress;
  final bool selected;
  final VoidCallback? onTap;

  const _LanguageCard({
    required this.label,
    required this.progress,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final p = progress;
    return Card(
      color: selected ? Theme.of(context).colorScheme.primaryContainer : null,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 8),
          child: Column(
            children: [
              Text(label, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
              const SizedBox(height: 6),
              if (p != null)
                Text(
                  '${p.introduced} / ${p.total} words\n'
                  '${p.coveragePct.toStringAsFixed(1)}% of the text',
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 12, color: Colors.grey),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
