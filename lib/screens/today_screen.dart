import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../data/database.dart';
import '../providers/study_provider.dart';
import '../widgets/topic_card.dart';

class TodayScreen extends StatelessWidget {
  const TodayScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<StudyProvider>();
    final cs = Theme.of(context).colorScheme;

    return Scaffold(
      body: SafeArea(
        child: StreamBuilder<List<Topic>>(
          stream: provider.watchTodayQueue(),
          builder: (context, snapshot) {
            final topics = snapshot.data ?? const <Topic>[];
            return RefreshIndicator(
              onRefresh: () => provider.recalculateAll(),
              child: CustomScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                slivers: [
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Today',
                            style: Theme.of(context)
                                .textTheme
                                .headlineMedium
                                ?.copyWith(fontWeight: FontWeight.w700),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Your scheduled micro-topics',
                            style: TextStyle(color: cs.onSurfaceVariant),
                          ),
                          const SizedBox(height: 16),
                          _SummaryCard(
                            daysUntilExam: provider.daysUntilExam,
                            panicMode: provider.settings.panicMode,
                            onPanicToggle: provider.togglePanicMode,
                          ),
                          if (provider.isScheduleOverloaded) ...[
                            const SizedBox(height: 12),
                            Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: const Color(0xFFFFF3D6),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                    color: const Color(0xFFF0C36D)),
                              ),
                              child: const Row(
                                children: [
                                  Icon(Icons.info_outline,
                                      size: 18, color: Color(0xFF8A5A00)),
                                  SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      'Your topics slightly exceed the '
                                      'available days before revision buffer. '
                                      'Consider raising your daily quota.',
                                      style: TextStyle(
                                        color: Color(0xFF8A5A00),
                                        fontSize: 12.5,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                          const SizedBox(height: 20),
                        ],
                      ),
                    ),
                  ),
                  if (topics.isEmpty)
                    SliverToBoxAdapter(
                      child: _EmptyState(
                        onStudyEarly: () async {
                          final next =
                              await provider.studyNextTopicEarly();
                          if (context.mounted && next != null) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(
                                    'Pulled "${next.topicTitle}" to today'),
                              ),
                            );
                          }
                        },
                      ),
                    )
                  else
                    SliverPadding(
                      padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
                      sliver: SliverList.separated(
                        itemCount: topics.length,
                        separatorBuilder: (_, __) =>
                            const SizedBox(height: 12),
                        itemBuilder: (context, i) {
                          final topic = topics[i];
                          return TopicCard(
                            topic: topic,
                            onDone: () => _handleTriage(
                              context,
                              topic: topic,
                              action: 'Done',
                              fn: (p) => p.triageDone(topic),
                            ),
                            onPartial: () => _handleTriage(
                              context,
                              topic: topic,
                              action: 'Partial',
                              fn: (p) => p.triagePartial(topic),
                            ),
                            onCarryOver: () => _handleTriage(
                              context,
                              topic: topic,
                              action: 'Carried over',
                              fn: (p) => p.triageCarryOver(topic),
                            ),
                          );
                        },
                      ),
                    ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  Future<void> _handleTriage(
    BuildContext context, {
    required Topic topic,
    required String action,
    required Future<void> Function(StudyProvider) fn,
  }) async {
    final provider = context.read<StudyProvider>();
    await fn(provider);
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('$action • ${topic.topicTitle}'),
        duration: const Duration(seconds: 4),
        action: SnackBarAction(
          label: 'Undo',
          onPressed: () => provider.restoreTopic(topic),
        ),
      ),
    );
  }
}

class _SummaryCard extends StatelessWidget {
  final int daysUntilExam;
  final bool panicMode;
  final ValueChanged<bool> onPanicToggle;

  const _SummaryCard({
    required this.daysUntilExam,
    required this.panicMode,
    required this.onPanicToggle,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [cs.primary, cs.primary.withOpacity(0.75)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'EXAM COUNTDOWN',
                      style: TextStyle(
                        color: Colors.white.withOpacity(0.85),
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        letterSpacing: 1.1,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.baseline,
                      textBaseline: TextBaseline.alphabetic,
                      children: [
                        Text(
                          '$daysUntilExam',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 40,
                            fontWeight: FontWeight.w700,
                            height: 1,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          daysUntilExam == 1 ? 'day left' : 'days left',
                          style: TextStyle(
                            color: Colors.white.withOpacity(0.9),
                            fontSize: 14,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                    horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.18),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    const Text(
                      'PANIC MODE',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.8,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Switch(
                      value: panicMode,
                      onChanged: onPanicToggle,
                      activeThumbColor: Colors.white,
                      activeTrackColor:
                          const Color(0xFFED4A4A).withOpacity(0.8),
                      inactiveThumbColor: Colors.white,
                      inactiveTrackColor:
                          Colors.white.withOpacity(0.35),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'High-Yield & Reviews Only',
            style: TextStyle(
              color: Colors.white.withOpacity(0.85),
              fontSize: 12.5,
            ),
          ),
        ],
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  final VoidCallback onStudyEarly;
  const _EmptyState({required this.onStudyEarly});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 40, 20, 24),
      child: Container(
        padding: const EdgeInsets.all(28),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: cs.outlineVariant.withOpacity(0.4)),
        ),
        child: Column(
          children: [
            Container(
              width: 72,
              height: 72,
              decoration: BoxDecoration(
                color: const Color(0xFFE8F6ED),
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.celebration_rounded,
                  color: Color(0xFF1B7A3E), size: 36),
            ),
            const SizedBox(height: 18),
            Text(
              'You\'re all caught up',
              style: Theme.of(context)
                  .textTheme
                  .titleLarge
                  ?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 8),
            Text(
              'No topics are scheduled for today. Take a well-earned break '
              '— or get ahead.',
              textAlign: TextAlign.center,
              style: TextStyle(color: cs.onSurfaceVariant, height: 1.4),
            ),
            const SizedBox(height: 20),
            FilledButton.icon(
              onPressed: onStudyEarly,
              icon: const Icon(Icons.fast_forward_rounded),
              label: const Text('Study Next Topic Early'),
            ),
          ],
        ),
      ),
    );
  }
}
