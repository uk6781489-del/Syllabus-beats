import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../data/database.dart';
import '../providers/study_provider.dart';
import '../services/syllabus_io_service.dart';
import '../widgets/add_topic_dialog.dart';

enum _Filter { all, highYield, pending, inReview, mastered }

class SyllabusScreen extends StatefulWidget {
  const SyllabusScreen({super.key});

  @override
  State<SyllabusScreen> createState() => _SyllabusScreenState();
}

class _SyllabusScreenState extends State<SyllabusScreen> {
  final _searchCtrl = TextEditingController();
  _Filter _filter = _Filter.all;

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  List<Topic> _applyFilters(List<Topic> all) {
    final q = _searchCtrl.text.trim().toLowerCase();
    return all.where((t) {
      // Search
      if (q.isNotEmpty) {
        final hay = '${t.subject} ${t.chapter} ${t.topicTitle} '
                '${t.sourceNote ?? ''}'
            .toLowerCase();
        if (!hay.contains(q)) return false;
      }
      // Filter
      switch (_filter) {
        case _Filter.all:
          return true;
        case _Filter.highYield:
          return t.yieldLevel == 1;
        case _Filter.pending:
          return t.status != 2 && t.revisionStage == 0;
        case _Filter.inReview:
          return t.status != 2 && t.revisionStage > 0;
        case _Filter.mastered:
          return t.status == 2;
      }
    }).toList();
  }

  Map<String, Map<String, List<Topic>>> _group(List<Topic> topics) {
    final out = <String, Map<String, List<Topic>>>{};
    for (final t in topics) {
      out.putIfAbsent(t.subject, () => {});
      out[t.subject]!.putIfAbsent(t.chapter, () => []);
      out[t.subject]![t.chapter]!.add(t);
    }
    return out;
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<StudyProvider>();
    return Scaffold(
      body: SafeArea(
        child: StreamBuilder<List<Topic>>(
          stream: provider.watchAllTopics(),
          builder: (context, snapshot) {
            final all = snapshot.data ?? const <Topic>[];
            final filtered = _applyFilters(all);
            final grouped = _group(filtered);

            return CustomScrollView(
              slivers: [
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                'Syllabus',
                                style: Theme.of(context)
                                    .textTheme
                                    .headlineMedium
                                    ?.copyWith(
                                        fontWeight: FontWeight.w700),
                              ),
                            ),
                            IconButton(
                              tooltip: 'Import JSON',
                              icon: const Icon(Icons.file_upload_outlined),
                              onPressed: () => _handleImport(context),
                            ),
                            IconButton(
                              tooltip: 'Export JSON',
                              icon: const Icon(Icons.file_download_outlined),
                              onPressed: () => _handleExport(context, all),
                            ),
                            IconButton(
                              tooltip: 'Load Sample',
                              icon: const Icon(Icons.auto_awesome_outlined),
                              onPressed: () => _handleSample(context),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        TextField(
                          controller: _searchCtrl,
                          onChanged: (_) => setState(() {}),
                          decoration: InputDecoration(
                            hintText: 'Search topics, chapters, notes…',
                            prefixIcon: const Icon(Icons.search),
                            filled: true,
                            fillColor: Colors.white,
                            contentPadding:
                                const EdgeInsets.symmetric(vertical: 0),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(14),
                              borderSide: BorderSide.none,
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                        SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: Row(
                            children: [
                              _chip('All', _Filter.all),
                              const SizedBox(width: 8),
                              _chip('High-Yield', _Filter.highYield),
                              const SizedBox(width: 8),
                              _chip('Pending', _Filter.pending),
                              const SizedBox(width: 8),
                              _chip('In Review', _Filter.inReview),
                              const SizedBox(width: 8),
                              _chip('Mastered', _Filter.mastered),
                            ],
                          ),
                        ),
                        const SizedBox(height: 8),
                      ],
                    ),
                  ),
                ),
                if (all.isEmpty)
                  SliverFillRemaining(
                    hasScrollBody: false,
                    child: _EmptySyllabus(
                      onSample: () => _handleSample(context),
                      onImport: () => _handleImport(context),
                    ),
                  )
                else if (filtered.isEmpty)
                  const SliverFillRemaining(
                    hasScrollBody: false,
                    child: Center(child: Text('No topics match your filters.')),
                  )
                else
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(20, 0, 20, 96),
                    sliver: SliverList.builder(
                      itemCount: grouped.length,
                      itemBuilder: (context, i) {
                        final subject = grouped.keys.elementAt(i);
                        final chapters = grouped[subject]!;
                        return _SubjectSection(
                          subject: subject,
                          chapters: chapters,
                        );
                      },
                    ),
                  ),
              ],
            );
          },
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openAddDialog(context),
        icon: const Icon(Icons.add),
        label: const Text('Add Topic'),
      ),
    );
  }

  Widget _chip(String label, _Filter f) {
    final selected = _filter == f;
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      onSelected: (_) => setState(() => _filter = f),
    );
  }

  Future<void> _handleImport(BuildContext context) async {
    final provider = context.read<StudyProvider>();
    try {
      final companions = await SyllabusIoService.pickAndParseJson();
      if (companions == null) return;
      if (companions.isEmpty) {
        if (!context.mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('No valid topics found in JSON.')),
        );
        return;
      }
      await provider.importTopics(companions);
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Imported ${companions.length} topics.')),
      );
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Import failed: $e')));
    }
  }

  Future<void> _handleExport(BuildContext context, List<Topic> topics) async {
    if (topics.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Nothing to export yet.')),
      );
      return;
    }
    final json = SyllabusIoService.exportTopics(topics);
    final path = await SyllabusIoService.saveJsonToFile(json);
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Exported to: ${path ?? "—"}')),
    );
  }

  Future<void> _handleSample(BuildContext context) async {
    final provider = context.read<StudyProvider>();
    await provider.loadSampleSyllabus();
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Sample syllabus loaded.')),
    );
  }

  Future<void> _openAddDialog(BuildContext context, {Topic? existing}) async {
    await showDialog<void>(
      context: context,
      builder: (_) => AddTopicDialog(existing: existing),
    );
  }
}

