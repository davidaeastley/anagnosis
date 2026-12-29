"""
Builds the full-entry dictionary asset (app/assets/dictionaries.db) from
Aletheia's data.

Usage:
    python build_dictionaries.py <aletheia.db> ../app/assets/interlinear.db ../app/assets/dictionaries.db

Hebrew is Brown-Driver-Briggs (Open Scriptures transcription, CC BY 4.0);
Greek is Thayer's lexicon (1889, public domain). Both are looked up by
Strong's number, and only numbers the app's vocabulary has are kept.
"""

import html
import os
import re
import sqlite3
import sys


def plain_text(markup):
    """BDB's HTML as text, one line per sense."""
    text = re.sub(r"<(div|p|br|li)\b[^>]*>", "\n", markup)
    text = html.unescape(re.sub(r"<[^>]+>", "", text))
    text = re.sub(r"[ \t]+", " ", text)
    return re.sub(r"\s*\n\s*", "\n", text).strip()


def main():
    if len(sys.argv) != 4:
        print(__doc__)
        sys.exit(1)
    source_path, interlinear_path, out_path = sys.argv[1:]

    interlinear = sqlite3.connect(interlinear_path)
    vocabulary = set(
        interlinear.execute(
            "SELECT language, strong FROM word_frequency WHERE language IN ('hebrew', 'greek')"
        )
    )
    interlinear.close()

    source = sqlite3.connect(source_path)
    entries = []
    for strong, ord_, markup in source.execute(
        "SELECT CAST(m.strong AS INTEGER), m.ord, b.html FROM bdb_map m JOIN bdb b ON b.id = m.bdb_id"
    ):
        if ("hebrew", strong) in vocabulary:
            entries.append(("hebrew", strong, ord_, plain_text(markup)))
    for strong, body in source.execute("SELECT strong, body FROM thayer"):
        if ("greek", strong) in vocabulary:
            entries.append(("greek", strong, 0, body.strip()))
    source.close()

    if os.path.exists(out_path):
        os.remove(out_path)
    out = sqlite3.connect(out_path)
    out.execute(
        "CREATE TABLE entry(language TEXT NOT NULL, strong INTEGER NOT NULL, "
        "ord INTEGER NOT NULL, body TEXT NOT NULL)"
    )
    out.executemany("INSERT INTO entry VALUES (?, ?, ?, ?)", entries)
    out.execute("CREATE INDEX entry_strong ON entry(language, strong)")
    out.commit()
    out.execute("VACUUM")
    out.close()

    for language in ("hebrew", "greek"):
        have = len({s for l, s, _, _ in entries if l == language})
        total = sum(1 for l, _ in vocabulary if l == language)
        print(f"{language}: full entries for {have} of {total} words")


if __name__ == "__main__":
    main()
