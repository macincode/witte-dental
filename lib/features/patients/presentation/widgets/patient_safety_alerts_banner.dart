import 'package:dio/dio.dart' show Options;
import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../../core/constants/api_endpoints.dart';
import '../../../../core/services/dio_service.dart';

class PatientSafetyAlertsBanner extends StatefulWidget {
  const PatientSafetyAlertsBanner({
    super.key,
    required this.patientId,
    this.canManage = false,
  });

  final dynamic patientId;
  final bool canManage;

  static List<Map<String, dynamic>> findDrugConflicts(
    List<Map<String, dynamic>> alerts,
    String medicineName,
  ) {
    final med = medicineName.trim().toLowerCase();
    if (med.isEmpty) return const [];
    return alerts.where((alert) {
      if (alert['is_active'] == false || alert['is_active'] == 0) return false;
      final keywords = (alert['drug_keywords'] ?? '')
          .toString()
          .split(',')
          .map((e) => e.trim().toLowerCase())
          .where((e) => e.isNotEmpty)
          .toList();
      final title = (alert['title'] ?? '').toString().toLowerCase();
      return keywords.any((k) => med.contains(k) || k.contains(med)) ||
          (keywords.isEmpty && title.isNotEmpty && med.contains(title));
    }).toList();
  }

  @override
  State<PatientSafetyAlertsBanner> createState() =>
      _PatientSafetyAlertsBannerState();
}

class _PatientSafetyAlertsBannerState extends State<PatientSafetyAlertsBanner> {
  final ApiServices _api = Get.find<ApiServices>();
  bool _loading = true;
  List<Map<String, dynamic>> _alerts = [];

  @override
  void initState() {
    super.initState();
    _loadAlerts();
  }

  @override
  void didUpdateWidget(covariant PatientSafetyAlertsBanner oldWidget) {
    super.didUpdateWidget(oldWidget);
    if ('${oldWidget.patientId}' != '${widget.patientId}') {
      _loadAlerts();
    }
  }

