"""
Latin Phase 5 data pipeline, gloss step: extracts short English glosses from
the Perseus digitization of Lewis & Short's "A Latin Dictionary" (CC BY-SA --
fine for this never-monetized app; requires crediting Perseus Digital Library,
see README note below), and writes them into an existing latin.db's
word_frequency table (built by build_latin.py), keyed by lowercased lemma.

Source: https://github.com/PerseusDL/lexica, path
CTS_XML_TEI/perseus/pdllex/lat/ls/lat.ls.perseus-eng2.xml (Unicode Greek
variant -- the companion -eng1.xml is the same text with Greek in beta code,
kept "for archival purposes only" per that directory's own README).

Lewis & Short's print convention, preserved in this markup: the English
gloss text is set in italics (<hi rend="ital">...</hi>), while Latin/Greek
citation examples proving each sense live inside <cit> elements. So for each
<entryFree>, this script collects <hi rend="ital"> text that is NOT inside a
<cit>, which reliably recovers just the definition prose and skips the
citations -- confirmed by manual inspection of several entries (amo, a/A,
amoenus) before trusting it at scale.

A `key` like "amo1"/"amo2" marks homonym entries (distinct lemmas that
happen to be spelled alike); this script strips the trailing digit and
merges all homonyms' glosses under one lemma key, since PROIEL/LatinCy
lemmas have no such disambiguation either.

Attribution requirement (per the source's own license terms -- CC BY-SA 4.0
-- not yet satisfied anywhere in this app as of this writing): any UI that
displays these glosses, or an About/credits screen, must credit "Lewis,
Charlton T. and Charles Short. A Latin Dictionary. Perseus Digital Library,
Tufts University" with a link to http://www.perseus.tufts.edu/, and derived
data redistributed must stay under CC BY-SA. This script does not add that
UI credit itself -- flagging it here so it isn't missed when Latin ships.

Usage:
    python build_gloss.py <path-to-lat.ls.perseus-eng2.xml> <path-to-latin.db>
"""

import re
import sqlite3
import sys
import xml.etree.ElementTree as ET
from collections import defaultdict

MAX_GLOSS_LEN = 160

# Strips Latin vowel-length diacritics (macrons/breves) that Lewis & Short's
# headwords carry but PROIEL/LatinCy lemmas never do, so keys line up.
_DIACRITIC_MAP = str.maketrans({
    'ā': 'a', 'ă': 'a', 'ē': 'e', 'ĕ': 'e', 'ī': 'i', 'ĭ': 'i',
    'ō': 'o', 'ŏ': 'o', 'ū': 'u', 'ŭ': 'u', 'ȳ': 'y',
    'Ā': 'A', 'Ă': 'A', 'Ē': 'E', 'Ĕ': 'E', 'Ī': 'I', 'Ĭ': 'I',
    'Ō': 'O', 'Ŏ': 'O', 'Ū': 'U', 'Ŭ': 'U',
})


def normalize_lemma(s):
    """Strips macrons and folds consonantal v/j to classical u/i, since
    Lewis & Short's print headwords use "v"/"j" (uenio -> venio, iam -> jam
    in some entries) while LatinCy/PROIEL lemmas are consistently u/i --
    confirmed by cross-checking several v-initial words (venio, vir, vester,
    civitas) that silently failed to match before this was added."""
    s = s.translate(_DIACRITIC_MAP).lower()
    return s.replace('v', 'u').replace('j', 'i')


def collect_ital_text(elem, in_cit=False):
    """Yields italic (<hi rend="ital">) text anywhere under elem, except
    inside <cit> (citation) subtrees."""
    tag = elem.tag
    if tag == 'cit':
        in_cit = True
    if tag == 'hi' and elem.get('rend') == 'ital' and not in_cit:
        text = ''.join(elem.itertext()).strip()
        if text:
            yield text
    else:
        for child in elem:
            yield from collect_ital_text(child, in_cit)


# Lewis & Short's own grammatical-abbreviation vocabulary (case labels, parts
# of speech, tense/mood/voice labels, etc.) also gets set in italics, so the
# naive "all italic text = gloss" rule picks these up as noise alongside the
# real definition, especially for heavily-irregular high-frequency words
# (confirmed by inspecting "in", "sum", "is" output before adding this filter).
_ABBREV_BLACKLIST = {
    'gen', 'dat', 'acc', 'abl', 'nom', 'voc', 'sing', 'plur', 'masc', 'fem',
    'neutr', 'adj', 'adv', 'conj', 'prep', 'pron', 'subst', 'v', 'n', 'a',
    'p', 'l', 'm', 'r', 'b', 'c', 'd', 'imp', 'perf', 'fut', 'praes', 'pres',
    'subj', 'indic', 'inf', 'part', 'partt', 'partic', 'sup', 'comp', 'posit',
    'absol', 'demonstr', 'interrog', 'rel', 'indef', 'poss', 'pers', 'recipr',
    'distrib', 'num', 'card', 'ordin', 'init', 'fin', 'med', 'sync', 'apoc',
    'id', 'ib', 'al', 'ap', 'cf', 'etc', 'i.e', 'e.g', 'q.v', 's.v', 'l.l',
    'class', 'archaic', 'old', 'poet', 'eccl', 'postclass', 'lat', 'gr',
    '1st', '2d', '2nd', '3d', '3rd',
}


