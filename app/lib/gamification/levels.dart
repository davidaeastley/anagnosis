/// Pillar 4: a thin motivational layer on top of the real SRS/parsing
/// activity — never a substitute for it. XP itself is earned in
/// ProgressRepository (vocab reviews + correct parsing answers); this file
/// just turns a raw XP total into a level and progress-to-next-level, which
/// is pure presentation logic and kept separate so it's trivially testable.
const int kXpPerLevel = 100;

/// Level 1 starts at 0 XP; every further 100 XP is another level.
int levelForXp(int xp) => (xp ~/ kXpPerLevel) + 1;

/// XP earned within the current level (0..kXpPerLevel-1).
int xpIntoCurrentLevel(int xp) => xp % kXpPerLevel;

/// 0.0-1.0 progress toward the next level, for a progress bar.
double levelProgress(int xp) => xpIntoCurrentLevel(xp) / kXpPerLevel;
