import 'package:dio/dio.dart' show Options;
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';

import '../../../core/constants/api_endpoints.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/controllers/theme_controller.dart';
import '../../../core/services/dio_service.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/haptic_utils.dart';
import '../../../core/utils/treatment_formatter.dart';
import 'animated_timeline_widgets.dart';
import 'hospital_ui.dart';

enum ClinicalTimelineMode { doctor, staff, admin }

enum TimelineCategoryFilter {
  all,
  active,
  completed,
  rescheduled,
  cancelled,
  operations,
}

enum TimelineEntryKind { appointment, clinicalOp }

/// Normalized entry displayed inside [ClinicalActivityTimeline] and the
/// dedicated full-screen timeline view.
class ClinicalTimelineEntry {
  const ClinicalTimelineEntry({
    required this.idKey,
    required this.kind,
    required this.badge,
    required this.title,
    required this.subtitle,
    required this.dateDisplay,
    required this.timeDisplay,
    required this.statusLabel,
    required this.personLabel,
    required this.extraLabel,
    required this.accentColor,
    required this.icon,
    required this.isActive,
    required this.isCompleted,
    required this.sortKey,
    required this.raw,
  });

  final String idKey;
  final TimelineEntryKind kind;
  final String badge;
  final String title;
  final String subtitle;
  final String dateDisplay;
  final String timeDisplay;
  final String statusLabel;
  final String personLabel;
  final String extraLabel;
  final Color accentColor;
  final IconData icon;
  final bool isActive;
  final bool isCompleted;
  final String sortKey;
  final Map<String, dynamic> raw;

  bool get isRescheduled => statusLabel.toLowerCase().contains('resched');
  bool get isCancelled => statusLabel.toLowerCase().contains('cancel');

  bool matchesQuery(String query) {
    if (query.isEmpty) return true;
    final q = query.toLowerCase();
    return title.toLowerCase().contains(q) ||
        subtitle.toLowerCase().contains(q) ||
        badge.toLowerCase().contains(q) ||
        statusLabel.toLowerCase().contains(q) ||
        personLabel.toLowerCase().contains(q) ||
        extraLabel.toLowerCase().contains(q) ||
        dateDisplay.toLowerCase().contains(q);
  }
}

/// Shared loader, status mutator, and detail-sheet presenter used by both
/// [ClinicalActivityTimeline] and the full-screen dedicated timeline view.
class ClinicalTimelineRepository {
  static const Color primaryBlue = Color(0xFF145BD9);
  static const Color completedGreen = Color(0xFF16A34A);
  static const Color cancelledRed = Color(0xFFDC2626);
  static const Color amber = Color(0xFFD97706);
  static const Color purple = Color(0xFF7B61FF);
  static const Color cyan = Color(0xFF0891B2);

  static Options get safeOptions => Options(
    validateStatus: (status) => status != null && status <= 499,
    sendTimeout: const Duration(seconds: 25),
    receiveTimeout: const Duration(seconds: 25),
    extra: const {'suppressErrorPage': true, 'retryOnConnectionReset': true},
  );

  static Future<List<ClinicalTimelineEntry>> fetchEntries({
    required ApiServices api,
    required ClinicalTimelineMode mode,
    int? doctorId,
    bool allowAppointments = true,
    bool allowClinicalOps = true,
  }) async {
    final today = DateFormat('yyyy-MM-dd').format(DateTime.now());
    final built = <ClinicalTimelineEntry>[];
    final seenAptIds = <String>{};

    Future<dynamic> safeGet(String path) async {
      try {
        final res = await api.get(path, options: safeOptions);
        return res.data;
      } catch (_) {
        return null;
      }
    }

    Future<dynamic> safePost(String path, Map<String, dynamic> data) async {
      try {
        final res = await api.post(path, data: data, options: safeOptions);
        return res.data;
      } catch (_) {
        return null;
      }
    }

    try {
      if (mode == ClinicalTimelineMode.doctor && doctorId != null) {
        final results = await Future.wait<dynamic>([
          safePost(ApiEndpoints.doctorAppointments, {
            'doctor_id': doctorId,
            'appointment_date': today,
          }),
          safeGet(ApiEndpoints.getAppointmentList),
        ]);

        final docToday = _extractList(results[0]);
        final allBranch = _extractList(results[1]).where((item) {
          return '${item['doctor_id'] ?? ''}' == '$doctorId';
        });

        for (final raw in [...docToday, ...allBranch]) {
          final idKey = '${raw['id'] ?? raw['appointment_id'] ?? ''}';
          if (idKey.isNotEmpty && !seenAptIds.add(idKey)) continue;
          built.add(_entryFromAppointment(raw, mode));
        }
      } else if (allowAppointments) {
        final rawList = _extractList(
          await safeGet(ApiEndpoints.getAppointmentList),
        );
        for (final raw in rawList) {
          final idKey = '${raw['id'] ?? raw['appointment_id'] ?? ''}';
          if (idKey.isNotEmpty && !seenAptIds.add(idKey)) continue;
          built.add(_entryFromAppointment(raw, mode));
        }
      }

      if (allowClinicalOps && mode != ClinicalTimelineMode.doctor) {
        final opsCalls = <Future<dynamic>>[
          safeGet(ApiEndpoints.clinicalOpsAuditLogs),
          if (mode == ClinicalTimelineMode.staff) ...[
            safeGet(ApiEndpoints.clinicalOpsLabCases),
            safeGet(ApiEndpoints.clinicalOpsSterilizationLogs),
          ],
        ];
        final opsResults = await Future.wait<dynamic>(opsCalls);
        for (final r in opsResults) {
          for (final item in _extractList(r)) {
            built.add(_entryFromClinicalOp(item));
          }
        }
      }
    } catch (_) {
      // Partial feeds still render gracefully.
    }

    built.sort((a, b) => b.sortKey.compareTo(a.sortKey));
    return built;
  }

