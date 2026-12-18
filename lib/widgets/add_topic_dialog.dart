import 'package:drift/drift.dart' show Value;
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../data/database.dart';
import '../providers/study_provider.dart';

class AddTopicDialog extends StatefulWidget {
  const AddTopicDialog({super.key, this.existing});

  final Topic? existing;

  @override
  State<AddTopicDialog> createState() => _AddTopicDialogState();
}

class _AddTopicDialogState extends State<AddTopicDialog> {
  final _formKey = GlobalKey<FormState>();
  late TextEditingController _subjectCtrl;
  late TextEditingController _chapterCtrl;
  late TextEditingController _titleCtrl;
  late TextEditingController _sourceCtrl;
  int _yieldLevel = 2;

  bool get _isEdit => widget.existing != null;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _subjectCtrl = TextEditingController(text: e?.subject ?? '');
    _chapterCtrl = TextEditingController(text: e?.chapter ?? '');
    _titleCtrl = TextEditingController(text: e?.topicTitle ?? '');
    _sourceCtrl = TextEditingController(text: e?.sourceNote ?? '');
    _yieldLevel = e?.yieldLevel ?? 2;
  }

  @override
  void dispose() {
    _subjectCtrl.dispose();
    _chapterCtrl.dispose();
    _titleCtrl.dispose();
    _sourceCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    final provider = context.read<StudyProvider>();
    final source = _sourceCtrl.text.trim();

    final companion = TopicsCompanion(
      subject: Value(_subjectCtrl.text.trim()),
      chapter: Value(_chapterCtrl.text.trim()),
      topicTitle: Value(_titleCtrl.text.trim()),
      yieldLevel: Value(_yieldLevel),
      sourceNote: Value(source.isEmpty ? null : source),
    );

    if (_isEdit) {
      await provider.updateTopic(widget.existing!.id, companion);
    } else {
      await provider.addTopic(companion);
    }
    if (!mounted) return;
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(_isEdit ? 'Edit Topic' : 'Add Micro-Topic'),
      content: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: _subjectCtrl,
                decoration: const InputDecoration(
                  labelText: 'Subject',
                  hintText: 'e.g. Pathology',
                ),
                validator: (v) =>
                    (v == null || v.trim().isEmpty) ? 'Required' : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _chapterCtrl,
                decoration: const InputDecoration(
                  labelText: 'Chapter',
                  hintText: 'e.g. Cardiovascular',
                ),
                validator: (v) =>
                    (v == null || v.trim().isEmpty) ? 'Required' : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _titleCtrl,
                maxLines: 2,
                decoration: const InputDecoration(
                  labelText: 'Topic Title',
                  hintText: 'e.g. Heart Failure Pathophysiology',
                ),
                validator: (v) =>
                    (v == null || v.trim().isEmpty) ? 'Required' : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _sourceCtrl,
                decoration: const InputDecoration(
                  labelText: 'Source Pointer (optional)',
                  hintText: 'Book page, note, or https://…',
                ),
              ),
              const SizedBox(height: 16),
              Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  'Yield Level',
                  style: Theme.of(context).textTheme.labelLarge,
                ),
              ),
              const SizedBox(height: 8),
              SegmentedButton<int>(
                segments: const [
                  ButtonSegment(value: 1, label: Text('High')),
                  ButtonSegment(value: 2, label: Text('Med')),
                  ButtonSegment(value: 3, label: Text('Low')),
                ],
                selected: {_yieldLevel},
                onSelectionChanged: (s) =>
                    setState(() => _yieldLevel = s.first),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _save,
          child: Text(_isEdit ? 'Save' : 'Add'),
        ),
      ],
    );
  }
}
