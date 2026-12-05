"""
Latin Phase 5 data pipeline, part 1 of 2: ingests PROIEL's tagged Vulgate New
Testament (CC BY-NC-SA 4.0 -- acceptable since this app is never monetized)
into the same verse/words/word_frequency shape the Hebrew/Greek pipeline
produces (see ../build_data.py), so the rest of the app's data layer can
treat Latin like a third language rather than a special case.

Source: https://github.com/syntacticus/syntacticus-treebank-data (proiel/latin-nt.xml)

Known limitation (confirmed against real file, not assumed): PROIEL's Vulgate
NT tagging is uneven. Overall verse coverage is ~88%, but ten books are under
50% tagged (Hebrews, James, 1-2 Peter, 1-3 John, Jude, 1-2 Timothy, Colossians
are the worst). Part 2 (build_latincy.py, not yet written) needs to self-tag
those gaps plus the whole Old Testament with LatinCy, using the same output
shape, so the two sources merge into one coherent Latin corpus.

Also NOT yet solved: PROIEL gives Latin lemmas but no English glosses or
transliterations (unlike Strong's for Hebrew/Greek) -- word_frequency rows
built here have lemma/raw_count/rank/cumulative_pct but gloss is left NULL.
Needs a Latin-English dictionary source (e.g. Lewis & Short via Perseus,
public domain) before Pillar 1 (vocab review) is usable for Latin.

Usage:
    python build_proiel.py <path-to-latin-nt.xml> <output-sqlite-path>
"""

import sqlite3
import sys
import json
import xml.etree.ElementTree as ET
from collections import defaultdict

# PROIEL citation-part book abbreviation -> (full English name, canonical NT book order).
# Order matches standard NT book order so `ord` sorts correctly across books.
BOOK_INFO = {
    'MATT': ('Matthew', 1), 'MARK': ('Mark', 2), 'LUKE': ('Luke', 3), 'JOHN': ('John', 4),
    'ACTS': ('Acts', 5), 'ROM': ('Romans', 6), '1COR': ('1 Corinthians', 7),
    '2COR': ('2 Corinthians', 8), 'GAL': ('Galatians', 9), 'EPH': ('Ephesians', 10),
    'PHIL': ('Philippians', 11), 'COL': ('Colossians', 12), '1THESS': ('1 Thessalonians', 13),
    '2THESS': ('2 Thessalonians', 14), '1TIM': ('1 Timothy', 15), '2TIM': ('2 Timothy', 16),
    'TIT': ('Titus', 17), 'PHILEM': ('Philemon', 18), 'HEB': ('Hebrews', 19), 'JAS': ('James', 20),
    '1PET': ('1 Peter', 21), '2PET': ('2 Peter', 22), '1JOHN': ('1 John', 23),
    '2JOHN': ('2 John', 24), '3JOHN': ('3 John', 25), 'JUDE': ('Jude', 26), 'REV': ('Revelation', 27),
}


def parse_proiel(xml_path):
    """Returns a list of (book_abbr, chapter:int, verse:int, [(form, lemma, pos, morph), ...])."""
    tree = ET.parse(xml_path)
    root = tree.getroot()

    # citation-part looks like "MATT 1.1" -- group real (non-elided) tokens by it,
    # preserving first-seen order within each verse.
    verse_order = []
    verse_tokens = defaultdict(list)
    seen_verses = set()

    for token in root.findall('.//token'):
        form = token.get('form')
        if not form:
            continue  # elided/implied token (e.g. a reconstructed verb) -- not real text
        cp = token.get('citation-part')
        if not cp or ' ' not in cp:
            continue
        book, ref = cp.split(' ', 1)
        if book not in BOOK_INFO:
            continue
        if cp not in seen_verses:
            seen_verses.add(cp)
            verse_order.append(cp)
        verse_tokens[cp].append((
            form,
            token.get('lemma') or form,
            token.get('part-of-speech') or '',
            token.get('morphology') or '',
        ))

    verses = []
    for cp in verse_order:
        book, ref = cp.split(' ', 1)
        chapter_str, verse_str = ref.split('.', 1)
        verses.append((book, int(chapter_str), int(verse_str), verse_tokens[cp]))
    return verses


