/// Decodes Latin morphology codes stored in latin.db's `words.json` arrays
/// into the same [ParseCategory]/[ParsedForm] shape morph_parser.dart uses
/// for Hebrew and Greek, so Pillar 2's parsing drills can treat Latin like a
/// third language.
///
/// Latin's corpus is stitched together from two independently-tagged
/// sources (see data_pipeline/latin/build_latin.py), so two different
/// tagging schemes show up side by side in the same `morph` column:
///   - PROIEL (hand-tagged NT): "<2-char POS>|<10-char single-letter code>",
///     e.g. "V-|3sria----i" -- confirmed against PROIEL's own
///     self-documenting <annotation> block in latin-nt.xml, and against
///     real tokens (e.g. "genuit" = V-|3sria----i = 3rd sing. perfect
///     active indicative, which is in fact what "genuit" means).
///   - LatinCy (self-tagged OT): "<UPOS>|<Universal Dependencies features>",
///     e.g. "VERB|Aspect=Perf|Mood=Ind|Number=Sing|Person=3|Tense=Past|
///     VerbForm=Fin|Voice=Act" -- confirmed against a real tagged sample
///     (data_pipeline/latin/latincy_test.txt).
/// The two are told apart by the POS token alone: PROIEL's are always
/// exactly 2 characters (Nb, V-, Ne, A-, Df, C-, ...); LatinCy's Universal
/// POS tags are never shorter than 3 (NOUN, VERB, ADP, ADJ, ...).
///
/// Both schemes put infinitive/participle/gerund/gerundive/supine under
/// what PROIEL calls "mood" (its morphology field is literally named
/// that) and LatinCy splits across its separate Mood/VerbForm features --
/// this parser folds both into one "Mood" category so a drill question
/// reads the same regardless of which source tagged the word.
library;

import 'morph_parser.dart' show ParseCategory, ParsedForm;

// ---------------------------------------------------------------------------
// Shared "answer options" lists, for multiple-choice drill UIs. Union of
// both sources' label sets.
// ---------------------------------------------------------------------------

const Map<String, String> _person = {'1': '1st', '2': '2nd', '3': '3rd'};
const Map<String, String> _number = {'s': 'Singular', 'p': 'Plural', 'd': 'Dual'};
const Map<String, String> _gender = {
  'm': 'Masculine', 'f': 'Feminine', 'n': 'Neuter',
};
const Map<String, String> _case = {
  'n': 'Nominative', 'a': 'Accusative', 'g': 'Genitive',
  'd': 'Dative', 'b': 'Ablative', 'v': 'Vocative', 'l': 'Locative',
};
const Map<String, String> _degree = {'p': 'Positive', 'c': 'Comparative', 's': 'Superlative'};
const Map<String, String> _voice = {'a': 'Active', 'p': 'Passive'};
const Map<String, String> _mood = {
  'i': 'Indicative', 's': 'Subjunctive', 'm': 'Imperative',
  'inf': 'Infinitive', 'part': 'Participle', 'ger': 'Gerund',
  'gdv': 'Gerundive', 'sup': 'Supine',
};
const Map<String, String> _tense = {
  'pres': 'Present', 'impf': 'Imperfect', 'perf': 'Perfect',
  'plup': 'Pluperfect', 'fut': 'Future', 'futperf': 'Future Perfect',
};

final Map<String, List<String>> kLatinCategoryOptions = {
  'Person': _person.values.toSet().toList(),
  'Number': _number.values.toSet().toList(),
  'Tense': _tense.values.toSet().toList(),
  'Mood': _mood.values.toSet().toList(),
  'Voice': _voice.values.toSet().toList(),
  'Gender': _gender.values.toSet().toList(),
  'Case': _case.values.toSet().toList(),
  'Degree': _degree.values.toSet().toList(),
};

const Map<String, String> kLatinPartsOfSpeechProiel = {
  'A-': 'Adjective', 'Df': 'Adverb', 'S-': 'Article', 'Ma': 'Numeral',
  'Mo': 'Numeral', 'Nb': 'Noun', 'Ne': 'Proper Noun', 'C-': 'Conjunction',
  'G-': 'Conjunction', 'Pd': 'Pronoun', 'Px': 'Pronoun', 'Pi': 'Pronoun',
  'Pp': 'Pronoun', 'Pk': 'Pronoun', 'Ps': 'Pronoun', 'Pt': 'Pronoun',
  'Pc': 'Pronoun', 'Pr': 'Pronoun', 'Du': 'Adverb', 'Dq': 'Adverb',
  'R-': 'Preposition', 'Py': 'Quantifier', 'V-': 'Verb', 'N-': 'Infinitive Marker',
  'F-': 'Foreign Word', 'I-': 'Interjection', 'X-': 'Unassigned',
};

