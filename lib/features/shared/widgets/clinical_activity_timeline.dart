import 'package:dio/dio.dart' show Options;
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';

import '../../../core/constants/api_endpoints.dart';
import '../../../core/services/dio_service.dart';
import '../../../core/utils/treatment_formatter.dart';
import 'animated_timeline_widgets.dart';
import 'hospital_ui.dart';

enum ClinicalTimelineMode { doctor, staff, admin }

enum _TimelineCategoryFilter { all, active, completed, operations }

/// Animated chronological clinic timeline shared across Doctor, Staff, and Admin
/// home screens, reusing [AnimatedTimelineStep].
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
  static const Color _primaryBlue = Color(0xFF145BD9);
  static const Color _completedGreen = Color(0xFF16A34A);
  static const Color _cancelledRed = Color(0xFFDC2626);
  static const Color _amber = Color(0xFFD97706);
  static const Color _purple = Color(0xFF7B61FF);
  static const Color _cyan = Color(0xFF0891B2);

  final ApiServices _api = Get.find<ApiServices>();

  late final AnimationController _entranceController;
  late final AnimationController _pulseController;

  bool _isLoading = true;
  bool _newestFirst = true;
  bool _showAll = false;
  _TimelineCategoryFilter _filter = _TimelineCategoryFilter.all;
  List<_ClinicalTimelineEntry> _entries = [];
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

  Options get _safeOptions => Options(
    validateStatus: (status) => status != null && status <= 422,
    sendTimeout: const Duration(seconds: 25),
    receiveTimeout: const Duration(seconds: 25),
    extra: const {'suppressErrorPage': true, 'retryOnConnectionReset': true},
  );

  Future<void> _load() async {
    setState(() => _isLoading = true);

    final today = DateFormat('yyyy-MM-dd').format(DateTime.now());
    final built = <_ClinicalTimelineEntry>[];
    final seenAptIds = <String>{};

    try {
      // 1. Appointments / consultations feed
      if (widget.mode == ClinicalTimelineMode.doctor &&
          widget.doctorId != null) {
        final results = await Future.wait<dynamic>([
          _safePost(ApiEndpoints.doctorAppointments, {
            'doctor_id': widget.doctorId,
            'appointment_date': today,
          }),
          _safeGet(ApiEndpoints.getAppointmentList),
        ]);

        final docToday = _extractList(results[0]);
        final allBranch = _extractList(results[1]).where((item) {
          return '${item['doctor_id'] ?? ''}' == '${widget.doctorId}';
        });

        for (final raw in [...docToday, ...allBranch]) {
          final idKey = '${raw['id'] ?? raw['appointment_id'] ?? ''}';
          if (idKey.isNotEmpty && !seenAptIds.add(idKey)) continue;
          built.add(_entryFromAppointment(raw));
        }
      } else if (widget.allowAppointments) {
        final rawList = _extractList(
          await _safeGet(ApiEndpoints.getAppointmentList),
        );
        for (final raw in rawList) {
          final idKey = '${raw['id'] ?? raw['appointment_id'] ?? ''}';
          if (idKey.isNotEmpty && !seenAptIds.add(idKey)) continue;
          built.add(_entryFromAppointment(raw));
        }
      }

      // 2. Clinical Ops & Audit Logs feed (for Staff & Admin)
      if (widget.allowClinicalOps &&
          widget.mode != ClinicalTimelineMode.doctor) {
        final opsCalls = <Future<dynamic>>[
          _safeGet(ApiEndpoints.clinicalOpsAuditLogs),
          if (widget.mode == ClinicalTimelineMode.staff) ...[
            _safeGet(ApiEndpoints.clinicalOpsLabCases),
            _safeGet(ApiEndpoints.clinicalOpsSterilizationLogs),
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
      // Partial feeds still render gracefully
    }

    built.sort((a, b) => b.sortKey.compareTo(a.sortKey));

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

  Future<dynamic> _safeGet(String path) async {
    try {
      final res = await _api.get(path, options: _safeOptions);
      return res.data;
    } catch (_) {
      return null;
    }
  }

  Future<dynamic> _safePost(String path, Map<String, dynamic> data) async {
    try {
      final res = await _api.post(path, data: data, options: _safeOptions);
      return res.data;
    } catch (_) {
      return null;
    }
  }

  List<Map<String, dynamic>> _extractList(dynamic body) {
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

  _ClinicalTimelineEntry _entryFromAppointment(Map<String, dynamic> raw) {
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
      color = _completedGreen;
      icon = Icons.check_rounded;
    } else if (lowerStatus.contains('cancel')) {
      color = _cancelledRed;
      icon = Icons.close_rounded;
    } else if (lowerStatus.contains('resched')) {
      color = _amber;
      icon = Icons.update_rounded;
    } else {
      color = _primaryBlue;
      icon = Icons.event_available_rounded;
    }

    final isActive =
        !lowerStatus.contains('complete') && !lowerStatus.contains('cancel');

    return _ClinicalTimelineEntry(
      idKey: 'apt-${raw['id'] ?? info.aptId}-$sortKey',
      kind: _TimelineEntryKind.appointment,
      badge: info.aptId != '-' ? info.aptId : 'Visit',
      title: title,
      subtitle: subtitle,
      dateDisplay: _prettyDate(info.dateDisplay),
      timeDisplay: info.timeDisplay,
      statusLabel: statusInfo.label,
      personLabel: widget.mode == ClinicalTimelineMode.doctor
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

  _ClinicalTimelineEntry _entryFromClinicalOp(Map<String, dynamic> raw) {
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
      color = _cyan;
    } else if (isSteril) {
      badge = 'Sterilization';
      title = (raw['cycleNumber'] ?? raw['autoclaveUnit'] ?? 'Cycle Log')
          .toString();
      subtitle = (raw['operatorName'] ?? 'Autoclave Verification').toString();
      icon = Icons.cleaning_services_rounded;
      color = _completedGreen;
    } else {
      badge = (raw['module'] ?? 'Audit').toString();
      title = (raw['action'] ?? raw['title'] ?? 'Clinic Event').toString();
      subtitle = (raw['actorName'] ?? raw['description'] ?? 'System Activity')
          .toString();
      icon = Icons.fact_check_rounded;
      color = _purple;
    }

    final status = (raw['status'] ?? 'Logged').toString();
    return _ClinicalTimelineEntry(
      idKey: 'op-${raw['id'] ?? title}-$created',
      kind: _TimelineEntryKind.clinicalOp,
      badge: badge,
      title: title,
      subtitle: subtitle,
      dateDisplay: _prettyDate(dateOnly.isNotEmpty ? dateOnly : created),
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

  static String _prettyDate(String raw) {
    final parsed = DateTime.tryParse(raw.trim());
    if (parsed == null) return raw;
    return DateFormat('dd MMM yyyy').format(parsed);
  }

  void _replayEntrance() {
    _entranceController
      ..reset()
      ..forward();
  }

  Future<void> _updateDoctorVisitStatus(
    Map<String, dynamic> appt,
    String newStatus,
  ) async {
    final id = appt['id'];
    if (id == null) return;
    try {
      final response = await _api.post(
        ApiEndpoints.appointmentStatusUpdate,
        data: {'id': id, 'appointment_status': newStatus},
      );
      final ok = response.statusCode != null && response.statusCode! < 300;
      Get.snackbar(
        ok ? 'Updated' : 'Error',
        ok
            ? 'Appointment marked as $newStatus'
            : ApiServices.extractErrorMessage(response.data),
        snackPosition: SnackPosition.BOTTOM,
      );
      if (ok) {
        await _load();
        widget.onAppointmentUpdated?.call();
      }
    } catch (e) {
      Get.snackbar(
        'Error',
        'Status update failed: $e',
        snackPosition: SnackPosition.BOTTOM,
      );
    }
  }

  List<_ClinicalTimelineEntry> get _filteredEntries {
    final list = _entries.where((e) {
      switch (_filter) {
        case _TimelineCategoryFilter.all:
          return true;
        case _TimelineCategoryFilter.active:
          return e.isActive;
        case _TimelineCategoryFilter.completed:
          return e.isCompleted;
        case _TimelineCategoryFilter.operations:
          return e.kind == _TimelineEntryKind.clinicalOp;
      }
    }).toList();

    if (!_newestFirst) {
      return list.reversed.toList();
    }
    return list;
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final filtered = _filteredEntries;
    final displayed = _showAll ? filtered : filtered.take(8).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: _primaryBlue.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Icon(
                Icons.timeline_rounded,
                size: 18,
                color: _primaryBlue,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          widget.title,
                          style: Theme.of(context).textTheme.titleMedium
                              ?.copyWith(fontWeight: FontWeight.bold),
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
                          color: _primaryBlue.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          '${_entries.length}',
                          style: const TextStyle(
                            color: _primaryBlue,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                  Text(
                    widget.subtitle,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                      fontSize: 11.5,
                    ),
                  ),
                ],
              ),
            ),
            ActionChip(
              avatar: Icon(
                _newestFirst
                    ? Icons.vertical_align_top_rounded
                    : Icons.vertical_align_bottom_rounded,
                size: 16,
                color: _primaryBlue,
              ),
              label: Text(
                _newestFirst ? 'Newest' : 'Oldest',
                style: const TextStyle(
                  color: _primaryBlue,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
              backgroundColor: _primaryBlue.withValues(alpha: 0.08),
              side: BorderSide(color: _primaryBlue.withValues(alpha: 0.2)),
              onPressed: () {
                setState(() => _newestFirst = !_newestFirst);
                _replayEntrance();
              },
            ),
          ],
        ),
        const SizedBox(height: 10),
        _buildFilterRow(scheme, isDark),
        const SizedBox(height: 14),
        if (_isLoading)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 24),
            child: Center(child: CircularProgressIndicator()),
          )
        else if (displayed.isEmpty)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: scheme.surfaceContainerLow,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: scheme.outlineVariant),
            ),
            child: Column(
              children: [
                Icon(
                  Icons.timeline_rounded,
                  size: 40,
                  color: _primaryBlue.withValues(alpha: 0.65),
                ),
                const SizedBox(height: 8),
                Text(
                  'No timeline events in this view yet',
                  style: Theme.of(context).textTheme.titleSmall
                      ?.copyWith(fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 4),
                Text(
                  'New visits and clinical updates will animate here automatically.',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodySmall,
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
              card: _ClinicalTimelineCard(
                entry: entry,
                isExpanded: isExpanded,
                canDoctorMutate:
                    widget.mode == ClinicalTimelineMode.doctor &&
                    entry.kind == _TimelineEntryKind.appointment &&
                    !entry.isCompleted,
                onToggle: () {
                  setState(() {
                    if (isExpanded) {
                      _expandedKeys.remove(entry.idKey);
                    } else {
                      _expandedKeys.add(entry.idKey);
                    }
                  });
                },
                onShowDetails: () => _openDetailSheet(context, entry),
                onMarkInProgress: () =>
                    _updateDoctorVisitStatus(entry.raw, 'In Progress'),
                onMarkCompleted: () =>
                    _updateDoctorVisitStatus(entry.raw, 'Completed'),
              ),
            );
          }),
          if (filtered.length > 8)
            Center(
              child: TextButton.icon(
                onPressed: () => setState(() => _showAll = !_showAll),
                icon: Icon(
                  _showAll
                      ? Icons.expand_less_rounded
                      : Icons.expand_more_rounded,
                ),
                label: Text(
                  _showAll
                      ? 'Show Recent 8'
                      : 'Show All ${filtered.length} Events',
                ),
              ),
            ),
        ],
      ],
    );
  }

  Widget _buildFilterRow(ColorScheme scheme, bool isDark) {
    final activeCount = _entries.where((e) => e.isActive).length;
    final completedCount = _entries.where((e) => e.isCompleted).length;
    final opsCount = _entries
        .where((e) => e.kind == _TimelineEntryKind.clinicalOp)
        .length;

    final chips = <(_TimelineCategoryFilter, String, int)>[
      (_TimelineCategoryFilter.all, 'All', _entries.length),
      (_TimelineCategoryFilter.active, 'Active', activeCount),
      (_TimelineCategoryFilter.completed, 'Completed', completedCount),
      if (widget.allowClinicalOps &&
          widget.mode != ClinicalTimelineMode.doctor &&
          opsCount > 0)
        (_TimelineCategoryFilter.operations, 'Ops & Audit', opsCount),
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
              label: Text('${c.$2} (${c.$3})'),
              selectedColor: _primaryBlue.withValues(alpha: 0.16),
              backgroundColor: isDark
                  ? scheme.surfaceContainerHigh
                  : scheme.surfaceContainerLow,
              labelStyle: TextStyle(
                color: selected ? _primaryBlue : scheme.onSurface,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                fontSize: 12,
              ),
              side: BorderSide(
                color: selected ? _primaryBlue : scheme.outlineVariant,
              ),
              onSelected: (_) {
                setState(() => _filter = c.$1);
                _replayEntrance();
              },
            ),
          );
        }).toList(),
      ),
    );
  }

  void _openDetailSheet(BuildContext context, _ClinicalTimelineEntry entry) {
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
            label: widget.mode == ClinicalTimelineMode.doctor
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
    );
  }
}

