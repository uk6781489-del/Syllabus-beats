import 'package:flutter/material.dart';

/// Holds every user-tunable scheduling parameter.
/// Persisted via SharedPreferencesAsync as JSON.
class ScheduleSettings {
  final DateTime examDate;
  final int dailyNewTopicCap;
  final int dailyReviewCap;

  /// 1–7 (Monday=1, Sunday=7), or 0 for "no catch-up day".
  final int catchUpWeekday;

  /// Fraction of days before examDate reserved for revision (0.10–0.40).
  final double revisionBufferPercent;

  /// When true, Low-Yield topics are hidden from the queue.
  final bool panicMode;

  /// Local time each day to send the daily focus notification.
  final TimeOfDay notificationTime;

  const ScheduleSettings({
    required this.examDate,
    required this.dailyNewTopicCap,
    required this.dailyReviewCap,
    required this.catchUpWeekday,
    required this.revisionBufferPercent,
    required this.panicMode,
    required this.notificationTime,
  });

  static ScheduleSettings defaults() => ScheduleSettings(
        examDate: DateTime(DateTime.now().year, DateTime.now().month,
            DateTime.now().day + 90),
        dailyNewTopicCap: 2,
        dailyReviewCap: 2,
        catchUpWeekday: DateTime.sunday,
        revisionBufferPercent: 0.25,
        panicMode: false,
        notificationTime: const TimeOfDay(hour: 8, minute: 0),
      );

  ScheduleSettings copyWith({
    DateTime? examDate,
    int? dailyNewTopicCap,
    int? dailyReviewCap,
    int? catchUpWeekday,
    double? revisionBufferPercent,
    bool? panicMode,
    TimeOfDay? notificationTime,
  }) =>
      ScheduleSettings(
        examDate: examDate ?? this.examDate,
        dailyNewTopicCap: dailyNewTopicCap ?? this.dailyNewTopicCap,
        dailyReviewCap: dailyReviewCap ?? this.dailyReviewCap,
        catchUpWeekday: catchUpWeekday ?? this.catchUpWeekday,
        revisionBufferPercent:
            revisionBufferPercent ?? this.revisionBufferPercent,
        panicMode: panicMode ?? this.panicMode,
        notificationTime: notificationTime ?? this.notificationTime,
      );

  Map<String, dynamic> toJson() => {
        'examDate': examDate.toIso8601String(),
        'dailyNewTopicCap': dailyNewTopicCap,
        'dailyReviewCap': dailyReviewCap,
        'catchUpWeekday': catchUpWeekday,
        'revisionBufferPercent': revisionBufferPercent,
        'panicMode': panicMode,
        'notificationHour': notificationTime.hour,
        'notificationMinute': notificationTime.minute,
      };

  static ScheduleSettings fromJson(Map<String, dynamic> j) => ScheduleSettings(
        examDate: DateTime.parse(j['examDate'] as String),
        dailyNewTopicCap: (j['dailyNewTopicCap'] as num).toInt(),
        dailyReviewCap: (j['dailyReviewCap'] as num).toInt(),
        catchUpWeekday: (j['catchUpWeekday'] as num).toInt(),
        revisionBufferPercent:
            (j['revisionBufferPercent'] as num).toDouble(),
        panicMode: j['panicMode'] as bool? ?? false,
        notificationTime: TimeOfDay(
          hour: (j['notificationHour'] as num).toInt(),
          minute: (j['notificationMinute'] as num).toInt(),
        ),
      );
}