  static Future<bool> updateAppointmentStatus({
    required ApiServices api,
    required Map<String, dynamic> appt,
    required String newStatus,
  }) async {
    final rawId = appt['id'] ?? appt['appointment_id'];
    final id = rawId is int ? rawId : int.tryParse('${rawId ?? ''}');
    if (id == null) {
      Get.snackbar(
        'Unavailable',
        'Appointment identifier not found for this timeline item.',
        snackPosition: SnackPosition.BOTTOM,
      );
      return false;
    }

    HapticUtils.medium();
    try {
      final payload = <String, dynamic>{
        'id': id,
        'appointment_status': newStatus,
        if (newStatus.toLowerCase() == 'completed')
          'complete_date': DateFormat('yyyy-MM-dd').format(DateTime.now()),
      };
      final response = await api.put(
        ApiEndpoints.appointmentStatusUpdate,
        data: payload,
        options: safeOptions,
      );
      final body = response.data;
      final ok =
          response.statusCode != null &&
          response.statusCode! < 300 &&
          (body is! Map || body['status'] != false);
      if (ok) {
        HapticUtils.light();
      } else {
        HapticUtils.heavy();
      }
      Get.snackbar(
        ok ? 'Updated' : 'Update Failed',
        ok
            ? 'Appointment marked as $newStatus'
            : ApiServices.extractErrorMessage(
                body,
                fallback: 'Could not update appointment status',
              ),
        snackPosition: SnackPosition.BOTTOM,
      );
      return ok;
    } catch (e) {
      HapticUtils.heavy();
      Get.snackbar(
        'Error',
        'Status update failed: $e',
        snackPosition: SnackPosition.BOTTOM,
      );
      return false;
    }
  }

  static void openOpRoute(ClinicalTimelineEntry entry) {
    final badgeLower = entry.badge.toLowerCase();
    if (badgeLower.contains('lab')) {
      Get.toNamed(AppConstants.labCasesRoute);
    } else if (badgeLower.contains('steril')) {
      Get.toNamed(AppConstants.sterilizationLogsRoute);
    } else {
      Get.toNamed(AppConstants.auditLogsRoute);
    }
  }