def _is_gloss_fragment(text):
    """Filters out grammatical-abbreviation noise, keeping real English prose."""
    bare = text.strip().rstrip('.').lower()
    if not bare:
        return False
    if bare in _ABBREV_BLACKLIST:
        return False
    # Multi-word fragments are virtually always real definition prose.
    if ' ' in bare:
        return True
    # A lone word: keep it only if it's long enough not to be an abbreviation
    # and isn't itself all-consonant/clipped-looking (e.g. "init", "subj").
    return len(bare) >= 4


def extract_gloss(entry_elem):
    """Returns a short English gloss string for one <entryFree>, or None."""
    # Only look inside the first <sense> (top-level senses after it are
    # further subdivisions/examples of the same core meaning for our purposes).
    senses = entry_elem.findall('.//sense')
    scope = senses[0] if senses else entry_elem
    parts = [p for p in collect_ital_text(scope) if _is_gloss_fragment(p)]
    if not parts:
        return None
    gloss = '; '.join(dict.fromkeys(parts))  # de-dupe, preserve order
    if len(gloss) > MAX_GLOSS_LEN:
        gloss = gloss[:MAX_GLOSS_LEN].rsplit(' ', 1)[0] + '...'
    return gloss


_KEY_HOMONYM_SUFFIX = re.compile(r'\d+$')


# Lewis & Short's entries for Latin's commonest function words (pronouns,
# conjunctions, prepositions) are dominated by paradigm tables and historical
# notes, not prose definitions -- the italic-text heuristic above recovers
# little or nothing usable for exactly the words a beginner needs most
# (confirmed by inspecting the automatic output for every word below before
# overriding it). Short, plain glosses for these are hand-supplied here
# rather than scraped, since a dictionary citation would be misleading for
# wording nobody actually uses as a definition.
_MANUAL_GLOSS_OVERRIDES = {
    'is': 'he, she, it; this, that',
    'qui': 'who, which, that',
    'non': 'not',
    'ego': 'I',
    'hic': 'this, this one, this man',
    'ab': 'from, away from, by',
    'enim': 'for, indeed, in fact',
    'ut': 'that, so that, as, how',
    'que': 'and (enclitic, attached to the word it joins)',
    'si': 'if',
    'per': 'through, by means of, during',
    'sed': 'but',
    'ne': 'not, lest; (question particle)',
    'nec': 'and not, nor',
    'vel': 'or',
    'aut': 'or (exclusive)',
    'quod': 'because, that, the fact that',
    'quis': 'who, what, which (interrogative/indefinite)',
    'nos': 'we, us',
    'vos': 'you (plural)',
    'ea': 'she, it; that',
    'id': 'it; that',
    'idem': 'the same',
    'ipse': 'himself, herself, itself, in person',
    'sum': 'to be, exist',
    'suus': 'his own, her own, its own, their own',
    'tuus': 'your, yours (singular)',
    'ille': 'that, that one, he',
    'meus': 'my, mine',
    'tu': 'you (singular)',
    'quis': 'who, what, which',
    'alius': 'other, another',
    'omnis': 'all, every, each',
    'multus': 'much, many',
    'nullus': 'no, none, not any',
    'nihil': 'nothing',
    'etiam': 'also, even, still',
    'iam': 'now, already, by this time',
    'tamen': 'nevertheless, yet, still',
    'quoque': 'also, too',
    'atque': 'and, and also',
    'at': 'but, yet, on the other hand',
    'nam': 'for, namely',
    # Short prepositions/conjunctions whose real gloss is too short (<4
    # letters) to survive the single-word length filter above.
    'et': 'and',
    'ad': 'to, towards, at, near',
    'in': 'in, into, on, among, against',
    'de': 'down from, concerning, about, from',
    'ab': 'from, away from, by',
    'ex': 'out of, from, because of',
    'a': 'from, away from, by',
    'e': 'out of, from',
    'ob': 'on account of, because of',
    'sub': 'under, below',
    'inter': 'between, among',
    'ante': 'before, in front of',
    'post': 'after, behind',
    'apud': 'at, near, in the presence of',
    'trans': 'across, beyond',
    'circa': 'around, about',
    'contra': 'against, opposite',
    'propter': 'on account of, because of',
    'usque': 'all the way, up to, until',
    'intra': 'within, inside',
    'extra': 'outside, beyond',
    'infra': 'below, beneath',
    'supra': 'above, over',
    'quam': 'than, how, as',
    'cur': 'why',
    'ubi': 'where, when',
    'unde': 'whence, from where',
    'quando': 'when',
    'quamuis': 'although',
    'quoniam': 'since, because',
    'donec': 'until, as long as',
    'postquam': 'after',
    'antequam': 'before',
    'tamquam': 'as if, just as',
    'uelut': 'just as, as if',
    'ergo': 'therefore',
    'igitur': 'therefore, then',
    'certe': 'certainly, surely',
    'ualde': 'very, greatly',
    'satis': 'enough, sufficiently',
    'semper': 'always',
    'numquam': 'never',
    'nunc': 'now',
    'tunc': 'then, at that time',
    'hodie': 'today',
    'statim': 'immediately',
    'sic': 'so, thus, in this way',
    'ita': 'so, thus, in this way',
    'bene': 'well',
    'male': 'badly',
    'magis': 'more',
    # Biblical proper nouns, not Classical-Latin dictionary entries at all.
    'dauid': 'David',
    'ierusalem': 'Jerusalem',
    'moyses': 'Moses',
    'abraham': 'Abraham',
    'iudas': 'Judah, Judas',
    'iesus': 'Jesus',
    'christus': 'Christ, the Anointed One',
    'iudaeus': 'a Jew, Jewish',
    'aegyptus': 'Egypt',
    'babylon': 'Babylon',
    'sion': 'Zion',
    'iacob': 'Jacob',
}


