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

/// Formats `YYYY-MM-DD` (or ISO timestamps) to web-style `DD-MM-YYYY`.
String formatDisplayDate(dynamic rawDate) {
  final iso = formatAppointmentDate(rawDate);
  if (iso.isEmpty) return '';
  final match = RegExp(r'^(\d{4})-(\d{2})-(\d{2})$').firstMatch(iso);
  if (match != null) {
    return '${match.group(3)}-${match.group(2)}-${match.group(1)}';
  }
  return iso;
}

class WebAppointmentStatus {
  const WebAppointmentStatus({required this.label, this.subtext});

  final String label;
  final String? subtext;
}

bool _isTruthyFlag(dynamic value) {
  if (value == true || value == 1) return true;
  final s = (value ?? '').toString().trim().toLowerCase();
  return s == '1' || s == 'true' || s == 'yes';
}

String? _findSubsequentAppointmentDate(
  Map<String, dynamic> current,
  List<Map<String, dynamic>>? allAppointments,
) {
  final directNext = formatDisplayDate(
    current['next_appointment_date'] ?? current['rescheduled_date'],
  );
  if (directNext.isNotEmpty) return directNext;
  if (allAppointments == null || allAppointments.isEmpty) return null;

  final serviceId = (current['service_id'] ?? '').toString().trim();
  if (serviceId.isEmpty || serviceId == 'null') return null;

  final currentId = int.tryParse('${current['id'] ?? ''}');
  final currentIso = formatAppointmentDate(current['appointment_date']);

  final candidates = <Map<String, dynamic>>[];
  for (final other in allAppointments) {
    if (identical(other, current)) continue;
    final otherId = int.tryParse('${other['id'] ?? ''}');
    if (currentId != null && otherId != null && otherId == currentId) continue;

    final otherService = (other['service_id'] ?? '').toString().trim();
    if (otherService != serviceId) continue;

    final otherIso = formatAppointmentDate(other['appointment_date']);
    if (otherIso.isEmpty) continue;

    if (currentIso.isNotEmpty && otherIso.compareTo(currentIso) < 0) continue;
    if (otherIso == currentIso &&
        currentId != null &&
        otherId != null &&
        otherId <= currentId) {
      continue;
    }
    candidates.add(other);
  }

  if (candidates.isEmpty) return null;
  candidates.sort((a, b) {
    final da = formatAppointmentDate(a['appointment_date']);
    final db = formatAppointmentDate(b['appointment_date']);
    final cmp = da.compareTo(db);
    if (cmp != 0) return cmp;
    final ia = int.tryParse('${a['id'] ?? ''}') ?? 0;
    final ib = int.tryParse('${b['id'] ?? ''}') ?? 0;
    return ia.compareTo(ib);
  });

  final nextDate = formatDisplayDate(candidates.first['appointment_date']);
  return nextDate.isNotEmpty ? nextDate : null;
}

/// Maps backend `appointment_status` values using the exact logic of
/// `DiagnosisSummary.jsx` (`renderTreatmentStatus`).
WebAppointmentStatus formatWebAppointmentStatus(
  Map<String, dynamic> apt, {
  List<Map<String, dynamic>>? allAppointments,
}) {
  final raw = (apt['appointment_status'] ?? apt['status'] ?? '')
      .toString()
      .trim();
  final lower = raw.toLowerCase();
  final hasNext = _isTruthyFlag(apt['has_next_appointment']);
  final isBooked = _isTruthyFlag(apt['is_booked']);

  if (lower == 'next') {
    final nextDate = _findSubsequentAppointmentDate(apt, allAppointments);
    return WebAppointmentStatus(
      label: 'Appointment Completed',
      subtext: nextDate != null ? 'Next: $nextDate' : null,
    );
  }

  if (lower == 'rescheduled') {
    final nextDate = _findSubsequentAppointmentDate(apt, allAppointments);
    return WebAppointmentStatus(
      label: 'Rescheduled',
      subtext: nextDate != null ? 'to $nextDate' : null,
    );
  }

  if (lower == 'completed') {
    if (hasNext) {
      final nextDate = _findSubsequentAppointmentDate(apt, allAppointments);
      return WebAppointmentStatus(
        label: 'Appointment Completed',
        subtext: nextDate != null ? 'Next: $nextDate' : null,
      );
    }
    return const WebAppointmentStatus(label: 'Completed');
  }

  if (lower == 'cancel' || lower == 'cancelled') {
    return const WebAppointmentStatus(label: 'Cancelled');
  }

  if (isBooked && (lower.isEmpty || lower == 'booked')) {
    return const WebAppointmentStatus(label: 'Booked');
  }

  if (raw.isEmpty) {
    return const WebAppointmentStatus(label: 'Open');
  }

  return WebAppointmentStatus(label: raw);
}

