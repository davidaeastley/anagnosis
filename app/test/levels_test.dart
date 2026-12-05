import 'package:biblical_languages/gamification/levels.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('levelForXp', () {
    test('0 XP is level 1, not level 0 — a brand-new learner should feel started, not behind', () {
      expect(levelForXp(0), 1);
    });

    test('99 XP is still level 1; 100 XP is level 2', () {
      expect(levelForXp(99), 1);
      expect(levelForXp(100), 2);
    });

    test('level increases by exactly 1 every kXpPerLevel XP', () {
      expect(levelForXp(250), 3);
      expect(levelForXp(999), 10);
      expect(levelForXp(1000), 11);
    });
  });

  group('xpIntoCurrentLevel / levelProgress', () {
    test('resets to 0 right at a level boundary', () {
      expect(xpIntoCurrentLevel(100), 0);
      expect(levelProgress(100), 0.0);
    });

    test('is a fraction of the way to the next 100 otherwise', () {
      expect(xpIntoCurrentLevel(150), 50);
      expect(levelProgress(150), 0.5);
      expect(levelProgress(190), closeTo(0.9, 0.001));
    });
  });
}
