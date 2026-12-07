import 'dart:convert';

/// Extracts a human-readable treatment label from an appointment payload.
///
/// Handles both plain `treatment_name` strings and JSON-encoded
/// `treatment_plan_mapping.patient_treatment` objects returned by the backend.
String formatTreatmentSummary(Map<String, dynamic> appointment) {
  final rawName = appointment['treatment_name']?.toString().trim() ?? '';
  if (rawName.isNotEmpty &&
      !rawName.startsWith('{') &&
      !rawName.startsWith('[')) {
    return rawName;
  }

  final rawJson =
      appointment['patient_treatment'] ??
      (rawName.startsWith('{') || rawName.startsWith('[') ? rawName : null);
  if (rawJson == null) {
    return (appointment['treatment_plan'] ?? 'Consultation').toString();
  }

  dynamic decoded = rawJson;
  if (rawJson is String) {
    final trimmed = rawJson.trim();
    if (trimmed.isEmpty) return 'Consultation';
    if (!trimmed.startsWith('{') && !trimmed.startsWith('[')) {
      return trimmed;
    }
    try {
      decoded = jsonDecode(trimmed);
    } catch (_) {
      return 'Consultation';
    }
  }

  if (decoded is List) {
    final labels = decoded
        .whereType<Map>()
        .map((m) => formatTreatmentSummary(Map<String, dynamic>.from(m)))
        .where((s) => s.isNotEmpty && s != 'Consultation')
        .toList();
    return labels.isNotEmpty ? labels.join(', ') : 'Consultation';
  }

  if (decoded is! Map) return 'Consultation';

  final map = Map<String, dynamic>.from(decoded);
  final parts = <String>[];

  void addNamesFromList(dynamic list, List<String> keys) {
    if (list is! List) return;
    for (final entry in list) {
      if (entry is Map) {
        for (final key in keys) {
          final val = entry[key]?.toString().trim() ?? '';
          if (val.isNotEmpty && !parts.contains(val)) {
            parts.add(val);
            break;
          }
        }
      }
    }
  }

  addNamesFromList(map['items'], const ['name', 'tname']);
  addNamesFromList(map['itemsPr'], const ['mname', 'name']);
  if (parts.isEmpty) {
    addNamesFromList(map['itemsP'], const ['sname', 'name']);
  }

  var diagnosis = '';
  final problem = map['problem'];
  if (problem is Map) {
    diagnosis = (problem['name'] ?? problem['dname'] ?? '').toString().trim();
  } else if (problem != null) {
    diagnosis = problem.toString().trim();
  }

  final tooth = map['tooth']?.toString().trim() ?? '';
  final price = map['discountPrice'] ?? map['price'];

  var summary = parts.isNotEmpty
      ? parts.join(' • ')
      : (diagnosis.isNotEmpty ? diagnosis : 'Consultation');
  if (parts.isNotEmpty && diagnosis.isNotEmpty) {
    summary = '$summary ($diagnosis)';
  }
  if (tooth.isNotEmpty) {
    summary = '$summary • Tooth $tooth';
  }
  if (price != null && price.toString().isNotEmpty && price.toString() != '0') {
    summary = '$summary • ₹$price';
  }
  return summary;
}

/// Formats a doctor's name without duplicating an existing "Dr." prefix.
String formatDoctorName(dynamic rawName) {
  final name = (rawName ?? '').toString().trim();
  if (name.isEmpty) return 'Doctor';
  if (RegExp(r'^dr\.?\s', caseSensitive: false).hasMatch(name) ||
      name.toLowerCase() == 'doctor') {
    return name;
  }
  return 'Dr. $name';
}

/// Formats `YYYY-MM-DD HH:MM:SS` strings cleanly into `YYYY-MM-DD`.
String formatAppointmentDate(dynamic rawDate) {
  final str = (rawDate ?? '').toString().trim();
  if (str.isEmpty) return '';
  if (str.contains(' ') && RegExp(r'^\d{4}-\d{2}-\d{2}\s').hasMatch(str)) {
    return str.split(' ').first;
  }
  if (str.contains('T') && RegExp(r'^\d{4}-\d{2}-\d{2}T').hasMatch(str)) {
    return str.split('T').first;
  }
  return str;
}

