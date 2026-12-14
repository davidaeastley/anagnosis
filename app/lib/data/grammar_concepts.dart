import 'sources.dart';

/// Hand-authored grammar/syntax concept catalog — the richer teaching
/// sequence derived from reading the app's library (Lambdin, Pratico, First
/// Hebrew Primer, Van Pelt & Pratico for Hebrew; Mounce, Wenham & Nunn,
/// Dobson for Greek; Collins and Scanlon for Latin) plus the live
/// word_frequency coverage curve in interlinear.db. Unlike [ConceptInfo]
/// (which is limited to the handful of categories the morphology parser
/// already tags per word — Hebrew's stems, Greek/Latin's tense/voice/mood),
/// most of these are structural/syntactic patterns no single word's tag can
/// capture, so they're taught via a short hand-written blurb and a couple of
/// hand-picked example sentences rather than an auto-generated parsing drill.
/// Every blurb/example below is original phrasing, not copied from any
/// source text — [sourceRefs] records which books' content/order it's
/// grounded in, for traceability, not attribution of copied text.
class GrammarConcept {
  /// Stable id, namespaced per language, e.g. "heb.construct_chains". Used
  /// as the concept_state.concept_key (prefixed, so it can never collide
  /// with an existing ConceptInfo.key like "Stem:Piel").
  final String id;
  final String language;
  final String title;

  /// 2-4 sentence orientation — enough to attempt the examples, not a full
  /// grammar-reference substitute.
  final String blurb;

  /// A couple of short illustrative examples (original phrasing or drawn
  /// from the public-domain/frequency-ranked vocab already in this app, not
  /// copied textbook sentences): (original/target text, gloss).
  final List<(String, String)> examples;

  /// The vocab-frequency rank by which a learner has enough words to make
  /// this concept's examples legible — the threshold [lessonsForLanguage]
  /// uses to decide how many vocab lessons come before this one.
  final int minVocabRank;

  /// Which library books' order/content this concept and its sequencing is
  /// grounded in — not a claim that any text was copied.
  final List<String> sourceRefs;

  /// If this concept has a matching morphologically-tagged category (e.g.
  /// Hebrew's Niphal stem, Greek's Middle voice), link it so the lesson can
  /// also offer a real-corpus parsing drill via [ParsingSource], same as
  /// Phase 10's concept review already does — kept as a bonus exercise, not
  /// a replacement for the hand-written teaching step.
  final ConceptInfo? morphologicalDrill;

  const GrammarConcept({
    required this.id,
    required this.language,
    required this.title,
    required this.blurb,
    required this.examples,
    required this.minVocabRank,
    required this.sourceRefs,
    this.morphologicalDrill,
  });

  /// Storage key for concept_state — namespaced so it can never collide with
  /// an existing ConceptInfo.key.
  String get key => 'gram:$id';
}

