import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show Clipboard, ClipboardData;

import '../data/sources.dart';
import 'theme.dart';

/// Phase 8: the app's first settings screen. Viewing mode, daily goal, and
/// review-heatmap customization are all persisted via [onChanged], which the
/// caller is expected to both save (through its SettingsStore) and apply
/// (e.g. swap the live theme) — this screen only edits the in-memory value.
class SettingsScreen extends StatefulWidget {
  final AppSettings settings;
  final void Function(AppSettings) onChanged;
  final ProgressStore progress;

  const SettingsScreen({super.key, required this.settings, required this.onChanged, required this.progress});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  late AppSettings _settings = widget.settings;

  void _update(AppSettings Function(AppSettings) change) {
    final next = change(_settings);
    setState(() => _settings = next);
    widget.onChanged(next);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(
        children: [
          _SectionHeader('Viewing mode'),
          for (final mode in ViewMode.values)
            RadioListTile<ViewMode>(
              value: mode,
              groupValue: _settings.viewMode,
              onChanged: (v) => _update((s) => s.copyWith(viewMode: v)),
              title: Text(viewModeLabel(mode)),
              subtitle: Text(viewModeDescription(mode)),
            ),
          const Divider(),
          _SectionHeader('Daily goal'),
          ListTile(
            title: Text('${_settings.dailyGoal} activities/day'),
            subtitle: const Text('Vocab reviews + parsing answers, combined.'),
            trailing: SizedBox(
              width: 160,
              child: Slider(
                value: _settings.dailyGoal.toDouble(),
                min: 5,
                max: 100,
                divisions: 19,
                label: '${_settings.dailyGoal}',
                onChanged: (v) => _update((s) => s.copyWith(dailyGoal: v.round())),
              ),
            ),
          ),
          const Divider(),
          _SectionHeader('Review heatmap'),
          ListTile(
            title: Text('${_settings.heatmapWeeks} weeks shown'),
            trailing: SizedBox(
              width: 160,
              child: Slider(
                value: _settings.heatmapWeeks.toDouble(),
                min: 8,
                max: 52,
                divisions: 44,
                label: '${_settings.heatmapWeeks}',
                onChanged: (v) => _update((s) => s.copyWith(heatmapWeeks: v.round())),
              ),
            ),
          ),
          ListTile(
            title: const Text('Color'),
            trailing: DropdownButton<HeatmapColorTheme>(
              value: _settings.heatmapColorTheme,
              items: [
                for (final c in HeatmapColorTheme.values)
                  DropdownMenuItem(value: c, child: Text(c.name)),
              ],
              onChanged: (v) => v == null ? null : _update((s) => s.copyWith(heatmapColorTheme: v)),
            ),
          ),
          SwitchListTile(
            title: const Text('Week starts on Monday'),
            value: _settings.heatmapWeekStartsMonday,
            onChanged: (v) => _update((s) => s.copyWith(heatmapWeekStartsMonday: v)),
          ),
          SwitchListTile(
            title: const Text('Show month labels'),
            value: _settings.heatmapShowMonthLabels,
            onChanged: (v) => _update((s) => s.copyWith(heatmapShowMonthLabels: v)),
          ),
          const Divider(),
          _SectionHeader('Typing Hebrew & Greek'),
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: _KeyboardInstructions(),
          ),
          const Divider(),
          _SectionHeader('Backup'),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: _BackupSection(progress: widget.progress),
          ),
        ],
      ),
    );
  }
}

/// Export/import of everything [ProgressStore] tracks (vocab/concept SRS
/// state, review history, settings, lesson progress), as a pasteable JSON
/// blob — the same "no account, just a code/blob you keep yourself" pattern
/// LatPat's "Exporter ma progression" uses, adapted to a full overwrite-based
/// restore rather than a file pick (this app has no file-picker dependency).
class _BackupSection extends StatefulWidget {
  final ProgressStore progress;
  const _BackupSection({required this.progress});

  @override
  State<_BackupSection> createState() => _BackupSectionState();
}

class _BackupSectionState extends State<_BackupSection> {
  bool _busy = false;

  Future<void> _export() async {
    setState(() => _busy = true);
    try {
      final json = await widget.progress.exportProgressBackup();
      await Clipboard.setData(ClipboardData(text: json));
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Backup copied to clipboard — paste it somewhere safe.')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Export failed: $e')));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _import() async {
    final pasted = await showDialog<String>(
      context: context,
      builder: (context) => _PasteBackupDialog(),
    );
    if (pasted == null || pasted.trim().isEmpty || !mounted) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Replace current progress?'),
        content: const Text(
          'This overwrites every word/concept you\'ve reviewed, your review history, and your '
          'lesson progress with what\'s in the pasted backup. This can\'t be undone.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.of(context).pop(true), child: const Text('Replace')),
        ],
      ),
    );
    if (confirmed != true) return;

    setState(() => _busy = true);
    try {
      await widget.progress.importProgressBackup(pasted);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Backup restored. Restart the app to see it everywhere.')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Import failed: $e')));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Back up your review history, lesson progress, and settings as a block of text you keep '
          'yourself — no account needed. Restoring replaces everything currently on this device.',
          style: TextStyle(color: Colors.grey),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            OutlinedButton.icon(
              onPressed: _busy ? null : _export,
              icon: const Icon(Icons.copy_outlined),
              label: const Text('Export backup'),
            ),
            const SizedBox(width: 12),
            OutlinedButton.icon(
              onPressed: _busy ? null : _import,
              icon: const Icon(Icons.paste_outlined),
              label: const Text('Import backup'),
            ),
          ],
        ),
      ],
    );
  }
}

class _PasteBackupDialog extends StatefulWidget {
  @override
  State<_PasteBackupDialog> createState() => _PasteBackupDialogState();
}

class _PasteBackupDialogState extends State<_PasteBackupDialog> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Paste backup'),
      content: TextField(
        controller: _controller,
        maxLines: 6,
        decoration: const InputDecoration(border: OutlineInputBorder(), hintText: 'Paste the exported text here…'),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Cancel')),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(_controller.text),
          child: const Text('Continue'),
        ),
      ],
    );
  }
}

class _SectionHeader extends StatelessWidget {
  final String title;
  const _SectionHeader(this.title);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
      child: Text(title, style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
    );
  }
}

class _KeyboardInstructions extends StatelessWidget {
  const _KeyboardInstructions();

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: const [
        Text(
          "You don't need a Hebrew or Greek keyboard to use this app — all typing "
          'happens in grading buttons and multiple-choice answers. These steps are '
          'only if you want to type Hebrew or Greek elsewhere on your phone '
          '(notes, search, messages).',
          style: TextStyle(color: Colors.grey),
        ),
        SizedBox(height: 16),
        Text('Hebrew (Gboard):', style: TextStyle(fontWeight: FontWeight.bold)),
        Text('Settings → System → Languages & input → On-screen keyboard → '
            'Gboard → Languages → Add a keyboard → Hebrew.'),
        SizedBox(height: 12),
        Text('Greek (Gboard):', style: TextStyle(fontWeight: FontWeight.bold)),
        Text('Same path, add Greek instead. Switch keyboards from the globe '
            'icon on the on-screen keyboard, or the language switcher in the '
            "status bar once more than one is installed. If your phone doesn't "
            'use Gboard, look for "Languages & input" in your System settings '
            'and add the language there instead — the option exists on every '
            'Android keyboard, just under a different menu.'),
      ],
    );
  }
}