def build(xml_path, out_path):
    verses = parse_proiel(xml_path)
    print(f'Parsed {len(verses)} verses, '
          f'{sum(len(v[3]) for v in verses)} real word tokens')

    # Sort into canonical NT reading order (book order, then chapter, then verse).
    verses.sort(key=lambda v: (BOOK_INFO[v[0]][1], v[1], v[2]))

    db = sqlite3.connect(out_path)
    db.execute('''
        CREATE TABLE verse (
            id INTEGER PRIMARY KEY,
            text_id TEXT NOT NULL,
            work TEXT NOT NULL,
            book TEXT NOT NULL,
            chapter TEXT NOT NULL,
            verse TEXT NOT NULL,
            ord INTEGER NOT NULL,
            ref TEXT NOT NULL,
            body TEXT NOT NULL
        )
    ''')
    db.execute('CREATE TABLE words (verse_id INTEGER NOT NULL, json TEXT NOT NULL)')

    lemma_ids = {}  # (lemma, pos) -> synthetic id, scoped to this language only
    freq = defaultdict(int)  # (lemma, pos) -> occurrence count
    lemma_display = {}  # (lemma, pos) -> lemma string to show (first-seen casing)

    for i, (book, chapter, verse_num, tokens) in enumerate(verses, start=1):
        book_name, _ = BOOK_INFO[book]
        ref = f'{book_name} {chapter}:{verse_num}'
        body = ' '.join(t[0] for t in tokens)
        db.execute(
            'INSERT INTO verse (id, text_id, work, book, chapter, verse, ord, ref, body) '
            'VALUES (?, "latin_nt_proiel", "bible", ?, ?, ?, ?, ?, ?)',
            (i, book.lower(), str(chapter), str(verse_num), i, ref, body),
        )

        word_array = []
        for form, lemma, pos, morph in tokens:
            # Lemma text alone (not lemma+pos): see build_latin.py for why --
            # the same reasoning applies even within PROIEL alone, since a
            # lemma occasionally gets tagged with more than one POS.
            key = lemma.lower()
            if key not in lemma_ids:
                lemma_ids[key] = len(lemma_ids) + 1
                lemma_display[key] = lemma
            freq[key] += 1
            word_array.append([form, str(lemma_ids[key]), f'{pos}|{morph}'])
        db.execute('INSERT INTO words (verse_id, json) VALUES (?, ?)', (i, json.dumps(word_array, ensure_ascii=False)))

    db.execute('''
        CREATE TABLE word_frequency (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            language TEXT NOT NULL,
            strong INTEGER NOT NULL,
            lemma TEXT,
            transliteration TEXT,
            gloss TEXT,
            raw_count INTEGER NOT NULL,
            rank INTEGER NOT NULL,
            cumulative_pct REAL NOT NULL
        )
    ''')
    total = sum(freq.values())
    running = 0
    for rank, (key, count) in enumerate(sorted(freq.items(), key=lambda kv: -kv[1]), start=1):
        running += count
        db.execute(
            'INSERT INTO word_frequency (language, strong, lemma, transliteration, gloss, raw_count, rank, cumulative_pct) '
            'VALUES ("latin", ?, ?, NULL, NULL, ?, ?, ?)',
            (lemma_ids[key], lemma_display[key], count, rank, 100.0 * running / total),
        )

    db.commit()
    print(f'{len(lemma_ids)} distinct (lemma, POS) pairs, {total} total occurrences')
    print('Top 10 by frequency:')
    for row in db.execute('SELECT rank, lemma, raw_count, ROUND(cumulative_pct,1) FROM word_frequency ORDER BY rank LIMIT 10'):
        print(' ', row)
    db.close()


if __name__ == '__main__':
    if len(sys.argv) != 3:
        print('Usage: python build_proiel.py <path-to-latin-nt.xml> <output-sqlite-path>')
        sys.exit(1)
    build(sys.argv[1], sys.argv[2])
