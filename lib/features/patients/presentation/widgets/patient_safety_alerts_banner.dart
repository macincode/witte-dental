import 'package:dio/dio.dart' show Options;
import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../../core/constants/api_endpoints.dart';
import '../../../../core/controllers/theme_controller.dart';
import '../../../../core/services/dio_service.dart';
import '../../../../core/theme/app_theme.dart';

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

    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final pureDark =
        (Get.isRegistered<ThemeController>() &&
            Get.find<ThemeController>().isPureDark) ||
        theme.scaffoldBackgroundColor == AppTheme.pureDarkBackgroundColor;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      backgroundColor: pureDark
          ? AppTheme.pureDarkSurfaceColor
          : scheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) => Padding(
          padding: EdgeInsets.fromLTRB(
            20,
            6,
            20,
            MediaQuery.of(ctx).viewInsets.bottom + 24,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        color: scheme.primary.withValues(
                          alpha: pureDark ? 0.2 : 0.12,
                        ),
                        borderRadius: BorderRadius.circular(11),
                      ),
                      child: Icon(
                        Icons.health_and_safety_outlined,
                        color: scheme.primary,
                        size: 20,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        'Add Clinical Alert / Drug Allergy',
                        style: Theme.of(ctx).textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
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
                const SizedBox(height: 12),
                TextField(
                  controller: titleCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Alert Title *',
                    hintText: 'e.g. Penicillin Allergy',
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: keywordsCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Drug Trigger Keywords (comma-separated)',
                    hintText: 'penicillin, amoxicillin, augmentin',
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: notesCtrl,
                  maxLines: 2,
                  decoration: const InputDecoration(
                    labelText: 'Reaction / Clinical Notes',
                  ),
                ),
                const SizedBox(height: 16),
                FilledButton(
                  style: FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(48),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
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
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final pureDark =
        (Get.isRegistered<ThemeController>() &&
            Get.find<ThemeController>().isPureDark) ||
        theme.scaffoldBackgroundColor == AppTheme.pureDarkBackgroundColor;
    final hasAlerts = _alerts.isNotEmpty;
    final hasCritical = _alerts.any(
      (a) => ['critical', 'high'].contains('${a['severity']}'.toLowerCase()),
    );

    final Color accentColor;
    final Color bgColor;
    final Color borderColor;
    if (!hasAlerts) {
      accentColor = AppTheme.successColor;
      bgColor = pureDark ? AppTheme.pureDarkSurfaceColor : scheme.surface;
      borderColor = pureDark
          ? AppTheme.pureDarkBorderColor
          : scheme.outlineVariant;
    } else if (hasCritical) {
      accentColor = isDark ? const Color(0xFFF87171) : const Color(0xFFB91C1C);
      bgColor = pureDark
          ? const Color(0xFF2B0B0E)
          : (isDark
                ? accentColor.withValues(alpha: 0.15)
                : const Color(0xFFFEF2F2));
      borderColor = accentColor.withValues(alpha: isDark ? 0.45 : 0.32);
    } else {
      accentColor = isDark ? const Color(0xFFFBBF24) : const Color(0xFFB45309);
      bgColor = pureDark
          ? const Color(0xFF2A1805)
          : (isDark
                ? accentColor.withValues(alpha: 0.14)
                : const Color(0xFFFFFBEB));
      borderColor = accentColor.withValues(alpha: isDark ? 0.45 : 0.32);
    }

    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(top: 6),
      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 11),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 30,
                height: 30,
                decoration: BoxDecoration(
                  color: accentColor.withValues(alpha: pureDark ? 0.18 : 0.12),
                  borderRadius: BorderRadius.circular(9),
                ),
                child: Icon(
                  hasAlerts
                      ? Icons.warning_amber_rounded
                      : Icons.verified_user_rounded,
                  color: accentColor,
                  size: 17,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  hasAlerts
                      ? 'Clinical Safety Alerts (${_alerts.length} Active)'
                      : 'No Active Drug Allergies or Medical Alerts',
                  style: theme.textTheme.bodySmall?.copyWith(
                    fontWeight: FontWeight.w700,
                    fontSize: 12.5,
                    color: hasAlerts ? accentColor : scheme.onSurface,
                  ),
                ),
              ),
              if (widget.canManage)
                TextButton.icon(
                  onPressed: _openAddSheet,
                  icon: Icon(Icons.add_rounded, size: 16, color: accentColor),
                  label: Text(
                    'Add Alert',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: accentColor,
                    ),
                  ),
                  style: TextButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    backgroundColor: accentColor.withValues(alpha: 0.12),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(20),
                    ),
                  ),
                ),
            ],
          ),
          if (hasAlerts) ...[
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: _alerts.map((a) {
                final isDerived = a['is_derived'] == true;
                final severityText = (a['severity'] ?? 'high')
                    .toString()
                    .toUpperCase();
                final titleText = (a['title'] ?? '').toString();
                final isItemCritical = [
                  'critical',
                  'high',
                ].contains('${a['severity']}'.toLowerCase());
                final pillColor = isItemCritical
                    ? (isDark
                          ? const Color(0xFFF87171)
                          : const Color(0xFFB91C1C))
                    : (isDark
                          ? const Color(0xFFFBBF24)
                          : const Color(0xFFB45309));

                return Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: pureDark
                        ? Colors.black.withValues(alpha: 0.45)
                        : scheme.surface.withValues(alpha: isDark ? 0.55 : 0.9),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: pillColor.withValues(alpha: 0.35),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 7,
                        height: 7,
                        decoration: BoxDecoration(
                          color: pillColor,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          '[$severityText] $titleText',
                          style: theme.textTheme.labelSmall?.copyWith(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: scheme.onSurface,
                          ),
                        ),
                      ),
                      if (!isDerived && widget.canManage) ...[
                        const SizedBox(width: 6),
                        InkWell(
                          borderRadius: BorderRadius.circular(12),
                          onTap: () async {
                            await _api.put(
                              ApiEndpoints.resolvePatientAlert,
                              data: {'id': a['id'], 'is_active': false},
                            );
                            await _loadAlerts();
                          },
                          child: Padding(
                            padding: const EdgeInsets.all(2),
                            child: Icon(
                              Icons.check_circle_outline_rounded,
                              size: 16,
                              color: pillColor,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                );
              }).toList(),
            ),
          ],
        ],
      ),
    );
  }
}