  static void openDetailSheet({
    required BuildContext context,
    required ClinicalTimelineEntry entry,
    required ClinicalTimelineMode mode,
    VoidCallback? onMarkInProgress,
    VoidCallback? onMarkCompleted,
  }) {
    final canMutateAppt =
        entry.kind == TimelineEntryKind.appointment &&
        !entry.isCompleted &&
        !entry.isCancelled;
    final lowerStatus = entry.statusLabel.toLowerCase();
    final isInProgress =
        lowerStatus.contains('progress') || lowerStatus.contains('chair');

    final actions = <Widget>[
      if (entry.kind == TimelineEntryKind.appointment) ...[
        if (canMutateAppt && !isInProgress && onMarkInProgress != null)
          OutlinedButton.icon(
            onPressed: () {
              Navigator.of(context).pop();
              onMarkInProgress();
            },
            icon: const Icon(Icons.play_arrow_rounded, size: 17),
            label: const Text('Start Visit'),
          ),
        if (canMutateAppt && onMarkCompleted != null)
          FilledButton.tonalIcon(
            onPressed: () {
              Navigator.of(context).pop();
              onMarkCompleted();
            },
            icon: const Icon(Icons.check_rounded, size: 17),
            label: const Text('Complete'),
          ),
        if (mode != ClinicalTimelineMode.doctor)
          TextButton.icon(
            onPressed: () {
              Navigator.of(context).pop();
              Get.toNamed(
                AppConstants.appointmentListManagement,
                arguments: {'searchQuery': entry.title},
              );
            },
            icon: const Icon(Icons.open_in_new_rounded, size: 16),
            label: const Text('Open Appointments'),
          )
        else
          TextButton.icon(
            onPressed: () {
              Navigator.of(context).pop();
              Get.toNamed(AppConstants.doctorAppointmentsRoute);
            },
            icon: const Icon(Icons.open_in_new_rounded, size: 16),
            label: const Text('All Appointments'),
          ),
      ] else
        FilledButton.tonalIcon(
          onPressed: () {
            Navigator.of(context).pop();
            openOpRoute(entry);
          },
          icon: const Icon(Icons.open_in_new_rounded, size: 16),
          label: Text(
            entry.badge.toLowerCase().contains('lab')
                ? 'Open Lab Cases'
                : entry.badge.toLowerCase().contains('steril')
                ? 'Open Sterilization'
                : 'Open Audit Logs',
          ),
        ),
    ];

    HospitalDetailSheet.show(
      context,
      title: entry.title,
      subtitle: '${entry.badge} • ${entry.dateDisplay}',
      badge: entry.statusLabel,
      icon: entry.icon,
      fields: [
        HospitalDetailField(
          label: 'Date & Time',
          value: entry.timeDisplay.isNotEmpty
              ? '${entry.dateDisplay} • ${entry.timeDisplay}'
              : entry.dateDisplay,
          icon: Icons.schedule_rounded,
        ),
        if (entry.subtitle.isNotEmpty)
          HospitalDetailField(
            label: 'Summary',
            value: entry.subtitle,
            icon: Icons.medical_services_outlined,
          ),
        if (entry.personLabel.isNotEmpty)
          HospitalDetailField(
            label: mode == ClinicalTimelineMode.doctor
                ? 'Area / Tooth'
                : 'Doctor / Operator',
            value: entry.personLabel,
            icon: Icons.person_outline_rounded,
          ),
        if (entry.extraLabel.isNotEmpty)
          HospitalDetailField(
            label: 'Details',
            value: entry.extraLabel,
            icon: Icons.notes_rounded,
          ),
      ],
      actions: actions,
    );
  }

  static List<Map<String, dynamic>> _extractList(dynamic body) {
    if (body is Map && body['data'] is List) {
      return (body['data'] as List)
          .whereType<Map>()
          .map(Map<String, dynamic>.from)
          .toList();
    }
    if (body is List) {
      return body.whereType<Map>().map(Map<String, dynamic>.from).toList();
    }
    return const [];
  }

  static ClinicalTimelineEntry _entryFromAppointment(
    Map<String, dynamic> raw,
    ClinicalTimelineMode mode,
  ) {
    final info = extractWebAppointmentInfo(raw);
    final statusInfo = formatWebAppointmentStatus(raw);
    final lowerStatus = statusInfo.label.toLowerCase();

    final patientName =
        '${raw['patient_first_name'] ?? raw['first_name'] ?? ''} ${raw['patient_sur_name'] ?? raw['patient_surname'] ?? raw['surname'] ?? ''}'
            .trim();
    final title = patientName.isNotEmpty ? patientName : info.diagnosisName;
    final subtitle = patientName.isNotEmpty
        ? info.diagnosisName
        : info.treatmentMethod;

    final rawDate = formatAppointmentDate(
      raw['appointment_date'] ?? raw['date'] ?? raw['created_at'],
    );
    final rawTime = (raw['appointment_time'] ?? '').toString().trim();
    final sortKey = '$rawDate ${rawTime.isNotEmpty ? rawTime : '00:00'}';

    final Color color;
    final IconData icon;
    if (lowerStatus.contains('complete')) {
      color = completedGreen;
      icon = Icons.check_rounded;
    } else if (lowerStatus.contains('cancel')) {
      color = cancelledRed;
      icon = Icons.close_rounded;
    } else if (lowerStatus.contains('resched')) {
      color = amber;
      icon = Icons.update_rounded;
    } else {
      color = primaryBlue;
      icon = Icons.event_available_rounded;
    }

    final isActive =
        !lowerStatus.contains('complete') && !lowerStatus.contains('cancel');

    return ClinicalTimelineEntry(
      idKey: 'apt-${raw['id'] ?? info.aptId}-$sortKey',
      kind: TimelineEntryKind.appointment,
      badge: info.aptId != '-' ? info.aptId : 'Visit',
      title: title,
      subtitle: subtitle,
      dateDisplay: prettyDate(info.dateDisplay),
      timeDisplay: info.timeDisplay,
      statusLabel: statusInfo.label,
      personLabel: mode == ClinicalTimelineMode.doctor
          ? info.typeOrTooth
          : info.doctorName,
      extraLabel: info.treatmentMethod != '-'
          ? info.treatmentMethod
          : info.branchName,
      accentColor: color,
      icon: icon,
      isActive: isActive,
      isCompleted: lowerStatus.contains('complete'),
      sortKey: sortKey,
      raw: raw,
    );
  }

