/// Phase 12: study plans — two deliberately different tracks rather than one
/// compromise design, since the two kinds of learner this is for actually
/// want different things:
///   A ([StudyPlanMode.targetDate]) is for someone preparing for a deadline
///     (an exam, a trip, a reading group) — "get me to Year 2 by June."
///   B ([StudyPlanMode.volume]) is for the more typical learner, who cares
///     less about a finish line and more about keeping up a sustainable
///     weekly habit — "N lessons a week, every week."
/// Both read from the same underlying data (lessonsForLanguage, the block
/// catalog, and a new per-lesson completion log) rather than inventing a
/// separate tracking mechanism.
library;

enum StudyPlanMode { targetDate, volume }

class StudyPlan {
  final StudyPlanMode mode;

  /// Track A only: the block label (see kLessonBlocks) the learner wants to
  /// have fully started by [targetDate] — "reach Year 2" means "complete
  /// every lesson before Year 2's first lesson."
  final String? targetBlockLabel;

  /// Track A only: the deadline.
  final DateTime? targetDate;

  /// Track B only: how many lessons per week the learner wants to sustain.
  final int? lessonsPerWeek;

  const StudyPlan.targetDate({required this.targetBlockLabel, required this.targetDate})
      : mode = StudyPlanMode.targetDate,
        lessonsPerWeek = null;

  const StudyPlan.volume({required this.lessonsPerWeek})
      : mode = StudyPlanMode.volume,
        targetBlockLabel = null,
        targetDate = null;

  Map<String, Object?> toJson() => {
        'mode': mode.name,
        'targetBlockLabel': targetBlockLabel,
        'targetDate': targetDate?.toIso8601String(),
        'lessonsPerWeek': lessonsPerWeek,
      };

  static StudyPlan? fromJson(Map<String, Object?> json) {
    StudyPlanMode? mode;
    for (final m in StudyPlanMode.values) {
      if (m.name == json['mode']) mode = m;
    }
    if (mode == null) return null;
    return switch (mode) {
      StudyPlanMode.targetDate => (json['targetBlockLabel'] is String && json['targetDate'] is String)
          ? StudyPlan.targetDate(
              targetBlockLabel: json['targetBlockLabel'] as String,
              targetDate: DateTime.parse(json['targetDate'] as String),
            )
          : null,
      StudyPlanMode.volume =>
        (json['lessonsPerWeek'] is int) ? StudyPlan.volume(lessonsPerWeek: json['lessonsPerWeek'] as int) : null,
    };
  }
}

/// The computed state of a [StudyPlan] right now — pure data, built by
/// [computeStudyPlanProgress] so the math stays in one testable place rather
/// than scattered across widgets.
class StudyPlanProgress {
  final StudyPlanMode mode;

  // Track A fields.
  final int? lessonsRemaining;
  final int? daysRemaining;
  final double? requiredLessonsPerWeek;
  final double? actualLessonsPerWeek;
  final bool? onTrack;

  // Track B fields.
  final int? completionsThisWeek;
  final int? weeklyTarget;
  final bool? metThisWeek;

  const StudyPlanProgress.targetDate({
    required this.lessonsRemaining,
    required this.daysRemaining,
    required this.requiredLessonsPerWeek,
    required this.actualLessonsPerWeek,
    required this.onTrack,
  })  : mode = StudyPlanMode.targetDate,
        completionsThisWeek = null,
        weeklyTarget = null,
        metThisWeek = null;

  const StudyPlanProgress.volume({
    required this.completionsThisWeek,
    required this.weeklyTarget,
    required this.metThisWeek,
  })  : mode = StudyPlanMode.volume,
        lessonsRemaining = null,
        daysRemaining = null,
        requiredLessonsPerWeek = null,
        actualLessonsPerWeek = null,
        onTrack = null;
}

/// Computes where a plan stands right now.
///
/// [lessonsCompleted] is the learner's current sequential progress (see
/// ProgressStore.lessonsCompletedCount). [targetLessonIndex] (track A only)
/// is the lesson index the target block begins at — see
/// lessonIndexWhereBlockBegins. [recentCompletions] (track A only) should be
/// every lesson-completion timestamp from roughly the last two weeks, used
/// to estimate the learner's actual current pace. [completionsThisWeek]
/// (track B only) is how many lessons were completed since the start of the
/// current week.
StudyPlanProgress computeStudyPlanProgress({
  required StudyPlan plan,
  required int lessonsCompleted,
  int? targetLessonIndex,
  List<DateTime> recentCompletions = const [],
  int completionsThisWeek = 0,
  DateTime? now,
}) {
  final at = now ?? DateTime.now();
  switch (plan.mode) {
    case StudyPlanMode.targetDate:
      final remaining = ((targetLessonIndex ?? lessonsCompleted) - lessonsCompleted).clamp(0, 1 << 30);
      final daysLeft = plan.targetDate!.difference(at).inDays;
      // recentCompletions is expected to span ~14 days; halve its count for a
      // weekly rate. An empty/short window just reads as "no pace data yet"
      // (0/week) rather than crashing on division — a learner's first week
      // on a plan has nothing to extrapolate from.
      final actualPerWeek = recentCompletions.length / 2.0;
      final requiredPerWeek = remaining == 0
          ? 0.0
          : daysLeft <= 0
              ? double.infinity
              : remaining / (daysLeft / 7.0);
      final onTrack = remaining == 0 || (daysLeft > 0 && actualPerWeek >= requiredPerWeek);
      return StudyPlanProgress.targetDate(
        lessonsRemaining: remaining,
        daysRemaining: daysLeft,
        requiredLessonsPerWeek: requiredPerWeek,
        actualLessonsPerWeek: actualPerWeek,
        onTrack: onTrack,
      );
    case StudyPlanMode.volume:
      final target = plan.lessonsPerWeek ?? 0;
      return StudyPlanProgress.volume(
        completionsThisWeek: completionsThisWeek,
        weeklyTarget: target,
        metThisWeek: completionsThisWeek >= target,
      );
  }
}
