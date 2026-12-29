import 'dart:io' show Platform;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';

/// One-time "how do I type Hebrew/Greek" tutorial, shown on first launch
/// (see home_screen.dart). Typing drills rely entirely on the device's own
/// keyboard rather than a bundled on-screen one — a real keyboard supports
/// swipe/autocorrect/word suggestions the way a learner already expects, and
/// avoids re-implementing IME behavior this app has no business owning. iOS
/// and Android differ in what's needed to get there, so the copy branches by
/// platform; [kIsWeb] guards the [Platform] check, which doesn't exist on web.
Future<void> showKeyboardTutorialDialog(BuildContext context) {
  final isIOS = !kIsWeb && Platform.isIOS;
  return showDialog<void>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('Typing Hebrew & Greek'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Typing exercises use your phone\'s own keyboard, so you\'ll want '
              'a Hebrew and/or Greek keyboard installed before you reach one.',
            ),
            const SizedBox(height: 16),
            Text(
              isIOS ? 'On iPhone/iPad (built in, no app needed):' : 'On Android, using Gboard:',
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            if (isIOS) ...[
              const _Step(n: 1, text: 'Open Settings → General → Keyboard → Keyboards.'),
              const _Step(n: 2, text: 'Tap "Add New Keyboard…" and choose Hebrew or Greek.'),
              const _Step(n: 3, text: 'While typing, tap the globe (🌐) key to switch keyboards.'),
            ] else ...[
              const _Step(n: 1, text: 'Install Gboard from the Play Store, if you don\'t have it.'),
              const _Step(n: 2, text: 'Open Gboard\'s settings → Languages → Add keyboard → Hebrew or Greek.'),
              const _Step(n: 3, text: 'While typing, tap the globe (🌐) key to switch keyboards.'),
            ],
            const SizedBox(height: 16),
            const Text(
              'You can revisit these steps any time from Settings.',
              style: TextStyle(color: Colors.grey),
            ),
          ],
        ),
      ),
      actions: [
        FilledButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Got it')),
      ],
    ),
  );
}

class _Step extends StatelessWidget {
  final int n;
  final String text;
  const _Step({required this.n, required this.text});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('$n. ', style: const TextStyle(fontWeight: FontWeight.bold)),
          Expanded(child: Text(text)),
        ],
      ),
    );
  }
}
