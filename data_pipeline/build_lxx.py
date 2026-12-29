"""
Builds the Septuagint reader asset (app/assets/lxx.db) from Aletheia's data.

Usage:
    python build_lxx.py <aletheia.db> <lxx_meta.js> ../app/assets/interlinear.db ../app/assets/lxx.db

Source: Rahlfs' Septuaginta (1935, public domain) with lemma and parsing from
OpenScriptorium lxx-morph (CC BY 4.0), as prepared in Aletheia.

Each word is stored as [surface, lemma, strong, parsing code]. The source has
no Strong's numbers, so `strong` is found by matching the lemma against the
New Testament vocabulary in interlinear.db; it is null for words the New
Testament never uses.
"""

import json
import os
import re
import sqlite3
import sys
import unicodedata

# The deuterocanonical books follow the Hebrew-canon books in reading order.
TEXT_IDS = ("lxx", "lxxa")

ABBREVIATIONS = {
    "pres": "present", "imperf": "imperfect", "fut": "future", "aor": "aorist",
    "perf": "perfect", "plup": "pluperfect", "ind": "indicative",
    "subj": "subjunctive", "opt": "optative", "imperat": "imperative",
    "inf": "infinitive", "ptcp": "participle", "part": "participle",
    "act": "active", "mid": "middle", "pass": "passive",
    "mid/pass": "middle/passive", "nom": "nominative", "gen": "genitive",
    "dat": "dative", "acc": "accusative", "voc": "vocative",
    "masc": "masculine", "fem": "feminine", "neut": "neuter",
    "sg": "singular", "pl": "plural",
}


def expand(label):
    """'verb|aor ind act 3rd sg' -> 'verb: aorist indicative active 3rd singular'."""
    pos, _, detail = label.partition("|")
    words = []
    for token in detail.split():
        whole = ABBREVIATIONS.get(token)
        words.append(whole or "/".join(ABBREVIATIONS.get(p, p) for p in token.split("/")))
    return f"{pos}: {' '.join(words)}" if words else pos


def normalize(lemma):
    return unicodedata.normalize("NFC", lemma).lower()


def main():
    if len(sys.argv) != 5:
        print(__doc__)
        sys.exit(1)
    source_path, meta_path, interlinear_path, out_path = sys.argv[1:]

    with open(meta_path, encoding="utf-8") as f:
        meta = f.read()
    match = re.search(r"window\.LXXP=(\[.*?\]);", meta, re.S)
    if match is None:
        sys.exit("parsing table (window.LXXP) not found")
    labels = json.loads(match.group(1))

    interlinear = sqlite3.connect(interlinear_path)
    strong_by_lemma = {}
    for lemma, strong in interlinear.execute(
        "SELECT lemma, strong FROM word_frequency WHERE language = 'greek' ORDER BY rank"
    ):
        if lemma:
            strong_by_lemma.setdefault(normalize(lemma), strong)
    interlinear.close()

    source = sqlite3.connect(source_path)
    if os.path.exists(out_path):
        os.remove(out_path)
    out = sqlite3.connect(out_path)
    out.execute(
        "CREATE TABLE verse(id INTEGER PRIMARY KEY, text_id TEXT NOT NULL, book TEXT NOT NULL, "
        "chapter TEXT NOT NULL, ord INTEGER NOT NULL, ref TEXT NOT NULL)"
    )
    out.execute("CREATE TABLE words(verse_id INTEGER PRIMARY KEY, json TEXT NOT NULL)")
    out.execute("CREATE TABLE parsing(code INTEGER PRIMARY KEY, label TEXT NOT NULL)")
    out.executemany("INSERT INTO parsing VALUES (?, ?)", [(i, expand(l)) for i, l in enumerate(labels)])

    ord_ = 0
    total = matched = 0
    for text_id in TEXT_IDS:
        rows = source.execute(
            "SELECT v.id, v.book, v.chapter, v.ref, w.json FROM verse v "
            "JOIN words w ON w.verse_id = v.id WHERE v.text_id = ? ORDER BY v.ord",
            (text_id,),
        )
        for verse_id, book, chapter, ref, raw in rows:
            words = []
            for entry in json.loads(raw):
                # A lone "^" marks a verse merged into its neighbour.
                if len(entry) != 3:
                    continue
                surface, lemma, code = entry
                strong = strong_by_lemma.get(normalize(lemma)) if lemma else None
                total += 1
                matched += strong is not None
                words.append([surface, lemma, strong, code])
            if not words:
                continue
            ord_ += 1
            out.execute("INSERT INTO verse VALUES (?, 'lxx', ?, ?, ?, ?)", (verse_id, book, chapter, ord_, ref))
            out.execute(
                "INSERT INTO words VALUES (?, ?)",
                (verse_id, json.dumps(words, ensure_ascii=False, separators=(",", ":"))),
            )

    out.execute("CREATE INDEX verse_ord ON verse(text_id, ord)")
    out.commit()
    out.execute("VACUUM")
    out.close()
    source.close()
    print(f"{ord_} verses, {total} words, {matched / total:.1%} matched to a meaning")


if __name__ == "__main__":
    main()