const List<GrammarConcept> kHebrewGrammarConcepts = [
  GrammarConcept(
    id: 'heb.alphabet_vowels',
    language: 'hebrew',
    title: 'Alphabet and vowel pointing',
    blurb: 'Hebrew is written right-to-left with 22 consonant letters; vowels are shown by small marks '
        '(niqqud) above, below, or inside a letter rather than by separate letters in the main text.',
    examples: [('בְּרֵאשִׁית', 'in the beginning'), ('שָׁלוֹם', 'peace')],
    minVocabRank: 1,
    sourceRefs: ['Lambdin ch.1', 'Pratico ch.1-2', 'First Hebrew Primer ch.1-3'],
  ),
  GrammarConcept(
    id: 'heb.noun_article_prepositions',
    language: 'hebrew',
    title: 'Noun gender/number, the definite article, and basic prepositions',
    blurb: 'Every Hebrew noun is masculine or feminine and can be singular, plural, or (for a few words) '
        'dual; "the" is a prefix (הַ) rather than a separate word, and common short prepositions '
        '(בְּ "in", לְ "to", כְּ "like") attach directly to the next word.',
    examples: [('הַמֶּלֶךְ', 'the king'), ('בַּבַּיִת', 'in the house')],
    minVocabRank: 1,
    sourceRefs: ['Lambdin ch.2-8', 'Pratico ch.3-6', 'First Hebrew Primer ch.4-6'],
  ),
  GrammarConcept(
    id: 'heb.pronouns_participle',
    language: 'hebrew',
    title: 'Independent pronouns and the participle',
    blurb: 'Independent pronouns (אֲנִי "I", הוּא "he", etc.) stand on their own as the subject of a '
        'clause; the participle describes an ongoing action or state and often doubles as "the one who..." .',
    examples: [('הוּא שׁוֹמֵר', 'he is guarding / he guards')],
    minVocabRank: 50,
    sourceRefs: ['Lambdin ch.6-8', 'Pratico ch.7-9'],
  ),
  GrammarConcept(
    id: 'heb.qal_perfect',
    language: 'hebrew',
    title: 'The Qal perfect (incl. weak roots)',
    blurb: 'The Qal perfect is Hebrew\'s basic "simple past" verb pattern; most roots follow one strong '
        'pattern, but roots with a guttural, a first-Aleph, or a third-He letter shift slightly — these '
        'are worth learning as named variants rather than one-off exceptions.',
    examples: [('כָּתַב', 'he wrote'), ('אָמַר', 'he said')],
    minVocabRank: 50,
    sourceRefs: ['Lambdin ch.9-15', 'Pratico ch.10-15', 'First Hebrew Primer ch.7'],
  ),
  GrammarConcept(
    id: 'heb.nominal_clauses',
    language: 'hebrew',
    title: 'Verbless (nominal) clauses and הָיָה',
    blurb: 'Hebrew often states "X is Y" with no verb at all — the two parts just sit side by side; '
        'הָיָה ("to be/become") is used instead mainly for past, future, or emphasis.',
    examples: [('הַמֶּלֶךְ טוֹב', 'the king is good')],
    minVocabRank: 150,
    sourceRefs: ['Lambdin ch.10', 'Pratico ch.9'],
  ),
  GrammarConcept(
    id: 'heb.construct_chains',
    language: 'hebrew',
    title: 'Construct chains',
    blurb: 'Two nouns in sequence can form a possessive-like phrase ("word of God") by putting the '
        'first noun in its "construct" form — often a shortened vowel pattern — rather than using a '
        'separate word for "of".',
    examples: [('דְּבַר הָאֱלֹהִים', 'the word of God')],
    minVocabRank: 150,
    sourceRefs: ['Lambdin ch.16-17', 'Pratico ch.11', 'First Hebrew Primer ch.9-10'],
  ),
  GrammarConcept(
    id: 'heb.pronominal_suffixes_nouns',
    language: 'hebrew',
    title: 'Pronominal suffixes on nouns',
    blurb: 'Instead of a separate possessive word ("my", "your"), Hebrew attaches a short suffix '
        'directly to the noun.',
    examples: [('סוּסִי', 'my horse'), ('סוּסְךָ', 'your horse')],
    minVocabRank: 250,
    sourceRefs: ['Lambdin ch.18-20', 'Pratico ch.16', 'First Hebrew Primer ch.15'],
  ),
  GrammarConcept(
    id: 'heb.stative_qal_imperfect',
    language: 'hebrew',
    title: 'Stative verbs and the Qal imperfect',
    blurb: 'Stative verbs describe a state rather than an action ("be heavy", "be old") and conjugate '
        'slightly differently; the Qal imperfect is used for future, habitual, or (in narrative) '
        'sequential action.',
    examples: [('יִכְתֹּב', 'he will write')],
    minVocabRank: 300,
    sourceRefs: ['Lambdin ch.21-27', 'Pratico ch.17-20'],
  ),
  GrammarConcept(
    id: 'heb.vav_consecutive',
    language: 'hebrew',
    title: 'The narrative vav-consecutive',
    blurb: 'Hebrew narrative chains verbs together with a special prefixed vav that shifts a perfect or '
        'imperfect verb\'s time reference — this single construction drives almost all biblical Hebrew '
        'storytelling.',
    examples: [('וַיֹּאמֶר', 'and he said')],
    minVocabRank: 500,
    sourceRefs: ['Lambdin ch.25', 'Pratico ch.18', 'First Hebrew Primer ch.17'],
  ),
  GrammarConcept(
    id: 'heb.weak_root_imperfects',
    language: 'hebrew',
    title: 'Weak-root imperfects',
    blurb: 'Roots whose first, middle, or last letter is a Nun, Yodh, He, or a "hollow"/doubled '
        'consonant shift the imperfect pattern in predictable, named ways.',
    examples: [('יֵלֵךְ', 'he will go')],
    minVocabRank: 850,
    sourceRefs: ['Lambdin ch.28-33', 'Pratico ch.21-23'],
  ),
  GrammarConcept(
    id: 'heb.infinitives_numbers',
    language: 'hebrew',
    title: 'Infinitive construct/absolute and the numbers 3-10',
    blurb: 'The infinitive construct is Hebrew\'s main "to do" form, often following a preposition; the '
        'infinitive absolute intensifies or continues a finite verb; cardinal numbers 3-10 agree with '
        'gender in an unusual (often "reversed") way.',
    examples: [('לִכְתֹּב', 'to write')],
    minVocabRank: 950,
    sourceRefs: ['Lambdin ch.34-36', 'Pratico ch.24-25'],
  ),
  GrammarConcept(
    id: 'heb.stem_niphal',
    language: 'hebrew',
    title: 'The Niphal stem',
    blurb: 'Niphal usually marks the passive or reflexive of the basic (Qal) action — "he was seen" '
        'rather than "he saw".',
    examples: [('נִרְאָה', 'he was seen / he appeared')],
    minVocabRank: 1100,
    sourceRefs: ['Lambdin ch.37-40', 'Pratico ch.26-27'],
    morphologicalDrill: ConceptInfo('Stem', 'Niphal'),
  ),
  GrammarConcept(
    id: 'heb.stem_piel_pual',
    language: 'hebrew',
    title: 'The Piel and Pual stems',
    blurb: 'Piel usually intensifies or makes a verb\'s action causative ("to break" → "to shatter"); '
        'Pual is Piel\'s passive counterpart.',
    examples: [('שִׁבַּר', 'he shattered')],
    minVocabRank: 1250,
    sourceRefs: ['Lambdin ch.41-43', 'Pratico ch.28-29'],
    morphologicalDrill: ConceptInfo('Stem', 'Piel'),
  ),
  GrammarConcept(
    id: 'heb.stem_hiphil_hophal',
    language: 'hebrew',
    title: 'The Hiphil and Hophal stems',
    blurb: 'Hiphil usually makes a verb causative ("to reign" → "to make reign/crown"); Hophal is '
        'Hiphil\'s passive counterpart.',
    examples: [('הִמְלִיךְ', 'he made [him] king')],
    minVocabRank: 1550,
    sourceRefs: ['Lambdin ch.44-47', 'Pratico ch.30-32'],
    morphologicalDrill: ConceptInfo('Stem', 'Hiphil'),
  ),
  GrammarConcept(
    id: 'heb.stem_hithpael',
    language: 'hebrew',
    title: 'The Hithpael stem',
    blurb: 'Hithpael usually marks a reflexive or reciprocal action — doing something to or for oneself.',
    examples: [('הִתְקַדֵּשׁ', 'he sanctified himself')],
    minVocabRank: 1850,
    sourceRefs: ['Lambdin ch.48-50', 'Pratico ch.33'],
    morphologicalDrill: ConceptInfo('Stem', 'Hithpael'),
  ),
  GrammarConcept(
    id: 'heb.object_suffixes_conditionals',
    language: 'hebrew',
    title: 'Object suffixes on verbs and conditional clauses',
    blurb: 'A pronoun object ("him", "it") can attach directly to the verb as a suffix instead of a '
        'separate word; conditional clauses are usually marked with אִם ("if").',
    examples: [('רְאִיתִיו', 'I saw him')],
    minVocabRank: 1903,
    sourceRefs: ['Lambdin ch.51-55', 'Pratico ch.34-36', 'Van Pelt & Pratico (≥10x ceiling)'],
  ),
];

