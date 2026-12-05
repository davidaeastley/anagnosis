/// Decodes the raw morphology codes already embedded in Aletheia's
/// interlinear corpus (`words.json`, one `[surface, strong, morph]` triple
/// per word) into human categories for Pillar 2's parsing drills.
///
/// These are NOT guessed: every code-to-meaning mapping here was checked
/// against real occurrences in the bundled corpus (actual words whose
/// grammatical form is independently known), not just taken from
/// documentation — see the Phase 2 data-audit notes. Hebrew follows the
/// Westminster/OSHB-style morphology scheme; Greek follows the MorphGNT
/// scheme (confirmed in Aletheia's own build tooling, tools/interlinear/
/// build-il.ps1, which explicitly converts into "the app's (MorphGNT)
/// ... 8-character parse").
library;

/// One quizzable grammatical category and its correct value, e.g.
/// category "Stem", value "Qal".
class ParseCategory {
  final String name;
  final String value;
  const ParseCategory(this.name, this.value);

  @override
  bool operator ==(Object other) =>
      other is ParseCategory && other.name == name && other.value == value;

  @override
  int get hashCode => Object.hash(name, value);

  @override
  String toString() => 'ParseCategory($name: $value)';
}

/// A fully decoded word form, ready to build a parsing-drill question from:
/// which categories apply to this particular word (a noun has no "Tense"; an
/// infinitive has no "Person"), and what the correct answer is for each.
class ParsedForm {
  final String partOfSpeech;
  final List<ParseCategory> categories;
  const ParsedForm({required this.partOfSpeech, required this.categories});
}

// ---------------------------------------------------------------------------
// Hebrew
// ---------------------------------------------------------------------------

const Map<String, String> kHebrewStems = {
  'q': 'Qal',
  'N': 'Niphal',
  'p': 'Piel',
  'P': 'Pual',
  'h': 'Hiphil',
  'H': 'Hophal',
  't': 'Hithpael',
};

const Map<String, String> kHebrewAspects = {
  'p': 'Perfect',
  'w': 'Consecutive Imperfect',
  'i': 'Imperfect',
  'q': 'Consecutive Perfect',
  'v': 'Imperative',
  'j': 'Jussive',
  'h': 'Cohortative',
  'r': 'Participle',
  's': 'Passive Participle',
  'c': 'Infinitive Construct',
  'a': 'Infinitive Absolute',
};

const Map<String, String> _hebrewPerson = {'1': '1st', '2': '2nd', '3': '3rd'};
const Map<String, String> _hebrewGender = {'m': 'Masculine', 'f': 'Feminine', 'c': 'Common'};
const Map<String, String> _hebrewNumber = {'s': 'Singular', 'p': 'Plural', 'd': 'Dual'};

/// All possible answer choices per quizzable category, for building a
/// multiple-choice drill UI — one map per language, since e.g. "Gender"
/// means {Masculine, Feminine, Common} in Hebrew but {Masculine, Feminine,
/// Neuter} in Greek, and "Number" includes Dual only in Hebrew.
final Map<String, List<String>> kHebrewCategoryOptions = {
  'Stem': kHebrewStems.values.toList(),
  'Aspect': kHebrewAspects.values.toList(),
  'Person': _hebrewPerson.values.toList(),
  'Gender': _hebrewGender.values.toList(),
  'Number': _hebrewNumber.values.toList(),
};

final Map<String, List<String>> kGreekCategoryOptions = {
  'Person': _greekPerson.values.toList(),
  'Tense': _greekTense.values.toList(),
  'Voice': _greekVoice.values.toList(),
  'Mood': _greekMood.values.toList(),
  'Case': _greekCase.values.toList(),
  'Number': _greekNumber.values.toList(),
  'Gender': _greekGender.values.toList(),
  'Degree': _greekDegree.values.toList(),
};

const Set<String> _hebrewFiniteAspects = {
  'Perfect', 'Consecutive Imperfect', 'Imperfect', 'Consecutive Perfect',
  'Imperative', 'Jussive', 'Cohortative',
};
const Set<String> _hebrewParticipleAspects = {'Participle', 'Passive Participle'};
const Set<String> _hebrewNonInflectingAspects = {'Infinitive Construct', 'Infinitive Absolute'};