  Future<void> _loadAlerts() async {
    final pid = widget.patientId?.toString().trim() ?? '';
    if (pid.isEmpty || pid == '0') {
      if (mounted) setState(() => _loading = false);
      return;
    }
    try {
      final res = await _api.get(
        ApiEndpoints.patientClinicalAlerts,
        queryParameters: {'patient_id': pid},
        options: Options(extra: const {'suppressErrorPage': true}),
      );
      final body = res.data;
      if (body is Map && body['data'] is Map && mounted) {
        final d = body['data'] as Map;
        final custom = ((d['alerts'] as List?) ?? [])
            .whereType<Map>()
            .map(Map<String, dynamic>.from)
            .where((a) => a['is_active'] != false && a['is_active'] != 0)
            .toList();
        final derived = ((d['medical_history_alerts'] as List?) ?? [])
            .whereType<Map>()
            .map(Map<String, dynamic>.from)
            .toList();
        setState(() {
          _alerts = [...custom, ...derived];
          _loading = false;
        });
        return;
      }
    } catch (_) {}
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _openAddSheet() async {
    final titleCtrl = TextEditingController();
    final keywordsCtrl = TextEditingController();
    final notesCtrl = TextEditingController();
    var alertType = 'allergy';
    var severity = 'critical';
    var saving = false;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) => Padding(
          padding: EdgeInsets.fromLTRB(
            16,
            16,
            16,
            MediaQuery.of(ctx).viewInsets.bottom + 20,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'Add Clinical Alert / Drug Allergy',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        initialValue: alertType,
                        decoration: const InputDecoration(
                          labelText: 'Type',
                          border: OutlineInputBorder(),
                        ),
                        items: const [
                          DropdownMenuItem(
                            value: 'allergy',
                            child: Text('Drug Allergy'),
                          ),
                          DropdownMenuItem(
                            value: 'medical',
                            child: Text('Medical Alert'),
                          ),
                          DropdownMenuItem(
                            value: 'drug',
                            child: Text('Drug Interaction'),
                          ),
                          DropdownMenuItem(
                            value: 'precaution',
                            child: Text('Precaution'),
                          ),
                        ],
                        onChanged: (v) =>
                            setSheetState(() => alertType = v ?? 'allergy'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        initialValue: severity,
                        decoration: const InputDecoration(
                          labelText: 'Severity',
                          border: OutlineInputBorder(),
                        ),
                        items: const [
                          DropdownMenuItem(
                            value: 'critical',
                            child: Text('Critical'),
                          ),
                          DropdownMenuItem(value: 'high', child: Text('High')),
                          DropdownMenuItem(
                            value: 'moderate',
                            child: Text('Moderate'),
                          ),
                          DropdownMenuItem(value: 'low', child: Text('Low')),
                        ],
                        onChanged: (v) =>
                            setSheetState(() => severity = v ?? 'critical'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: titleCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Alert Title *',
                    hintText: 'e.g. Penicillin Allergy',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: keywordsCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Drug Trigger Keywords (comma-separated)',
                    hintText: 'penicillin, amoxicillin, augmentin',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: notesCtrl,
                  maxLines: 2,
                  decoration: const InputDecoration(
                    labelText: 'Reaction / Clinical Notes',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 14),
                FilledButton(
                  onPressed: saving
                      ? null
                      : () async {
                          if (titleCtrl.text.trim().isEmpty) return;
                          setSheetState(() => saving = true);
                          try {
                            final res = await _api.post(
                              ApiEndpoints.storePatientAlert,
                              data: {
                                'patient_id': widget.patientId,
                                'alert_type': alertType,
                                'severity': severity,
                                'title': titleCtrl.text.trim(),
                                'drug_keywords': keywordsCtrl.text.trim(),
                                'reaction_notes': notesCtrl.text.trim(),
                              },
                            );
                            if (res.statusCode != null &&
                                res.statusCode! < 300) {
                              if (ctx.mounted) Navigator.of(ctx).pop();
                              await _loadAlerts();
                            }
                          } finally {
                            setSheetState(() => saving = false);
                          }
                        },
                  child: Text(saving ? 'Saving...' : 'Save Safety Alert'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const SizedBox.shrink();
    final hasAlerts = _alerts.isNotEmpty;
    final hasCritical = _alerts.any(
      (a) => ['critical', 'high'].contains('${a['severity']}'.toLowerCase()),
    );

    final bgColor = !hasAlerts
        ? Colors.green.withValues(alpha: 0.08)
        : (hasCritical
              ? Colors.red.withValues(alpha: 0.12)
              : Colors.amber.withValues(alpha: 0.12));
    final borderColor = !hasAlerts
        ? Colors.green.withValues(alpha: 0.35)
        : (hasCritical
              ? Colors.red.withValues(alpha: 0.45)
              : Colors.amber.withValues(alpha: 0.45));
    final textColor = !hasAlerts
        ? Colors.green.shade800
        : (hasCritical ? Colors.red.shade800 : Colors.amber.shade900);

    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(top: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                hasAlerts
                    ? Icons.warning_amber_rounded
                    : Icons.verified_user_rounded,
                color: textColor,
                size: 18,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  hasAlerts
                      ? 'Clinical Safety Alerts (${_alerts.length} Active)'
                      : 'No Active Drug Allergies or Medical Alerts',
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 12.5,
                    color: textColor,
                  ),
                ),
              ),
              if (widget.canManage)
                TextButton.icon(
                  onPressed: _openAddSheet,
                  icon: const Icon(Icons.add, size: 16),
                  label: const Text(
                    'Add Alert',
                    style: TextStyle(fontSize: 12),
                  ),
                  style: TextButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                  ),
                ),
            ],
          ),
          if (hasAlerts) ...[
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: _alerts.map((a) {
                final isDerived = a['is_derived'] == true;
                return InputChip(
                  label: Text(
                    '[${(a['severity'] ?? 'high').toString().toUpperCase()}] ${a['title'] ?? ''}',
                    style: const TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  deleteIcon: (!isDerived && widget.canManage)
                      ? const Icon(Icons.check_circle_outline, size: 15)
                      : null,
                  onDeleted: (!isDerived && widget.canManage)
                      ? () async {
                          await _api.put(
                            ApiEndpoints.resolvePatientAlert,
                            data: {'id': a['id'], 'is_active': false},
                          );
                          await _loadAlerts();
                        }
                      : null,
                );
              }).toList(),
            ),
          ],
        ],
      ),
    );
  }
}