const List<GrammarConcept> kGreekGrammarConcepts = [
  GrammarConcept(
    id: 'grk.alphabet_cases_article',
    language: 'greek',
    title: 'Alphabet, noun cases, and the article',
    blurb: 'Greek case endings (nominative, genitive, dative, accusative) show a noun\'s grammatical '
        'role instead of relying on word order; the article (ὁ, ἡ, τό) marks gender/case/number and '
        'often doubles as "this" or a possessive marker.',
    examples: [('ὁ λόγος', 'the word')],
    minVocabRank: 1,
    sourceRefs: ['Mounce ch.1-6', 'Wenham & Nunn ch.1-9'],
  ),
  GrammarConcept(
    id: 'grk.present_active_indicative',
    language: 'greek',
    title: 'Present active indicative',
    blurb: 'The present indicative is Greek\'s basic "I do/am doing" verb form — person and number are '
        'shown entirely by the verb ending, so a pronoun subject is optional.',
    examples: [('λέγω', 'I say'), ('λέγει', 'he/she says')],
    minVocabRank: 50,
    sourceRefs: ['Mounce ch.7-11', 'Wenham & Nunn ch.3'],
  ),
  GrammarConcept(
    id: 'grk.adjectives_pronouns',
    language: 'greek',
    title: 'Adjectives and pronouns',
    blurb: 'Adjectives agree with the noun they modify in gender, case, and number; personal, '
        'demonstrative, and relative pronouns each have their own full case pattern to learn.',
    examples: [('οὗτος ὁ ἄνθρωπος', 'this man')],
    minVocabRank: 100,
    sourceRefs: ['Mounce ch.12-16', 'Wenham & Nunn ch.10-15'],
  ),
  GrammarConcept(
    id: 'grk.remaining_active_tenses',
    language: 'greek',
    title: 'Future, imperfect, aorist, and perfect active indicative',
    blurb: 'Beyond the present, Greek marks a one-time past action (aorist), an ongoing past action '
        '(imperfect), a completed action with present relevance (perfect), and the future, each with '
        'its own stem change rather than just a different ending.',
    examples: [('ἔλυσα', 'I loosed (aorist)'), ('ἔλυον', 'I was loosing (imperfect)')],
    minVocabRank: 150,
    sourceRefs: ['Mounce ch.17-25', 'Wenham & Nunn ch.13,21-27,34'],
  ),
  GrammarConcept(
    id: 'grk.participles_infinitives',
    language: 'greek',
    title: 'Participles and infinitives',
    blurb: 'The Greek participle is a verbal adjective ("the one speaking") used constantly in NT prose '
        'for background action and circumstance; the infinitive ("to speak") fills many of the roles '
        'English uses a that-clause for.',
    examples: [('ὁ λέγων', 'the one speaking')],
    minVocabRank: 400,
    sourceRefs: ['Mounce ch.26-31', 'Wenham & Nunn ch.36'],
  ),
  GrammarConcept(
    id: 'grk.middle_passive',
    language: 'greek',
    title: 'Middle and passive voice',
    blurb: 'Middle voice shows the subject acting on or for itself; passive shows the subject receiving '
        'the action — in several tenses the two share identical forms, disambiguated only by context.',
    examples: [('λύεται', 'he is being loosed / he looses himself')],
    minVocabRank: 500,
    sourceRefs: ['Mounce ch.32-33', 'Wenham & Nunn ch.17,35'],
    morphologicalDrill: ConceptInfo('Voice', 'Passive'),
  ),
  GrammarConcept(
    id: 'grk.subjunctive_conditionals',
    language: 'greek',
    title: 'Subjunctive mood and conditional clauses',
    blurb: 'The subjunctive marks possibility, purpose ("in order that"), or exhortation rather than a '
        'plain fact; it combines with specific particles to build Greek\'s several distinct types of '
        'conditional ("if...") sentence.',
    examples: [('ἵνα λύσῃ', 'in order that he might loose')],
    minVocabRank: 650,
    sourceRefs: ['Mounce ch.34', 'Wenham & Nunn ch.38'],
    morphologicalDrill: ConceptInfo('Mood', 'Subjunctive'),
  ),
  GrammarConcept(
    id: 'grk.optative_genitive_absolute',
    language: 'greek',
    title: 'The optative mood and the genitive absolute',
    blurb: 'The optative (rare in the NT) marks a wish or a more remote possibility than the '
        'subjunctive; a genitive absolute is a free-standing participial phrase with its own subject, '
        'grammatically detached from the main clause.',
    examples: [('μὴ γένοιτο', 'may it never be')],
    minVocabRank: 1000,
    sourceRefs: ['Mounce ch.35-36', 'Wenham & Nunn ch.37,39'],
    morphologicalDrill: ConceptInfo('Mood', 'Optative'),
  ),
];

