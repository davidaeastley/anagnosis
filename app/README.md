# Anagnosis

A Flutter app for learning Biblical Hebrew, Greek and Latin: frequency-ordered
vocabulary, parsing drills, graded reading and writing practice.

## Running

From this folder:

    flutter pub get
    flutter run

## Data sources and licences

The bundled text data has its own licences, which apply to it wherever it is
reused:

| Data | Source | Licence |
|---|---|---|
| Hebrew morphology | [Open Scriptures Hebrew Bible](https://github.com/openscriptures/morphhb) | CC BY 4.0 |
| Septuagint | Rahlfs 1935, tagged by [lxx-morph](https://github.com/OpenScriptorium/lxx-morph) | Public domain text, CC BY 4.0 tagging |
| Hebrew and Greek meanings | [Strong's, Open Scriptures edition](https://github.com/openscriptures/strongs) | CC BY-SA |
| Hebrew dictionary | [Brown-Driver-Briggs, Open Scriptures](https://github.com/openscriptures/HebrewLexicon) | CC BY 4.0 |
| Greek dictionary | Thayer's lexicon (1889), "Thayer's Unabridged" electronic text | Public domain work |
| Greek New Testament | [SBLGNT and MorphGNT](https://github.com/morphgnt/sblgnt) | Text CC BY 4.0, tagging CC BY-SA 3.0 |
| Latin New Testament | [PROIEL Treebank](https://github.com/syntacticus/syntacticus-treebank-data) | CC BY-NC-SA 4.0 (non-commercial) |
| Latin Old Testament | Clementine Vulgate via eBible.org, tagged with [LatinCy](https://huggingface.co/latincy) | Public domain text, MIT model |
| Latin glosses | [Lewis & Short, Perseus Digital Library](https://github.com/PerseusDL/lexica) | CC BY-SA 4.0 |

Because of the PROIEL licence, the app with its bundled data may not be used
commercially.

The LatinCy model used by the data pipeline is not included here; download
`la_core_web_lg` from the LatinCy page above to re-run that step.
