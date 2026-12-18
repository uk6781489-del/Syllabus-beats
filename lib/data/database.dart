import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';

part 'database.g.dart';

/// Micro-topic definition. Every date field must be normalized to
/// `YYYY-MM-DD 00:00:00` local time before writing.
class Topics extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get subject => text()();
  TextColumn get chapter => text()();
  TextColumn get topicTitle => text()();
  IntColumn get yieldLevel => integer().withDefault(const Constant(2))();

  /// Free-text note or URL pointer to the external resource.
  TextColumn get sourceNote => text().nullable()();

  /// 0 = pending, 1 = partial, 2 = mastered / done.
  IntColumn get status => integer().withDefault(const Constant(0))();

  /// 0 = fresh, 1 = 3d review, 2 = 7d review, 3 = 21d review.
  IntColumn get revisionStage => integer().withDefault(const Constant(0))();

  DateTimeColumn get assignedDate => dateTime().nullable()();
  DateTimeColumn get completedAt => dateTime().nullable()();
}

@DriftDatabase(tables: [Topics])
class AppDatabase extends _$AppDatabase {
  AppDatabase() : super(_openConnection());

  @override
  int get schemaVersion => 1;

  static QueryExecutor _openConnection() {
    return driftDatabase(name: 'syllabus_pulse');
  }

  // ─────────────────────────────────────────────────────────────
  // Reactive & one-shot queries
  // ─────────────────────────────────────────────────────────────

  /// Watches the active daily queue for the supplied normalized day.
  /// Ordering: review-stage DESC (reviews bubble up), then yield ASC.
  Stream<List<Topic>> watchTodayQueue(DateTime todayNormalized) {
    return (select(topics)
          ..where((t) =>
              t.assignedDate.isSmallerOrEqualValue(todayNormalized) &
              t.status.isNotValue(2))
          ..orderBy([
            (t) => OrderingTerm.desc(t.revisionStage),
            (t) => OrderingTerm.asc(t.yieldLevel),
            (t) => OrderingTerm.asc(t.id),
          ]))
        .watch();
  }

  /// One-shot snapshot of the active daily queue (used by notifications).
  Future<List<Topic>> getTodayQueue(DateTime todayNormalized) {
    return (select(topics)
          ..where((t) =>
              t.assignedDate.isSmallerOrEqualValue(todayNormalized) &
              t.status.isNotValue(2))
          ..orderBy([
            (t) => OrderingTerm.desc(t.revisionStage),
            (t) => OrderingTerm.asc(t.yieldLevel),
            (t) => OrderingTerm.asc(t.id),
          ]))
        .get();
  }

  /// All topics grouped by subject → chapter → id.
  Future<List<Topic>> getAllTopicsSorted() {
    return (select(topics)
          ..orderBy([
            (t) => OrderingTerm.asc(t.subject),
            (t) => OrderingTerm.asc(t.chapter),
            (t) => OrderingTerm.asc(t.id),
          ]))
        .get();
  }

  /// Reactive variant for the syllabus tree screen.
  Stream<List<Topic>> watchAllTopics() {
    return (select(topics)
          ..orderBy([
            (t) => OrderingTerm.asc(t.subject),
            (t) => OrderingTerm.asc(t.chapter),
            (t) => OrderingTerm.asc(t.id),
          ]))
        .watch();
  }

  /// Unfinished topics (status != 2) for the scheduler.
  Future<List<Topic>> getAllUnfinishedTopics() {
    return (select(topics)..where((t) => t.status.isNotValue(2))).get();
  }

  Future<Topic?> getTopicById(int id) {
    return (select(topics)..where((t) => t.id.equals(id))).getSingleOrNull();
  }

  /// The very next pending topic, ordered by yield then id.
  Future<Topic?> getNextPendingTopic() {
    return (select(topics)
          ..where((t) => t.status.isNotValue(2))
          ..orderBy([
            (t) => OrderingTerm.asc(t.yieldLevel),
            (t) => OrderingTerm.asc(t.id),
          ])
          ..limit(1))
        .getSingleOrNull();
  }

  /// Topics assigned to a specific normalized date (for notification bodies).
  Future<List<Topic>> getTopicsForDate(DateTime dateNormalized) {
    return (select(topics)
          ..where((t) =>
              t.assignedDate.equals(dateNormalized) & t.status.isNotValue(2))
          ..orderBy([
            (t) => OrderingTerm.desc(t.revisionStage),
            (t) => OrderingTerm.asc(t.yieldLevel),
          ]))
        .get();
  }

  // ─────────────────────────────────────────────────────────────
  // Writes
  // ─────────────────────────────────────────────────────────────

  /// Batch-insert imported topics inside a single transaction.
  Future<void> insertTopicsBatch(List<TopicsCompanion> companions) async {
    if (companions.isEmpty) return;
    await batch((b) {
      b.insertAll(topics, companions);
    });
  }

  Future<int> insertTopic(TopicsCompanion companion) {
    return into(topics).insert(companion);
  }

  Future<void> updateTopicById(int id, TopicsCompanion companion) async {
    await (update(topics)..where((t) => t.id.equals(id))).write(companion);
  }

  Future<void> deleteTopicById(int id) async {
    await (delete(topics)..where((t) => t.id.equals(id))).go();
  }

  /// Apply an explicit triage update. Any null `assignedDate` clears the
  /// column — use `completedAt` on mastered topics only.
  Future<void> applyTriage({
    required int id,
    required int status,
    required int revisionStage,
    required DateTime? assignedDate,
    DateTime? completedAt,
  }) async {
    await (update(topics)..where((t) => t.id.equals(id))).write(
      TopicsCompanion(
        status: Value(status),
        revisionStage: Value(revisionStage),
        assignedDate: Value(assignedDate),
        completedAt: Value(completedAt),
      ),
    );
  }

  /// Batch-update `assignedDate` for many topics in one transaction.
  Future<void> updateScheduleBatch(Map<int, DateTime?> assignments) async {
    if (assignments.isEmpty) return;
    await batch((b) {
      for (final entry in assignments.entries) {
        b.update(
          topics,
          TopicsCompanion(assignedDate: Value(entry.value)),
          where: (t) => t.id.equals(entry.key),
        );
      }
    });
  }

  Future<void> clearAll() async {
    await delete(topics).go();
  }
}