class _SubjectSection extends StatefulWidget {
  final String subject;
  final Map<String, List<Topic>> chapters;

  const _SubjectSection({required this.subject, required this.chapters});

  @override
  State<_SubjectSection> createState() => _SubjectSectionState();
}

class _SubjectSectionState extends State<_SubjectSection> {
  bool _expanded = true;

  @override
  Widget build(BuildContext context) {
    final totalTopics = widget.chapters.values
        .fold<int>(0, (acc, list) => acc + list.length);
    final cs = Theme.of(context).colorScheme;

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: () => setState(() => _expanded = !_expanded),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
              child: Row(
                children: [
                  Icon(
                    _expanded
                        ? Icons.expand_more_rounded
                        : Icons.chevron_right_rounded,
                    color: cs.onSurfaceVariant,
                  ),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Text(
                      widget.subject,
                      style: Theme.of(context)
                          .textTheme
                          .titleMedium
                          ?.copyWith(fontWeight: FontWeight.w700),
                    ),
                  ),
                  Text(
                    '$totalTopics',
                    style: TextStyle(
                      color: cs.onSurfaceVariant,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (_expanded)
            ...widget.chapters.entries.map((e) => _ChapterGroup(
                  chapter: e.key,
                  topics: e.value,
                )),
        ],
      ),
    );
  }
}

class _ChapterGroup extends StatelessWidget {
  final String chapter;
  final List<Topic> topics;

  const _ChapterGroup({required this.chapter, required this.topics});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(left: 12, bottom: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Text(
              chapter,
              style: TextStyle(
                color: cs.onSurfaceVariant,
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                letterSpacing: 0.4,
              ),
            ),
          ),
          ...topics.map((t) => _TopicRow(topic: t)),
        ],
      ),
    );
  }
}

class _TopicRow extends StatelessWidget {
  final Topic topic;
  const _TopicRow({required this.topic});

  String _statusLine() {
    if (topic.status == 2) return 'Mastered';
    if (topic.assignedDate != null) {
      final d = topic.assignedDate!;
      final stageLabel = switch (topic.revisionStage) {
        0 => 'New',
        1 => '3d review',
        2 => '7d review',
        _ => '21d review',
      };
      return '$stageLabel • ${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
    }
    return 'Unscheduled';
  }

  Color _yieldColor() {
    return switch (topic.yieldLevel) {
      1 => const Color(0xFF1B7A3E),
      2 => const Color(0xFF8A5A00),
      _ => const Color(0xFF5A5F6B),
    };
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: () => showDialog<void>(
        context: context,
        builder: (_) => AddTopicDialog(existing: topic),
      ),
      onLongPress: () => _confirmDelete(context),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 6),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              margin: const EdgeInsets.only(top: 5),
              width: 8,
              height: 8,
              decoration: BoxDecoration(
                color: topic.status == 2
                    ? const Color(0xFFB0B4BE)
                    : _yieldColor(),
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    topic.topicTitle,
                    style: TextStyle(
                      fontWeight: FontWeight.w500,
                      decoration: topic.status == 2
                          ? TextDecoration.lineThrough
                          : null,
                      color: topic.status == 2
                          ? cs.onSurfaceVariant
                          : cs.onSurface,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    _statusLine(),
                    style: TextStyle(
                      fontSize: 11.5,
                      color: cs.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            if (topic.status == 2)
              const Padding(
                padding: EdgeInsets.only(left: 8),
                child: Icon(Icons.check_circle_rounded,
                    size: 18, color: Color(0xFF1B7A3E)),
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _confirmDelete(BuildContext context) async {
    final provider = context.read<StudyProvider>();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Topic?'),
        content: Text(topic.topicTitle),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (ok == true) {
      await provider.deleteTopic(topic.id);
    }
  }
}

class _EmptySyllabus extends StatelessWidget {
  final VoidCallback onSample;
  final VoidCallback onImport;
  const _EmptySyllabus({required this.onSample, required this.onImport});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.all(32),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.menu_book_rounded,
              size: 64, color: cs.onSurfaceVariant.withOpacity(0.4)),
          const SizedBox(height: 16),
          Text(
            'No syllabus yet',
            style: Theme.of(context)
                .textTheme
                .titleLarge
                ?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          Text(
            'Load a sample syllabus to explore, or import your own JSON.',
            textAlign: TextAlign.center,
            style: TextStyle(color: cs.onSurfaceVariant),
          ),
          const SizedBox(height: 24),
          FilledButton.icon(
            onPressed: onSample,
            icon: const Icon(Icons.auto_awesome_rounded),
            label: const Text('Load Sample Syllabus'),
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: onImport,
            icon: const Icon(Icons.file_upload_outlined),
            label: const Text('Import JSON'),
          ),
        ],
      ),
    );
  }
}