const List<GrammarConcept> kLatinGrammarConcepts = [
  GrammarConcept(
    id: 'lat.pronunciation_1st_2nd_declension',
    language: 'latin',
    title: 'Pronunciation and 1st/2nd declension nouns',
    blurb: 'Classical/ecclesiastical Latin pronunciation is largely phonetic; nouns are grouped into '
        'declensions by their case-ending pattern, and the 1st (mostly feminine, -a) and 2nd (mostly '
        'masculine/neuter, -us/-um) are the first two patterns to learn.',
    examples: [('terra', 'land, earth'), ('dominus', 'lord')],
    minVocabRank: 1,
    sourceRefs: ['Collins Units 1-5', "D'Ooge ch.1-4"],
  ),
  GrammarConcept(
    id: 'lat.present_imperfect_future_active',
    language: 'latin',
    title: 'Present, imperfect, and future active indicative',
    blurb: 'Latin\'s four conjugations each build the present system from a stem plus a set of personal '
        'endings — present ("I do"), imperfect ("I was doing"), and future ("I will do") differ mainly '
        'by a tense-marking infix.',
    examples: [('amat', 'he loves'), ('amabat', 'he was loving')],
    minVocabRank: 50,
    sourceRefs: ['Collins Units 6-11', "D'Ooge ch.5-10"],
  ),
  GrammarConcept(
    id: 'lat.3rd_declension',
    language: 'latin',
    title: '3rd declension nouns and adjectives',
    blurb: 'The 3rd declension covers nouns of all three genders with a consonant-stem pattern that '
        'doesn\'t show gender as transparently as the 1st/2nd — it has to be learned per noun.',
    examples: [('rex, regis', 'king')],
    minVocabRank: 150,
    sourceRefs: ['Collins Units 12-15', 'Allen & Greenough'],
  ),
  GrammarConcept(
    id: 'lat.perfect_system_active',
    language: 'latin',
    title: 'Perfect, pluperfect, and future-perfect active',
    blurb: 'The perfect system is built from a separate perfect stem (often unpredictable and worth '
        'memorizing per verb) plus its own set of endings, covering a completed action ("I have done" / '
        '"I did").',
    examples: [('amavit', 'he loved / has loved')],
    minVocabRank: 250,
    sourceRefs: ['Collins Units 16-19'],
  ),
  GrammarConcept(
    id: 'lat.passive_voice',
    language: 'latin',
    title: 'Passive voice (present system)',
    blurb: 'Passive voice shows the subject receiving the action rather than performing it, formed with '
        'its own set of personal endings in the present system.',
    examples: [('amatur', 'he is loved')],
    minVocabRank: 350,
    sourceRefs: ['Collins Units 20-21'],
    morphologicalDrill: ConceptInfo('Voice', 'Passive'),
  ),
  GrammarConcept(
    id: 'lat.participles',
    language: 'latin',
    title: 'Participles',
    blurb: 'Latin has a present active participle ("loving"), a perfect passive participle ("having '
        'been loved"), and a future active participle ("about to love") — each a verbal adjective '
        'agreeing with a noun.',
    examples: [('amans', 'loving'), ('amatus', 'having been loved')],
    minVocabRank: 450,
    sourceRefs: ['Collins Units 22-23'],
  ),
  GrammarConcept(
    id: 'lat.subjunctive_purpose_result',
    language: 'latin',
    title: 'Subjunctive mood: purpose and result clauses',
    blurb: 'The subjunctive marks a clause as a wish, possibility, or dependent purpose/result rather '
        'than a plain fact — "ut" clauses built on the subjunctive are extremely common in both '
        'classical and ecclesiastical Latin.',
    examples: [('ut videat', 'in order that he may see')],
    minVocabRank: 550,
    sourceRefs: ['Collins Units 24-25', 'Scanlon lessons on the subjunctive'],
    morphologicalDrill: ConceptInfo('Mood', 'Subjunctive'),
  ),
  GrammarConcept(
    id: 'lat.causal_relative_sequence',
    language: 'latin',
    title: 'Causal and characterizing-relative clauses; sequence of tenses',
    blurb: 'A subjunctive clause introduced by "cum" (since/because) or a relative pronoun describing a '
        'type/characteristic follows a fixed "sequence of tenses" rule matching its tense to the main '
        'verb\'s.',
    examples: [('cum videret', 'since/when he was seeing')],
    minVocabRank: 750,
    sourceRefs: ['Collins Units 26-27'],
  ),
  GrammarConcept(
    id: 'lat.indirect_statement',
    language: 'latin',
    title: 'Indirect statement (stages 1-3)',
    blurb: 'Reporting what someone said or thought uses an infinitive with its subject in the '
        'accusative ("he said [him to be] good") rather than English\'s "that..." clause, with the '
        'infinitive\'s tense (present/perfect/future) showing time relative to the main verb.',
    examples: [('dixit eum esse bonum', 'he said that he was good')],
    minVocabRank: 1000,
    sourceRefs: ['Collins Units 28-30'],
  ),
  GrammarConcept(
    id: 'lat.conditionals_1_2',
    language: 'latin',
    title: 'Conditional clauses (simple and future-more-vivid)',
    blurb: 'A straightforward "if...then" condition uses the indicative; a condition about a likely '
        'future situation uses the future or future-perfect in both clauses.',
    examples: [('si venit, videbit', 'if he comes, he will see')],
    minVocabRank: 1200,
    sourceRefs: ['Collins Unit 31'],
  ),
  GrammarConcept(
    id: 'lat.ablative_absolute',
    language: 'latin',
    title: 'Ablative absolute',
    blurb: 'A noun and a participle in the ablative case can stand together as a free-standing '
        '"background circumstance" phrase, detached from the main clause\'s grammar — roughly "with X '
        'having been done".',
    examples: [('urbe capta', 'the city having been captured / once the city was captured')],
    minVocabRank: 1350,
    sourceRefs: ['Collins Unit 32'],
  ),
  GrammarConcept(
    id: 'lat.indirect_statement_advanced',
    language: 'latin',
    title: 'Indirect statement (stages 4-5)',
    blurb: 'The remaining, less common infinitive-tense combinations for indirect statement, completing '
        'the system introduced earlier.',
    examples: [('dixit eum vidisse', 'he said that he had seen')],
    minVocabRank: 1600,
    sourceRefs: ['Collins Unit 33'],
  ),
  GrammarConcept(
    id: 'lat.conditionals_contrafactual',
    language: 'latin',
    title: 'Contrafactual conditionals',
    blurb: 'A condition describing something present or past that didn\'t actually happen uses the '
        'imperfect or pluperfect subjunctive in both clauses — "if he were coming" / "if he had come".',
    examples: [('si venisset, vidisset', 'if he had come, he would have seen')],
    minVocabRank: 1800,
    sourceRefs: ['Collins Unit 33'],
  ),
  GrammarConcept(
    id: 'lat.gerunds_gerundives',
    language: 'latin',
    title: 'Gerunds and gerundives',
    blurb: 'The gerund is a verbal noun ("the [act of] seeing"); the gerundive is a verbal adjective '
        'often marking obligation ("[a thing] to be seen", "must be seen").',
    examples: [('videndum est', 'it must be seen')],
    minVocabRank: 2200,
    sourceRefs: ['Collins Unit 34'],
  ),
  GrammarConcept(
    id: 'lat.greek_periphrastics',
    language: 'latin',
    title: 'Greek-derived periphrastic tenses',
    blurb: 'A handful of NT-loanword verbs borrow a Greek-style periphrastic (participle + "to be") '
        'tense pattern rather than following native Latin conjugation.',
    examples: [('erat docens', 'he was teaching')],
    minVocabRank: 2600,
    sourceRefs: ['Collins Unit 34'],
  ),
  GrammarConcept(
    id: 'lat.case_usage_summary',
    language: 'latin',
    title: 'Summary of case uses (genitive, dative, accusative, ablative)',
    blurb: 'A capstone review tying together every distinct use of each oblique case encountered across '
        'the previous units — possession, indirect object, direct object, means/manner/time, and so on.',
    examples: [('die tertia', 'on the third day (ablative of time)')],
    minVocabRank: 3000,
    sourceRefs: ['Collins Unit 35'],
  ),
];