class WebAppointmentInfo {
  const WebAppointmentInfo({
    required this.aptId,
    required this.dateDisplay,
    required this.timeDisplay,
    required this.typeOrTooth,
    required this.diagnosisName,
    required this.treatmentMethod,
    required this.doctorName,
    required this.totalDisplay,
    required this.summaries,
    required this.branchName,
  });

  final String aptId;
  final String dateDisplay;
  final String timeDisplay;
  final String typeOrTooth;
  final String diagnosisName;
  final String treatmentMethod;
  final String doctorName;
  final String totalDisplay;
  final List<Map<String, dynamic>> summaries;
  final String branchName;
}

double? _toDoubleValue(dynamic v) {
  if (v == null) return null;
  if (v is num) return v.toDouble();
  final cleaned = v.toString().replaceAll(RegExp('[^0-9.-]'), '');
  if (cleaned.isEmpty) return null;
  return double.tryParse(cleaned);
}

/// Extracts clinical columns matching the web Patient Appointments table:
/// Date, APT ID, Type / Tooth No., Diagnosis Name, Doctor Name,
/// Treatment Method, Total, and Summary entries.
WebAppointmentInfo extractWebAppointmentInfo(Map<String, dynamic> apt) {
  var parsedTreatment = <String, dynamic>{};
  final rawPt = apt['patient_treatment'];
  if (rawPt is Map) {
    parsedTreatment = Map<String, dynamic>.from(rawPt);
  } else if (rawPt is String && rawPt.trim().startsWith('{')) {
    try {
      final decoded = jsonDecode(rawPt);
      if (decoded is Map) {
        parsedTreatment = Map<String, dynamic>.from(decoded);
      }
    } catch (_) {}
  }

  final rawAptId = (apt['appointment_id'] ?? apt['apt_id'] ?? '')
      .toString()
      .trim();
  final aptId = rawAptId.isNotEmpty
      ? rawAptId
      : (apt['id'] != null ? '#${apt['id']}' : '-');

  final dateDisplay = formatDisplayDate(apt['appointment_date'] ?? apt['date']);
  final timeDisplay = (apt['appointment_time'] ?? '').toString().trim();

  final rawType = (parsedTreatment['type'] ?? apt['type'] ?? '')
      .toString()
      .trim();
  final rawTooth = (parsedTreatment['tooth'] ?? apt['tooth'] ?? '')
      .toString()
      .trim();
  final String typeOrTooth;
  if (rawTooth.isNotEmpty &&
      rawTooth.toLowerCase() != 'null' &&
      rawType.toLowerCase() != 'general') {
    typeOrTooth = 'Tooth $rawTooth';
  } else if (rawType.isNotEmpty && rawType.toLowerCase() != 'null') {
    typeOrTooth = rawType;
  } else {
    typeOrTooth = 'general';
  }

  final problemObj = parsedTreatment['problem'] ?? apt['problem'];
  final problemName = problemObj is Map
      ? (problemObj['name'] ?? '').toString().trim()
      : '';
  final treatmentName = (apt['treatment_name'] ?? '').toString().trim();
  final diagnosisName = problemName.isNotEmpty
      ? problemName
      : (treatmentName.isNotEmpty
            ? treatmentName
            : formatTreatmentSummary(apt));

  final itemsRaw = parsedTreatment['itemsPr'] ?? apt['itemsPr'];
  final methods = <String>[];
  double itemsTotal = 0;
  var hasItemPrice = false;
  if (itemsRaw is List) {
    for (final entry in itemsRaw.whereType<Map>()) {
      final m =
          (entry['mname'] ??
                  entry['method_name'] ??
                  entry['treatment_method'] ??
                  entry['name'] ??
                  '')
              .toString()
              .trim();
      if (m.isNotEmpty && !methods.contains(m)) {
        methods.add(m);
      }
      final itemCost = _toDoubleValue(
        entry['totalCost'] ??
            entry['total_cost'] ??
            entry['cost'] ??
            entry['amount'] ??
            entry['price'],
      );
      if (itemCost != null) {
        hasItemPrice = true;
        itemsTotal += itemCost;
      }
    }
  }

  final fallbackMethod =
      (apt['treatment_method'] ??
              apt['method_name'] ??
              (problemName.isNotEmpty && treatmentName.isNotEmpty
                  ? treatmentName
                  : ''))
          .toString()
          .trim();
  final treatmentMethod = methods.isNotEmpty
      ? methods.join(', ')
      : (fallbackMethod.isNotEmpty ? fallbackMethod : '-');

  final explicitTotal = _toDoubleValue(
    parsedTreatment['totalCost'] ??
        parsedTreatment['total_cost'] ??
        parsedTreatment['total'] ??
        apt['totalCost'] ??
        apt['total_cost'] ??
        apt['total'],
  );
  final resolvedTotal = explicitTotal ?? (hasItemPrice ? itemsTotal : null);
  final totalDisplay = resolvedTotal != null
      ? '₹${resolvedTotal.toStringAsFixed(2)}'
      : '-';

  final summaries = <Map<String, dynamic>>[];
  final rawSummaries = apt['summaries'];
  if (rawSummaries is List) {
    for (final s in rawSummaries) {
      if (s is Map) {
        summaries.add(Map<String, dynamic>.from(s));
      } else if (s != null && s.toString().trim().isNotEmpty) {
        summaries.add({'summary': s.toString().trim()});
      }
    }
  } else if (rawSummaries is String && rawSummaries.trim().isNotEmpty) {
    summaries.add({'summary': rawSummaries.trim()});
  }

  final doctorName = formatDoctorName(
    apt['doctor_name'] ?? apt['doctor_first_name'],
  );
  final branchName = (apt['hospital_name'] ?? '').toString().trim();

  return WebAppointmentInfo(
    aptId: aptId,
    dateDisplay: dateDisplay.isNotEmpty ? dateDisplay : '-',
    timeDisplay: timeDisplay,
    typeOrTooth: typeOrTooth,
    diagnosisName: diagnosisName,
    treatmentMethod: treatmentMethod,
    doctorName: doctorName,
    totalDisplay: totalDisplay,
    summaries: summaries,
    branchName: branchName,
  );
}

