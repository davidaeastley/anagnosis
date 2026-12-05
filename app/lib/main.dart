import 'package:flutter/material.dart';

import 'data/database_provider.dart';
import 'data/interlinear_repository.dart';
import 'data/progress_repository.dart';
import 'data/sources.dart' show AppSettings, ViewMode;
import 'ui/app_shell.dart';
import 'ui/theme.dart';

void main() {
  runApp(const BiblicalLanguagesApp());
}

class BiblicalLanguagesApp extends StatefulWidget {
  const BiblicalLanguagesApp({super.key});

  @override
  State<BiblicalLanguagesApp> createState() => _BiblicalLanguagesAppState();
}

class _BiblicalLanguagesAppState extends State<BiblicalLanguagesApp> {
  ViewMode _viewMode = ViewMode.dark;
  late final Future<(InterlinearRepository, ProgressRepository, AppSettings)> _future = _load();

  Future<(InterlinearRepository, ProgressRepository, AppSettings)> _load() async {
    final interlinear = await DatabaseProvider.openInterlinear();
    final progress = await DatabaseProvider.openProgress();
    final settings = await progress.loadSettings();
    if (mounted) setState(() => _viewMode = settings.viewMode);
    return (interlinear, progress, settings);
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Biblical Languages',
      debugShowCheckedModeBanner: false,
      theme: themeForViewMode(_viewMode),
      home: FutureBuilder(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Scaffold(body: Center(child: CircularProgressIndicator()));
          }
          if (snapshot.hasError) {
            return Scaffold(body: Center(child: Text('Failed to load data: ${snapshot.error}')));
          }
          final (interlinear, progress, settings) = snapshot.data!;
          return AppShell(
            interlinear: interlinear,
            progress: progress,
            parsing: interlinear,
            reading: interlinear,
            settingsStore: progress,
            textbookStore: progress,
            initialSettings: settings,
            onSettingsChanged: (next) => setState(() => _viewMode = next.viewMode),
          );
        },
      ),
    );
  }
}