/// The hand-authored concept catalog for [language], in teaching order.
List<GrammarConcept> grammarConceptsForLanguage(String language) => switch (language) {
      'hebrew' => kHebrewGrammarConcepts,
      'greek' => kGreekGrammarConcepts,
      'latin' => kLatinGrammarConcepts,
      _ => const [],
    };

/// A graded reading-checkpoint milestone — a specific canonical passage to
/// read once a block's vocab/grammar is in place, ordered by the difficulty
/// curve the library's graded readers actually use (Pratico's Graded Reader
/// for Hebrew; Scanlon's Gospel lessons + Collins' Luke 1-2 for Latin; simple
/// Gospel passages building to full books/epistles for Greek) rather than
/// canon order.
class ReadingMilestone {
  final String language;
  final String reference; // e.g. "Genesis 1"
  final int afterVocabRank; // place this checkpoint once vocab reaches this rank
  final String sourceRef;

  /// A short, hand-written (never textbook-copied) note on what's worth
  /// noticing in this specific passage — the same spirit as
  /// [conceptCategoryBlurb], applied to a reading checkpoint instead of a
  /// grammar category, so the passage reads as more than a bare reference.
  final String? note;

  const ReadingMilestone({
    required this.language,
    required this.reference,
    required this.afterVocabRank,
    required this.sourceRef,
    this.note,
  });
}

