"""
Latin Phase 5 data pipeline, last step: merges latin.db (build_latin.py +
build_gloss.py's output) into the app's single bundled asset,
app/assets/interlinear.db, the same way Hebrew/Greek already live there
(see ../build_data.py) -- so InterlinearRepository can treat Latin as a
third `language` value with no separate asset or code path.

Only `verse.id`/`words.verse_id` and `word_frequency.id` need an offset
before merging, to avoid colliding with Hebrew/Greek's existing primary
keys in the shared tables. `word_frequency.strong` does NOT get offset:
for Latin it's a synthetic per-language id (not a real Strong's number),
but every lookup that uses it is already scoped by `language = 'latin'`
(see InterlinearRepository.wordByStrong/randomParsingCandidate/verseAt),
so it only has to be internally consistent with the ids embedded in
latin.db's own words.json -- which it already is, since both were
assigned by the same build_latin.py run. Confirmed by inspecting
interlinear.db's current max ids before picking the offsets below.

Existing interlinear.db's `verse` table has no `source` column (that was
latin.db-only bookkeeping about which tagger -- PROIEL or LatinCy -- tagged
each verse, not something the app reads), so it's dropped during the copy
rather than added to the shared schema.

Usage:
    python merge_into_interlinear.py <path-to-latin.db> <path-to-interlinear.db>

Safe to re-run: deletes any previously-merged Latin rows first (detected by
`text_id = 'latin_vulgate'` / `language = 'latin'`) so re-running after a
corpus or gloss rebuild doesn't duplicate rows.
"""

import sqlite3
import sys

VERSE_ID_OFFSET = 300000
WORD_FREQ_ID_OFFSET = 100000


def merge(latin_db_path, interlinear_db_path):
    db = sqlite3.connect(interlinear_db_path)
    db.execute('ATTACH DATABASE ? AS latin', (latin_db_path,))

    # Idempotency: remove any previously-merged Latin rows first.
    old_verse_ids = [r[0] for r in db.execute(
        "SELECT id FROM verse WHERE text_id = 'latin_vulgate'"
    )]
    if old_verse_ids:
        db.executemany('DELETE FROM words WHERE verse_id = ?', [(i,) for i in old_verse_ids])
        db.execute("DELETE FROM verse WHERE text_id = 'latin_vulgate'")
    db.execute("DELETE FROM word_frequency WHERE language = 'latin'")

    db.execute('''
        INSERT INTO verse (id, text_id, work, book, chapter, verse, ord, ref, body)
        SELECT id + ?, text_id, work, book, chapter, verse, ord, ref, body FROM latin.verse
    ''', (VERSE_ID_OFFSET,))
    n_verses = db.execute("SELECT COUNT(*) FROM verse WHERE text_id = 'latin_vulgate'").fetchone()[0]

    db.execute('''
        INSERT INTO words (verse_id, json)
        SELECT verse_id + ?, json FROM latin.words
    ''', (VERSE_ID_OFFSET,))

    db.execute('''
        INSERT INTO word_frequency
            (id, language, strong, lemma, transliteration, gloss, raw_count, rank, cumulative_pct)
        SELECT id + ?, language, strong, lemma, transliteration, gloss, raw_count, rank, cumulative_pct
        FROM latin.word_frequency
    ''', (WORD_FREQ_ID_OFFSET,))
    n_words = db.execute("SELECT COUNT(*) FROM word_frequency WHERE language = 'latin'").fetchone()[0]

    db.commit()
    db.execute('DETACH DATABASE latin')
    print(f'Merged {n_verses} verses and {n_words} word_frequency rows into {interlinear_db_path}')

    print('\nSanity check -- Genesis 1:1 round-trip through the merged schema:')
    row = db.execute(
        "SELECT v.ref, w.json FROM verse v JOIN words w ON w.verse_id = v.id "
        "WHERE v.text_id = 'latin_vulgate' AND v.ord = (SELECT MIN(ord) FROM verse WHERE text_id='latin_vulgate')"
    ).fetchone()
    print(' ', row)
    db.close()


if __name__ == '__main__':
    if len(sys.argv) != 3:
        print('Usage: python merge_into_interlinear.py <latin.db> <interlinear.db>')
        sys.exit(1)
    merge(sys.argv[1], sys.argv[2])