/// Strips HTML tags/entities (such as Gemini clinical report HTML) into clean
/// plain text with structured line breaks and bullets.
String stripHtmlSummary(String rawHtml) {
  var text = rawHtml.trim();
  if (text.isEmpty) return '';

  text = text
      .replaceAll(RegExp(r'^```html\s*', caseSensitive: false), '')
      .replaceAll(RegExp(r'\s*```$'), '');

  text = text
      .replaceAll(RegExp(r'<br\s*/?>', caseSensitive: false), '\n')
      .replaceAll(
        RegExp('</(p|div|h1|h2|h3|h4|h5|h6|ul|ol|tr)>', caseSensitive: false),
        '\n',
      )
      .replaceAll(RegExp('<li[^>]*>', caseSensitive: false), '\n• ')
      .replaceAll(RegExp('</li>', caseSensitive: false), '')
      .replaceAll(RegExp('<[^>]+>'), '');

  text = text
      .replaceAll('&nbsp;', ' ')
      .replaceAll('&amp;', '&')
      .replaceAll('&lt;', '<')
      .replaceAll('&gt;', '>')
      .replaceAll('&quot;', '"')
      .replaceAll('&#39;', "'")
      .replaceAll(RegExp(r'\n{3,}'), '\n\n')
      .trim();

  return text;
}

class SummaryBlock {
  const SummaryBlock({
    required this.text,
    this.isHeading = false,
    this.isBullet = false,
  });

  final String text;
  final bool isHeading;
  final bool isBullet;
}

/// Parses an HTML or Markdown-ish AI clinical summary into structured blocks
/// (section headings, bullet points, paragraphs) with zero raw HTML tags.
List<SummaryBlock> parseSummaryBlocks(String rawHtml) {
  var source = rawHtml
      .replaceAll(RegExp(r'^```html\s*', caseSensitive: false), '')
      .replaceAll(RegExp(r'\s*```$'), '')
      .trim();
  if (source.isEmpty) return const [];

  final blocks = <SummaryBlock>[];

  // Tokenize headings and list items while falling back to plain text lines.
  source = source
      .replaceAll(RegExp(r'<br\s*/?>', caseSensitive: false), '\n')
      .replaceAllMapped(
        RegExp(
          '<h[1-6][^>]*>(.*?)</h[1-6]>',
          caseSensitive: false,
          dotAll: true,
        ),
        (m) => '\n@@HEADING@@${stripHtmlSummary(m.group(1) ?? '')}\n',
      )
      .replaceAllMapped(
        RegExp('<li[^>]*>(.*?)</li>', caseSensitive: false, dotAll: true),
        (m) => '\n@@BULLET@@${stripHtmlSummary(m.group(1) ?? '')}\n',
      );

  final cleaned = stripHtmlSummary(source);
  for (final rawLine in cleaned.split('\n')) {
    final line = rawLine.trim();
    if (line.isEmpty) continue;
    if (line.startsWith('@@HEADING@@')) {
      final h = line.substring('@@HEADING@@'.length).trim();
      if (h.isNotEmpty) blocks.add(SummaryBlock(text: h, isHeading: true));
    } else if (line.startsWith('@@BULLET@@')) {
      final b = line.substring('@@BULLET@@'.length).trim();
      if (b.isNotEmpty) blocks.add(SummaryBlock(text: b, isBullet: true));
    } else if (line.startsWith('• ')) {
      blocks.add(SummaryBlock(text: line.substring(2).trim(), isBullet: true));
    } else if (line.startsWith('### ') || line.startsWith('## ')) {
      blocks.add(
        SummaryBlock(
          text: line.replaceFirst(RegExp(r'^#{1,6}\s+'), '').trim(),
          isHeading: true,
        ),
      );
    } else {
      blocks.add(SummaryBlock(text: line));
    }
  }
  return blocks;
}