  static ClinicalTimelineEntry _entryFromClinicalOp(Map<String, dynamic> raw) {
    final created = (raw['createdAt'] ?? raw['created_at'] ?? '').toString();
    final dateOnly = formatAppointmentDate(created);
    final timeOnly = created.contains('T')
        ? created.split('T').last.split('.').first
        : (created.contains(' ') ? created.split(' ').last : '');

    final isLab = raw['caseType'] != null || raw['labName'] != null;
    final isSteril = raw['cycleNumber'] != null || raw['autoclaveUnit'] != null;

    final String badge;
    final String title;
    final String subtitle;
    final IconData icon;
    final Color color;

    if (isLab) {
      badge = 'Lab Case';
      title = (raw['patientName'] ?? raw['caseType'] ?? 'Lab Order').toString();
      subtitle = (raw['labName'] ?? raw['caseType'] ?? 'Dental Lab').toString();
      icon = Icons.biotech_rounded;
      color = cyan;
    } else if (isSteril) {
      badge = 'Sterilization';
      title = (raw['cycleNumber'] ?? raw['autoclaveUnit'] ?? 'Cycle Log')
          .toString();
      subtitle = (raw['operatorName'] ?? 'Autoclave Verification').toString();
      icon = Icons.cleaning_services_rounded;
      color = completedGreen;
    } else {
      badge = (raw['module'] ?? 'Audit').toString();
      title = (raw['action'] ?? raw['title'] ?? 'Clinic Event').toString();
      subtitle = (raw['actorName'] ?? raw['description'] ?? 'System Activity')
          .toString();
      icon = Icons.fact_check_rounded;
      color = purple;
    }

    final status = (raw['status'] ?? 'Logged').toString();
    return ClinicalTimelineEntry(
      idKey: 'op-${raw['id'] ?? title}-$created',
      kind: TimelineEntryKind.clinicalOp,
      badge: badge,
      title: title,
      subtitle: subtitle,
      dateDisplay: prettyDate(dateOnly.isNotEmpty ? dateOnly : created),
      timeDisplay: timeOnly.length >= 5 ? timeOnly.substring(0, 5) : timeOnly,
      statusLabel: status,
      personLabel: (raw['operatorName'] ?? raw['actorName'] ?? '').toString(),
      extraLabel: (raw['notes'] ?? '').toString(),
      accentColor: color,
      icon: icon,
      isActive:
          status.toLowerCase().contains('pending') ||
          status.toLowerCase().contains('progress'),
      isCompleted:
          status.toLowerCase().contains('complete') ||
          status.toLowerCase().contains('pass'),
      sortKey: '$dateOnly $timeOnly',
      raw: raw,
    );
  }

  static String prettyDate(String raw) {
    final parsed = DateTime.tryParse(raw.trim());
    if (parsed == null) return raw;
    return DateFormat('dd MMM yyyy').format(parsed);
  }
}

/// Animated chronological clinic timeline shared across Doctor, Staff, and Admin
/// home screens, reusing [AnimatedTimelineStep] and linking to the full screen
/// dedicated timeline when histories grow large (1000+ records).
class ClinicalActivityTimeline extends StatefulWidget {
  const ClinicalActivityTimeline({
    super.key,
    required this.mode,
    required this.title,
    required this.subtitle,
    this.doctorId,
    this.allowAppointments = true,
    this.allowClinicalOps = true,
    this.reloadToken = 0,
    this.onAppointmentUpdated,
  });

  final ClinicalTimelineMode mode;
  final String title;
  final String subtitle;
  final int? doctorId;
  final bool allowAppointments;
  final bool allowClinicalOps;
  final int reloadToken;
  final VoidCallback? onAppointmentUpdated;

  @override
  State<ClinicalActivityTimeline> createState() =>
      _ClinicalActivityTimelineState();
}

