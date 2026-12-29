import 'package:flutter/material.dart';

/// One data source this app's content is built from, and what its license
/// requires by way of credit. Shown so the app satisfies the attribution
/// terms of the licenses it depends on (see each entry's `license`) — most
/// directly, Lewis & Short's CC BY-SA 4.0 requirement to credit the Perseus
/// Digital Library with a link, which build_gloss.py's docstring flagged as
/// still outstanding until this screen existed.
class _Credit {
  final String title;
  final String body;
  final String license;
  const _Credit({required this.title, required this.body, required this.license});
}

const List<_Credit> _credits = [
  _Credit(
    title: 'Hebrew dictionary — Brown-Driver-Briggs',
    body: 'F. Brown, S. R. Driver and C. A. Briggs, 1906, in the Open Scriptures Hebrew '
        'Lexicon transcription (Open Scriptures Hebrew Bible Project).\n'
        'Source: https://github.com/openscriptures/HebrewLexicon',
    license: 'CC BY 4.0 — https://creativecommons.org/licenses/by/4.0/',
  ),
  _Credit(
    title: 'Greek dictionary — Thayer',
    body: 'Joseph H. Thayer, A Greek-English Lexicon of the New Testament (1889), from '
        'the "Thayer\'s Unabridged" electronic text based on Rob Sauers\'s theWord module. '
        'Hebrew words quoted inside entries were garbled in that conversion and have '
        'been restored automatically, so an occasional one may still be wrong.',
    license: 'The lexicon is in the public domain.',
  ),
  _Credit(
    title: 'Septuagint',
    body: 'Rahlfs\' Septuaginta (1935), with dictionary forms and parsing from '
        'OpenScriptorium lxx-morph. Verses follow the King James numbering.\n'
        'Source: https://github.com/OpenScriptorium/lxx-morph',
    license: 'Text: public domain. Tagging: CC BY 4.0 — https://creativecommons.org/licenses/by/4.0/',
  ),
  _Credit(
    title: 'Hebrew & Greek meanings — Strong\'s dictionaries',
    body: 'James Strong\'s Hebrew and Greek dictionaries, JSON edition by Open Scriptures.\n'
        'Source: https://github.com/openscriptures/strongs',
    license: 'Text: public domain. Edition: CC BY-SA.',
  ),
  _Credit(
    title: 'Hebrew morphology — Open Scriptures Hebrew Bible',
    body: 'Word-by-word tagging of the Westminster Leningrad Codex.\n'
        'Source: https://github.com/openscriptures/morphhb',
    license: 'CC BY 4.0 — https://creativecommons.org/licenses/by/4.0/',
  ),
  _Credit(
    title: 'Greek New Testament — SBLGNT and MorphGNT',
    body: 'The SBL Greek New Testament, edited by Michael W. Holmes (Society of '
        'Biblical Literature and Logos Bible Software), with morphological '
        'tagging from MorphGNT, edited by James K. Tauber.\n'
        'Source: https://github.com/morphgnt/sblgnt',
    license: 'Text: CC BY 4.0. Tagging: CC BY-SA 3.0 — '
        'https://creativecommons.org/licenses/by-sa/3.0/',
  ),
  _Credit(
    title: 'Hebrew & Greek interlinear text',
    body: 'Strong\'s-tagged Old Testament (Hebrew) and New Testament (Greek) '
        'text, morphology, and lexical data, built on the Aletheia project\'s '
        'existing interlinear corpus.',
    license: 'Public domain source texts; Strong\'s numbering is traditional/public domain.',
  ),
  _Credit(
    title: 'Latin New Testament — PROIEL Treebank',
    body: 'Hand-tagged Vulgate New Testament morphology and dependency data, '
        'from the Syntacticus / PROIEL Treebank project.\n'
        'Source: https://github.com/syntacticus/syntacticus-treebank-data',
    license: 'CC BY-NC-SA 4.0 — https://creativecommons.org/licenses/by-nc-sa/4.0/',
  ),
  _Credit(
    title: 'Latin Old Testament tagging — LatinCy',
    body: 'Burns, Patrick J. LatinCy: Synthetic Trained Pipelines for Latin '
        'NLP. Latin Old Testament morphology was self-tagged by running the '
        'public-domain Vulgate text through LatinCy\'s la_core_web_lg model.\n'
        'Source: https://huggingface.co/latincy',
    license: 'MIT License.',
  ),
  _Credit(
    title: 'Latin English glosses — Lewis & Short, via Perseus',
    body: 'Lewis, Charlton T. and Charles Short. A Latin Dictionary. Perseus '
        'Digital Library, Tufts University. http://www.perseus.tufts.edu/. '
        'English definitions for Latin vocabulary are drawn from this '
        'dictionary\'s digitized text.\n'
        'Source: https://github.com/PerseusDL/lexica '
        '(CTS_XML_TEI/perseus/pdllex/lat/ls)',
    license: 'CC BY-SA 4.0 — https://creativecommons.org/licenses/by-sa/4.0/. '
        'Reuse must credit the Perseus Digital Library, as this entry does; '
        'corrections should be offered back to the Perseus Digital Library.',
  ),
  _Credit(
    title: 'Latin Old Testament source text',
    body: 'Clementine Vulgate (1598), public-domain text, sourced via eBible.org.',
    license: 'Public domain.',
  ),
];

class CreditsScreen extends StatelessWidget {
  const CreditsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Credits & licenses')),
      body: ListView.separated(
        padding: const EdgeInsets.all(20),
        itemCount: _credits.length,
        separatorBuilder: (_, __) => const Divider(height: 32),
        itemBuilder: (context, i) {
          final c = _credits[i];
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(c.title, style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  )),
              const SizedBox(height: 8),
              Text(c.body, style: const TextStyle(fontSize: 14)),
              const SizedBox(height: 8),
              Text(c.license, style: TextStyle(fontSize: 13, color: Colors.grey.shade700)),
            ],
          );
        },
      ),
    );
  }
}