// References are "Book Chapter" strings, matched against ReadingSource's own
// listBooks()/bookDisplayName() at lesson-open time (see lesson_screen.dart)
// — kept here as plain canonical refs rather than a book-level/descriptive
// label, so the lookup is a simple, unambiguous display-name + chapter match.
const List<ReadingMilestone> kHebrewReadingMilestones = [
  ReadingMilestone(
    language: 'hebrew', reference: 'Genesis 1', afterVocabRank: 1000, sourceRef: "Pratico's Graded Reader",
    note: 'Watch the chain of vav-consecutive imperfects carrying the narrative forward — '
        'almost every main verb in this chapter uses it.',
  ),
  ReadingMilestone(
    language: 'hebrew', reference: 'Genesis 2', afterVocabRank: 1300, sourceRef: "Pratico's Graded Reader",
    note: 'A second, more detailed creation account, with its own vocabulary for the garden and '
        'the man/woman relationship — notice where it overlaps with chapter 1 and where it doesn\'t.',
  ),
  ReadingMilestone(
    language: 'hebrew', reference: 'Genesis 26', afterVocabRank: 1600, sourceRef: "Pratico's Graded Reader",
    note: 'Isaac repeats Abraham\'s "she is my sister" episode — good practice recognizing a Qal '
        'narrative with mostly familiar vocabulary at this vocab level.',
  ),
  ReadingMilestone(
    language: 'hebrew', reference: 'Ruth 1', afterVocabRank: 1903, sourceRef: "Pratico's Graded Reader",
    note: 'Ruth\'s prose is simpler than Genesis\'s — a good first whole-book target, and the first '
        'passage here with a named female narrator-adjacent voice (Naomi\'s speeches).',
  ),
  ReadingMilestone(
    language: 'hebrew', reference: '1 Samuel 1', afterVocabRank: 3000, sourceRef: "Pratico's Graded Reader",
    note: 'Hannah\'s prayer shifts briefly into poetic parallelism within an otherwise narrative '
        'chapter — listen for the rhythm change.',
  ),
];