def build_gloss_map(xml_path):
    """Returns {lemma_lower_no_macrons: gloss}."""
    print(f'Parsing {xml_path} ...')
    tree = ET.parse(xml_path)
    root = tree.getroot()

    glosses_by_key = defaultdict(list)
    count = 0
    for entry in root.iter('entryFree'):
        key = entry.get('key')
        if not key:
            continue
        gloss = extract_gloss(entry)
        if not gloss:
            continue
        base_key = _KEY_HOMONYM_SUFFIX.sub('', key)
        lemma_key = normalize_lemma(base_key)
        glosses_by_key[lemma_key].append(gloss)
        count += 1
    print(f'{count} entries with a gloss, {len(glosses_by_key)} distinct lemma keys')

    # Use only the first homonym entry's gloss, not a concatenation of all of
    # them: "creo1" (the verb "to create") and "creo2" (a proper name, a king
    # of Corinth) share a stripped key but are unrelated words, and
    # concatenating their glosses produced exactly that nonsense ("to create;
    # A king of Corinth...") for a real word in the app -- caught by checking
    # creuit's gloss on-device, not by this script's own sanity-check printout
    # alone. The first-listed homonym is reliably the common/primary sense in
    # Lewis & Short's own ordering.
    merged = {key: gloss_list[0] for key, gloss_list in glosses_by_key.items()}
    merged.update(_MANUAL_GLOSS_OVERRIDES)
    return merged


def apply_to_db(gloss_map, db_path):
    db = sqlite3.connect(db_path)
    rows = db.execute(
        "SELECT id, lemma FROM word_frequency WHERE language = 'latin'"
    ).fetchall()
    print(f'{len(rows)} Latin word_frequency rows to match against')

    matched = 0
    for row_id, lemma in rows:
        if not lemma:
            continue
        key = normalize_lemma(lemma)
        gloss = gloss_map.get(key)
        if gloss:
            db.execute('UPDATE word_frequency SET gloss = ? WHERE id = ?', (gloss, row_id))
            matched += 1
    db.commit()

    total = len(rows)
    print(f'Matched {matched}/{total} lemmas ({100.0 * matched / total:.1f}%)')
    print('\nSample matches (top 20 by frequency):')
    for row in db.execute(
        "SELECT lemma, gloss FROM word_frequency WHERE language = 'latin' "
        "ORDER BY rank LIMIT 20"
    ):
        print(' ', row)
    db.close()


if __name__ == '__main__':
    if len(sys.argv) != 3:
        print('Usage: python build_gloss.py <lat.ls.perseus-eng2.xml> <latin.db>')
        sys.exit(1)
    gloss_map = build_gloss_map(sys.argv[1])
    apply_to_db(gloss_map, sys.argv[2])
