import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../models/schedule_settings.dart';
import '../providers/study_provider.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<StudyProvider>();
    final s = provider.settings;
    final cs = Theme.of(context).colorScheme;

    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 40),
          children: [
            Text(
              'Settings',
              style: Theme.of(context)
                  .textTheme
                  .headlineMedium
                  ?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 20),

            // Exam Date
            _Card(
              child: ListTile(
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                leading: const Icon(Icons.event_rounded),
                title: const Text('Target Exam Date'),
                subtitle: Text(DateFormat.yMMMMd().format(s.examDate)),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () async {
                  final picked = await showDatePicker(
                    context: context,
                    initialDate: s.examDate,
                    firstDate: DateTime.now(),
                    lastDate: DateTime.now()
                        .add(const Duration(days: 365 * 3)),
                  );
                  if (picked != null) {
                    await provider.updateSettings(
                      s.copyWith(
                        examDate: DateTime(
                          picked.year,
                          picked.month,
                          picked.day,
                        ),
                      ),
                    );
                  }
                },
              ),
            ),
            const SizedBox(height: 12),

            // Notification time
            _Card(
              child: ListTile(
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                leading: const Icon(Icons.notifications_active_rounded),
                title: const Text('Daily Notification Time'),
                subtitle: Text(
                  MaterialLocalizations.of(context)
                      .formatTimeOfDay(s.notificationTime),
                ),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () async {
                  final picked = await showTimePicker(
                    context: context,
                    initialTime: s.notificationTime,
                  );
                  if (picked != null) {
                    await provider.updateSettings(
                      s.copyWith(notificationTime: picked),
                      recalculate: false,
                    );
                  }
                },
              ),
            ),
            const SizedBox(height: 12),

            // Daily new topic quota
            _Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    const Icon(Icons.speed_rounded),
                    const SizedBox(width: 12),
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Daily New Topic Quota',
                              style: TextStyle(
                                  fontWeight: FontWeight.w600)),
                          Text('1–6 per day',
                              style: TextStyle(
                                  fontSize: 12, color: Colors.grey)),
                        ],
                      ),
                    ),
                    IconButton(
                      onPressed: s.dailyNewTopicCap > 1
                          ? () => provider.updateSettings(s.copyWith(
                              dailyNewTopicCap: s.dailyNewTopicCap - 1))
                          : null,
                      icon: const Icon(Icons.remove_circle_outline),
                    ),
                    Text(
                      '${s.dailyNewTopicCap}',
                      style: const TextStyle(
                          fontSize: 18, fontWeight: FontWeight.w700),
                    ),
                    IconButton(
                      onPressed: s.dailyNewTopicCap < 6
                          ? () => provider.updateSettings(s.copyWith(
                              dailyNewTopicCap: s.dailyNewTopicCap + 1))
                          : null,
                      icon: const Icon(Icons.add_circle_outline),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),

            // Catch-up weekday
            _Card(
              child: ListTile(
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                leading: const Icon(Icons.beach_access_rounded),
                title: const Text('Weekly Catch-Up Day'),
                subtitle: Text(_weekdayName(s.catchUpWeekday)),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () async {
                  final picked = await showModalBottomSheet<int>(
                    context: context,
                    builder: (ctx) => SafeArea(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          for (var i = 0; i <= 7; i++)
                            ListTile(
                              title: Text(_weekdayName(i)),
                              onTap: () => Navigator.pop(ctx, i),
                            ),
                        ],
                      ),
                    ),
                  );
                  if (picked != null) {
                    await provider
                        .updateSettings(s.copyWith(catchUpWeekday: picked));
                  }
                },
              ),
            ),
            const SizedBox(height: 12),

            // Revision buffer slider
            _Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.hourglass_bottom_rounded),
                        const SizedBox(width: 12),
                        const Expanded(
                          child: Text(
                            'Revision Buffer',
                            style: TextStyle(fontWeight: FontWeight.w600),
                          ),
                        ),
                        Text(
                          '${(s.revisionBufferPercent * 100).round()}%',
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 16,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Reserves the final slice of days before the exam for '
                      'review only (no new topics).',
                      style: TextStyle(
                          fontSize: 12, color: cs.onSurfaceVariant),
                    ),
                    Slider(
                      value: s.revisionBufferPercent,
                      min: 0.10,
                      max: 0.40,
                      divisions: 6,
                      label:
                          '${(s.revisionBufferPercent * 100).round()}%',
                      onChanged: (v) => provider.updateSettings(
                          s.copyWith(revisionBufferPercent: v),
                          recalculate: false),
                      onChangeEnd: (_) => provider.recalculateAll(),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),

            // Test notification
            _Card(
              child: ListTile(
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                leading: const Icon(Icons.notifications_none_rounded),
                title: const Text('Send Test Notification'),
                subtitle:
                    const Text('Verify notifications reach your lock screen'),
                onTap: () async {
                  await provider.sendTestNotification();
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                          content: Text('Test notification sent.')),
                    );
                  }
                },
              ),
            ),
            const SizedBox(height: 12),

            // Battery optimization tip
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: const Color(0xFFFFF8E6),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: const Color(0xFFF0D68A)),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: const [
                  Icon(Icons.battery_saver_rounded,
                      color: Color(0xFF8A5A00)),
                  SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Reliable Notifications',
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF8A5A00),
                          ),
                        ),
                        SizedBox(height: 4),
                        Text(
                          'For notifications to fire reliably in the '
                          'background, set Android Battery Optimization to '
                          '"Unrestricted" for SyllabusPulse in system '
                          'settings.',
                          style: TextStyle(
                            color: Color(0xFF8A5A00),
                            fontSize: 12.5,
                            height: 1.35,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),

            // Danger zone
            _Card(
              child: ListTile(
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                leading: Icon(Icons.delete_forever_rounded, color: cs.error),
                title: Text(
                  'Clear All Data',
                  style: TextStyle(color: cs.error),
                ),
                subtitle: const Text('Removes all topics and settings'),
                onTap: () async {
                  final ok = await showDialog<bool>(
                    context: context,
                    builder: (ctx) => AlertDialog(
                      title: const Text('Clear all data?'),
                      content: const Text(
                          'This permanently deletes every topic. '
                          'This cannot be undone.'),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.pop(ctx, false),
                          child: const Text('Cancel'),
                        ),
                        FilledButton(
                          style: FilledButton.styleFrom(
                            backgroundColor: cs.error,
                          ),
                          onPressed: () => Navigator.pop(ctx, true),
                          child: const Text('Delete Everything'),
                        ),
                      ],
                    ),
                  );
                  if (ok == true) {
                    await provider.clearAllData();
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('All data cleared.')),
                      );
                    }
                  }
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  static String _weekdayName(int w) {
    if (w == 0) return 'None';
    const names = [
      '',
      'Monday',
      'Tuesday',
      'Wednesday',
      'Thursday',
      'Friday',
      'Saturday',
      'Sunday',
    ];
    return names[w];
  }
}

class _Card extends StatelessWidget {
  final Widget child;
  const _Card({required this.child});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: cs.outlineVariant.withOpacity(0.4)),
      ),
      child: child,
    );
  }
}
