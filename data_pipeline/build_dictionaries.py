"""
Builds the full-entry dictionary asset (app/assets/dictionaries.db) from
Aletheia's data.

Usage:
    python build_dictionaries.py <aletheia.db> ../app/assets/interlinear.db ../app/assets/dictionaries.db

Hebrew is Brown-Driver-Briggs (Open Scriptures transcription, CC BY 4.0);
Greek is Thayer's lexicon (1889, public domain). Both are looked up by
Strong's number, and only numbers the app's vocabulary has are kept.

The Thayer text reaches us with its Hebrew read in the wrong character set
(Windows-1255 bytes shown as Windows-1253 Greek); repair_hebrew undoes that.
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


# A run of anything but spaces, ASCII punctuation and typographic dashes/quotes.
TOKEN = re.compile(r"[^\s\x21-\x7e\u2010-\u2027]+")
# The sin dot has no Greek counterpart and arrived as this private-use character.
SIN_DOT = "\uf8fa"
HEBREW_WORD = re.compile("[\u05d0-\u05ea][\u05b0-\u05c4\u05d0-\u05ea]*")
VOWEL_POINT = re.compile("[\u05b0-\u05c2]")
# Final-form letters anywhere but the end of a word (maqaf starts a new one).
MISPLACED_FINAL = re.compile("[\u05da\u05dd\u05df\u05e3\u05e5](?=[\u05b0-\u05bd\u05bf-\u05c4]*[\u05d0-\u05ea])")
HEBREW_FOLLOWS = re.compile(r"(?:Sept\.(?: chiefly| mostly| generally| usually)? for|Hebrew) $")


def repair_hebrew(text):
    """Turns Hebrew that was decoded as Greek back into Hebrew.

    Real Greek is left alone: a word is only converted if it comes out as
    well-formed Hebrew, and either carries a vowel point, starts with alef
    (a letter no Greek word starts with unaccented) or follows a phrase that
    introduces Hebrew.
    """

    def repair(match):
        token = match.group()
        try:
            raw = b"\xd2".join(part.encode("cp1253") for part in token.split(SIN_DOT))
            hebrew = raw.decode("cp1255")
        except UnicodeError:
            return token
        if not HEBREW_WORD.fullmatch(hebrew) or MISPLACED_FINAL.search(hebrew):
            return token
        introduced = len(token) > 1 and HEBREW_FOLLOWS.search(text[: match.start()][-40:])
        if VOWEL_POINT.search(hebrew) or token.startswith("\u03b0") or introduced:
            return hebrew
        return token

    return TOKEN.sub(repair, text)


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
            entries.append(("greek", strong, 0, repair_hebrew(body).strip()))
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