const Map<String, String> kLatinPartsOfSpeechLatincy = {
  'NOUN': 'Noun', 'PROPN': 'Proper Noun', 'VERB': 'Verb', 'AUX': 'Auxiliary Verb',
  'ADJ': 'Adjective', 'ADV': 'Adverb', 'PRON': 'Pronoun', 'DET': 'Determiner',
  'ADP': 'Preposition', 'CCONJ': 'Conjunction', 'SCONJ': 'Conjunction',
  'NUM': 'Numeral', 'PART': 'Particle', 'INTJ': 'Interjection', 'X': 'Unassigned',
};

// ---------------------------------------------------------------------------
// PROIEL: "<2-char POS>|<10-char code>" -- fields in fixed order (confirmed
// against latin-nt.xml's own <annotation><morphology> block): person,
// number, tense, mood, voice, gender, case, degree, strength, inflection.
// '-' means "not applicable"; strength/inflection aren't quizzable categories.
// ---------------------------------------------------------------------------

const Map<String, String> _proielTense = {
  'p': 'Present', 'i': 'Imperfect', 'r': 'Perfect', 's': 'Perfect',
  'a': 'Perfect', 'u': 'Past', 'l': 'Pluperfect', 'f': 'Future', 't': 'Future Perfect',
};
const Map<String, String> _proielMood = {
  'i': 'Indicative', 's': 'Subjunctive', 'm': 'Imperative', 'o': 'Optative',
  'n': 'Infinitive', 'p': 'Participle', 'd': 'Gerund', 'g': 'Gerundive', 'u': 'Supine',
};
const Map<String, String> _proielVoice = {'a': 'Active', 'm': 'Middle', 'p': 'Passive'};
const Map<String, String> _proielGender = {'m': 'Masculine', 'f': 'Feminine', 'n': 'Neuter'};
const Map<String, String> _proielCase = {
  'n': 'Nominative', 'a': 'Accusative', 'g': 'Genitive', 'd': 'Dative',
  'b': 'Ablative', 'i': 'Instrumental', 'l': 'Locative', 'v': 'Vocative',
};
const Map<String, String> _proielDegree = {'p': 'Positive', 'c': 'Comparative', 's': 'Superlative'};

ParsedForm? _parseProiel(String pos, String morph) {
  final posName = kLatinPartsOfSpeechProiel[pos];
  if (posName == null || morph.length != 10) return null;

  final categories = <ParseCategory>[];
  void addIfPresent(String name, Map<String, String> table, String code) {
    if (code == '-' || code == 'x') return;
    final value = table[code];
    if (value != null) categories.add(ParseCategory(name, value));
  }

  addIfPresent('Person', _person, morph[0]);
  addIfPresent('Number', _number, morph[1]);
  addIfPresent('Tense', _proielTense, morph[2]);
  addIfPresent('Mood', _proielMood, morph[3]);
  addIfPresent('Voice', _proielVoice, morph[4]);
  addIfPresent('Gender', _proielGender, morph[5]);
  addIfPresent('Case', _proielCase, morph[6]);
  addIfPresent('Degree', _proielDegree, morph[7]);

  if (categories.isEmpty) return null;
  return ParsedForm(partOfSpeech: posName, categories: categories);
}

// ---------------------------------------------------------------------------
// LatinCy: "<UPOS>|<Feature=Value|Feature=Value|...>" (Universal
// Dependencies). Tense+Aspect are combined into one Latin-style "Tense"
// label; Mood+VerbForm are combined into one "Mood" label, matching
// PROIEL's single mood field above.
// ---------------------------------------------------------------------------