class WebTreatmentPaymentItem {
  const WebTreatmentPaymentItem({
    required this.title,
    required this.methodSummary,
    required this.typeOrTooth,
    required this.doctorName,
    required this.dateDisplay,
    required this.totalAmount,
    required this.discountAmount,
    required this.discountedTotal,
    required this.paidAmount,
    required this.dueAmount,
    required this.statusLabel,
    this.appointmentId,
    this.treatmentId,
    this.serviceId,
    this.patientId,
    this.paymentTransactionId,
    this.discountType = '',
    this.discountInput = 0,
    this.sortDateIso = '',
    this.paymentHistory = const [],
  });

  final String title;
  final String methodSummary;
  final String typeOrTooth;
  final String doctorName;
  final String dateDisplay;
  final double totalAmount;
  final double discountAmount;
  final double discountedTotal;
  final double paidAmount;
  final double dueAmount;
  final String statusLabel;
  final int? appointmentId;
  final int? treatmentId;
  final int? serviceId;
  final int? patientId;
  final int? paymentTransactionId;
  final String discountType;
  final double discountInput;
  final String sortDateIso;
  final List<Map<String, dynamic>> paymentHistory;
}

/// Parses `POST /list_payment_trans` response rows using the exact math of
/// `payment.jsx` (`getPaymentCalculation`, `paidDisplay`, and `due`).
List<WebTreatmentPaymentItem> extractTreatmentPayments(dynamic rawBody) {
  var rawRows = const <dynamic>[];
  if (rawBody is Map && rawBody['data'] is List) {
    rawRows = rawBody['data'] as List;
  } else if (rawBody is List) {
    rawRows = rawBody;
  }
  if (rawRows.isEmpty) return const [];

  final results = <WebTreatmentPaymentItem>[];
  for (final entry in rawRows.whereType<Map>()) {
    final row = Map<String, dynamic>.from(entry);
    final paymentList = row['payment'] is List
        ? (row['payment'] as List).whereType<Map>().toList()
        : <Map>[row];
    if (paymentList.isEmpty) continue;

    final p = Map<String, dynamic>.from(paymentList.first);
    final services = p['services'] is List
        ? (p['services'] as List).whereType<Map>().toList()
        : const <Map>[];

    var totalAmount = _toDoubleValue(p['total']) ?? 0;
    final titles = <String>[];
    final methods = <String>[];
    final types = <String>[];
    int? appointmentId;
    int? treatmentId;
    int? serviceId;
    int? paymentPatientId;
    // Legacy payment rows can have no linked treatment services. Read the
    // transaction ID from the payment itself so its due can still be paid.
    final paymentTransactionId = int.tryParse(
      '${p['payment_transaction_id'] ?? p['payment_id'] ?? ''}',
    );

    for (final svc in services) {
      appointmentId ??= int.tryParse('${svc['appointment_id'] ?? ''}');
      treatmentId ??= int.tryParse('${svc['treatment_id'] ?? ''}');
      serviceId ??= int.tryParse('${svc['service_id'] ?? ''}');
      paymentPatientId ??= int.tryParse('${svc['patient_id'] ?? ''}');

      final rawPt = svc['patient_treatment'];
      var pt = <String, dynamic>{};
      if (rawPt is Map) {
        pt = Map<String, dynamic>.from(rawPt);
      } else if (rawPt is List && rawPt.isNotEmpty && rawPt.first is Map) {
        pt = Map<String, dynamic>.from(rawPt.first as Map);
      } else if (rawPt is String) {
        final trimmedPt = rawPt.trim();
        if (trimmedPt.startsWith('{') || trimmedPt.startsWith('[')) {
          try {
            final decoded = jsonDecode(trimmedPt);
            if (decoded is Map) {
              pt = Map<String, dynamic>.from(decoded);
            } else if (decoded is List &&
                decoded.isNotEmpty &&
                decoded.first is Map) {
              pt = Map<String, dynamic>.from(decoded.first as Map);
            }
          } catch (_) {}
        }
      }

      final type = (pt['type'] ?? '').toString().trim();
      final tooth = (pt['tooth'] ?? '').toString().trim();
      final typeLabel = (type == 'tooth' && tooth.isNotEmpty)
          ? 'Tooth $tooth'
          : (type.isNotEmpty ? type : 'general');
      if (!types.contains(typeLabel)) types.add(typeLabel);

      final prob = pt['problem'];
      final probName = prob is Map
          ? (prob['name'] ?? '').toString().trim()
          : '';
      final fallbackName = (svc['treatment_name'] ?? '').toString().trim();
      final title = probName.isNotEmpty ? probName : fallbackName;
      if (title.isNotEmpty && !titles.contains(title)) titles.add(title);

      final itemsPr = pt['itemsPr'];
      if (itemsPr is List) {
        for (final item in itemsPr.whereType<Map>()) {
          final mname = (item['mname'] ?? item['name'] ?? '').toString().trim();
          if (mname.isNotEmpty && !methods.contains(mname)) methods.add(mname);
          if ((_toDoubleValue(p['total']) ?? 0) <= 0) {
            totalAmount += _toDoubleValue(item['price'] ?? item['cost']) ?? 0;
          }
        }
      }
    }

    // Some legacy visit rows have no total in `payment.total`. Recover their
    // billed amount from the transaction fee or the paid plus remaining balance.
    if ((_toDoubleValue(p['total']) ?? 0) <= 0) {
      final consultationFee = _toDoubleValue(p['consultation_fee']) ?? 0;
      final paidForBill =
          _toDoubleValue(p['already_paid_amount'] ?? p['paid_amt']) ?? 0;
      final balanceForBill =
          _toDoubleValue(p['balance_amount'] ?? p['balance']) ?? 0;
      final reportedTotal = consultationFee > paidForBill + balanceForBill
          ? consultationFee
          : paidForBill + balanceForBill;
      if (reportedTotal > totalAmount) totalAmount = reportedTotal;
    }

    if (appointmentId == null && p['appointment_id'] != null) {
      final rawAptIds = p['appointment_id'];
      if (rawAptIds is List && rawAptIds.isNotEmpty) {
        appointmentId = int.tryParse('${rawAptIds.first}');
      } else if (rawAptIds is String && rawAptIds.trim().startsWith('[')) {
        try {
          final decoded = jsonDecode(rawAptIds);
          if (decoded is List && decoded.isNotEmpty) {
            appointmentId = int.tryParse('${decoded.first}');
          }
        } catch (_) {}
      } else {
        appointmentId = int.tryParse('$rawAptIds');
      }
    }

    final discountType = (p['discount_type'] ?? '')
        .toString()
        .trim()
        .toLowerCase();
    final discountInput = _toDoubleValue(p['discount']) ?? 0;
    final explicitDiscountAmt = _toDoubleValue(p['discount_amt']) ?? 0;
    final paidAmount =
        _toDoubleValue(p['already_paid_amount'] ?? p['paid_amt']) ?? 0;

    double discountValue = 0;
    if (discountType == 'discount' && discountInput > 0) {
      discountValue = (totalAmount * discountInput / 100).roundToDouble();
    } else if (discountType == 'flatrate' && discountInput > 0) {
      discountValue =
          (discountInput > totalAmount ? totalAmount : discountInput)
              .roundToDouble();
    } else if (explicitDiscountAmt > 0) {
      discountValue = explicitDiscountAmt;
    }

    final calculatedDiscountedTotal = (totalAmount - discountValue) < 0
        ? 0.0
        : (totalAmount - discountValue);
    // Legacy payment rows can carry stale discount metadata even though the
    // billed amount has already been paid. Do not report a bill below its
    // collected amount; otherwise the patient sees ₹0 total against ₹2,000 paid.
    final discountedTotal = calculatedDiscountedTotal < paidAmount
        ? paidAmount
        : calculatedDiscountedTotal;
    final rawBalance = _toDoubleValue(p['balance_amount']);
    final dueAmount = discountedTotal > 0
        ? ((discountedTotal - paidAmount) > 0
              ? (discountedTotal - paidAmount)
              : 0.0)
        : (rawBalance != null && rawBalance > 0 ? rawBalance : 0.0);

    final doctors = p['doctors'] is List
        ? (p['doctors'] as List)
              .whereType<Map>()
              .map((d) => formatDoctorName(d['name'] ?? d['first_name']))
              .where((s) => s.isNotEmpty && s != 'Doctor')
              .toSet()
              .join(', ')
        : '';

    final rawDateIso = (row['date'] ?? p['date'] ?? p['updated_at'] ?? '')
        .toString()
        .trim();
    final dateDisplay = formatDisplayDate(rawDateIso);
    final String statusLabel;
    if (dueAmount > 0.01) {
      statusLabel = paidAmount > 0 ? 'Partial' : 'Due';
    } else {
      statusLabel = 'Paid';
    }
    final rawHistory = p['payment_history'] is List
        ? (p['payment_history'] as List)
              .whereType<Map>()
              .map(Map<String, dynamic>.from)
              .where((h) => (_toDoubleValue(h['paid_amt']) ?? 0) > 0)
              .toList()
        : <Map<String, dynamic>>[];
    if (rawHistory.isEmpty && paidAmount > 0) {
      rawHistory.add({
        if (paymentTransactionId != null) 'id': paymentTransactionId,
        if (p['invoice'] != null) 'invoice': p['invoice'],
        'date': p['date'] ?? rawDateIso,
        'paid_amt': paidAmount,
        'payment_mode': p['payment_mode'] ?? 'clinic',
        'payment_channel': p['payment_channel'] ?? 'offline',
        'balance': dueAmount,
        'status': statusLabel,
        'created_at': p['payment_created_at'] ?? rawDateIso,
      });
    }

    results.add(
      WebTreatmentPaymentItem(
        title: titles.isNotEmpty ? titles.join(', ') : 'Dental Treatment',
        methodSummary: methods.isNotEmpty ? methods.join(', ') : '-',
        typeOrTooth: types.isNotEmpty ? types.join(', ') : 'general',
        doctorName: doctors.isNotEmpty ? doctors : '-',
        dateDisplay: dateDisplay.isNotEmpty ? dateDisplay : '-',
        totalAmount: totalAmount,
        discountAmount: discountValue,
        discountedTotal: discountedTotal,
        paidAmount: paidAmount,
        dueAmount: dueAmount,
        statusLabel: statusLabel,
        appointmentId: appointmentId,
        treatmentId: treatmentId,
        serviceId: serviceId,
        patientId: paymentPatientId ?? int.tryParse('${p['patient_id'] ?? ''}'),
        paymentTransactionId: paymentTransactionId,
        discountType: discountType,
        discountInput: discountInput,
        sortDateIso: rawDateIso,
        paymentHistory: rawHistory,
      ),
    );
  }

  // Sort most recent first chronologically by ISO date (matching web's order).
  results.sort((a, b) {
    final da = DateTime.tryParse(a.sortDateIso);
    final db = DateTime.tryParse(b.sortDateIso);
    if (da != null && db != null) return db.compareTo(da);
    return b.sortDateIso.compareTo(a.sortDateIso);
  });
  return results;
}
