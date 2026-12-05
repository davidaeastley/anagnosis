"""
Latin Phase 5 data pipeline, final step: merges PROIEL's hand-tagged Vulgate
NT (build_proiel.py's parser, reused here) with LatinCy's self-tagged Vulgate
Old Testament into one unified `latin` language dataset, in the same
verse/words/word_frequency shape the Hebrew/Greek pipeline produces.

Why both sources: PROIEL has no Old Testament at all, and its NT coverage,
while generally excellent (~88% of verses), is very uneven -- Hebrews,
James, 1-2 Peter, 1-3 John, Jude, 1-2 Timothy and Colossians are almost
entirely untagged (see build_proiel.py's module docstring for the measured
per-book numbers). LatinCy (MIT-licensed, self-run, no license entanglement)
fills every verse PROIEL doesn't have tagged, for both testaments.

Two tagging schemes end up side by side in the `morph` field:
  - PROIEL tokens: "<2-char POS>|<10-char single-letter morphology code>"
    e.g. "Nb|-s---mn--i"
  - LatinCy tokens: "<UPOS>|<UD feature string>"
    e.g. "NOUN|Case=Nom|Gender=Masc|Number=Sing"
A Latin morph parser (not yet written) needs to handle both; they're
distinguishable by the POS token on the left of the first '|'.

Usage:
    python build_latin.py <path-to-latin-nt.xml> <path-to-latVUC_usfx.xml> <output-sqlite-path>

Requires the project venv (`.venv`) with la_core_web_lg installed, since it
imports LatinCy to tag the Old Testament live.
"""

import json
import sqlite3
import sys
import time
import xml.etree.ElementTree as ET
from collections import defaultdict

from build_proiel import BOOK_INFO as NT_BOOK_INFO
from build_proiel import parse_proiel

# Old Testament (+ Deuterocanon, since the Vulgate includes it) in canonical
# reading order. USFX book ids -> (full English name, order). NT continues
# the numbering from build_proiel.BOOK_INFO, offset so OT always sorts first.
OT_BOOK_INFO = {
    'GEN': ('Genesis', 1), 'EXO': ('Exodus', 2), 'LEV': ('Leviticus', 3),
    'NUM': ('Numbers', 4), 'DEU': ('Deuteronomy', 5), 'JOS': ('Joshua', 6),
    'JDG': ('Judges', 7), 'RUT': ('Ruth', 8), '1SA': ('1 Samuel', 9),
    '2SA': ('2 Samuel', 10), '1KI': ('1 Kings', 11), '2KI': ('2 Kings', 12),
    '1CH': ('1 Chronicles', 13), '2CH': ('2 Chronicles', 14), 'EZR': ('Ezra', 15),
    'NEH': ('Nehemiah', 16), 'EST': ('Esther', 17), 'JOB': ('Job', 18),
    'PSA': ('Psalms', 19), 'PRO': ('Proverbs', 20), 'ECC': ('Ecclesiastes', 21),
    'SNG': ('Song of Solomon', 22), 'ISA': ('Isaiah', 23), 'JER': ('Jeremiah', 24),
    'LAM': ('Lamentations', 25), 'EZK': ('Ezekiel', 26), 'DAN': ('Daniel', 27),
    'HOS': ('Hosea', 28), 'JOL': ('Joel', 29), 'AMO': ('Amos', 30), 'OBA': ('Obadiah', 31),
    'JON': ('Jonah', 32), 'MIC': ('Micah', 33), 'NAM': ('Nahum', 34), 'HAB': ('Habakkuk', 35),
    'ZEP': ('Zephaniah', 36), 'HAG': ('Haggai', 37), 'ZEC': ('Zechariah', 38), 'MAL': ('Malachi', 39),
    # Deuterocanon
    'TOB': ('Tobit', 40), 'JDT': ('Judith', 41), 'WIS': ('Wisdom', 42), 'SIR': ('Sirach', 43),
    'BAR': ('Baruch', 44), '1MA': ('1 Maccabees', 45), '2MA': ('2 Maccabees', 46),
}
OT_BOOK_COUNT = len(OT_BOOK_INFO)  # NT ord offset


def extract_usfx_verses(usfx_path, wanted_book_ids):
    """Returns {bcv: verse_text} for books in wanted_book_ids, footnotes stripped."""
    tree = ET.parse(usfx_path)
    root = tree.getroot()

    out = {}
    current_bcv = None
    buffer = []

    def flush():
        if current_bcv is not None:
            out[current_bcv] = ''.join(buffer).strip()

    def walk(elem, in_footnote, in_wanted_book):
        nonlocal current_bcv, buffer
        tag = elem.tag
        if tag == 'book':
            in_wanted_book = elem.get('id') in wanted_book_ids
        elif tag == 'v' and in_wanted_book:
            flush()
            current_bcv = elem.get('bcv')
            buffer = []
        elif tag == 'f':
            in_footnote = True

        if in_wanted_book and not in_footnote and elem.text and tag != 'f':
            buffer.append(elem.text)
        for child in elem:
            walk(child, in_footnote, in_wanted_book)
        if in_wanted_book and not in_footnote and elem.tail and tag != 'f':
            buffer.append(elem.tail)

    walk(root, False, False)
    flush()
    return out


