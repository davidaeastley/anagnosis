/// FSRS (Free Spaced Repetition Scheduler) v4.5 — the algorithm behind modern
/// Anki. Chosen deliberately over a fixed-interval ladder: competitor apps in
/// this space (Ginoskos specifically) use a hardcoded time+repeat-count
/// schedule with no per-item difficulty model, which is the gap this app is
/// meant to close.
///
/// Reference: https://github.com/open-spaced-repetition/fsrs4anki (v4.5 spec).
/// Parameter values below are FSRS-4.5's published defaults, not tuned on our
/// own review data (there isn't any yet) — revisit once real review logs exist.
library;

import 'dart:math';

enum Rating { again, hard, good, easy }

enum CardState { newCard, learning, review, relearning }

/// FSRS-4.5 default weights (17 parameters), as published by the
/// open-spaced-repetition project.
const List<double> kDefaultWeights = [
  0.4, 0.6, 2.4, 5.8, 4.93, 0.94, 0.86, 0.01, 1.49, 0.14,
  0.94, 2.18, 0.05, 0.34, 1.26, 0.29, 2.61,
];

const double _decay = -0.5;
final double _factor = pow(0.9, 1 / _decay) - 1; // = 19/81 ≈ 0.234568

double _clampDifficulty(double d) => d.clamp(1.0, 10.0);

/// Immutable scheduling state for one card (one vocabulary item).
class CardMemory {
  final double stability;
  final double difficulty;
  final CardState state;
  final int reps;
  final int lapses;

  const CardMemory({
    required this.stability,
    required this.difficulty,
    required this.state,
    this.reps = 0,
    this.lapses = 0,
  });

  /// A brand-new card has no stability/difficulty yet.
  factory CardMemory.fresh() => const CardMemory(
        stability: 0,
        difficulty: 0,
        state: CardState.newCard,
      );

  CardMemory copyWith({
    double? stability,
    double? difficulty,
    CardState? state,
    int? reps,
    int? lapses,
  }) {
    return CardMemory(
      stability: stability ?? this.stability,
      difficulty: difficulty ?? this.difficulty,
      state: state ?? this.state,
      reps: reps ?? this.reps,
      lapses: lapses ?? this.lapses,
    );
  }
}

/// Result of grading a review: the card's new memory state plus when it's due next.
class ReviewResult {
  final CardMemory memory;
  final Duration nextInterval;
  final DateTime dueAt;

  const ReviewResult({
    required this.memory,
    required this.nextInterval,
    required this.dueAt,
  });
}

class Fsrs {
  final List<double> weights;

  /// The retention rate the scheduler aims to keep each card above.
  /// 0.9 is FSRS's own recommended default.
  final double desiredRetention;

  const Fsrs({
    this.weights = kDefaultWeights,
    this.desiredRetention = 0.9,
  });

  /// Retrievability: probability of recall after [elapsedDays] given [stability].
  double retrievability(double elapsedDays, double stability) {
    if (stability <= 0) return 0;
    return pow(1 + _factor * elapsedDays / stability, _decay).toDouble();
  }

  /// Days until retrievability drops to [desiredRetention], given [stability].
  double _intervalForStability(double stability) {
    return (stability / _factor) *
        (pow(desiredRetention, 1 / _decay) - 1);
  }

  double _initialStability(Rating rating) => weights[rating.index];

  double _initialDifficulty(Rating rating) {
    final d = weights[4] - (rating.index - 2) * weights[5];
    return _clampDifficulty(d);
  }

  double _nextDifficulty(double difficulty, Rating rating) {
    final easyD0 = _initialDifficulty(Rating.easy);
    final delta = difficulty - weights[6] * (rating.index - 2);
    final reverted = weights[7] * easyD0 + (1 - weights[7]) * delta;
    return _clampDifficulty(reverted);
  }

  double _nextStabilityOnRecall(
    double stability,
    double difficulty,
    double retrievability,
    Rating rating,
  ) {
    final hardPenalty = rating == Rating.hard ? weights[15] : 1.0;
    final easyBonus = rating == Rating.easy ? weights[16] : 1.0;
    final growth = exp(weights[8]) *
            (11 - difficulty) *
            pow(stability, -weights[9]) *
            (exp(weights[10] * (1 - retrievability)) - 1) *
            hardPenalty *
            easyBonus +
        1;
    return stability * growth;
  }

  double _nextStabilityOnLapse(
    double stability,
    double difficulty,
    double retrievability,
  ) {
    return weights[11] *
        pow(difficulty, -weights[12]) *
        (pow(stability + 1, weights[13]) - 1) *
        exp(weights[14] * (1 - retrievability));
  }

  /// Grades a review and returns the card's updated memory + next due date.
  ///
  /// [elapsedDays] is the time since the card was last reviewed (0 for a
  /// brand-new card). [now] defaults to [DateTime.now] and exists as a
  /// parameter so tests can be deterministic.
  ReviewResult grade(
    CardMemory memory,
    Rating rating, {
    double elapsedDays = 0,
    DateTime? now,
  }) {
    final at = now ?? DateTime.now();

    if (memory.state == CardState.newCard) {
      final stability = _initialStability(rating);
      final difficulty = _initialDifficulty(rating);
      final nextState =
          rating == Rating.again ? CardState.learning : CardState.review;
      final interval = _intervalForStability(stability);
      final updated = memory.copyWith(
        stability: stability,
        difficulty: difficulty,
        state: nextState,
        reps: 1,
      );
      return ReviewResult(
        memory: updated,
        nextInterval: _daysToDuration(interval),
        dueAt: at.add(_daysToDuration(interval)),
      );
    }

    final r = retrievability(elapsedDays, memory.stability);
    final newDifficulty = _nextDifficulty(memory.difficulty, rating);

    double newStability;
    CardState newState;
    int newLapses = memory.lapses;
    if (rating == Rating.again) {
      newStability = _nextStabilityOnLapse(memory.stability, memory.difficulty, r);
      newState = CardState.relearning;
      newLapses += 1;
    } else {
      newStability = _nextStabilityOnRecall(
        memory.stability,
        memory.difficulty,
        r,
        rating,
      );
      newState = CardState.review;
    }

    final interval = _intervalForStability(newStability);
    final updated = memory.copyWith(
      stability: newStability,
      difficulty: newDifficulty,
      state: newState,
      reps: memory.reps + 1,
      lapses: newLapses,
    );
    return ReviewResult(
      memory: updated,
      nextInterval: _daysToDuration(interval),
      dueAt: at.add(_daysToDuration(interval)),
    );
  }

  Duration _daysToDuration(double days) {
    final clamped = days.clamp(1.0 / 1440, 36500.0); // floor at 1 minute, cap at 100y
    return Duration(seconds: (clamped * 86400).round());
  }
}