class _ClinicalActivityTimelineState extends State<ClinicalActivityTimeline>
    with TickerProviderStateMixin {
  final ApiServices _api = Get.find<ApiServices>();

  late final AnimationController _entranceController;
  late final AnimationController _pulseController;

  bool _isLoading = true;
  bool _newestFirst = true;
  TimelineCategoryFilter _filter = TimelineCategoryFilter.all;
  List<ClinicalTimelineEntry> _entries = [];
  final Set<String> _expandedKeys = <String>{};

  @override
  void initState() {
    super.initState();
    _entranceController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    );
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2400),
    )..repeat();
    _load();
  }

  @override
  void didUpdateWidget(covariant ClinicalActivityTimeline oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.reloadToken != widget.reloadToken ||
        oldWidget.doctorId != widget.doctorId ||
        oldWidget.mode != widget.mode) {
      _load();
    }
  }

  @override
  void dispose() {
    _entranceController.dispose();
    _pulseController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _isLoading = true);
    final built = await ClinicalTimelineRepository.fetchEntries(
      api: _api,
      mode: widget.mode,
      doctorId: widget.doctorId,
      allowAppointments: widget.allowAppointments,
      allowClinicalOps: widget.allowClinicalOps,
    );

    if (!mounted) return;
    setState(() {
      _entries = built;
      _expandedKeys.clear();
      if (built.isNotEmpty) {
        _expandedKeys.add(built.first.idKey);
      }
      _isLoading = false;
    });
    _replayEntrance();
  }

  void _replayEntrance() {
    _entranceController
      ..reset()
      ..forward();
  }

  Future<void> _updateVisitStatus(
    Map<String, dynamic> appt,
    String newStatus,
  ) async {
    final ok = await ClinicalTimelineRepository.updateAppointmentStatus(
      api: _api,
      appt: appt,
      newStatus: newStatus,
    );
    if (ok) {
      await _load();
      widget.onAppointmentUpdated?.call();
    }
  }

  void _openFullTimeline() {
    HapticUtils.selection();
    Get.toNamed(
      AppConstants.clinicalTimelineRoute,
      arguments: <String, dynamic>{
        'mode': widget.mode,
        'doctorId': widget.doctorId,
        'allowAppointments': widget.allowAppointments,
        'allowClinicalOps': widget.allowClinicalOps,
        'initialEntries': _entries,
      },
    )?.then((updated) {
      if (updated == true) {
        _load();
        widget.onAppointmentUpdated?.call();
      }
    });
  }

  List<ClinicalTimelineEntry> get _filteredEntries {
    final list = _entries.where((e) {
      switch (_filter) {
        case TimelineCategoryFilter.all:
          return true;
        case TimelineCategoryFilter.active:
          return e.isActive;
        case TimelineCategoryFilter.completed:
          return e.isCompleted;
        case TimelineCategoryFilter.rescheduled:
          return e.isRescheduled;
        case TimelineCategoryFilter.cancelled:
          return e.isCancelled;
        case TimelineCategoryFilter.operations:
          return e.kind == TimelineEntryKind.clinicalOp;
      }
    }).toList();

    return _newestFirst ? list : list.reversed.toList();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final pureDark =
        (Get.isRegistered<ThemeController>() &&
            Get.find<ThemeController>().isPureDark) ||
        theme.scaffoldBackgroundColor == AppTheme.pureDarkBackgroundColor;
    final cardColor = pureDark ? AppTheme.pureDarkSurfaceColor : scheme.surface;
    final tileBg = pureDark
        ? AppTheme.pureDarkContainerHigh
        : scheme.surfaceContainerHighest.withValues(
            alpha: isDark ? 0.35 : 0.45,
          );
    final borderColor = pureDark
        ? AppTheme.pureDarkBorderColor
        : scheme.outlineVariant;
    final filtered = _filteredEntries;
    final displayed = filtered.take(8).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: cardColor,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: borderColor),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: ClinicalTimelineRepository.primaryBlue.withValues(
                        alpha: pureDark ? 0.22 : 0.12,
                      ),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(
                      Icons.timeline_rounded,
                      size: 20,
                      color: ClinicalTimelineRepository.primaryBlue,
                    ),
                  ),
                  const SizedBox(width: 11),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Flexible(
                              child: Text(
                                widget.title,
                                style: theme.textTheme.titleMedium?.copyWith(
                                  fontWeight: FontWeight.w800,
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: ClinicalTimelineRepository.primaryBlue
                                    .withValues(alpha: 0.14),
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Text(
                                '${_entries.length}',
                                style: const TextStyle(
                                  color: ClinicalTimelineRepository.primaryBlue,
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 2),
                        Text(
                          widget.subtitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                            fontSize: 11.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: _newestFirst ? 'Newest First' : 'Oldest First',
                    visualDensity: VisualDensity.compact,
                    onPressed: () {
                      HapticUtils.selection();
                      setState(() => _newestFirst = !_newestFirst);
                      _replayEntrance();
                    },
                    style: IconButton.styleFrom(
                      backgroundColor: tileBg,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    icon: Icon(
                      _newestFirst
                          ? Icons.vertical_align_top_rounded
                          : Icons.vertical_align_bottom_rounded,
                      color: ClinicalTimelineRepository.primaryBlue,
                      size: 18,
                    ),
                  ),
                  const SizedBox(width: 4),
                  FilledButton.tonalIcon(
                    style: FilledButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    onPressed: _openFullTimeline,
                    icon: const Icon(Icons.open_in_full_rounded, size: 14),
                    label: const Text(
                      'Full',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              _buildFilterRow(
                scheme,
                cardColor: tileBg,
                borderColor: borderColor,
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        if (_isLoading)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 28),
            child: Center(child: CircularProgressIndicator()),
          )
        else if (displayed.isEmpty)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: cardColor,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: borderColor),
            ),
            child: Column(
              children: [
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: ClinicalTimelineRepository.primaryBlue.withValues(
                      alpha: pureDark ? 0.2 : 0.12,
                    ),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.timeline_rounded,
                    size: 30,
                    color: ClinicalTimelineRepository.primaryBlue,
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  'No timeline events in this view yet',
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'New visits and clinical updates will animate here automatically.',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          )
        else ...[
          ...List.generate(displayed.length, (index) {
            final entry = displayed[index];
            final isFirst = index == 0;
            final isLast = index == displayed.length - 1;
            final nextColor = !isLast
                ? displayed[index + 1].accentColor
                : entry.accentColor;
            final isExpanded = _expandedKeys.contains(entry.idKey);

            return AnimatedTimelineStep(
              key: ValueKey('clin-timeline-${entry.idKey}'),
              index: index,
              entranceAnimation: _entranceController,
              pulseAnimation: _pulseController,
              isFirst: isFirst,
              isLast: isLast,
              isExpanded: isExpanded,
              isActiveNode: entry.isActive,
              dotColor: entry.accentColor,
              nextDotColor: nextColor,
              dotIcon: entry.icon,
              onToggle: () {
                setState(() {
                  if (isExpanded) {
                    _expandedKeys.remove(entry.idKey);
                  } else {
                    _expandedKeys.add(entry.idKey);
                  }
                });
              },
              card: ClinicalTimelineCard(
                entry: entry,
                mode: widget.mode,
                isExpanded: isExpanded,
                onToggle: () {
                  setState(() {
                    if (isExpanded) {
                      _expandedKeys.remove(entry.idKey);
                    } else {
                      _expandedKeys.add(entry.idKey);
                    }
                  });
                },
                onShowDetails: () => ClinicalTimelineRepository.openDetailSheet(
                  context: context,
                  entry: entry,
                  mode: widget.mode,
                  onMarkInProgress: () =>
                      _updateVisitStatus(entry.raw, 'In Progress'),
                  onMarkCompleted: () =>
                      _updateVisitStatus(entry.raw, 'Completed'),
                ),
                onMarkInProgress: () =>
                    _updateVisitStatus(entry.raw, 'In Progress'),
                onMarkCompleted: () =>
                    _updateVisitStatus(entry.raw, 'Completed'),
              ),
            );
          }),
          if (filtered.length > 8)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Center(
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    backgroundColor: cardColor,
                    side: BorderSide(color: borderColor),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  onPressed: _openFullTimeline,
                  icon: const Icon(Icons.list_alt_rounded, size: 17),
                  label: Text('Open Full Timeline (${filtered.length} Events)'),
                ),
              ),
            ),
        ],
      ],
    );
  }

  Widget _buildFilterRow(
    ColorScheme scheme, {
    required Color cardColor,
    required Color borderColor,
  }) {
    final activeCount = _entries.where((e) => e.isActive).length;
    final completedCount = _entries.where((e) => e.isCompleted).length;
    final opsCount = _entries
        .where((e) => e.kind == TimelineEntryKind.clinicalOp)
        .length;

    final chips = <(TimelineCategoryFilter, String, int)>[
      (TimelineCategoryFilter.all, 'All', _entries.length),
      (TimelineCategoryFilter.active, 'Active', activeCount),
      (TimelineCategoryFilter.completed, 'Completed', completedCount),
      if (widget.allowClinicalOps &&
          widget.mode != ClinicalTimelineMode.doctor &&
          opsCount > 0)
        (TimelineCategoryFilter.operations, 'Ops & Audit', opsCount),
    ];

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: chips.map((c) {
          final selected = _filter == c.$1;
          return Padding(
            padding: const EdgeInsets.only(right: 8),
            child: ChoiceChip(
              selected: selected,
              showCheckmark: false,
              visualDensity: VisualDensity.compact,
              label: Text('${c.$2} (${c.$3})'),
              selectedColor: ClinicalTimelineRepository.primaryBlue.withValues(
                alpha: 0.16,
              ),
              backgroundColor: cardColor,
              labelStyle: TextStyle(
                fontSize: 12,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
                color: selected
                    ? ClinicalTimelineRepository.primaryBlue
                    : scheme.onSurface,
              ),
              side: BorderSide(
                color: selected
                    ? ClinicalTimelineRepository.primaryBlue
                    : borderColor,
              ),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(11),
              ),
              onSelected: (_) {
                HapticUtils.selection();
                setState(() => _filter = c.$1);
                _replayEntrance();
              },
            ),
          );
        }).toList(),
      ),
    );
  }
}