const List<ReadingMilestone> kGreekReadingMilestones = [
  ReadingMilestone(
    language: 'greek', reference: 'John 1', afterVocabRank: 500, sourceRef: 'Mounce reading practice',
    note: 'The prologue (vv. 1-18) is dense and worth slowing down on; the Baptist narrative after '
        'it is much more straightforward koine prose.',
  ),
  ReadingMilestone(
    language: 'greek', reference: 'Mark 1', afterVocabRank: 1000, sourceRef: 'standard first-year reading target',
    note: 'Mark\'s Greek is the simplest of the Gospels\' — short clauses, frequent "immediately" '
        '(εὐθύς), and present-tense narration for vividness.',
  ),
  ReadingMilestone(
    language: 'greek', reference: 'Philippians 1', afterVocabRank: 2000, sourceRef: 'standard second-year reading target',
    note: 'Epistolary Greek reads differently from narrative — longer, more subordinated sentences. '
        'Paul\'s opening thanksgiving (vv. 3-11) is one long period in the original.',
  ),
  ReadingMilestone(
    language: 'greek', reference: 'Matthew 1', afterVocabRank: 2000, sourceRef: "parallel-Gospel comparison alongside Aland's Synopsis / Decker's Koine Greek Reader",
    note: 'The genealogy\'s relentless ἐγέννησεν ("begat") pattern is a free aorist-indicative drill '
        'before the birth narrative shifts back to ordinary storytelling prose.',
  ),
];

