import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../data/database.dart';

/// Actionable study card with source pointer and triage buttons.
class TopicCard extends StatelessWidget {
  const TopicCard({
    super.key,
    required this.topic,
    required this.onDone,
    required this.onPartial,
    required this.onCarryOver,
    this.showTriage = true,
  });

  final Topic topic;
  final VoidCallback onDone;
  final VoidCallback onPartial;
  final VoidCallback onCarryOver;
  final bool showTriage;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    return Card(
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: cs.outlineVariant.withOpacity(0.4)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header row: subject pill + yield + stage
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                _SubjectPill(subject: topic.subject),
                _YieldBadge(level: topic.yieldLevel),
                _StageBadge(stage: topic.revisionStage, status: topic.status),
              ],
            ),
            const SizedBox(height: 12),

            // Title
            Text(
              topic.topicTitle,
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                    height: 1.25,
                  ),
            ),
            const SizedBox(height: 4),
            Text(
              '${topic.chapter} • ${topic.subject}',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: cs.onSurfaceVariant,
                  ),
            ),

            // Source pointer
            if (topic.sourceNote != null && topic.sourceNote!.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 10),
                child: _SourceChip(note: topic.sourceNote!),
              ),

            if (showTriage) ...[
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: () {
                        HapticFeedback.lightImpact();
                        onDone();
                      },
                      icon: const Icon(Icons.check_rounded, size: 18),
                      label: const Text('Done'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () {
                        HapticFeedback.lightImpact();
                        onPartial();
                      },
                      icon: const Icon(Icons.timelapse_rounded, size: 18),
                      label: const Text('Partial'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () {
                        HapticFeedback.lightImpact();
                        onCarryOver();
                      },
                      icon: const Icon(Icons.redo_rounded, size: 18),
                      label: const Text('Carry'),
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _SubjectPill extends StatelessWidget {
  final String subject;
  const _SubjectPill({required this.subject});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: cs.primaryContainer,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        subject,
        style: TextStyle(
          color: cs.onPrimaryContainer,
          fontSize: 11,
          fontWeight: FontWeight.w600,
          letterSpacing: 0.2,
        ),
      ),
    );
  }
}

class _YieldBadge extends StatelessWidget {
  final int level;
  const _YieldBadge({required this.level});

  @override
  Widget build(BuildContext context) {
    late final String label;
    late final Color bg;
    late final Color fg;
    switch (level) {
      case 1:
        label = 'High';
        bg = const Color(0xFFE3F5E8);
        fg = const Color(0xFF1B7A3E);
        break;
      case 2:
        label = 'Med';
        bg = const Color(0xFFFDF1D3);
        fg = const Color(0xFF8A5A00);
        break;
      default:
        label = 'Low';
        bg = const Color(0xFFF0F1F4);
        fg = const Color(0xFF5A5F6B);
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        '$label-Yield',
        style: TextStyle(
          color: fg,
          fontSize: 11,
          fontWeight: FontWeight.w600,
          letterSpacing: 0.2,
        ),
      ),
    );
  }
}

class _StageBadge extends StatelessWidget {
  final int stage;
  final int status;
  const _StageBadge({required this.stage, required this.status});

  @override
  Widget build(BuildContext context) {
    late final String label;
    Color bg = const Color(0xFFE9ECFB);
    Color fg = const Color(0xFF314BCC);

    if (status == 1) {
      label = 'Partial';
      bg = const Color(0xFFFCEEE3);
      fg = const Color(0xFFA85300);
    } else if (stage == 0) {
      label = 'New';
    } else if (stage == 1) {
      label = '3d Review';
      bg = const Color(0xFFF1E9FB);
      fg = const Color(0xFF6A2DAA);
    } else if (stage == 2) {
      label = '7d Review';
      bg = const Color(0xFFF1E9FB);
      fg = const Color(0xFF6A2DAA);
    } else {
      label = '21d Review';
      bg = const Color(0xFFF1E9FB);
      fg = const Color(0xFF6A2DAA);
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: fg,
          fontSize: 11,
          fontWeight: FontWeight.w600,
          letterSpacing: 0.2,
        ),
      ),
    );
  }
}

class _SourceChip extends StatelessWidget {
  final String note;
  const _SourceChip({required this.note});

  bool get _isUrl =>
      note.startsWith('http://') || note.startsWith('https://');

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    if (_isUrl) {
      return InkWell(
        onTap: () async {
          final uri = Uri.tryParse(note);
          if (uri == null) return;
          if (await canLaunchUrl(uri)) {
            await launchUrl(uri, mode: LaunchMode.externalApplication);
          }
        },
        borderRadius: BorderRadius.circular(10),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          decoration: BoxDecoration(
            color: cs.primaryContainer.withOpacity(0.6),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.link_rounded,
                  size: 16, color: cs.onPrimaryContainer),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  note,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: cs.onPrimaryContainer,
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    decoration: TextDecoration.underline,
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: const Color(0xFFF3F4F8),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.notes_rounded, size: 16, color: Color(0xFF5A5F6B)),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              note,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: Color(0xFF3A3F4B),
                fontSize: 12,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
