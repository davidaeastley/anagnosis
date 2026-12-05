/// One frequency-ranked vocabulary item, as stored in the `word_frequency`
/// table of the bundled `interlinear.db` asset (see data_pipeline/build_data.py).
class VocabWord {
  final int strong;
  final String language; // 'hebrew' | 'greek'
  final String? lemma;
  final String? transliteration;
  final String? gloss;
  final int rawCount;
  final int rank;
  final double cumulativePct;

  const VocabWord({
    required this.strong,
    required this.language,
    required this.lemma,
    required this.transliteration,
    required this.gloss,
    required this.rawCount,
    required this.rank,
    required this.cumulativePct,
  });

  factory VocabWord.fromMap(Map<String, Object?> map) {
    return VocabWord(
      strong: map['strong'] as int,
      language: map['language'] as String,
      lemma: map['lemma'] as String?,
      transliteration: map['transliteration'] as String?,
      gloss: map['gloss'] as String?,
      rawCount: map['raw_count'] as int,
      rank: map['rank'] as int,
      cumulativePct: (map['cumulative_pct'] as num).toDouble(),
    );
  }
}
