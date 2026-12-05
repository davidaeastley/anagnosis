"""
Phase 0 data pipeline: builds the slim interlinear SQLite asset for the Flutter app
from Aletheia's aletheia.db.

Usage:
    python build_data.py <path-to-aletheia.db> ../app/assets/interlinear.db

Always point <output-path> at app/assets/interlinear.db directly — that's the
single canonical copy (it's also what the integration tests in app/test read
from). Don't regenerate a separate copy elsewhere; it will just go stale.

What it does:
  1. Copies only the tables needed for the language-learning app (words, wordocc,
     strongs, strongs_text, bdb, bdb_map, thayer, heading, and verse rows for the
     heb/grk/lxx/lxxa text_ids) into a new, slim SQLite file.
  2. Builds a new `word_frequency` table from `wordocc`, joined to `strongs`/`strongs_text`
     for lemma/transliteration/gloss, with rank and cumulative-coverage percentage —
     the ordering data Pillar 1 (frequency-ordered vocab SRS) needs.

Excluded on purpose: every *_fts* search-index table, enc_*, tg_*, jst*, tv*, kjvs,
app_json, meta, book, text, and all non-interlinear verse rows (bom/dc/pgp/apoc
reading texts) — none of that is used by this app.
"""

import sqlite3
import sys
import time

# wordocc.kind -> (language label, strongs.kind value)
LANGUAGES = {
    0: ("hebrew", "heb"),
    1: ("greek", "grk"),
}

NEEDED_TABLES = [
    "words",
    "wordocc",
    "strongs",
    "strongs_text",
    "bdb",
    "bdb_map",
    "thayer",
    "heading",
]

INTERLINEAR_TEXT_IDS = ("heb", "grk", "lxx", "lxxa")


def copy_table(src, dst, table_name, where_clause=None, params=()):
    cur = src.execute(f"SELECT sql FROM sqlite_master WHERE type='table' AND name=?", (table_name,))
    row = cur.fetchone()
    if row is None:
        raise RuntimeError(f"source table not found: {table_name}")
    create_sql = row[0]
    dst.execute(create_sql)

    cols = [r[1] for r in src.execute(f'PRAGMA table_info("{table_name}")')]
    col_list = ", ".join(f'"{c}"' for c in cols)
    placeholders = ", ".join("?" for _ in cols)

    query = f'SELECT {col_list} FROM "{table_name}"'
    if where_clause:
        query += f" WHERE {where_clause}"

    rows = src.execute(query, params).fetchall()
    dst.executemany(
        f'INSERT INTO "{table_name}" ({col_list}) VALUES ({placeholders})', rows
    )
    return len(rows)


def build_word_frequency(src, dst):
    dst.execute(
        """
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
        """
    )
    dst.execute("CREATE INDEX idx_word_frequency_lang_rank ON word_frequency(language, rank)")
    dst.execute("CREATE UNIQUE INDEX idx_word_frequency_lang_strong ON word_frequency(language, strong)")

    total_inserted = 0
    for kind, (lang_label, strongs_kind) in LANGUAGES.items():
        freq_rows = src.execute(
            "SELECT strong, SUM(cnt) AS freq FROM wordocc WHERE kind = ? GROUP BY strong ORDER BY freq DESC",
            (kind,),
        ).fetchall()

        total_occurrences = sum(r[1] for r in freq_rows)
        running = 0
        to_insert = []
        for rank, (strong, freq) in enumerate(freq_rows, start=1):
            running += freq
            cumulative_pct = 100.0 * running / total_occurrences if total_occurrences else 0.0

            lemma_row = src.execute(
                "SELECT json FROM strongs WHERE kind = ? AND num = ?",
                (strongs_kind, str(strong)),
            ).fetchone()
            lemma = transliteration = gloss = None
            if lemma_row:
                import json as _json
                try:
                    parsed = _json.loads(lemma_row[0])
                    lemma = parsed[0] if len(parsed) > 0 else None
                    transliteration = parsed[1] if len(parsed) > 1 else None
                    # parsed[2] is Strong's own short definition (e.g. "to create" for
                    # H1254); parsed[3] is the raw KJV-usage field, a comma-dump of
                    # every English word the KJV translators happened to use for any
                    # form of the root across the whole Bible (for H1254: "choose,
                    # create (creator), cut down, dispatch, do, make (fat)."), which
                    # reads as word salad rather than a gloss. Prefer the definition;
                    # fall back to KJV usage only for the rare entry with no definition
                    # (e.g. G1473, the pronoun "I", whose definition field is empty).
                    gloss = parsed[2] if len(parsed) > 2 and parsed[2] else (parsed[3] if len(parsed) > 3 else None)
                except Exception:
                    pass

            to_insert.append(
                (lang_label, strong, lemma, transliteration, gloss, freq, rank, cumulative_pct)
            )

        dst.executemany(
            """
            INSERT INTO word_frequency
                (language, strong, lemma, transliteration, gloss, raw_count, rank, cumulative_pct)
            VALUES (?, ?, ?, ?, ?, ?, ?, ?)
            """,
            to_insert,
        )
        total_inserted += len(to_insert)
        print(f"  {lang_label}: {len(to_insert)} distinct words, {total_occurrences} total occurrences")

    return total_inserted


def main():
    if len(sys.argv) != 3:
        print("Usage: python build_data.py <path-to-aletheia.db> <output-path>")
        sys.exit(1)

    src_path, dst_path = sys.argv[1], sys.argv[2]
    t0 = time.time()

    src = sqlite3.connect(src_path)
    dst = sqlite3.connect(dst_path)

    print("Copying interlinear tables...")
    for t in NEEDED_TABLES:
        n = copy_table(src, dst, t)
        print(f"  {t}: {n} rows")

    print("Copying verse rows (heb/grk/lxx/lxxa only)...")
    placeholders = ",".join("?" for _ in INTERLINEAR_TEXT_IDS)
    n = copy_table(
        src, dst, "verse",
        where_clause=f"text_id IN ({placeholders})",
        params=INTERLINEAR_TEXT_IDS,
    )
    print(f"  verse: {n} rows")

    print("Building word_frequency table...")
    n = build_word_frequency(src, dst)
    print(f"  word_frequency: {n} rows total")

    dst.commit()
    dst.execute("VACUUM")
    dst.commit()

    src.close()
    dst.close()

    print(f"Done in {time.time() - t0:.1f}s")


if __name__ == "__main__":
    main()
