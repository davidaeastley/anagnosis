import 'package:biblical_languages/srs/fsrs.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Fsrs', () {
    test('first review with Good gives an interval equal to initial stability in days', () {
      // Known property of FSRS at desiredRetention=0.9: the first interval
      // (in days) numerically equals the initial stability S0, because the
      // retention target cancels the decay/factor constants exactly.
      final fsrs = Fsrs();
      final fresh = CardMemory.fresh();
      final now = DateTime(2026, 1, 1);

      final result = fsrs.grade(fresh, Rating.good, now: now);

      expect(result.memory.state, CardState.review);
      expect(result.memory.stability, closeTo(kDefaultWeights[2], 1e-9));
      final days = result.nextInterval.inSeconds / 86400;
      expect(days, closeTo(kDefaultWeights[2], 0.01));
    });

    test('Again on a new card moves it to learning, not review', () {
      final fsrs = Fsrs();
      final result = fsrs.grade(CardMemory.fresh(), Rating.again);
      expect(result.memory.state, CardState.learning);
    });

    test('Easy produces a longer interval than Good on first review', () {
      final fsrs = Fsrs();
      final good = fsrs.grade(CardMemory.fresh(), Rating.good);
      final easy = fsrs.grade(CardMemory.fresh(), Rating.easy);
      expect(easy.nextInterval, greaterThan(good.nextInterval));
    });

    test('Hard produces a shorter interval than Good on first review', () {
      final fsrs = Fsrs();
      final good = fsrs.grade(CardMemory.fresh(), Rating.good);
      final hard = fsrs.grade(CardMemory.fresh(), Rating.hard);
      expect(hard.nextInterval, lessThan(good.nextInterval));
    });

    test('repeated successful reviews grow stability (interval lengthens)', () {
      final fsrs = Fsrs();
      var memory = CardMemory.fresh();
      var result = fsrs.grade(memory, Rating.good);
      memory = result.memory;
      final firstInterval = result.nextInterval;

      // Review again at exactly the scheduled due date (elapsed == interval).
      final elapsedDays = firstInterval.inSeconds / 86400;
      result = fsrs.grade(memory, Rating.good, elapsedDays: elapsedDays);

      expect(result.memory.stability, greaterThan(memory.stability));
      expect(result.nextInterval, greaterThan(firstInterval));
    });

    test('a lapse (Again) after review drops the card into relearning and increments lapses', () {
      final fsrs = Fsrs();
      var result = fsrs.grade(CardMemory.fresh(), Rating.good);
      final afterFirstReview = result.memory;

      result = fsrs.grade(afterFirstReview, Rating.again, elapsedDays: 2);

      expect(result.memory.state, CardState.relearning);
      expect(result.memory.lapses, 1);
    });

    test('retrievability decays toward 0 as elapsed time grows, and is ~desiredRetention at the scheduled interval', () {
      final fsrs = Fsrs();
      const stability = 10.0;

      final atZero = fsrs.retrievability(0, stability);
      final atModerate = fsrs.retrievability(1000, stability);
      final atFar = fsrs.retrievability(10000, stability);
      expect(atZero, closeTo(1.0, 1e-9));
      expect(atModerate, lessThan(atZero));
      expect(atFar, lessThan(atModerate));
      expect(atFar, lessThan(0.1));

      // At t == stability (desiredRetention=0.9's defining property), R should be ~0.9.
      final atStability = fsrs.retrievability(stability, stability);
      expect(atStability, closeTo(0.9, 0.01));
    });

    test('difficulty stays within the documented [1,10] bound across many Again ratings', () {
      final fsrs = Fsrs();
      var memory = CardMemory.fresh();
      var result = fsrs.grade(memory, Rating.again);
      memory = result.memory;
      for (var i = 0; i < 20; i++) {
        result = fsrs.grade(memory, Rating.again, elapsedDays: 1);
        memory = result.memory;
        expect(memory.difficulty, inInclusiveRange(1.0, 10.0));
      }
    });
  });
}
