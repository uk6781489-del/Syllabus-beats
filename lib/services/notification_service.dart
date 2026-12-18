import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../data/database.dart';
import '../models/schedule_settings.dart';
import 'scheduler_service.dart';

/// Schedules the rolling 7-day set of daily focus notifications.
/// Uses `inexactAllowWhileIdle` — compliant with Google Play's
/// non-alarm app policies (no `USE_EXACT_ALARM`).
class NotificationService {
  NotificationService._();

  static final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();

  static const String _channelId = 'syllabus_daily_focus';
  static const int _baseId = 100;

  static bool _initialized = false;

  // ── Initialization ────────────────────────────────────────────

  static Future<void> init() async {
    if (_initialized) return;

    tzdata.initializeTimeZones();
    try {
      final name = await FlutterTimezone.getLocalTimezone();
      tz.setLocalLocation(tz.getLocation(name));
    } catch (_) {
      // Fallback: timezone package defaults to UTC; app still works.
    }

    const androidInit =
        AndroidInitializationSettings('@mipmap/ic_launcher');
    const initSettings = InitializationSettings(android: androidInit);

    await _plugin.initialize(initSettings);

    final android = _plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    if (android != null) {
      await android.requestNotificationsPermission();
      await android.createNotificationChannel(
        const AndroidNotificationChannel(
          _channelId,
          'Daily Study Focus',
          description:
              'A morning reminder naming today\'s scheduled micro-topics.',
          importance: Importance.high,
        ),
      );
    }

    _initialized = true;
  }

  // ── Scheduling ────────────────────────────────────────────────

  /// Cancel everything and re-schedule notifications for today → +6 days.
  /// Skips today's slot if the notification time has already passed.
  static Future<void> rescheduleNext7Days({
    required AppDatabase db,
    required ScheduleSettings settings,
  }) async {
    try {
      await _plugin.cancelAll();
    } catch (_) {/* best-effort */}

    final now = DateTime.now();
    final today = SchedulerService.normalizeDate(now);
    final hour = settings.notificationTime.hour;
    final minute = settings.notificationTime.minute;

    for (var i = 0; i < 7; i++) {
      final targetDate = today.add(Duration(days: i));

      // Skip today if time already passed.
      if (i == 0) {
        final todaySlot = DateTime(
          targetDate.year,
          targetDate.month,
          targetDate.day,
          hour,
          minute,
        );
        if (!todaySlot.isAfter(now)) continue;
      }

      final topics = await db.getTopicsForDate(targetDate);

      String body;
      if (topics.isEmpty) {
        final isCatchUp = settings.catchUpWeekday != 0 &&
            targetDate.weekday == settings.catchUpWeekday;
        if (!isCatchUp) continue;
        body = 'Catch-Up Day: Review tricky notes or rest up.';
      } else {
        final parts = topics.map((t) {
          final prefix = t.revisionStage > 0 ? 'Review' : 'Study';
          return '$prefix: ${t.topicTitle}';
        }).join(' • ');
        body = parts.length > 220 ? '${parts.substring(0, 217)}…' : parts;
      }

      final scheduled = tz.TZDateTime(
        tz.local,
        targetDate.year,
        targetDate.month,
        targetDate.day,
        hour,
        minute,
      );
      if (scheduled.isBefore(tz.TZDateTime.now(tz.local))) continue;

      await _plugin.zonedSchedule(
        _baseId + i,
        'SyllabusPulse',
        body,
        scheduled,
        const NotificationDetails(
          android: AndroidNotificationDetails(
            _channelId,
            'Daily Study Focus',
            channelDescription:
                'A morning reminder naming today\'s scheduled micro-topics.',
            importance: Importance.high,
            priority: Priority.high,
            styleInformation: BigTextStyleInformation(''),
          ),
        ),
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        uiLocalNotificationDateInterpretation:
            UILocalNotificationDateInterpretation.absoluteTime,
      );
    }
  }

  /// Fires an immediate test notification.
  static Future<void> sendTestNotification() async {
    await _plugin.show(
      999,
      'SyllabusPulse Test',
      'Notifications are wired up correctly. Your daily focus will '
          'appear here.',
      const NotificationDetails(
        android: AndroidNotificationDetails(
          _channelId,
          'Daily Study Focus',
          importance: Importance.high,
          priority: Priority.high,
        ),
      ),
    );
  }
}