/// Shared expandable card rendered for a single [ClinicalTimelineEntry].
class ClinicalTimelineCard extends StatelessWidget {
  const ClinicalTimelineCard({
    super.key,
    required this.entry,
    required this.mode,
    required this.isExpanded,
    required this.onToggle,
    required this.onShowDetails,
    required this.onMarkInProgress,
    required this.onMarkCompleted,
  });

  final ClinicalTimelineEntry entry;
  final ClinicalTimelineMode mode;
  final bool isExpanded;
  final VoidCallback onToggle;
  final VoidCallback onShowDetails;
  final VoidCallback onMarkInProgress;
  final VoidCallback onMarkCompleted;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final pureDark =
        (Get.isRegistered<ThemeController>() &&
            Get.find<ThemeController>().isPureDark) ||
        theme.scaffoldBackgroundColor == AppTheme.pureDarkBackgroundColor;
    final cardColor = pureDark ? AppTheme.pureDarkSurfaceColor : scheme.surface;
    final tileBg = pureDark
        ? AppTheme.pureDarkContainerHigh
        : scheme.surfaceContainerHighest.withValues(
            alpha: isDark ? 0.38 : 0.45,
          );
    final borderColor = pureDark
        ? AppTheme.pureDarkBorderColor
        : scheme.outlineVariant;

