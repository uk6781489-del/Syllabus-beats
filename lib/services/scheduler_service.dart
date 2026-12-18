import '../data/database.dart';
import '../models/schedule_settings.dart';

/// Immutable result of a scheduling pass.
class ScheduleResult {
  final bool isScheduleOverloaded;

  /// Map of topic-id → normalized local date (YYYY-MM-DD 00:00:00).
  final Map<int, DateTime> assignments;

  const ScheduleResult({
    required this.isScheduleOverloaded,
    required this.assignments,
  });
}

/// Pure-Dart deterministic backward-scheduling + spaced-repetition engine.
/// No Flutter, no DB, no notification deps — unit-testable in isolation.
class SchedulerService {
  // ── Date helpers ──────────────────────────────────────────────

  /// Strip time; enforce midnight local time.
  static DateTime normalizeDate(DateTime d) => DateTime(d.year, d.month, d.day);

  /// Today at local midnight.
  static DateTime today() => normalizeDate(DateTime.now());

  static DateTime tomorrow() => normalizeDate(DateTime.now())
      .add(const Duration(days: 1));

  // ── Core recalculation ────────────────────────────────────────

  /// Recompute `assignedDate` for all unfinished topics.
  ///
  /// * Reviews (`revisionStage > 0`) keep their target date but roll
  ///   overdue reviews forward to [startDate].
  /// * Fresh / partial topics (`revisionStage == 0`) are sorted by
  ///   Partial-first → yield ASC → id ASC and distributed from
  ///   `startDate` up to `examDate − revisionBufferPercent`, skipping
  ///   `catchUpWeekday`. If more topics than slots exist, they are
  ///   evenly distributed across active study days and the returned
  ///   flag is `true` so the UI can show a gentle pacing tip.
  static ScheduleResult recalculateSchedule({
    required List<Topic> topics,
    required ScheduleSettings settings,
    required DateTime startDate,
  }) {
    final today = normalizeDate(startDate);
    final examDate = normalizeDate(settings.examDate);
    final assignments = <int, DateTime>{};

    // 1. Partition
    final reviews = <Topic>[];
    final newTopics = <Topic>[];
    for (final t in topics) {
      if (t.status == 2) continue; // already mastered
      if (t.revisionStage > 0) {
        reviews.add(t);
      } else {
        if (settings.panicMode && t.yieldLevel == 3) continue;
        newTopics.add(t);
      }
    }

    // 2. Reviews — keep target date, roll overdue to `today`
    for (final r in reviews) {
      final raw = r.assignedDate == null ? today : normalizeDate(r.assignedDate!);
      assignments[r.id] = raw.isBefore(today) ? today : raw;
    }

    // 3. Sort fresh/partial
    newTopics.sort((a, b) {
      final aPartial = a.status == 1 ? 0 : 1;
      final bPartial = b.status == 1 ? 0 : 1;
      if (aPartial != bPartial) return aPartial.compareTo(bPartial);
      if (a.yieldLevel != b.yieldLevel) {
        return a.yieldLevel.compareTo(b.yieldLevel);
      }
      return a.id.compareTo(b.id);
    });

    // 4. Degenerate case: exam already passed or is today → all-in.
    if (!examDate.isAfter(today)) {
      for (final t in newTopics) {
        assignments[t.id] = today;
      }
      return ScheduleResult(
        isScheduleOverloaded: newTopics.isNotEmpty,
        assignments: assignments,
      );
    }

    // 5. Compute the new-topic horizon (revision buffer).
    final totalDays = examDate.difference(today).inDays;
    final bufferDays = (totalDays * settings.revisionBufferPercent).round();
    final newTopicDeadline = examDate.subtract(Duration(days: bufferDays));

    // 6. Build the active study-day list (skip catch-up weekday).
    final activeDays = <DateTime>[];
    var cursor = today;
    while (!cursor.isAfter(newTopicDeadline)) {
      if (settings.catchUpWeekday == 0 ||
          cursor.weekday != settings.catchUpWeekday) {
        activeDays.add(cursor);
      }
      cursor = cursor.add(const Duration(days: 1));
    }

    if (activeDays.isEmpty) {
      for (final t in newTopics) {
        assignments[t.id] = today;
      }
      return ScheduleResult(
        isScheduleOverloaded: newTopics.isNotEmpty,
        assignments: assignments,
      );
    }

    // 7. First pass — fill each day up to the daily new-topic cap.
    var idx = 0;
    for (final day in activeDays) {
      if (idx >= newTopics.length) break;
      for (var i = 0; i < settings.dailyNewTopicCap && idx < newTopics.length;
          i++) {
        assignments[newTopics[idx].id] = day;
        idx++;
      }
    }

    // 8. Second pass — overflow distributed evenly across active days.
    var overloaded = false;
    if (idx < newTopics.length) {
      overloaded = true;
      var dayIdx = 0;
      for (var i = idx; i < newTopics.length; i++) {
        assignments[newTopics[i].id] = activeDays[dayIdx % activeDays.length];
        dayIdx++;
      }
    }

    return ScheduleResult(
      isScheduleOverloaded: overloaded,
      assignments: assignments,
    );
  }

  // ── Triage transitions ────────────────────────────────────────

  /// "Done" transition. Returns the new row values. Pure — caller persists.
  ///
  /// Stage 0 → 1 (+3d), 1 → 2 (+7d), 2 → 3 (+21d), ≥3 → mastered.
  /// Next review is clamped to `examDate − 1 day`.
  static TriageOutcome doneOutcome({
    required Topic topic,
    required DateTime now,
    required DateTime examDate,
  }) {
    final today = normalizeDate(now);
    final exam = normalizeDate(examDate);
    DateTime clamp(DateTime d) {
      final max = exam.subtract(const Duration(days: 1));
      return d.isAfter(max) ? max : d;
    }

    switch (topic.revisionStage) {
      case 0:
        return TriageOutcome(
          status: 0,
          revisionStage: 1,
          assignedDate: clamp(today.add(const Duration(days: 3))),
          completedAt: topic.completedAt,
        );
      case 1:
        return TriageOutcome(
          status: 0,
          revisionStage: 2,
          assignedDate: clamp(today.add(const Duration(days: 7))),
          completedAt: topic.completedAt,
        );
      case 2:
        return TriageOutcome(
          status: 0,
          revisionStage: 3,
          assignedDate: clamp(today.add(const Duration(days: 21))),
          completedAt: topic.completedAt,
        );
      default:
        return TriageOutcome(
          status: 2,
          revisionStage: topic.revisionStage,
          assignedDate: null,
          completedAt: now,
        );
    }
  }

  /// "Partial" transition — status=1, assignedDate=tomorrow.
  static TriageOutcome partialOutcome({
    required Topic topic,
    required DateTime now,
  }) {
    return TriageOutcome(
      status: 1,
      revisionStage: topic.revisionStage,
      assignedDate: normalizeDate(now).add(const Duration(days: 1)),
      completedAt: topic.completedAt,
    );
  }

  /// "Carry Over" transition — status=0, assignedDate=null.
  static TriageOutcome carryOverOutcome({required Topic topic}) {
    return TriageOutcome(
      status: 0,
      revisionStage: topic.revisionStage,
      assignedDate: null,
      completedAt: topic.completedAt,
    );
  }
}

/// Plain value object describing the row-values after a triage transition.
class TriageOutcome {
  final int status;
  final int revisionStage;
  final DateTime? assignedDate;
  final DateTime? completedAt;

  const TriageOutcome({
    required this.status,
    required this.revisionStage,
    required this.assignedDate,
    required this.completedAt,
  });
}
