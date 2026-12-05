// Demo entrypoint for verifying the UI on Flutter web, where sqflite can't
// run. Uses the in-memory DemoVocabSource/DemoProgressStore (demo_sources.dart)
// instead of the real database-backed repositories main.dart uses. Run with:
//   flutter run -d chrome -t lib/demo_main.dart
// or
//   flutter build web -t lib/demo_main.dart
import 'package:flutter/material.dart';

import 'data/demo_sources.dart';
import 'data/sources.dart' show ViewMode;
import 'srs/fsrs.dart';
import 'ui/app_shell.dart';
import 'ui/theme.dart';

void main() {
  runApp(const DemoApp());
}

class DemoApp extends StatefulWidget {
  const DemoApp({super.key});

  @override
  State<DemoApp> createState() => _DemoAppState();
}

class _DemoAppState extends State<DemoApp> {
  ViewMode _viewMode = ViewMode.dark;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Biblical Languages (demo)',
      debugShowCheckedModeBanner: false,
      theme: themeForViewMode(_viewMode),
      home: _DemoRoot(onViewModeChanged: (mode) => setState(() => _viewMode = mode)),
    );
  }
}

class _DemoRoot extends StatefulWidget {
  final void Function(ViewMode) onViewModeChanged;

  const _DemoRoot({required this.onViewModeChanged});

  @override
  State<_DemoRoot> createState() => _DemoRootState();
}

class _DemoRootState extends State<_DemoRoot> {
  final interlinear = DemoVocabSource();
  final progress = DemoProgressStore();
  final settingsStore = DemoSettingsStore();
  final textbookStore = DemoTextbookStore();
  bool _seeded = false;

  @override
  void initState() {
    super.initState();
    _seedHistory();
  }

  Future<void> _seedHistory() async {
    // Fake a 6-day review streak with a gap, purely so the heatmap has
    // something to show on first load of the demo.
    final today = DateTime.now();
    final pattern = [6, 5, 4, 2, 1, 0]; // days ago; skips day 3 to show a gap
    for (final daysAgo in pattern) {
      final day = today.subtract(Duration(days: daysAgo));
      await progress.gradeWord('greek', 3588, Rating.good, now: day);
      await progress.gradeWord('hebrew', 853, Rating.good, now: day.add(const Duration(minutes: 5)));
    }
    if (mounted) setState(() => _seeded = true);
  }

  @override
  Widget build(BuildContext context) {
    if (!_seeded) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    return AppShell(
      interlinear: interlinear,
      progress: progress,
      parsing: interlinear,
      reading: interlinear,
      settingsStore: settingsStore,
      textbookStore: textbookStore,
      onSettingsChanged: (next) => widget.onViewModeChanged(next.viewMode),
    );
  }
}