enum _TimelineEntryKind { appointment, clinicalOp }

class _ClinicalTimelineEntry {
  const _ClinicalTimelineEntry({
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
  final _TimelineEntryKind kind;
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
}

class _ClinicalTimelineCard extends StatelessWidget {
  const _ClinicalTimelineCard({
    required this.entry,
    required this.isExpanded,
    required this.canDoctorMutate,
    required this.onToggle,
    required this.onShowDetails,
    required this.onMarkInProgress,
    required this.onMarkCompleted,
  });

  final _ClinicalTimelineEntry entry;
  final bool isExpanded;
  final bool canDoctorMutate;
  final VoidCallback onToggle;
  final VoidCallback onShowDetails;
  final VoidCallback onMarkInProgress;
  final VoidCallback onMarkCompleted;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final dateTimeText = entry.timeDisplay.isNotEmpty
        ? '${entry.dateDisplay} • ${entry.timeDisplay}'
        : entry.dateDisplay;

    return Card(
      margin: EdgeInsets.zero,
      elevation: isExpanded ? 3 : 1,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color: isExpanded
              ? entry.accentColor.withValues(alpha: 0.45)
              : scheme.outlineVariant.withValues(alpha: 0.65),
          width: isExpanded ? 1.4 : 1,
        ),
      ),
      child: InkWell(
        onTap: onToggle,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: entry.accentColor.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(8),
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
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      dateTimeText,
                      style: Theme.of(context).textTheme.bodySmall
                          ?.copyWith(fontWeight: FontWeight.w600),
                    ),
                  ),
                  HospitalStatusBadge(label: entry.statusLabel),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      entry.title,
                      style: Theme.of(context).textTheme.titleSmall
                          ?.copyWith(fontWeight: FontWeight.w700),
                    ),
                  ),
                  AnimatedRotation(
                    turns: isExpanded ? 0.5 : 0.0,
                    duration: const Duration(milliseconds: 220),
                    child: Icon(
                      Icons.keyboard_arrow_down_rounded,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
              if (entry.subtitle.isNotEmpty) ...[
                const SizedBox(height: 4),
                Text(
                  entry.subtitle,
                  style: Theme.of(context).textTheme.bodySmall
                      ?.copyWith(color: scheme.onSurfaceVariant),
                ),
              ],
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
                            Divider(
                              height: 1,
                              color: scheme.outlineVariant.withValues(
                                alpha: 0.6,
                              ),
                            ),
                            const SizedBox(height: 8),
                            if (entry.personLabel.isNotEmpty)
                              Text(
                                entry.personLabel,
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                            if (entry.extraLabel.isNotEmpty) ...[
                              const SizedBox(height: 4),
                              Text(
                                entry.extraLabel,
                                style: Theme.of(context).textTheme.bodySmall
                                    ?.copyWith(color: scheme.onSurfaceVariant),
                              ),
                            ],
                            const SizedBox(height: 8),
                            Wrap(
                              spacing: 8,
                              runSpacing: 6,
                              children: [
                                TextButton.icon(
                                  onPressed: onShowDetails,
                                  icon: const Icon(
                                    Icons.open_in_new_rounded,
                                    size: 16,
                                  ),
                                  label: const Text('Details'),
                                ),
                                if (canDoctorMutate) ...[
                                  OutlinedButton.icon(
                                    onPressed: onMarkInProgress,
                                    icon: const Icon(
                                      Icons.play_arrow_rounded,
                                      size: 16,
                                    ),
                                    label: const Text('Start'),
                                  ),
                                  FilledButton.tonalIcon(
                                    onPressed: onMarkCompleted,
                                    icon: const Icon(
                                      Icons.check_rounded,
                                      size: 16,
                                    ),
                                    label: const Text('Complete'),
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