const List<ReadingMilestone> kLatinReadingMilestones = [
  ReadingMilestone(
    language: 'latin', reference: 'Luke 1', afterVocabRank: 750, sourceRef: "Scanlon's Vulgate-Gospel reading lessons",
    note: 'The angel\'s annunciation speeches are formal and formulaic — good for spotting subjunctive '
        'and imperative forms in a predictable context.',
  ),
  ReadingMilestone(
    language: 'latin', reference: 'Mark 1', afterVocabRank: 1500, sourceRef: "Collins' Unit exercises (liturgical excerpts)",
    note: 'Jerome\'s Vulgate stays close to the Greek word order here, which can read as unusually '
        'blunt Latin syntax compared to Classical prose — a useful contrast to notice.',
  ),
  ReadingMilestone(
    language: 'latin', reference: 'Luke 2', afterVocabRank: 3000, sourceRef: "Collins' Further Readings (Benedictus, Nativity)",
    note: 'The Benedictus (vv. 68-79) is liturgical Latin still recited today — if anything here '
        'sounds familiar, that\'s likely why.',
  ),
  ReadingMilestone(
    language: 'latin', reference: 'Psalms 22', afterVocabRank: 3000,
    sourceRef: "Gallup's reader, final selections (the Shepherd Psalm — Vulgate numbering, confirmed against the live corpus: Psalm 22 opens \"Dominus regit me\")",
    note: 'Hebrew poetic parallelism survives translation into Latin reasonably well here — each verse '
        'tends to restate its own idea a second way, not add a new one.',
  ),
];

List<ReadingMilestone> readingMilestonesForLanguage(String language) => switch (language) {
      'hebrew' => kHebrewReadingMilestones,
      'greek' => kGreekReadingMilestones,
      'latin' => kLatinReadingMilestones,
      _ => const [],
    };

/// A vocab-rank threshold at which a new teaching "block" starts — the
/// coarse Foundations/Year-1/Year-2/Year-3+ groupings from the curriculum
/// sketch, used only to label sections in the learn screen (not to gate
/// anything; the underlying lock is still strict lesson sequence via
/// [ProgressStore.lessonsCompletedCount]). Boundaries match where each
/// language's own concept/coverage curve settles into "no new core
/// grammar, vocabulary only" territory (see grammar_concepts.dart's own
/// catalogs and the word_frequency coverage numbers behind them).
const Map<String, List<(int minVocabRank, String label)>> kLessonBlocks = {
  'hebrew': [
    (0, 'Foundations'),
    (50, 'Year 1'),
    (1000, 'Year 2'),
    (1903, 'Year 3+ (completionist)'),
  ],
  'greek': [
    (0, 'Foundations'),
    (100, 'Year 1'),
    (1000, 'Year 2'),
    (2000, 'Year 3+ (completionist)'),
  ],
  'latin': [
    (0, 'Foundations'),
    (250, 'Year 1'),
    (1500, 'Year 2'),
    (3000, 'Year 3+ (completionist)'),
  ],
};

/// The block label for [language] at vocab-rank position [rank] (the
/// learner's cumulative vocab offset at the point a lesson appears in the
/// sequence — see [lessonsForLanguage]).
String lessonBlockLabel(String language, int rank) {
  final blocks = kLessonBlocks[language] ?? const [(0, 'Lessons')];
  var label = blocks.first.$2;
  for (final (threshold, blockLabel) in blocks) {
    if (rank >= threshold) label = blockLabel;
  }
  return label;
}