    final dateTimeText = entry.timeDisplay.isNotEmpty
        ? '${entry.dateDisplay} • ${entry.timeDisplay}'
        : entry.dateDisplay;

    final canMutateAppointment =
        entry.kind == TimelineEntryKind.appointment &&
        !entry.isCompleted &&
        !entry.isCancelled;
    final lowerStatus = entry.statusLabel.toLowerCase();
    final alreadyInProgress =
        lowerStatus.contains('progress') || lowerStatus.contains('chair');

    return Material(
      color: cardColor,
      borderRadius: BorderRadius.circular(18),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onToggle,
        child: Container(
          padding: const EdgeInsets.all(13),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: isExpanded
                  ? entry.accentColor.withValues(alpha: 0.48)
                  : borderColor,
              width: isExpanded ? 1.3 : 1.0,
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: entry.accentColor.withValues(
                        alpha: pureDark ? 0.2 : 0.12,
                      ),
                      borderRadius: BorderRadius.circular(7),
                    ),
                    child: Text(
                      entry.badge,
                      style: TextStyle(
                        color: entry.accentColor,
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Flexible(
                    child: HospitalStatusBadge(label: entry.statusLabel),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                entry.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w800,
                  fontSize: 14.5,
                ),
              ),
              if (entry.subtitle.isNotEmpty) ...[
                const SizedBox(height: 2),
                Text(
                  entry.subtitle,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
              const SizedBox(height: 7),
              Row(
                children: [
                  Icon(
                    Icons.schedule_rounded,
                    size: 13.5,
                    color: scheme.onSurfaceVariant,
                  ),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Text(
                      dateTimeText,
                      style: theme.textTheme.labelSmall?.copyWith(
                        fontWeight: FontWeight.w600,
                        color: scheme.onSurfaceVariant,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    width: 26,
                    height: 26,
                    decoration: BoxDecoration(
                      color: tileBg,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: AnimatedRotation(
                      turns: isExpanded ? 0.5 : 0.0,
                      duration: const Duration(milliseconds: 220),
                      child: Icon(
                        Icons.keyboard_arrow_down_rounded,
                        size: 18,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                ],
              ),
              AnimatedSize(
                duration: const Duration(milliseconds: 240),
                curve: Curves.easeOutCubic,
                alignment: Alignment.topCenter,
                child: isExpanded
                    ? Padding(
                        padding: const EdgeInsets.only(top: 10),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (entry.personLabel.isNotEmpty ||
                                entry.extraLabel.isNotEmpty) ...[
                              Container(
                                width: double.infinity,
                                padding: const EdgeInsets.all(10),
                                decoration: BoxDecoration(
                                  color: tileBg,
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(
                                    color: borderColor.withValues(alpha: 0.7),
                                  ),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    if (entry.personLabel.isNotEmpty)
                                      Row(
                                        children: [
                                          Icon(
                                            mode == ClinicalTimelineMode.doctor
                                                ? Icons
                                                      .medical_information_outlined
                                                : Icons.person_outline_rounded,
                                            size: 14,
                                            color: scheme.primary,
                                          ),
                                          const SizedBox(width: 6),
                                          Expanded(
                                            child: Text(
                                              entry.personLabel,
                                              style: theme.textTheme.bodySmall
                                                  ?.copyWith(
                                                    fontWeight: FontWeight.w600,
                                                  ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    if (entry.personLabel.isNotEmpty &&
                                        entry.extraLabel.isNotEmpty)
                                      const SizedBox(height: 4),
                                    if (entry.extraLabel.isNotEmpty)
                                      Row(
                                        children: [
                                          Icon(
                                            Icons.notes_rounded,
                                            size: 14,
                                            color: scheme.onSurfaceVariant,
                                          ),
                                          const SizedBox(width: 6),
                                          Expanded(
                                            child: Text(
                                              entry.extraLabel,
                                              style: theme.textTheme.bodySmall
                                                  ?.copyWith(
                                                    color:
                                                        scheme.onSurfaceVariant,
                                                  ),
                                            ),
                                          ),
                                        ],
                                      ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 10),
                            ],
                            Wrap(
                              spacing: 6,
                              runSpacing: 6,
                              children: [
                                OutlinedButton.icon(
                                  style: OutlinedButton.styleFrom(
                                    visualDensity: VisualDensity.compact,
                                    side: BorderSide(color: borderColor),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 6,
                                    ),
                                  ),
                                  onPressed: onShowDetails,
                                  icon: const Icon(
                                    Icons.info_outline_rounded,
                                    size: 15,
                                  ),
                                  label: const Text('Details'),
                                ),
                                if (canMutateAppointment) ...[
                                  if (!alreadyInProgress)
                                    OutlinedButton.icon(
                                      style: OutlinedButton.styleFrom(
                                        visualDensity: VisualDensity.compact,
                                        side: BorderSide(color: borderColor),
                                        shape: RoundedRectangleBorder(
                                          borderRadius: BorderRadius.circular(
                                            10,
                                          ),
                                        ),
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 10,
                                          vertical: 6,
                                        ),
                                      ),
                                      onPressed: onMarkInProgress,
                                      icon: const Icon(
                                        Icons.play_arrow_rounded,
                                        size: 16,
                                      ),
                                      label: const Text('Start'),
                                    ),
                                  FilledButton.tonalIcon(
                                    style: FilledButton.styleFrom(
                                      visualDensity: VisualDensity.compact,
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(10),
                                      ),
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 10,
                                        vertical: 6,
                                      ),
                                    ),
                                    onPressed: onMarkCompleted,
                                    icon: const Icon(
                                      Icons.check_rounded,
                                      size: 16,
                                    ),
                                    label: const Text('Complete'),
                                  ),
                                ] else if (entry.kind ==
                                    TimelineEntryKind.clinicalOp) ...[
                                  OutlinedButton.icon(
                                    style: OutlinedButton.styleFrom(
                                      visualDensity: VisualDensity.compact,
                                      side: BorderSide(color: borderColor),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(10),
                                      ),
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 10,
                                        vertical: 6,
                                      ),
                                    ),
                                    onPressed: () =>
                                        ClinicalTimelineRepository.openOpRoute(
                                          entry,
                                        ),
                                    icon: const Icon(
                                      Icons.open_in_new_rounded,
                                      size: 15,
                                    ),
                                    label: const Text('Open Module'),
                                  ),
                                ] else ...[
                                  OutlinedButton.icon(
                                    style: OutlinedButton.styleFrom(
                                      visualDensity: VisualDensity.compact,
                                      side: BorderSide(color: borderColor),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(10),
                                      ),
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 10,
                                        vertical: 6,
                                      ),
                                    ),
                                    onPressed: () => Get.toNamed(
                                      mode == ClinicalTimelineMode.doctor
                                          ? AppConstants.doctorAppointmentsRoute
                                          : AppConstants
                                                .appointmentListManagement,
                                      arguments:
                                          mode == ClinicalTimelineMode.doctor
                                          ? null
                                          : {'searchQuery': entry.title},
                                    ),
                                    icon: const Icon(
                                      Icons.calendar_today_rounded,
                                      size: 14,
                                    ),
                                    label: const Text('View Appts'),
                                  ),
                                ],
                              ],
                            ),
                          ],
                        ),
                      )
                    : const SizedBox.shrink(),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