def tag_ot_with_latincy(verses_by_bcv):
    """verses_by_bcv: {bcv: text}. Returns [(book, chapter, verse, [(form, lemma, pos, morph), ...])]."""
    import la_core_web_lg
    nlp = la_core_web_lg.load()

    items = list(verses_by_bcv.items())
    bcvs = [bcv for bcv, _ in items]
    texts = [text for _, text in items]

    print(f'Tagging {len(texts)} OT verses with LatinCy...')
    t0 = time.time()
    docs = nlp.pipe(texts, batch_size=100)

    results = []
    for bcv, doc in zip(bcvs, docs):
        book_abbr, chapter_str, verse_str = bcv.split('.')
        tokens = []
        for tok in doc:
            if tok.is_space or tok.is_punct:
                continue
            morph_str = str(tok.morph)
            tokens.append((tok.text, tok.lemma_, tok.pos_, morph_str))
        results.append((book_abbr, int(chapter_str), int(verse_str), tokens))
    print(f'  done in {time.time() - t0:.1f}s')
    return results


def build(nt_xml_path, usfx_path, out_path):
    # --- NT: PROIEL ---
    nt_verses = parse_proiel(nt_xml_path)
    print(f'PROIEL NT: {len(nt_verses)} verses, {sum(len(v[3]) for v in nt_verses)} tokens')

    # --- OT: extract text, then tag with LatinCy ---
    ot_bcvs = extract_usfx_verses(usfx_path, set(OT_BOOK_INFO))
    print(f'Vulgate OT text extracted: {len(ot_bcvs)} verses')
    ot_verses = tag_ot_with_latincy(ot_bcvs)

    # --- Merge into one ordered list: OT first (canonical order), then NT ---
    all_verses = []
    for book, chapter, verse_num, tokens in ot_verses:
        name, order = OT_BOOK_INFO[book]
        all_verses.append((order, chapter, verse_num, name, tokens, 'latincy'))
    for book, chapter, verse_num, tokens in nt_verses:
        name, order = NT_BOOK_INFO[book]
        all_verses.append((OT_BOOK_COUNT + order, chapter, verse_num, name, tokens, 'proiel'))
    all_verses.sort(key=lambda v: (v[0], v[1], v[2]))

    db = sqlite3.connect(out_path)
    db.execute('''
        CREATE TABLE verse (
            id INTEGER PRIMARY KEY, text_id TEXT NOT NULL, work TEXT NOT NULL,
            book TEXT NOT NULL, chapter TEXT NOT NULL, verse TEXT NOT NULL,
            ord INTEGER NOT NULL, ref TEXT NOT NULL, body TEXT NOT NULL, source TEXT NOT NULL
        )
    ''')
    db.execute('CREATE TABLE words (verse_id INTEGER NOT NULL, json TEXT NOT NULL)')

    lemma_ids = {}
    freq = defaultdict(int)
    lemma_display = {}

    for i, (_, chapter, verse_num, book_name, tokens, source) in enumerate(all_verses, start=1):
        ref = f'{book_name} {chapter}:{verse_num}'
        body = ' '.join(t[0] for t in tokens)
        db.execute(
            'INSERT INTO verse (id, text_id, work, book, chapter, verse, ord, ref, body, source) '
            'VALUES (?, "latin_vulgate", "bible", ?, ?, ?, ?, ?, ?, ?)',
            (i, book_name.lower().replace(' ', '_'), str(chapter), str(verse_num), i, ref, body, source),
        )
        word_array = []
        for form, lemma, pos, morph in tokens:
            # Keyed on lemma text alone, deliberately not (lemma, pos): PROIEL's
            # own POS tags ("C-") and LatinCy's Universal POS tags ("CCONJ")
            # are different vocabularies for the same categories, so keying on
            # both would silently split one lemma (e.g. "et") into two
            # frequency entries depending on which source tagged which
            # occurrence -- confirmed by that exact bug on the first run.
            key = lemma.lower()
            if key not in lemma_ids:
                lemma_ids[key] = len(lemma_ids) + 1
                lemma_display[key] = lemma.lower()
            freq[key] += 1
            # strong-id stored as a string, matching the Hebrew/Greek
            # pipeline's convention (build_data.py) -- the app's
            # InterlinearRepository casts this JSON field `as String?`,
            # which throws at runtime on a raw JSON int.
            word_array.append([form, str(lemma_ids[key]), f'{pos}|{morph}'])
        db.execute('INSERT INTO words (verse_id, json) VALUES (?, ?)', (i, json.dumps(word_array, ensure_ascii=False)))

    db.execute('''
        CREATE TABLE word_frequency (
            id INTEGER PRIMARY KEY AUTOINCREMENT, language TEXT NOT NULL, strong INTEGER NOT NULL,
            lemma TEXT, transliteration TEXT, gloss TEXT, raw_count INTEGER NOT NULL,
            rank INTEGER NOT NULL, cumulative_pct REAL NOT NULL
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

    print(f'\nMerged corpus: {len(all_verses)} verses, {total} tokens, {len(lemma_ids)} distinct lemmas')
    print('Top 10 by frequency:')
    for row in db.execute('SELECT rank, lemma, raw_count, ROUND(cumulative_pct,1) FROM word_frequency ORDER BY rank LIMIT 10'):
        print(' ', row)
    print('\nSource breakdown by verse:')
    for row in db.execute('SELECT source, COUNT(*) FROM verse GROUP BY source'):
        print(' ', row)
    db.close()


if __name__ == '__main__':
    if len(sys.argv) != 4:
        print('Usage: python build_latin.py <latin-nt.xml> <latVUC_usfx.xml> <output.db>')
        sys.exit(1)
    build(sys.argv[1], sys.argv[2], sys.argv[3])