const Map<String, String> _udCase = {
  'Nom': 'Nominative', 'Acc': 'Accusative', 'Gen': 'Genitive',
  'Dat': 'Dative', 'Abl': 'Ablative', 'Voc': 'Vocative', 'Loc': 'Locative',
};
const Map<String, String> _udGender = {'Masc': 'Masculine', 'Fem': 'Feminine', 'Neut': 'Neuter'};
const Map<String, String> _udNumber = {'Sing': 'Singular', 'Plur': 'Plural'};
const Map<String, String> _udVoice = {'Act': 'Active', 'Pass': 'Passive'};
const Map<String, String> _udDegree = {'Pos': 'Positive', 'Cmp': 'Comparative', 'Sup': 'Superlative'};
const Map<String, String> _udMoodFinite = {'Ind': 'Indicative', 'Sub': 'Subjunctive', 'Imp': 'Imperative'};
const Map<String, String> _udVerbFormMood = {
  'Inf': 'Infinitive', 'Part': 'Participle', 'Ger': 'Gerund',
  'Gdv': 'Gerundive', 'Sup': 'Supine',
};

String? _udTense(Map<String, String> feats) {
  final tense = feats['Tense'];
  final aspect = feats['Aspect'];
  if (tense == 'Pres') return 'Present';
  if (tense == 'Fut') return aspect == 'Perf' ? 'Future Perfect' : 'Future';
  if (tense == 'Past' || tense == 'Pqp') {
    if (aspect == 'Perf') return tense == 'Pqp' ? 'Pluperfect' : 'Perfect';
    if (aspect == 'Imp') return 'Imperfect';
    return 'Past';
  }
  return null;
}

String? _udMood(Map<String, String> feats) {
  final verbForm = feats['VerbForm'];
  if (verbForm != null && _udVerbFormMood.containsKey(verbForm)) {
    return _udVerbFormMood[verbForm];
  }
  final mood = feats['Mood'];
  if (mood != null) return _udMoodFinite[mood];
  return null;
}

ParsedForm? _parseLatincy(String pos, String morph) {
  final posName = kLatinPartsOfSpeechLatincy[pos];
  if (posName == null) return null;

  final feats = <String, String>{};
  if (morph.isNotEmpty) {
    for (final pair in morph.split('|')) {
      final eq = pair.indexOf('=');
      if (eq > 0) feats[pair.substring(0, eq)] = pair.substring(eq + 1);
    }
  }

  final categories = <ParseCategory>[];
  final person = feats['Person'];
  if (person != null && _person.containsKey(person)) {
    categories.add(ParseCategory('Person', _person[person]!));
  }
  final number = feats['Number'];
  if (number != null && _udNumber.containsKey(number)) {
    categories.add(ParseCategory('Number', _udNumber[number]!));
  }
  final tense = _udTense(feats);
  if (tense != null) categories.add(ParseCategory('Tense', tense));
  final mood = _udMood(feats);
  if (mood != null) categories.add(ParseCategory('Mood', mood));
  final voice = feats['Voice'];
  if (voice != null && _udVoice.containsKey(voice)) {
    categories.add(ParseCategory('Voice', _udVoice[voice]!));
  }
  final gender = feats['Gender'];
  if (gender != null && _udGender.containsKey(gender)) {
    categories.add(ParseCategory('Gender', _udGender[gender]!));
  }
  final grammCase = feats['Case'];
  if (grammCase != null && _udCase.containsKey(grammCase)) {
    categories.add(ParseCategory('Case', _udCase[grammCase]!));
  }
  final degree = feats['Degree'];
  if (degree != null && degree != 'Pos' && _udDegree.containsKey(degree)) {
    categories.add(ParseCategory('Degree', _udDegree[degree]!));
  }

  if (categories.isEmpty) return null;
  return ParsedForm(partOfSpeech: posName, categories: categories);
}

/// Parses one Latin morph code from latin.db's `words.json`, e.g.
/// `"V-|3sria----i"` (PROIEL) or `"VERB|Mood=Ind|Tense=Past|..."` (LatinCy).
/// Returns null for punctuation, un-parseable codes, or words with nothing
/// quizzable (e.g. an indeclinable conjunction) -- same convention as
/// [parseGreekMorph] in morph_parser.dart.
ParsedForm? parseLatinMorph(String code) {
  final bar = code.indexOf('|');
  if (bar < 0) return null;
  final pos = code.substring(0, bar);
  final morph = code.substring(bar + 1);

  return pos.length == 2 ? _parseProiel(pos, morph) : _parseLatincy(pos, morph);
}
