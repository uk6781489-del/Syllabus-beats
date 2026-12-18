import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/database.dart';
import '../models/schedule_settings.dart';
import '../services/notification_service.dart';
import '../services/scheduler_service.dart';
import '../services/syllabus_io_service.dart';

/// Central coordinator: DB ↔ Scheduler ↔ Notifications ↔ Settings.
class StudyProvider extends ChangeNotifier {
  StudyProvider({required this.db});

  final AppDatabase db;

  static const String _prefsKey = 'syllabus_pulse.settings.v1';

  ScheduleSettings _settings = ScheduleSettings.defaults();
  ScheduleSettings get settings => _settings;

  bool _isScheduleOverloaded = false;
  bool get isScheduleOverloaded => _isScheduleOverloaded;

  bool _initialized = false;
  bool get initialized => _initialized;

  // ── Lifecycle ─────────────────────────────────────────────────

  Future<void> initialize() async {
    await _loadSettings();
    await recalculateAll();
    _initialized = true;
    notifyListeners();
  }

  Future<void> _loadSettings() async {
    final prefs = SharedPreferencesAsync();
    final raw = await prefs.getString(_prefsKey);
    if (raw == null) return;
    try {
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      _settings = ScheduleSettings.fromJson(decoded);
    } catch (_) {/* fall back to defaults */}
  }

  Future<void> _persistSettings() async {
    final prefs = SharedPreferencesAsync();
    await prefs.setString(_prefsKey, jsonEncode(_settings.toJson()));
  }

  // ── Convenience getters ───────────────────────────────────────

  DateTime get todayNormalized => SchedulerService.today();

  int get daysUntilExam {
    final today = SchedulerService.today();
    final exam = SchedulerService.normalizeDate(_settings.examDate);
    final diff = exam.difference(today).inDays;
    return diff < 0 ? 0 : diff;
  }

  // ── Reactive stream helpers ───────────────────────────────────

  Stream<List<Topic>> watchTodayQueue() {
    return db.watchTodayQueue(todayNormalized);
  }

  Stream<List<Topic>> watchAllTopics() => db.watchAllTopics();

  // ── Settings mutations ────────────────────────────────────────

  Future<void> updateSettings(ScheduleSettings next,
      {bool recalculate = true}) async {
    _settings = next;
    await _persistSettings();
    if (recalculate) {
      await recalculateAll();
    } else {
      await NotificationService.rescheduleNext7Days(
          db: db, settings: _settings);
      notifyListeners();
    }
  }

  Future<void> togglePanicMode(bool value) async {
    _settings = _settings.copyWith(panicMode: value);
    await _persistSettings();
    await recalculateAll();
  }

  // ── Scheduling ────────────────────────────────────────────────

  /// Recompute the entire schedule and refresh notifications.
  Future<void> recalculateAll({DateTime? startFrom}) async {
    final unfinished = await db.getAllUnfinishedTopics();
    final result = SchedulerService.recalculateSchedule(
      topics: unfinished,
      settings: _settings,
      startDate: startFrom ?? SchedulerService.today(),
    );
    await db.updateScheduleBatch(result.assignments);
    _isScheduleOverloaded = result.isScheduleOverloaded;
    await NotificationService.rescheduleNext7Days(
        db: db, settings: _settings);
    notifyListeners();
  }

  // ── Triage handlers ───────────────────────────────────────────

  Future<void> triageDone(Topic topic) async {
    final outcome = SchedulerService.doneOutcome(
      topic: topic,
      now: DateTime.now(),
      examDate: _settings.examDate,
    );
    await db.applyTriage(
      id: topic.id,
      status: outcome.status,
      revisionStage: outcome.revisionStage,
      assignedDate: outcome.assignedDate,
      completedAt: outcome.completedAt,
    );
    await NotificationService.rescheduleNext7Days(
        db: db, settings: _settings);
    notifyListeners();
  }

  Future<void> triagePartial(Topic topic) async {
    final outcome = SchedulerService.partialOutcome(
      topic: topic,
      now: DateTime.now(),
    );
    await db.applyTriage(
      id: topic.id,
      status: outcome.status,
      revisionStage: outcome.revisionStage,
      assignedDate: outcome.assignedDate,
      completedAt: outcome.completedAt,
    );
    await recalculateAll(startFrom: SchedulerService.tomorrow());
  }

  Future<void> triageCarryOver(Topic topic) async {
    final outcome = SchedulerService.carryOverOutcome(topic: topic);
    await db.applyTriage(
      id: topic.id,
      status: outcome.status,
      revisionStage: outcome.revisionStage,
      assignedDate: outcome.assignedDate,
      completedAt: outcome.completedAt,
    );
    await recalculateAll(startFrom: SchedulerService.tomorrow());
  }

  /// Restore a topic exactly as it was (used by Undo).
  Future<void> restoreTopic(Topic snapshot) async {
    await db.applyTriage(
      id: snapshot.id,
      status: snapshot.status,
      revisionStage: snapshot.revisionStage,
      assignedDate: snapshot.assignedDate,
      completedAt: snapshot.completedAt,
    );
    await recalculateAll();
  }

  // ── Early-study helper ────────────────────────────────────────

  /// Pull the very next pending topic forward onto today.
  Future<Topic?> studyNextTopicEarly() async {
    final next = await db.getNextPendingTopic();
    if (next == null) return null;
    await db.applyTriage(
      id: next.id,
      status: next.status,
      revisionStage: next.revisionStage,
      assignedDate: SchedulerService.today(),
      completedAt: next.completedAt,
    );
    await NotificationService.rescheduleNext7Days(
        db: db, settings: _settings);
    notifyListeners();
    return next;
  }

  // ── Syllabus CRUD ─────────────────────────────────────────────

  Future<void> importTopics(List<TopicsCompanion> companions) async {
    await db.insertTopicsBatch(companions);
    await recalculateAll();
  }

  Future<void> loadSampleSyllabus() async {
    await db.insertTopicsBatch(SyllabusIoService.sampleCompanions());
    await recalculateAll();
  }

  Future<void> addTopic(TopicsCompanion companion) async {
    await db.insertTopic(companion);
    await recalculateAll();
  }

  Future<void> updateTopic(int id, TopicsCompanion companion) async {
    await db.updateTopicById(id, companion);
    await recalculateAll();
  }

  Future<void> deleteTopic(int id) async {
    await db.deleteTopicById(id);
    await recalculateAll();
  }

  Future<void> clearAllData() async {
    await db.clearAll();
    await recalculateAll();
  }

  Future<void> sendTestNotification() {
    return NotificationService.sendTestNotification();
  }
}