/// Parses one Hebrew verb morpheme segment (already split off any prefix
/// morphemes like a conjunction or preposition, and with the leading
/// language marker — 'H' or 'A' — already optionally present).
///
/// Returns null for anything this parser doesn't (yet) support: a non-verb
/// segment, or one of the long tail of rare/poetic stems beyond the 7 this
/// app teaches (matching Aletheia's own shipped parsing-guide, which only
/// documents Qal/Niphal/Piel/Pual/Hiphil/Hophal/Hithpael).
ParsedForm? parseHebrewVerb(String segment) {
  final match = RegExp(r'^[HA]?V(.)(.)(.*)$').firstMatch(segment);
  if (match == null) return null;

  final stemCode = match.group(1)!;
  final aspectCode = match.group(2)!;
  final rest = match.group(3)!;

  final stem = kHebrewStems[stemCode];
  final aspect = kHebrewAspects[aspectCode];
  if (stem == null || aspect == null) return null;

  final categories = <ParseCategory>[
    ParseCategory('Stem', stem),
    ParseCategory('Aspect', aspect),
  ];

  if (_hebrewFiniteAspects.contains(aspect)) {
    if (rest.length != 3) return null;
    final person = _hebrewPerson[rest[0]];
    final gender = _hebrewGender[rest[1]];
    final number = _hebrewNumber[rest[2]];
    if (person == null || gender == null || number == null) return null;
    categories.add(ParseCategory('Person', person));
    categories.add(ParseCategory('Gender', gender));
    categories.add(ParseCategory('Number', number));
  } else if (_hebrewParticipleAspects.contains(aspect)) {
    if (rest.length != 3) return null;
    final gender = _hebrewGender[rest[0]];
    final number = _hebrewNumber[rest[1]];
    if (gender == null || number == null) return null;
    categories.add(ParseCategory('Gender', gender));
    categories.add(ParseCategory('Number', number));
  } else if (_hebrewNonInflectingAspects.contains(aspect)) {
    if (rest.isNotEmpty) return null;
  }

  return ParsedForm(partOfSpeech: 'Verb', categories: categories);
}

// ---------------------------------------------------------------------------
// Greek
// ---------------------------------------------------------------------------

const Map<String, String> kGreekPartsOfSpeech = {
  'N-': 'Noun',
  'V-': 'Verb',
  'RA': 'Article',
  'RP': 'Personal Pronoun',
  'RD': 'Demonstrative Pronoun',
  'RR': 'Relative Pronoun',
  'RI': 'Interrogative/Indefinite Pronoun',
  'C-': 'Conjunction',
  'P-': 'Preposition',
  'A-': 'Adjective',
  'D-': 'Adverb',
  'X-': 'Particle',
  'I-': 'Interjection',
};

const Map<String, String> _greekPerson = {'1': '1st', '2': '2nd', '3': '3rd'};
const Map<String, String> _greekTense = {
  'P': 'Present', 'I': 'Imperfect', 'F': 'Future',
  'A': 'Aorist', 'X': 'Perfect', 'Y': 'Pluperfect',
};
const Map<String, String> _greekVoice = {'A': 'Active', 'M': 'Middle', 'P': 'Passive'};
const Map<String, String> _greekMood = {
  'I': 'Indicative', 'D': 'Imperative', 'S': 'Subjunctive',
  'O': 'Optative', 'N': 'Infinitive', 'P': 'Participle',
};
const Map<String, String> _greekCase = {
  'N': 'Nominative', 'V': 'Vocative', 'A': 'Accusative', 'G': 'Genitive', 'D': 'Dative',
};
const Map<String, String> _greekNumber = {'S': 'Singular', 'P': 'Plural'};
const Map<String, String> _greekGender = {'M': 'Masculine', 'F': 'Feminine', 'N': 'Neuter'};
const Map<String, String> _greekDegree = {'C': 'Comparative', 'S': 'Superlative'};

/// Parses a full Greek morph code, e.g. `"V-|2FPI-S--"` (POS, '|', then 8
/// person/tense/voice/mood/case/number/gender/degree slots, '-' = n/a).
/// Only categories that actually apply to this word (non-'-' slots) are
/// included — a noun never gets asked about Tense, an indicative verb never
/// gets asked about Case.
ParsedForm? parseGreekMorph(String code) {
  final parts = code.split('|');
  if (parts.length != 2 || parts[1].length != 8) return null;

  final pos = kGreekPartsOfSpeech[parts[0]];
  if (pos == null) return null;
  final slots = parts[1];

  final categories = <ParseCategory>[];
  void addIfPresent(String name, Map<String, String> table, String code) {
    if (code == '-') return;
    final value = table[code];
    if (value != null) categories.add(ParseCategory(name, value));
  }

  addIfPresent('Person', _greekPerson, slots[0]);
  addIfPresent('Tense', _greekTense, slots[1]);
  addIfPresent('Voice', _greekVoice, slots[2]);
  addIfPresent('Mood', _greekMood, slots[3]);
  addIfPresent('Case', _greekCase, slots[4]);
  addIfPresent('Number', _greekNumber, slots[5]);
  addIfPresent('Gender', _greekGender, slots[6]);
  addIfPresent('Degree', _greekDegree, slots[7]);

  if (categories.isEmpty) return null; // e.g. a conjunction: nothing to quiz
  return ParsedForm(partOfSpeech: pos, categories: categories);
}
