import 'package:flutter/material.dart';

import '../data/sources.dart';
import 'bank_screen.dart';
import 'home_screen.dart';
import 'learn_screen.dart';
import 'reading_screen.dart';
import 'review_screen.dart';
import 'textbook_library_screen.dart';

/// Top-level navigation shell — a Biblingo-style bottom nav (Home / Learn /
/// Review / Bank / Read) plus a language selector that applies to every tab
/// except Home (which shows all languages' progress at once). Each tab's
/// screen keeps its own Scaffold/AppBar; this shell has none of its own, so
/// nesting them doesn't double up app bars.
class AppShell extends StatefulWidget {
  final VocabSource interlinear;
  final ProgressStore progress;
  final ParsingSource parsing;
  final ReadingSource reading;
  final SettingsStore settingsStore;
  final TextbookStore textbookStore;
  final AppSettings initialSettings;

  /// Bubbles a changed [AppSettings] up to the app root, which applies the
  /// viewing mode to the live [MaterialApp] theme — a shell-level [setState]
  /// alone can't do that, since the theme is built above this widget.
  final void Function(AppSettings) onSettingsChanged;

  const AppShell({
    super.key,
    required this.interlinear,
    required this.progress,
    required this.parsing,
    required this.reading,
    required this.settingsStore,
    required this.textbookStore,
    this.initialSettings = const AppSettings(),
    required this.onSettingsChanged,
  });

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  int _tabIndex = 0;
  String _language = kSupportedLanguages.first;
  late AppSettings _settings = widget.initialSettings;

  // Bumped each time a tab is (re)selected, and folded into that tab's
  // widget key — IndexedStack keeps every tab's State alive permanently, so
  // without this, Home's dashboard stats and Bank's word lists would only
  // ever reflect data as of app launch, never refreshing after a review
  // session the way they used to when Home pushed those screens directly.
  int _homeTick = 0;
  int _bankTick = 0;
  int _readTick = 0;
  int _libraryTick = 0;

  void _selectLanguage(String language) {
    setState(() => _language = language);
  }

  Future<void> _updateSettings(AppSettings next) async {
    await widget.settingsStore.saveSettings(next);
    setState(() => _settings = next);
    widget.onSettingsChanged(next);
  }

  void _goToTab(int index) {
    setState(() {
      _tabIndex = index;
      switch (index) {
        case 0:
          _homeTick++;
        case 3:
          _bankTick++;
        case 4:
          _readTick++;
        case 5:
          _libraryTick++;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final tabs = [
      HomeScreen(
        key: ValueKey('home-$_homeTick'),
        interlinear: widget.interlinear,
        progress: widget.progress,
        parsing: widget.parsing,
        reading: widget.reading,
        selectedLanguage: _language,
        onSelectLanguage: _selectLanguage,
        settings: _settings,
        onSettingsChanged: _updateSettings,
      ),
      LearnScreen(
        key: ValueKey('learn-$_language'),
        language: _language,
        vocab: widget.interlinear,
        parsing: widget.parsing,
        reading: widget.reading,
        progress: widget.progress,
      ),
      ReviewScreen(
        key: ValueKey('review-$_language'),
        language: _language,
        interlinear: widget.interlinear,
        parsing: widget.parsing,
        progress: widget.progress,
      ),
      BankScreen(
        key: ValueKey('bank-$_language-$_bankTick'),
        language: _language,
        interlinear: widget.interlinear,
        progress: widget.progress,
      ),
      ReadingScreen(
        key: ValueKey('read-$_language-$_readTick'),
        language: _language,
        reading: widget.reading,
        vocab: widget.interlinear,
        progress: widget.progress,
      ),
      TextbookLibraryScreen(
        key: ValueKey('library-$_libraryTick'),
        store: widget.textbookStore,
      ),
    ];

    return Scaffold(
      body: IndexedStack(index: _tabIndex, children: tabs),
      bottomNavigationBar: SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (_tabIndex != 0 && _tabIndex != 5)
              _LanguageSelectorBar(selected: _language, onSelect: _selectLanguage),
            NavigationBar(
              selectedIndex: _tabIndex,
              onDestinationSelected: (index) => _goToTab(index),
              destinations: const [
                NavigationDestination(icon: Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home), label: 'Home'),
                NavigationDestination(icon: Icon(Icons.school_outlined), selectedIcon: Icon(Icons.school), label: 'Learn'),
                NavigationDestination(icon: Icon(Icons.style_outlined), selectedIcon: Icon(Icons.style), label: 'Review'),
                NavigationDestination(icon: Icon(Icons.collections_bookmark_outlined), selectedIcon: Icon(Icons.collections_bookmark), label: 'Bank'),
                NavigationDestination(icon: Icon(Icons.menu_book_outlined), selectedIcon: Icon(Icons.menu_book), label: 'Read'),
                NavigationDestination(icon: Icon(Icons.local_library_outlined), selectedIcon: Icon(Icons.local_library), label: 'Library'),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _LanguageSelectorBar extends StatelessWidget {
  final String selected;
  final void Function(String language) onSelect;

  const _LanguageSelectorBar({required this.selected, required this.onSelect});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Wrap(
        alignment: WrapAlignment.center,
        spacing: 8,
        children: [
          for (final language in kSupportedLanguages)
            ChoiceChip(
              label: Text(languageLabel(language)),
              selected: selected == language,
              onSelected: (_) => onSelect(language),
            ),
        ],
      ),
    );
  }
}
