import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../data/database.dart';

/// JSON schema (v1):
/// ```json
/// {
///   "version": 1,
///   "topics": [
///     {
///       "subject": "Pathology",
///       "chapter": "Cardiovascular",
///       "topicTitle": "Heart Failure Pathophysiology",
///       "yieldLevel": 1,
///       "sourceNote": "Robbins p. 555"
///     }
///   ]
/// }
/// ```
class SyllabusIoService {
  SyllabusIoService._();

  static const int schemaVersion = 1;

  /// Parse a decoded JSON payload into companion objects.
  static List<TopicsCompanion> parsePayload(Map<String, dynamic> payload) {
    final raw = payload['topics'];
    if (raw is! List) {
      throw const FormatException('JSON missing "topics" array.');
    }
    final out = <TopicsCompanion>[];
    for (final entry in raw) {
      if (entry is! Map) continue;
      final subject = (entry['subject'] as String? ?? '').trim();
      final chapter = (entry['chapter'] as String? ?? '').trim();
      final title = (entry['topicTitle'] as String? ?? '').trim();
      if (subject.isEmpty || chapter.isEmpty || title.isEmpty) continue;

      final yieldRaw = (entry['yieldLevel'] as num?)?.toInt() ?? 2;
      final yieldLevel = yieldRaw.clamp(1, 3);
      final source = (entry['sourceNote'] as String?)?.trim();

      out.add(TopicsCompanion.insert(
        subject: subject,
        chapter: chapter,
        topicTitle: title,
        yieldLevel: Value(yieldLevel),
        sourceNote: Value(source == null || source.isEmpty ? null : source),
      ));
    }
    return out;
  }

  /// Let user pick a JSON file, parse it, and return the companions.
  static Future<List<TopicsCompanion>?> pickAndParseJson() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: const ['json'],
      withData: true,
    );
    if (result == null || result.files.isEmpty) return null;
    final file = result.files.first;
    final bytes = file.bytes;
    if (bytes == null) return null;
    final decoded = jsonDecode(utf8.decode(bytes));
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('Root JSON must be an object.');
    }
    return parsePayload(decoded);
  }

  /// Serialize all topics (as stored in DB) to a JSON string.
  static String exportTopics(List<Topic> topics) {
    final payload = {
      'version': schemaVersion,
      'topics': topics
          .map((t) => {
                'subject': t.subject,
                'chapter': t.chapter,
                'topicTitle': t.topicTitle,
                'yieldLevel': t.yieldLevel,
                if (t.sourceNote != null && t.sourceNote!.isNotEmpty)
                  'sourceNote': t.sourceNote,
              })
          .toList(),
    };
    return const JsonEncoder.withIndent('  ').convert(payload);
  }

  /// Write JSON to a temporary file, then hand it to the platform picker.
  static Future<String?> saveJsonToFile(String jsonText,
      {String filename = 'syllabus_pulse_export.json'}) async {
    final dir = await getTemporaryDirectory();
    final file = File(p.join(dir.path, filename));
    await file.writeAsString(jsonText);
    return file.path;
  }

  /// Built-in starter dataset so the app is immediately useful.
  static const List<Map<String, dynamic>> sampleTopicsJson = [
    {
      'subject': 'Pathology',
      'chapter': 'Cardiovascular',
      'topicTitle': 'Heart Failure Pathophysiology & Drugs',
      'yieldLevel': 1,
      'sourceNote': 'Robbins p. 555',
    },
    {
      'subject': 'Pathology',
      'chapter': 'Cardiovascular',
      'topicTitle': 'Atherosclerosis & Plaque Rupture',
      'yieldLevel': 1,
      'sourceNote': 'Robbins p. 498',
    },
    {
      'subject': 'Pharmacology',
      'chapter': 'Cardiovascular',
      'topicTitle': 'Antihypertensives — MOA & Side Effects',
      'yieldLevel': 1,
      'sourceNote': 'Katzung ch. 11',
    },
    {
      'subject': 'Physiology',
      'chapter': 'Renal',
      'topicTitle': 'Glomerular Filtration Rate Regulation',
      'yieldLevel': 2,
      'sourceNote': 'Guyton ch. 27',
    },
    {
      'subject': 'Microbiology',
      'chapter': 'Respiratory',
      'topicTitle': 'Streptococcus Pneumoniae Virulence Factors',
      'yieldLevel': 2,
      'sourceNote': 'First Aid p. 137',
    },
    {
      'subject': 'Biochemistry',
      'chapter': 'Metabolism',
      'topicTitle': 'Glycolysis Regulation & Key Enzymes',
      'yieldLevel': 1,
      'sourceNote': 'Lippincott ch. 7',
    },
    {
      'subject': 'Anatomy',
      'chapter': 'Neuroanatomy',
      'topicTitle': 'Brachial Plexus Lesions & Deficits',
      'yieldLevel': 2,
      'sourceNote': 'Snell p. 462',
    },
    {
      'subject': 'Pathology',
      'chapter': 'Respiratory',
      'topicTitle': 'COPD vs Asthma Pathophysiology',
      'yieldLevel': 1,
      'sourceNote': 'Robbins p. 678',
    },
    {
      'subject': 'Pharmacology',
      'chapter': 'CNS',
      'topicTitle': 'Antiepileptic Drugs — Mechanism Map',
      'yieldLevel': 2,
      'sourceNote': 'Katzung ch. 24',
    },
    {
      'subject': 'Microbiology',
      'chapter': 'GI',
      'topicTitle': 'Hepatitis B Serology Interpretation',
      'yieldLevel': 1,
      'sourceNote': 'First Aid p. 178',
    },
    {
      'subject': 'Pathology',
      'chapter': 'Endocrine',
      'topicTitle': 'Thyroid Disorders — Functional Classification',
      'yieldLevel': 1,
      'sourceNote': 'Robbins p. 1102',
    },
    {
      'subject': 'Anatomy',
      'chapter': 'Musculoskeletal',
      'topicTitle': 'Rotator Cuff Muscles & Innervation',
      'yieldLevel': 3,
      'sourceNote': 'Moore p. 811',
    },
  ];

  /// Companions for the built-in sample syllabus.
  static List<TopicsCompanion> sampleCompanions() => sampleTopicsJson
      .map((e) => TopicsCompanion.insert(
            subject: e['subject'] as String,
            chapter: e['chapter'] as String,
            topicTitle: e['topicTitle'] as String,
            yieldLevel: Value((e['yieldLevel'] as num).toInt()),
            sourceNote: Value(e['sourceNote'] as String?),
          ))
      .toList();
}
