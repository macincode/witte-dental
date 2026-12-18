import 'package:dio/dio.dart' show DioException, DioExceptionType, Options;
// import 'package:flutter/foundation.dart' show debugPrint;
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';

import '../../core/constants/api_endpoints.dart';
import '../../core/constants/app_constants.dart';
import '../../core/controllers/theme_controller.dart';
import '../../core/services/dio_service.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/haptic_utils.dart';
import '../../core/utils/treatment_formatter.dart';
import '../auth/presentation/controllers/auth_controller.dart';
import '../shared/widgets/hospital_ui.dart';
import '../shared/widgets/medical_reports_section.dart';
import '../shared/widgets/role_based_drawer.dart';
import '../shared/widgets/theme_aware_app_bar.dart';
import 'patient_payments_content.dart';

bool _isPortalPureDark(BuildContext context) {
  if (Get.isRegistered<ThemeController>() &&
      Get.find<ThemeController>().isPureDark) {
    return true;
  }
  return Theme.of(context).scaffoldBackgroundColor ==
      AppTheme.pureDarkBackgroundColor;
}

dynamic _resolveActivePatientParam(AuthController auth) {
  final member = auth.selectedMember;
  final globalId =
      member?['global_patient_id']?.toString() ??
      auth.currentUser?.globalPatientId ??
      auth.currentUser?.patientRegNo;
  if (globalId != null &&
      RegExp('^(UHID|WDC|TMP)', caseSensitive: false).hasMatch(globalId)) {
    return globalId;
  }
  return member?['id'] ?? auth.currentUser?.id;
}

int? _resolveNumericMemberId(AuthController auth) {
  final raw = auth.selectedMember?['id'] ?? auth.currentUser?.id;
  if (raw is int) return raw;
  return int.tryParse(raw?.toString() ?? '');
}

class PatientAppointmentsScreen extends StatefulWidget {
  const PatientAppointmentsScreen({
    super.key,
    this.embedded = false,
    this.reloadToken = 0,
    this.onOpenDrawer,
  });

  final bool embedded;
  final int reloadToken;
  final VoidCallback? onOpenDrawer;

  @override
  State<PatientAppointmentsScreen> createState() =>
      _PatientAppointmentsScreenState();
}

class _PatientAppointmentsScreenState extends State<PatientAppointmentsScreen> {
  final ApiServices _api = Get.find<ApiServices>();
  final AuthController _auth = Get.find<AuthController>();

  bool _isLoading = true;
  String? _error;
  List<Map<String, dynamic>> _appointments = [];
  String _statusFilter = 'All';

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(covariant PatientAppointmentsScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.reloadToken != widget.reloadToken) {
      _load();
    }
  }

  Future<void> _load() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final patientParam = _resolveActivePatientParam(_auth);
      final numericId = _resolveNumericMemberId(_auth);

      var list = <dynamic>[];

      // 1. Canonical web endpoint (`DiagnosisSummary.jsx`) returning all
      // clinical fields, `summaries`, `has_next_appointment`, and statuses
      // (`Rescheduled`, `Open`, `Next`, `Completed`, `Cancel`).
      if (numericId != null) {
        final response = await _api.post(
          ApiEndpoints.patientAppointmentList,
          data: {'patient_id': numericId},
        );
        final body = response.data;
        if (body is Map && body['data'] is List) {
          list = body['data'] as List;
        }
      }

      // 2. UHID cross-branch fallback if patient has no branch member row or empty
      if (list.isEmpty && patientParam != null) {
        final paramStr = patientParam.toString();
        if (paramStr.startsWith('UHID')) {
          try {
            final crossRes = await _api.post(
              ApiEndpoints.crossBranchPatientData,
              data: {'patient_id': paramStr, 'data_type': 'appointments'},
            );
            final cBody = crossRes.data;
            if (cBody is Map && cBody['data'] is Map) {
              final nested = (cBody['data'] as Map)['appointments'];
              if (nested is List) list = nested;
            } else if (cBody is Map && cBody['data'] is List) {
              list = cBody['data'] as List;
            }
          } catch (_) {}
        }
      }

      // 3. Final fallback to legacy /patient_appointment
      if (list.isEmpty && patientParam != null) {
        final response = await _api.post(
          ApiEndpoints.patientAppointment,
          data: {'patient_id': patientParam},
        );
        final body = response.data;
        if (body is Map && body['data'] is List) {
          list = body['data'] as List;
        }
      }

      final normalized =
          list.whereType<Map>().map(Map<String, dynamic>.from).toList()
            ..sort((a, b) {
              final da = formatAppointmentDate(
                a['appointment_date'] ?? a['date'],
              );
              final db = formatAppointmentDate(
                b['appointment_date'] ?? b['date'],
              );
              final dateCmp = db.compareTo(da);
              if (dateCmp != 0) return dateCmp;
              final ia = int.tryParse('${a['id'] ?? ''}') ?? 0;
              final ib = int.tryParse('${b['id'] ?? ''}') ?? 0;
              return ib.compareTo(ia);
            });

      if (mounted) {
        setState(() {
          _appointments = normalized;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _error = 'Failed to load appointments: $e');
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  bool _matchesFilter(WebAppointmentStatus statusInfo, String filter) {
    final s = statusInfo.label.toLowerCase();
    switch (filter) {
      case 'Upcoming':
        return !s.contains('complete') && !s.contains('cancel');
      case 'Completed':
        return s.contains('complete');
      case 'Cancelled':
        return s.contains('cancel');
      default:
        return true;
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final pureDark = _isPortalPureDark(context);
    final cardColor = pureDark ? AppTheme.pureDarkSurfaceColor : scheme.surface;
    final borderColor = pureDark
        ? AppTheme.pureDarkBorderColor
        : scheme.outlineVariant;

    final filtered = _appointments.where((item) {
      final statusInfo = formatWebAppointmentStatus(
        item,
        allAppointments: _appointments,
      );
      return _matchesFilter(statusInfo, _statusFilter);
    }).toList();

    final upcomingCount = _appointments.where((item) {
      final s = formatWebAppointmentStatus(
        item,
        allAppointments: _appointments,
      );
      return _matchesFilter(s, 'Upcoming');
    }).length;
    final completedCount = _appointments.where((item) {
      final s = formatWebAppointmentStatus(
        item,
        allAppointments: _appointments,
      );
      return _matchesFilter(s, 'Completed');
    }).length;

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      drawer: widget.embedded ? null : RoleBasedDrawer.forScreen(context),
      floatingActionButton: widget.embedded
          ? null
          : FloatingActionButton.extended(
              backgroundColor: scheme.primary,
              foregroundColor: scheme.onPrimary,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              onPressed: () async {
                HapticUtils.medium();
                final booked = await Get.toNamed('/patient/appointments/book');
                if (booked == true) {
                  await _load();
                }
              },
              icon: const Icon(Icons.calendar_month_rounded, size: 20),
              label: const Text(
                'Book Appointment',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
      appBar: AppBar(
        surfaceTintColor: Colors.transparent,
        backgroundColor: pureDark
            ? AppTheme.pureDarkSurfaceColor
            : scheme.surface,
        leadingWidth: AppLogoDrawerButton.barLeadingWidth,
        titleSpacing: AppLogoDrawerButton.barTitleSpacing,
        leading: widget.embedded
            ? AppLogoDrawerButton(onPressed: widget.onOpenDrawer)
            : AppLogoDrawerButton.auto(context),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'My Appointments',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.titleMedium?.copyWith(
                color: scheme.onSurface,
                fontSize: 17.5,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.3,
              ),
            ),
            if (!_isLoading && _error == null)
              Text(
                '${_appointments.length} visit${_appointments.length == 1 ? '' : 's'} recorded',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                  fontWeight: FontWeight.w600,
                  fontSize: 11,
                ),
              ),
          ],
        ),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Divider(
            height: 1,
            thickness: 0.8,
            color: borderColor.withValues(alpha: 0.65),
          ),
        ),
        actions: [
          if (_auth.hasModuleAccess('timeline')) ...[
            AppBarActionButton(
              tooltip: 'Visit Timeline',
              icon: Icons.timeline_rounded,
              isAccent: true,
              onPressed: () {
                HapticUtils.light();
                Get.toNamed(AppConstants.patientVisitTimelineRoute);
              },
            ),
            const SizedBox(width: 8),
          ],
          AppBarActionButton(
            tooltip: 'Refresh',
            icon: Icons.refresh_rounded,
            onPressed: () {
              HapticUtils.light();
              _load();
            },
          ),
          const SizedBox(width: 12),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: scheme.error.withValues(alpha: 0.1),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        Icons.cloud_off_rounded,
                        size: 34,
                        color: scheme.error,
                      ),
                    ),
                    const SizedBox(height: 14),
                    Text(
                      _error!,
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodyMedium,
                    ),
                    const SizedBox(height: 16),
                    FilledButton.icon(
                      onPressed: _load,
                      icon: const Icon(Icons.refresh_rounded),
                      label: const Text('Try Again'),
                    ),
                  ],
                ),
              ),
            )
          : RefreshIndicator(
              color: scheme.primary,
              onRefresh: _load,
              child: _appointments.isEmpty
                  ? ListView(
                      padding: const EdgeInsets.all(32),
                      children: [
                        const SizedBox(height: 72),
                        HospitalEmptyState(
                          icon: Icons.event_available_rounded,
                          title: 'No appointments found.',
                          subtitle:
                              'Book your next dental consultation in seconds.',
                          action: FilledButton.icon(
                            onPressed: () async {
                              final booked = await Get.toNamed(
                                '/patient/appointments/book',
                              );
                              if (booked == true) {
                                await _load();
                              }
                            },
                            icon: const Icon(Icons.calendar_month_rounded),
                            label: const Text('Book Appointment'),
                          ),
                        ),
                      ],
                    )
                  : Column(
                      children: [
                        Container(
                          padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                          decoration: BoxDecoration(
                            color: cardColor,
                            border: Border(
                              bottom: BorderSide(
                                color: borderColor.withValues(alpha: 0.55),
                              ),
                            ),
                          ),
                          child: Column(
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: _PatientMiniKpi(
                                      label: 'Total Visits',
                                      value: '${_appointments.length}',
                                      color: scheme.primary,
                                      pureDark: pureDark,
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: _PatientMiniKpi(
                                      label: 'Upcoming',
                                      value: '$upcomingCount',
                                      color: AppTheme.warningColor,
                                      pureDark: pureDark,
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: _PatientMiniKpi(
                                      label: 'Completed',
                                      value: '$completedCount',
                                      color: AppTheme.successColor,
                                      pureDark: pureDark,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 10),
                              SizedBox(
                                height: 34,
                                child: ListView(
                                  scrollDirection: Axis.horizontal,
                                  children:
                                      const [
                                        'All',
                                        'Upcoming',
                                        'Completed',
                                        'Cancelled',
                                      ].map((filter) {
                                        final selected =
                                            _statusFilter == filter;
                                        return Padding(
                                          padding: const EdgeInsets.only(
                                            right: 8,
                                          ),
                                          child: FilterChip(
                                            label: Text(filter),
                                            selected: selected,
                                            showCheckmark: false,
                                            visualDensity:
                                                VisualDensity.compact,
                                            backgroundColor: cardColor,
                                            selectedColor: scheme.primary
                                                .withValues(
                                                  alpha: pureDark ? 0.22 : 0.14,
                                                ),
                                            labelStyle: TextStyle(
                                              color: selected
                                                  ? scheme.primary
                                                  : scheme.onSurface,
                                              fontWeight: selected
                                                  ? FontWeight.w700
                                                  : FontWeight.w500,
                                              fontSize: 12.5,
                                            ),
                                            side: BorderSide(
                                              color: selected
                                                  ? scheme.primary
                                                  : borderColor,
                                            ),
                                            shape: RoundedRectangleBorder(
                                              borderRadius:
                                                  BorderRadius.circular(12),
                                            ),
                                            onSelected: (_) {
                                              HapticUtils.selection();
                                              setState(
                                                () => _statusFilter = filter,
                                              );
                                            },
                                          ),
                                        );
                                      }).toList(),
                                ),
                              ),
                            ],
                          ),
                        ),
                        Expanded(
                          child: filtered.isEmpty
                              ? ListView(
                                  padding: const EdgeInsets.all(24),
                                  children: [
                                    const SizedBox(height: 48),
                                    HospitalEmptyState(
                                      icon: Icons.filter_list_off_rounded,
                                      title: 'No $_statusFilter appointments',
                                      subtitle: 'Switch filter above to view all recorded visits.',
                                      action: TextButton(
                                        onPressed: () => setState(
                                          () => _statusFilter = 'All',
                                        ),
                                        child: const Text('Show All'),
                                      ),
                                    ),
                                  ],
                                )
                              : ListView.separated(
                                  physics: const AlwaysScrollableScrollPhysics(
                                    parent: BouncingScrollPhysics(),
                                  ),
                                  padding: const EdgeInsets.fromLTRB(
                                    16,
                                    14,
                                    16,
                                    108,
                                  ),
                                  itemCount: filtered.length,
                                  separatorBuilder: (_, __) =>
                                      const SizedBox(height: 10),
                                  itemBuilder: (_, i) {
                                    final item = filtered[i];
                                    final info = extractWebAppointmentInfo(
                                      item,
                                    );
                                    final statusInfo =
                                        formatWebAppointmentStatus(
                                          item,
                                          allAppointments: _appointments,
                                        );
                                    final dateTimeLabel =
                                        info.timeDisplay.isNotEmpty
                                        ? '${info.dateDisplay} • ${info.timeDisplay}'
                                        : info.dateDisplay;
                                    final isDark =
                                        theme.brightness == Brightness.dark;
                                    final accentColor = scheme.primary;
                                    final innerSurface = pureDark
                                        ? AppTheme.pureDarkContainerHigh
                                        : scheme.surfaceContainerHighest
                                              .withValues(
                                                alpha: isDark ? 0.35 : 0.45,
                                              );

                                    return Material(
                                      color: cardColor,
                                      borderRadius: BorderRadius.circular(18),
                                      clipBehavior: Clip.antiAlias,
                                      child: InkWell(
                                        onTap: () => _openAppointmentDetails(
                                          context,
                                          info,
                                          statusInfo,
                                        ),
                                        child: DecoratedBox(
                                          decoration: BoxDecoration(
                                            borderRadius: BorderRadius.circular(
                                              18,
                                            ),
                                            border: Border.all(
                                              color: borderColor,
                                            ),
                                          ),
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Container(
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                      horizontal: 14,
                                                      vertical: 9,
                                                    ),
                                                decoration: BoxDecoration(
                                                  color: accentColor.withValues(
                                                    alpha: pureDark
                                                        ? 0.14
                                                        : (isDark
                                                              ? 0.12
                                                              : 0.06),
                                                  ),
                                                  border: Border(
                                                    bottom: BorderSide(
                                                      color: borderColor
                                                          .withValues(
                                                            alpha: 0.6,
                                                          ),
                                                    ),
                                                  ),
                                                ),
                                                child: Row(
                                                  children: [
                                                    Container(
                                                      padding:
                                                          const EdgeInsets.symmetric(
                                                            horizontal: 8,
                                                            vertical: 3,
                                                          ),
                                                      decoration: BoxDecoration(
                                                        color: accentColor
                                                            .withValues(
                                                              alpha: pureDark
                                                                  ? 0.24
                                                                  : 0.14,
                                                            ),
                                                        borderRadius:
                                                            BorderRadius.circular(
                                                              8,
                                                            ),
                                                      ),
                                                      child: Text(
                                                        info.aptId,
                                                        style: TextStyle(
                                                          color: accentColor,
                                                          fontSize: 11,
                                                          fontWeight:
                                                              FontWeight.w800,
                                                        ),
                                                      ),
                                                    ),
                                                    const SizedBox(width: 8),
                                                    Expanded(
                                                      child: Text(
                                                        dateTimeLabel,
                                                        maxLines: 1,
                                                        overflow: TextOverflow
                                                            .ellipsis,
                                                        style: theme
                                                            .textTheme
                                                            .bodySmall
                                                            ?.copyWith(
                                                              fontWeight:
                                                                  FontWeight
                                                                      .w700,
                                                            ),
                                                      ),
                                                    ),
                                                    const SizedBox(width: 6),
                                                    HospitalStatusBadge(
                                                      label: statusInfo.label,
                                                    ),
                                                  ],
                                                ),
                                              ),
                                              Padding(
                                                padding:
                                                    const EdgeInsets.fromLTRB(
                                                      14,
                                                      12,
                                                      14,
                                                      14,
                                                    ),
                                                child: Column(
                                                  crossAxisAlignment:
                                                      CrossAxisAlignment.start,
                                                  children: [
                                                    if (statusInfo.subtext !=
                                                        null)
                                                      Padding(
                                                        padding:
                                                            const EdgeInsets.only(
                                                              bottom: 4,
                                                            ),
                                                        child: Text(
                                                          statusInfo.subtext!,
                                                          maxLines: 1,
                                                          overflow: TextOverflow
                                                              .ellipsis,
                                                          style: theme
                                                              .textTheme
                                                              .labelSmall
                                                              ?.copyWith(
                                                                color:
                                                                    accentColor,
                                                                fontWeight:
                                                                    FontWeight
                                                                        .w700,
                                                              ),
                                                        ),
                                                      ),
                                                    Row(
                                                      children: [
                                                        Expanded(
                                                          child: Text(
                                                            info.diagnosisName,
                                                            maxLines: 2,
                                                            overflow:
                                                                TextOverflow
                                                                    .ellipsis,
                                                            style: theme
                                                                .textTheme
                                                                .titleMedium
                                                                ?.copyWith(
                                                                  fontWeight:
                                                                      FontWeight
                                                                          .w800,
                                                                  fontSize:
                                                                      15.5,
                                                                ),
                                                          ),
                                                        ),
                                                        const SizedBox(
                                                          width: 8,
                                                        ),
                                                        Container(
                                                          width: 28,
                                                          height: 28,
                                                          decoration:
                                                              BoxDecoration(
                                                                color:
                                                                    innerSurface,
                                                                borderRadius:
                                                                    BorderRadius.circular(
                                                                      9,
                                                                    ),
                                                              ),
                                                          child: Icon(
                                                            Icons
                                                                .chevron_right_rounded,
                                                            size: 18,
                                                            color: scheme
                                                                .onSurfaceVariant,
                                                          ),
                                                        ),
                                                      ],
                                                    ),
                                                    const SizedBox(height: 6),
                                                    Row(
                                                      children: [
                                                        Icon(
                                                          Icons
                                                              .person_outline_rounded,
                                                          size: 14,
                                                          color: accentColor,
                                                        ),
                                                        const SizedBox(
                                                          width: 5,
                                                        ),
                                                        Expanded(
                                                          child: Text(
                                                            info.doctorName,
                                                            maxLines: 1,
                                                            overflow:
                                                                TextOverflow
                                                                    .ellipsis,
                                                            style: theme
                                                                .textTheme
                                                                .bodySmall
                                                                ?.copyWith(
                                                                  color: scheme
                                                                      .onSurfaceVariant,
                                                                  fontWeight:
                                                                      FontWeight
                                                                          .w500,
                                                                ),
                                                          ),
                                                        ),
                                                        if (info
                                                            .summaries
                                                            .isNotEmpty) ...[
                                                          const SizedBox(
                                                            width: 8,
                                                          ),
                                                          Text(
                                                            '${info.summaries.length} note${info.summaries.length == 1 ? '' : 's'}',
                                                            style: theme
                                                                .textTheme
                                                                .labelSmall
                                                                ?.copyWith(
                                                                  color:
                                                                      accentColor,
                                                                  fontWeight:
                                                                      FontWeight
                                                                          .w700,
                                                                ),
                                                          ),
                                                        ],
                                                      ],
                                                    ),
                                                  ],
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    );
                                  },
                                ),
                        ),
                      ],
                    ),
            ),
    );
  }

  String _extractSummaryBody(Map<String, dynamic> s) {
    for (final key in const [
      'summary',
      'description',
      'notes',
      'clinical_notes',
      'treatment_summary',
      'content',
      'comment',
    ]) {
      final val = (s[key] ?? '').toString().trim();
      if (val.isNotEmpty && val != 'null') return val;
    }
    return '';
  }

  void _openAppointmentDetails(
    BuildContext context,
    WebAppointmentInfo info,
    WebAppointmentStatus statusInfo,
  ) {
    final combinedSummary = info.summaries
        .map((s) => stripHtmlSummary(_extractSummaryBody(s)))
        .where((text) => text.isNotEmpty)
        .join('\n\n');

    HospitalDetailSheet.show(
      context,
      title: info.diagnosisName,
      subtitle: '${info.aptId} • ${info.doctorName}',
      badge: statusInfo.label,
      icon: Icons.calendar_today_rounded,
      fields: [
        HospitalDetailField(
          label: 'Date & Time',
          value: info.timeDisplay.isNotEmpty
              ? '${info.dateDisplay} ${info.timeDisplay}'
              : info.dateDisplay,
          icon: Icons.schedule_rounded,
        ),
        HospitalDetailField(
          label: 'Type / Tooth No.',
          value: info.typeOrTooth,
          icon: Icons.medical_services_outlined,
        ),
        HospitalDetailField(
          label: 'Treatment Method',
          value: info.treatmentMethod,
          icon: Icons.healing_outlined,
        ),
        HospitalDetailField(
          label: 'Total',
          value: info.totalDisplay,
          icon: Icons.payments_outlined,
        ),
        if (statusInfo.subtext != null)
          HospitalDetailField(
            label: 'Schedule Note',
            value: statusInfo.subtext!,
            icon: Icons.event_repeat_rounded,
          ),
        if (info.branchName.isNotEmpty)
          HospitalDetailField(
            label: 'Branch',
            value: info.branchName,
            icon: Icons.local_hospital_outlined,
          ),
      ],
      notesTitle: combinedSummary.isNotEmpty ? 'Clinical Summary' : null,
      notes: combinedSummary.isNotEmpty ? combinedSummary : null,
      actions: [
        if (info.summaries.isNotEmpty)
          FilledButton.tonalIcon(
            onPressed: () {
              Navigator.of(context).pop();
              _showSummarySheet(context, info);
            },
            icon: const Icon(Icons.description_outlined, size: 17),
            label: Text('View Summary (${info.summaries.length})'),
          ),
      ],
    );
  }

  void _showSummarySheet(BuildContext context, WebAppointmentInfo info) {
    final pureDark = _isPortalPureDark(context);
    final scheme = Theme.of(context).colorScheme;
    final cardColor = pureDark
        ? AppTheme.pureDarkContainerHigh
        : scheme.surfaceContainerHighest.withValues(alpha: 0.45);
    final borderColor = pureDark
        ? AppTheme.pureDarkBorderColor
        : scheme.outlineVariant;

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: pureDark ? AppTheme.pureDarkSurfaceColor : scheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => SafeArea(
        child: DraggableScrollableSheet(
          expand: false,
          initialChildSize: 0.58,
          minChildSize: 0.35,
          maxChildSize: 0.9,
          builder: (_, scrollController) => ListView(
            controller: scrollController,
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
            children: [
              Text(
                'Clinical Summary • ${info.aptId}',
                style: Theme.of(ctx).textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                '${info.diagnosisName} • ${info.dateDisplay}',
                style: Theme.of(ctx).textTheme.bodySmall,
              ),
              Divider(height: 24, color: borderColor.withValues(alpha: 0.7)),
              ...info.summaries.map((s) {
                final body = _extractSummaryBody(s);
                final date = formatDisplayDate(
                  s['created_at'] ?? s['date'] ?? s['appointment_date'],
                );
                return Container(
                  margin: const EdgeInsets.only(bottom: 12),
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: cardColor,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: borderColor),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (date.isNotEmpty) ...[
                        Text(date, style: Theme.of(ctx).textTheme.labelSmall),
                        const SizedBox(height: 6),
                      ],
                      HospitalFormattedSummary(
                        rawSummary: body.isNotEmpty
                            ? body
                            : 'No details provided.',
                      ),
                    ],
                  ),
                );
              }),
            ],
          ),
        ),
      ),
    );
  }
}

class PatientPrescriptionsScreen extends StatefulWidget {
  const PatientPrescriptionsScreen({
    super.key,
    this.embedded = false,
    this.onOpenDrawer,
  });

  final bool embedded;
  final VoidCallback? onOpenDrawer;

  @override
  State<PatientPrescriptionsScreen> createState() =>
      _PatientPrescriptionsScreenState();
}

class _PatientPrescriptionsScreenState
    extends State<PatientPrescriptionsScreen> {
  final ApiServices _api = Get.find<ApiServices>();
  final AuthController _auth = Get.find<AuthController>();

  bool _isLoading = true;
  String? _error;
  List<Map<String, dynamic>> _items = [];
  String _statusFilter = 'All';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final patientId =
          _resolveActivePatientParam(_auth) ?? _resolveNumericMemberId(_auth);
      final response = await _api.post(
        ApiEndpoints.patientPrescriptionListMapping,
        data: {'patient_id': patientId},
        options: Options(extra: const {'suppressErrorPage': true}),
      );
      final body = response.data;
      final flattened = <Map<String, dynamic>>[];

      if (body is Map && body['data'] is List) {
        for (final entry in (body['data'] as List)) {
          if (entry is Map && entry['prescription'] is List) {
            final groupDate = (entry['date'] ?? '').toString();
            for (final p in (entry['prescription'] as List)) {
              if (p is Map) {
                flattened.add({
                  ...Map<String, dynamic>.from(p),
                  if (groupDate.isNotEmpty) 'group_date': groupDate,
                });
              }
            }
          } else if (entry is Map) {
            flattened.add(Map<String, dynamic>.from(entry));
          }
        }
      }

      if (mounted) setState(() => _items = flattened);
    } catch (e) {
      debugPrint('Failed to load patient prescriptions: $e');
      if (mounted) {
        setState(
          () => _error = 'Prescriptions couldn’t be loaded. Please try again.',
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  bool _isPaidStatus(String status) {
    final s = status.toLowerCase();
    return (s.contains('paid') && !s.contains('unpaid')) ||
        s.contains('recorded') ||
        s.contains('complete');
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final pureDark = _isPortalPureDark(context);
    final cardColor = pureDark ? AppTheme.pureDarkSurfaceColor : scheme.surface;
    final borderColor = pureDark
        ? AppTheme.pureDarkBorderColor
        : scheme.outlineVariant;

    String itemStatus(Map<String, dynamic> item) {
      final paymentRef = item['prescription_payment_id']?.toString();
      return (item['status'] ??
              (paymentRef != null && paymentRef.isNotEmpty
                  ? 'Recorded'
                  : 'Unpaid'))
          .toString();
    }

    final paidCount = _items.where((i) => _isPaidStatus(itemStatus(i))).length;
    final unpaidCount = _items.length - paidCount;
    final filtered = _items.where((item) {
      if (_statusFilter == 'All') return true;
      final paid = _isPaidStatus(itemStatus(item));
      return _statusFilter == 'Paid' ? paid : !paid;
    }).toList();

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      drawer: widget.embedded ? null : RoleBasedDrawer.forScreen(context),
      appBar: AppBar(
        surfaceTintColor: Colors.transparent,
        backgroundColor: cardColor,
        leadingWidth: AppLogoDrawerButton.barLeadingWidth,
        titleSpacing: AppLogoDrawerButton.barTitleSpacing,
        leading: widget.embedded
            ? AppLogoDrawerButton(onPressed: widget.onOpenDrawer)
            : AppLogoDrawerButton.auto(context),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'My Prescriptions',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.titleMedium?.copyWith(
                color: scheme.onSurface,
                fontSize: 17.5,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.3,
              ),
            ),
            if (!_isLoading && _error == null)
              Text(
                '${_items.length} medication${_items.length == 1 ? '' : 's'}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                  fontWeight: FontWeight.w600,
                  fontSize: 11,
                ),
              ),
          ],
        ),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Divider(
            height: 1,
            thickness: 0.8,
            color: borderColor.withValues(alpha: 0.65),
          ),
        ),
        actions: [
          AppBarActionButton(
            tooltip: 'Refresh',
            icon: Icons.refresh_rounded,
            onPressed: () {
              HapticUtils.light();
              _load();
            },
          ),
          const SizedBox(width: 12),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: scheme.error.withValues(alpha: 0.1),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        Icons.cloud_off_rounded,
                        size: 36,
                        color: scheme.error,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(_error!, textAlign: TextAlign.center),
                    const SizedBox(height: 16),
                    FilledButton.icon(
                      onPressed: _load,
                      icon: const Icon(Icons.refresh_rounded),
                      label: const Text('Try again'),
                    ),
                  ],
                ),
              ),
            )
          : RefreshIndicator(
              color: scheme.primary,
              onRefresh: _load,
              child: _items.isEmpty
                  ? ListView(
                      padding: const EdgeInsets.all(32),
                      children: const [
                        SizedBox(height: 80),
                        HospitalEmptyState(
                          icon: Icons.medication_outlined,
                          title: 'No prescriptions found.',
                          subtitle: 'Medications prescribed during your clinic visits will appear here.',
                        ),
                      ],
                    )
                  : Column(
                      children: [
                        Container(
                          padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                          decoration: BoxDecoration(
                            color: cardColor,
                            border: Border(
                              bottom: BorderSide(
                                color: borderColor.withValues(alpha: 0.55),
                              ),
                            ),
                          ),
                          child: Column(
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: _PatientMiniKpi(
                                      label: 'Total Meds',
                                      value: '${_items.length}',
                                      color: scheme.primary,
                                      pureDark: pureDark,
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: _PatientMiniKpi(
                                      label: 'Recorded / Paid',
                                      value: '$paidCount',
                                      color: AppTheme.successColor,
                                      pureDark: pureDark,
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: _PatientMiniKpi(
                                      label: 'Unpaid',
                                      value: '$unpaidCount',
                                      color: unpaidCount > 0
                                          ? AppTheme.warningColor
                                          : AppTheme.successColor,
                                      pureDark: pureDark,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 10),
                              SizedBox(
                                height: 34,
                                child: ListView(
                                  scrollDirection: Axis.horizontal,
                                  children: const ['All', 'Paid', 'Unpaid'].map(
                                    (filter) {
                                      final selected = _statusFilter == filter;
                                      return Padding(
                                        padding: const EdgeInsets.only(
                                          right: 8,
                                        ),
                                        child: FilterChip(
                                          label: Text(filter),
                                          selected: selected,
                                          showCheckmark: false,
                                          visualDensity: VisualDensity.compact,
                                          backgroundColor: cardColor,
                                          selectedColor: scheme.primary
                                              .withValues(
                                                alpha: pureDark ? 0.22 : 0.14,
                                              ),
                                          labelStyle: TextStyle(
                                            color: selected
                                                ? scheme.primary
                                                : scheme.onSurface,
                                            fontWeight: selected
                                                ? FontWeight.w700
                                                : FontWeight.w500,
                                            fontSize: 12.5,
                                          ),
                                          side: BorderSide(
                                            color: selected
                                                ? scheme.primary
                                                : borderColor,
                                          ),
                                          shape: RoundedRectangleBorder(
                                            borderRadius: BorderRadius.circular(
                                              12,
                                            ),
                                          ),
                                          onSelected: (_) {
                                            HapticUtils.selection();
                                            setState(
                                              () => _statusFilter = filter,
                                            );
                                          },
                                        ),
                                      );
                                    },
                                  ).toList(),
                                ),
                              ),
                            ],
                          ),
                        ),
                        Expanded(
                          child: filtered.isEmpty
                              ? ListView(
                                  padding: const EdgeInsets.all(24),
                                  children: [
                                    const SizedBox(height: 48),
                                    HospitalEmptyState(
                                      icon: Icons.medication_outlined,
                                      title: 'No $_statusFilter prescriptions',
                                      subtitle: 'Switch filter above to view all prescriptions.',
                                      action: TextButton(
                                        onPressed: () => setState(
                                          () => _statusFilter = 'All',
                                        ),
                                        child: const Text('Show All'),
                                      ),
                                    ),
                                  ],
                                )
                              : ListView.separated(
                                  physics: const AlwaysScrollableScrollPhysics(
                                    parent: BouncingScrollPhysics(),
                                  ),
                                  padding: const EdgeInsets.fromLTRB(
                                    16,
                                    14,
                                    16,
                                    96,
                                  ),
                                  itemCount: filtered.length,
                                  separatorBuilder: (_, __) =>
                                      const SizedBox(height: 10),
                                  itemBuilder: (_, i) {
                                    final item = filtered[i];
                                    final med =
                                        (item['sub_name'] ??
                                                item['medicine_name'] ??
                                                'Medicine')
                                            .toString();
                                    final qty = (item['quantity'] ?? '-')
                                        .toString();
                                    final amount = item['total_amt']
                                        ?.toString();
                                    final paymentRef =
                                        item['prescription_payment_id']
                                            ?.toString();
                                    final paymentStatus = itemStatus(item);
                                    final paymentMode =
                                        (item['payment_mode'] ?? '').toString();
                                    final paymentChannel =
                                        (item['payment_channel'] ?? '')
                                            .toString();
                                    final paymentDetails =
                                        item['payment_details'] is Map
                                        ? Map<String, dynamic>.from(
                                            item['payment_details'] as Map,
                                          )
                                        : <String, dynamic>{};
                                    final date =
                                        (item['group_date'] ??
                                                item['created_at'] ??
                                                '')
                                            .toString();
                                    final slots = <String>[
                                      if ('${item['morning'] ?? ''}' == '1' ||
                                          item['morning'] == true)
                                        'Morning',
                                      if ('${item['afternoon'] ?? ''}' == '1' ||
                                          item['afternoon'] == true)
                                        'Afternoon',
                                      if ('${item['evening'] ?? ''}' == '1' ||
                                          item['evening'] == true)
                                        'Evening',
                                      if ('${item['night'] ?? ''}' == '1' ||
                                          item['night'] == true)
                                        'Night',
                                    ];
                                    final schedule = slots.join(', ');

                                    final isDark =
                                        theme.brightness == Brightness.dark;
                                    final innerSurface = pureDark
                                        ? AppTheme.pureDarkContainerHigh
                                        : scheme.surfaceContainerHighest
                                              .withValues(
                                                alpha: isDark ? 0.35 : 0.45,
                                              );
                                    final formattedDate = date.isNotEmpty
                                        ? formatAppointmentDate(date)
                                        : 'Prescribed';

                                    return Material(
                                      color: cardColor,
                                      borderRadius: BorderRadius.circular(18),
                                      clipBehavior: Clip.antiAlias,
                                      child: InkWell(
                                        onTap: () => HospitalDetailSheet.show(
                                          context,
                                          title: med,
                                          subtitle: 'Quantity: $qty',
                                          badge: paymentStatus,
                                          icon: Icons.medication_outlined,
                                          fields: [
                                            HospitalDetailField(
                                              label: 'Dosage Schedule',
                                              value: schedule.isNotEmpty
                                                  ? schedule
                                                  : 'As directed by dentist',
                                              icon: Icons.schedule_rounded,
                                            ),
                                            HospitalDetailField(
                                              label: 'Prescribed Date',
                                              value: formatAppointmentDate(
                                                date,
                                              ),
                                              icon:
                                                  Icons.calendar_today_outlined,
                                            ),
                                            if (amount != null)
                                              HospitalDetailField(
                                                label: 'Prescription Amount',
                                                value:
                                                    '${_auth.currencySymbol}$amount',
                                                icon: Icons.payments_outlined,
                                              ),
                                            HospitalDetailField(
                                              label: 'Payment Status',
                                              value: paymentStatus,
                                              icon: Icons.info_outline_rounded,
                                            ),
                                            if (paymentMode.isNotEmpty)
                                              HospitalDetailField(
                                                label: 'Payment Mode',
                                                value:
                                                    '${paymentChannel == 'online' || paymentMode == 'online' ? 'Online' : 'Offline'}${paymentMode == 'online' ? '' : ' · ${paymentMode.replaceAll('_', ' ')}'}',
                                                icon: Icons.payments_outlined,
                                              ),
                                            if (paymentDetails['method'] !=
                                                null)
                                              HospitalDetailField(
                                                label: 'Online Method',
                                                value:
                                                    '${paymentDetails['method']}'
                                                        .toUpperCase(),
                                                icon:
                                                    Icons.credit_card_outlined,
                                              ),
                                            if (paymentRef != null &&
                                                paymentRef.isNotEmpty)
                                              HospitalDetailField(
                                                label: 'Payment Reference',
                                                value: paymentRef,
                                                icon: Icons.tag_rounded,
                                              ),
                                          ],
                                        ),
                                        child: DecoratedBox(
                                          decoration: BoxDecoration(
                                            borderRadius: BorderRadius.circular(
                                              18,
                                            ),
                                            border: Border.all(
                                              color: borderColor,
                                            ),
                                          ),
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Container(
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                      horizontal: 14,
                                                      vertical: 9,
                                                    ),
                                                decoration: BoxDecoration(
                                                  color: scheme.primary
                                                      .withValues(
                                                        alpha: pureDark
                                                            ? 0.14
                                                            : (isDark
                                                                  ? 0.12
                                                                  : 0.06),
                                                      ),
                                                  border: Border(
                                                    bottom: BorderSide(
                                                      color: borderColor
                                                          .withValues(
                                                            alpha: 0.6,
                                                          ),
                                                    ),
                                                  ),
                                                ),
                                                child: Row(
                                                  children: [
                                                    Container(
                                                      padding:
                                                          const EdgeInsets.symmetric(
                                                            horizontal: 8,
                                                            vertical: 3,
                                                          ),
                                                      decoration: BoxDecoration(
                                                        color: scheme.primary
                                                            .withValues(
                                                              alpha: pureDark
                                                                  ? 0.24
                                                                  : 0.14,
                                                            ),
                                                        borderRadius:
                                                            BorderRadius.circular(
                                                              8,
                                                            ),
                                                      ),
                                                      child: Text(
                                                        'RX',
                                                        style: TextStyle(
                                                          color: scheme.primary,
                                                          fontSize: 11,
                                                          fontWeight:
                                                              FontWeight.w800,
                                                        ),
                                                      ),
                                                    ),
                                                    const SizedBox(width: 8),
                                                    Expanded(
                                                      child: Text(
                                                        formattedDate,
                                                        maxLines: 1,
                                                        overflow: TextOverflow
                                                            .ellipsis,
                                                        style: theme
                                                            .textTheme
                                                            .bodySmall
                                                            ?.copyWith(
                                                              fontWeight:
                                                                  FontWeight
                                                                      .w700,
                                                            ),
                                                      ),
                                                    ),
                                                    const SizedBox(width: 6),
                                                    HospitalStatusBadge(
                                                      label: paymentStatus,
                                                    ),
                                                  ],
                                                ),
                                              ),
                                              Padding(
                                                padding:
                                                    const EdgeInsets.fromLTRB(
                                                      14,
                                                      12,
                                                      14,
                                                      14,
                                                    ),
                                                child: Column(
                                                  crossAxisAlignment:
                                                      CrossAxisAlignment.start,
                                                  children: [
                                                    Row(
                                                      children: [
                                                        Expanded(
                                                          child: Text(
                                                            med,
                                                            maxLines: 2,
                                                            overflow:
                                                                TextOverflow
                                                                    .ellipsis,
                                                            style: theme
                                                                .textTheme
                                                                .titleMedium
                                                                ?.copyWith(
                                                                  fontWeight:
                                                                      FontWeight
                                                                          .w800,
                                                                  fontSize:
                                                                      15.5,
                                                                ),
                                                          ),
                                                        ),
                                                        const SizedBox(
                                                          width: 8,
                                                        ),
                                                        Container(
                                                          width: 28,
                                                          height: 28,
                                                          decoration:
                                                              BoxDecoration(
                                                                color:
                                                                    innerSurface,
                                                                borderRadius:
                                                                    BorderRadius.circular(
                                                                      9,
                                                                    ),
                                                              ),
                                                          child: Icon(
                                                            Icons
                                                                .chevron_right_rounded,
                                                            size: 18,
                                                            color: scheme
                                                                .onSurfaceVariant,
                                                          ),
                                                        ),
                                                      ],
                                                    ),
                                                    const SizedBox(height: 6),
                                                    Row(
                                                      children: [
                                                        Icon(
                                                          Icons
                                                              .medication_outlined,
                                                          size: 14,
                                                          color: scheme.primary,
                                                        ),
                                                        const SizedBox(
                                                          width: 5,
                                                        ),
                                                        Expanded(
                                                          child: Text(
                                                            'Qty: $qty${amount != null ? ' • ${_auth.currencySymbol}$amount' : ''}',
                                                            maxLines: 1,
                                                            overflow:
                                                                TextOverflow
                                                                    .ellipsis,
                                                            style: theme
                                                                .textTheme
                                                                .bodySmall
                                                                ?.copyWith(
                                                                  color: scheme
                                                                      .onSurfaceVariant,
                                                                  fontWeight:
                                                                      FontWeight
                                                                          .w500,
                                                                ),
                                                          ),
                                                        ),
                                                      ],
                                                    ),
                                                  ],
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    );
                                  },
                                ),
                        ),
                      ],
                    ),
            ),
    );
  }
}

class PatientHistoryScreen extends StatefulWidget {
  const PatientHistoryScreen({super.key});

  @override
  State<PatientHistoryScreen> createState() => _PatientHistoryScreenState();
}

class _PatientHistoryScreenState extends State<PatientHistoryScreen> {
  final ApiServices _api = Get.find<ApiServices>();
  final AuthController _auth = Get.find<AuthController>();

  bool _isLoading = true;
  String? _error;
  List<Map<String, dynamic>> _records = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final memberId = _resolveNumericMemberId(_auth);
      final userId = _auth.currentUser?.id;
      final uhid =
          (_auth.selectedMember?['global_patient_id'] ??
                  _auth.currentUser?.globalPatientId ??
                  _auth.currentUser?.patientRegNo ??
                  '')
              .toString()
              .trim();

      final response = await _api.get(
        ApiEndpoints.getMedicalRecords,
        queryParameters: {
          if (memberId != null && memberId > 0) 'patient_id': memberId,
          if (uhid.isNotEmpty) 'global_patient_id': uhid,
        },
        options: Options(
          validateStatus: (status) => status != null && status <= 422,
          sendTimeout: const Duration(seconds: 30),
          receiveTimeout: const Duration(seconds: 30),
          headers: const {'Connection': 'close'},
          extra: const {'suppressErrorPage': true},
        ),
      );
      final body = response.data;

      if (response.statusCode != null && response.statusCode! >= 400) {
        throw Exception(
          ApiServices.extractErrorMessage(
            body,
            fallback: 'Server returned status ${response.statusCode}.',
          ),
        );
      }

      var rawList = <Map<String, dynamic>>[];
      if (body is Map && body['data'] is List) {
        rawList = (body['data'] as List)
            .whereType<Map>()
            .map(Map<String, dynamic>.from)
            .toList();
      } else if (body is Map && body['data'] is Map) {
        rawList = [Map<String, dynamic>.from(body['data'] as Map)];
      } else if (body is List) {
        rawList = body.whereType<Map>().map(Map<String, dynamic>.from).toList();
      }

      final parsed = rawList.where((r) {
        final pid = r['patient_id']?.toString();
        final rUhid = r['global_patient_id']?.toString().trim();
        return pid == null ||
            pid == memberId?.toString() ||
            pid == userId?.toString() ||
            (uhid.isNotEmpty && rUhid == uhid);
      }).toList();

      if (mounted) setState(() => _records = parsed);
    } catch (e) {
      if (mounted) {
        setState(() => _error = _formatHistoryError(e));
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  String _formatHistoryError(Object error) {
    if (error is DioException) {
      final raw = '${error.message ?? ''} ${error.error ?? ''}'.toLowerCase();
      if (raw.contains('connection closed before full header was received') ||
          raw.contains('connection closed while receiving data') ||
          error.type == DioExceptionType.connectionError) {
        return 'Unable to reach the server right now (connection interrupted). Please tap Try Again.';
      }
      if (error.type == DioExceptionType.connectionTimeout ||
          error.type == DioExceptionType.receiveTimeout) {
        return 'The request timed out while loading medical history. Please tap Try Again.';
      }
      return ApiServices.extractErrorMessage(
        error.response?.data,
        fallback: error.message ?? 'Could not load medical history.',
      );
    }
    return error.toString().replaceFirst('Exception: ', '');
  }

  @override
  Widget build(BuildContext context) {
    final memberId = _resolveNumericMemberId(_auth) ?? 0;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final pureDark = _isPortalPureDark(context);
    final cardColor = pureDark ? AppTheme.pureDarkSurfaceColor : scheme.surface;
    final borderColor = pureDark
        ? AppTheme.pureDarkBorderColor
        : scheme.outlineVariant;

    return DefaultTabController(
      length: 2,
      child: Scaffold(
        backgroundColor: theme.scaffoldBackgroundColor,
        drawer: RoleBasedDrawer.forScreen(context),
        appBar: AppBar(
          surfaceTintColor: Colors.transparent,
          backgroundColor: cardColor,
          leadingWidth: AppLogoDrawerButton.barLeadingWidth,
          titleSpacing: AppLogoDrawerButton.barTitleSpacing,
          leading: AppLogoDrawerButton.auto(context),
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Medical History & Reports',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.titleMedium?.copyWith(
                  color: scheme.onSurface,
                  fontSize: 17.5,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.3,
                ),
              ),
              Text(
                'Health screening & clinical files',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                  fontWeight: FontWeight.w600,
                  fontSize: 11,
                ),
              ),
            ],
          ),
          actions: [
            if (_auth.hasModuleAccess('timeline')) ...[
              AppBarActionButton(
                tooltip: 'Visit Timeline',
                icon: Icons.timeline_rounded,
                isAccent: true,
                onPressed: () {
                  HapticUtils.light();
                  Get.toNamed(AppConstants.patientVisitTimelineRoute);
                },
              ),
              const SizedBox(width: 8),
            ],
            AppBarActionButton(
              tooltip: 'Refresh',
              icon: Icons.refresh_rounded,
              onPressed: () {
                HapticUtils.light();
                _load();
              },
            ),
            const SizedBox(width: 12),
          ],
          bottom: PreferredSize(
            preferredSize: const Size.fromHeight(kTextTabBarHeight + 1),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Divider(
                  height: 1,
                  thickness: 0.8,
                  color: borderColor.withValues(alpha: 0.65),
                ),
                const TabBar(
                  tabs: [
                    Tab(text: 'Medical History'),
                    Tab(text: 'Medical Reports'),
                  ],
                ),
              ],
            ),
          ),
        ),
        body: TabBarView(
          children: [
            if (_isLoading)
              const Center(child: CircularProgressIndicator())
            else if (_error != null)
              Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: scheme.error.withValues(alpha: 0.1),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          Icons.cloud_off_rounded,
                          size: 36,
                          color: scheme.error,
                        ),
                      ),
                      const SizedBox(height: 14),
                      Text(
                        _error!,
                        textAlign: TextAlign.center,
                        style: theme.textTheme.bodyMedium,
                      ),
                      const SizedBox(height: 16),
                      FilledButton.icon(
                        onPressed: _load,
                        icon: const Icon(Icons.refresh_rounded),
                        label: const Text('Try Again'),
                      ),
                    ],
                  ),
                ),
              )
            else
              RefreshIndicator(
                color: scheme.primary,
                onRefresh: _load,
                child: _records.isEmpty
                    ? ListView(
                        padding: const EdgeInsets.all(32),
                        children: const [
                          SizedBox(height: 72),
                          HospitalEmptyState(
                            icon: Icons.health_and_safety_outlined,
                            title: 'No medical history records.',
                            subtitle:
                                'Your health screening questionnaires will appear here once recorded by the clinic.',
                          ),
                        ],
                      )
                    : ListView.separated(
                        physics: const AlwaysScrollableScrollPhysics(
                          parent: BouncingScrollPhysics(),
                        ),
                        padding: const EdgeInsets.fromLTRB(16, 16, 16, 36),
                        itemCount: _records.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 10),
                        itemBuilder: (_, i) {
                          final r = _records[i];
                          final flags = <String>[
                            if ('${r['astjma'] ?? ''}' == '1' ||
                                '${r['astjma'] ?? ''}'.toLowerCase() == 'yes')
                              'Asthma',
                            if ('${r['diabets'] ?? ''}' == '1' ||
                                '${r['diabets'] ?? ''}'.toLowerCase() == 'yes')
                              'Diabetes',
                            if ('${r['heart_problem'] ?? ''}' == '1' ||
                                '${r['heart_problem'] ?? ''}'.toLowerCase() ==
                                    'yes')
                              'Heart Condition',
                            if ('${r['epilepsy'] ?? ''}' == '1' ||
                                '${r['epilepsy'] ?? ''}'.toLowerCase() == 'yes')
                              'Epilepsy',
                            if ('${r['blood_disease'] ?? ''}' == '1' ||
                                '${r['blood_disease'] ?? ''}'.toLowerCase() ==
                                    'yes')
                              'Blood Disorder',
                          ];
                          final notes = (r['other_conditions'] ?? '')
                              .toString()
                              .trim();

                          return Material(
                            color: cardColor,
                            borderRadius: BorderRadius.circular(18),
                            clipBehavior: Clip.antiAlias,
                            child: InkWell(
                              onTap: () => HospitalDetailSheet.show(
                                context,
                                title: (r['med_ran_id'] ?? 'Medical Record')
                                    .toString(),
                                subtitle: 'Health Screening Record',
                                badge: flags.isEmpty
                                    ? 'All Clear'
                                    : '${flags.length} Flagged',
                                icon: Icons.health_and_safety_outlined,
                                fields: [
                                  HospitalDetailField(
                                    label: 'Reported Conditions',
                                    value: flags.isEmpty
                                        ? 'None reported'
                                        : flags.join(', '),
                                    icon: Icons.health_and_safety_outlined,
                                  ),
                                ],
                                notes: notes,
                              ),
                              child: Container(
                                padding: const EdgeInsets.all(15),
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(18),
                                  border: Border.all(color: borderColor),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Container(
                                          width: 38,
                                          height: 38,
                                          decoration: BoxDecoration(
                                            color: scheme.primary.withValues(
                                              alpha: pureDark ? 0.22 : 0.12,
                                            ),
                                            borderRadius: BorderRadius.circular(
                                              11,
                                            ),
                                          ),
                                          child: Icon(
                                            Icons.medical_information_rounded,
                                            color: scheme.primary,
                                            size: 20,
                                          ),
                                        ),
                                        const SizedBox(width: 12),
                                        Expanded(
                                          child: Text(
                                            (r['med_ran_id'] ??
                                                    'Health Screening Record')
                                                .toString(),
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: theme.textTheme.titleSmall
                                                ?.copyWith(
                                                  fontWeight: FontWeight.w700,
                                                ),
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        HospitalStatusBadge(
                                          label: flags.isEmpty
                                              ? 'All Clear'
                                              : '${flags.length} Condition${flags.length == 1 ? '' : 's'}',
                                          color: flags.isEmpty
                                              ? AppTheme.successColor
                                              : AppTheme.warningColor,
                                        ),
                                        const SizedBox(width: 4),
                                        Icon(
                                          Icons.chevron_right_rounded,
                                          size: 18,
                                          color: scheme.onSurfaceVariant,
                                        ),
                                      ],
                                    ),
                                    if (flags.isNotEmpty) ...[
                                      const SizedBox(height: 10),
                                      Wrap(
                                        spacing: 6,
                                        runSpacing: 6,
                                        children: flags.map((flag) {
                                          return Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 9,
                                              vertical: 4,
                                            ),
                                            decoration: BoxDecoration(
                                              color: AppTheme.warningColor
                                                  .withValues(
                                                    alpha: pureDark
                                                        ? 0.2
                                                        : 0.1,
                                                  ),
                                              borderRadius:
                                                  BorderRadius.circular(8),
                                            ),
                                            child: Text(
                                              flag,
                                              style: const TextStyle(
                                                color: AppTheme.warningColor,
                                                fontSize: 11.5,
                                                fontWeight: FontWeight.w600,
                                              ),
                                            ),
                                          );
                                        }).toList(),
                                      ),
                                    ] else ...[
                                      const SizedBox(height: 8),
                                      Text(
                                        'No chronic conditions reported on this screening.',
                                        style: theme.textTheme.bodySmall,
                                      ),
                                    ],
                                    if (notes.isNotEmpty &&
                                        notes != 'null') ...[
                                      const SizedBox(height: 8),
                                      Text(
                                        'Notes: $notes',
                                        style: theme.textTheme.bodySmall,
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                            ),
                          );
                        },
                      ),
              ),
            MedicalReportsSection(patientId: memberId, canDelete: false),
          ],
        ),
      ),
    );
  }
}

class PatientPaymentsScreen extends StatefulWidget {
  const PatientPaymentsScreen({
    super.key,
    this.embedded = false,
    this.onOpenDrawer,
  });

  final bool embedded;
  final VoidCallback? onOpenDrawer;

  @override
  State<PatientPaymentsScreen> createState() => _PatientPaymentsScreenState();
}

class _PatientPaymentsScreenState extends State<PatientPaymentsScreen> {
  final ApiServices _api = Get.find<ApiServices>();
  final AuthController _auth = Get.find<AuthController>();

  bool _isLoading = true;
  String? _error;
  List<WebTreatmentPaymentItem> _treatmentPayments = [];
  List<Map<String, dynamic>> _payments = [];
  List<Map<String, dynamic>> _prescriptionPaymentGroups = [];

  List<Map<String, dynamic>> _extractMapList(dynamic body) {
    dynamic data = body;
    // API responses vary between a direct list, {data: [...]}, and
    // Laravel's nested {data: {data: [...]}} pagination envelope.
    for (var depth = 0; depth < 3 && data is Map; depth++) {
      final map = Map<String, dynamic>.from(data);
      if (map['data'] is List) {
        data = map['data'];
        break;
      }
      if (map['data'] is Map) {
        data = map['data'];
        continue;
      }
      break;
    }
    if (data is List) {
      return data.whereType<Map>().map(Map<String, dynamic>.from).toList();
    }
    return const [];
  }

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final patientId = _resolveNumericMemberId(_auth) ?? 0;
      final patientParam = _resolveActivePatientParam(_auth);
      final memberHosp = int.tryParse(
        '${_auth.selectedMember?['hospital_id'] ?? ''}',
      );
      final hospitalId = memberHosp ?? _auth.activeHospitalId ?? 1;

      final historyFuture = patientId > 0
          ? _api
                .get(
                  ApiEndpoints.patientPaymentHistory.replaceAll(
                    '{id}',
                    patientId.toString(),
                  ),
                  queryParameters: {'hospital_id': hospitalId},
                )
                .then<dynamic>((r) => r.data)
                .catchError((_) => null)
          : Future<dynamic>.value();

      final transFuture = _api
          .post(
            ApiEndpoints.listPaymentTrans,
            data: {
              'patient_id': patientParam ?? patientId,
              'hospital_id': hospitalId,
            },
          )
          .then<dynamic>((r) => r.data)
          .catchError((_) => null);

      final prescriptionFuture = _api
          .post(
            ApiEndpoints.patientPrescriptionListMapping,
            data: {'patient_id': patientParam ?? patientId},
            options: Options(extra: const {'suppressErrorPage': true}),
          )
          .then<dynamic>((r) => r.data)
          .catchError((_) => null);

      final results = await Future.wait<dynamic>([
        transFuture,
        historyFuture,
        prescriptionFuture,
      ]);
      final treatmentList = extractTreatmentPayments(results[0]);

      final historyBody = results[1];
      var rawList = <dynamic>[];
      if (historyBody is Map) {
        final data = historyBody['data'];
        if (data is List) {
          rawList = data;
        } else if (data is Map && data['data'] is List) {
          rawList = data['data'] as List;
        }
      }

      final rawPrescriptionGroups = _extractMapList(results[2]);

      if (mounted) {
        setState(() {
          _treatmentPayments = treatmentList;
          _prescriptionPaymentGroups = rawPrescriptionGroups;
          _payments = rawList
              .whereType<Map>()
              .map(Map<String, dynamic>.from)
              .toList();
        });
      }
    } catch (e) {
      if (mounted) setState(() => _error = 'Failed to fetch payments: $e');
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final patientId = _resolveNumericMemberId(_auth) ?? 0;
    final user = _auth.currentUser;
    final selected = _auth.selectedMember;
    final memberName =
        '${selected?['first_name'] ?? ''} ${selected?['surname'] ?? ''}'.trim();
    final name = memberName.isNotEmpty ? memberName : (user?.name ?? 'Patient');
    final hospitalId =
        int.tryParse('${selected?['hospital_id'] ?? ''}') ??
        _auth.activeHospitalId ??
        1;

    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final pureDark = _isPortalPureDark(context);

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      drawer: widget.embedded ? null : RoleBasedDrawer.forScreen(context),
      appBar: AppBar(
        surfaceTintColor: Colors.transparent,
        backgroundColor: pureDark
            ? AppTheme.pureDarkSurfaceColor
            : scheme.surface,
        leadingWidth: AppLogoDrawerButton.barLeadingWidth,
        titleSpacing: AppLogoDrawerButton.barTitleSpacing,
        leading: widget.embedded
            ? AppLogoDrawerButton(onPressed: widget.onOpenDrawer)
            : AppLogoDrawerButton.auto(context),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'My Payments',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.titleMedium?.copyWith(
                color: scheme.onSurface,
                fontSize: 17.5,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.3,
              ),
            ),
            Text(
              name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.labelSmall?.copyWith(
                color: scheme.onSurfaceVariant,
                fontWeight: FontWeight.w600,
                fontSize: 11,
              ),
            ),
          ],
        ),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Divider(
            height: 1,
            thickness: 0.8,
            color:
                (pureDark
                        ? AppTheme.pureDarkBorderColor
                        : scheme.outlineVariant)
                    .withValues(alpha: 0.65),
          ),
        ),
        actions: [
          AppBarActionButton(
            tooltip: 'Refresh',
            icon: Icons.refresh_rounded,
            onPressed: () {
              HapticUtils.light();
              _load();
            },
          ),
          const SizedBox(width: 12),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: scheme.error.withValues(alpha: 0.1),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        Icons.cloud_off_rounded,
                        size: 34,
                        color: scheme.error,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(_error!, textAlign: TextAlign.center),
                    const SizedBox(height: 16),
                    FilledButton.icon(
                      onPressed: _load,
                      icon: const Icon(Icons.refresh_rounded),
                      label: const Text('Try Again'),
                    ),
                  ],
                ),
              ),
            )
          : RefreshIndicator(
              color: scheme.primary,
              onRefresh: _load,
              child: PatientPaymentsContent(
                treatmentPayments: _treatmentPayments,
                onlineReceipts: _payments,
                prescriptionPaymentGroups: _prescriptionPaymentGroups,
                patientId: patientId,
                patientName: name,
                patientPhone: (selected?['phone'] ?? user?.phone)?.toString(),
                patientEmail: (selected?['email'] ?? user?.email)?.toString(),
                hospitalId: hospitalId,
                onPaymentSuccess: _load,
              ),
            ),
    );
  }
}

class PatientFamilyScreen extends StatelessWidget {
  const PatientFamilyScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final auth = Get.find<AuthController>();
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final pureDark = _isPortalPureDark(context);
    final cardColor = pureDark ? AppTheme.pureDarkSurfaceColor : scheme.surface;
    final borderColor = pureDark
        ? AppTheme.pureDarkBorderColor
        : scheme.outlineVariant;

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      drawer: RoleBasedDrawer.forScreen(context),
      appBar: const ThemeAwareAppBar(
        title: 'Family Members',
        subtitle: 'Switch active patient profile',
        showDrawerLogo: true,
      ),
      body: Obx(() {
        final members = auth.patientMembers;
        final selectedId = auth.selectedMember?['id'];

        if (members.isEmpty) {
          return const Center(
            child: Padding(
              padding: EdgeInsets.all(32),
              child: HospitalEmptyState(
                icon: Icons.family_restroom_rounded,
                title: 'No linked family profiles',
                subtitle:
                    'Family members registered under your mobile number will appear here.',
              ),
            ),
          );
        }

        return ListView.separated(
          physics: const AlwaysScrollableScrollPhysics(
            parent: BouncingScrollPhysics(),
          ),
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 36),
          itemCount: members.length + 1,
          separatorBuilder: (_, __) => const SizedBox(height: 10),
          itemBuilder: (_, index) {
            if (index == 0) {
              return Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: scheme.primary.withValues(
                    alpha: pureDark ? 0.14 : 0.07,
                  ),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: scheme.primary.withValues(alpha: 0.25),
                  ),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.family_restroom_rounded,
                      color: scheme.primary,
                      size: 20,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        '${members.length} linked profile${members.length == 1 ? '' : 's'} · Switching updates appointments, records & bills across the portal.',
                        style: theme.textTheme.bodySmall?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              );
            }

            final raw = members[index - 1];
            if (raw is! Map) return const SizedBox.shrink();
            final m = Map<String, dynamic>.from(raw);
            final name = '${m['first_name'] ?? ''} ${m['surname'] ?? ''}'
                .trim();
            final displayName = name.isNotEmpty ? name : 'Family Member';
            final initial = displayName[0].toUpperCase();
            final uhid =
                (m['global_patient_id'] ??
                        m['patient_reg_no'] ??
                        'ID: ${m['id']}')
                    .toString();
            final phone = (m['phone'] ?? '').toString().trim();
            final isSelected = selectedId == m['id'];

            return Material(
              color: cardColor,
              borderRadius: BorderRadius.circular(18),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: isSelected
                    ? null
                    : () async {
                        HapticUtils.selection();
                        await auth.selectPatientMember(m);
                        Get.snackbar(
                          'Profile Switched',
                          'Viewing records for $displayName',
                          snackPosition: SnackPosition.BOTTOM,
                        );
                      },
                child: Container(
                  padding: const EdgeInsets.all(15),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(
                      color: isSelected
                          ? scheme.primary.withValues(alpha: 0.65)
                          : borderColor,
                      width: isSelected ? 1.5 : 1,
                    ),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          color: isSelected
                              ? scheme.primary
                              : scheme.primary.withValues(
                                  alpha: pureDark ? 0.22 : 0.12,
                                ),
                          shape: BoxShape.circle,
                        ),
                        child: Center(
                          child: Text(
                            initial,
                            style: TextStyle(
                              color: isSelected
                                  ? scheme.onPrimary
                                  : scheme.primary,
                              fontWeight: FontWeight.w800,
                              fontSize: 17,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              displayName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.titleSmall?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              phone.isNotEmpty
                                  ? 'UHID: $uhid • $phone'
                                  : 'UHID: $uhid',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.bodySmall,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 10),
                      if (isSelected)
                        const HospitalStatusBadge(
                          label: 'Active',
                          color: AppTheme.successColor,
                        )
                      else
                        FilledButton.tonal(
                          onPressed: () async {
                            HapticUtils.selection();
                            await auth.selectPatientMember(m);
                            Get.snackbar(
                              'Profile Switched',
                              'Viewing records for $displayName',
                              snackPosition: SnackPosition.BOTTOM,
                            );
                          },
                          style: FilledButton.styleFrom(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 8,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          child: const Text(
                            'Switch',
                            style: TextStyle(fontWeight: FontWeight.w700),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      }),
    );
  }
}

class PatientEnquiryScreen extends StatefulWidget {
  const PatientEnquiryScreen({super.key});

  @override
  State<PatientEnquiryScreen> createState() => _PatientEnquiryScreenState();
}

class _PatientEnquiryScreenState extends State<PatientEnquiryScreen> {
  final ApiServices _api = Get.find<ApiServices>();
  final AuthController _auth = Get.find<AuthController>();
  final TextEditingController _messageCtrl = TextEditingController();
  bool _submitting = false;
  String? _selectedTopic;

  static const _quickTopics = [
    'Appointment Help',
    'Billing & Payments',
    'Prescription Refill',
    'Lab / Scan Report',
    'Treatment Question',
  ];

  @override
  void dispose() {
    _messageCtrl.dispose();
    super.dispose();
  }

  void _selectTopic(String topic) {
    HapticUtils.selection();
    setState(() => _selectedTopic = topic);
    final current = _messageCtrl.text.trim();
    if (current.isEmpty) {
      _messageCtrl.text = '$topic: ';
      _messageCtrl.selection = TextSelection.fromPosition(
        TextPosition(offset: _messageCtrl.text.length),
      );
    }
  }

  Future<void> _submit() async {
    final text = _messageCtrl.text.trim();
    if (text.isEmpty) {
      HapticUtils.light();
      Get.snackbar(
        'Validation',
        'Please enter your enquiry message.',
        snackPosition: SnackPosition.BOTTOM,
      );
      return;
    }

    HapticUtils.medium();
    setState(() => _submitting = true);
    try {
      final patientId = _resolveNumericMemberId(_auth) ?? _auth.currentUser?.id;
      final today = DateFormat('yyyy-MM-dd').format(DateTime.now());
      final response = await _api.post(
        ApiEndpoints.storeEnquiry,
        data: {'patient_id': patientId, 'date': today, 'enquiry': text},
      );
      final body = response.data;
      final ok =
          response.statusCode != null &&
          response.statusCode! < 300 &&
          !(body is Map && body['status'] == false);

      Get.snackbar(
        ok ? 'Sent' : 'Error',
        ok
            ? 'Your enquiry has been submitted to the clinic.'
            : ApiServices.extractErrorMessage(body),
        snackPosition: SnackPosition.BOTTOM,
      );
      if (ok) {
        _messageCtrl.clear();
        setState(() => _selectedTopic = null);
      }
    } catch (e) {
      Get.snackbar(
        'Error',
        'Failed to submit enquiry: $e',
        snackPosition: SnackPosition.BOTTOM,
      );
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final pureDark = _isPortalPureDark(context);
    final cardColor = pureDark ? AppTheme.pureDarkSurfaceColor : scheme.surface;
    final borderColor = pureDark
        ? AppTheme.pureDarkBorderColor
        : scheme.outlineVariant;
    final activeBranch = (_auth.currentHospital?['name'] ?? '')
        .toString()
        .trim();

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      drawer: RoleBasedDrawer.forScreen(context),
      appBar: ThemeAwareAppBar(
        title: 'Clinic Enquiry',
        subtitle: activeBranch.isNotEmpty
            ? activeBranch
            : 'Direct Clinic Support',
        showDrawerLogo: true,
      ),
      body: ListView(
        physics: const AlwaysScrollableScrollPhysics(
          parent: BouncingScrollPhysics(),
        ),
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 36),
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: scheme.primary.withValues(alpha: pureDark ? 0.14 : 0.07),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: scheme.primary.withValues(alpha: 0.25),
              ),
            ),
            child: Row(
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: scheme.primary.withValues(
                      alpha: pureDark ? 0.24 : 0.14,
                    ),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    Icons.support_agent_rounded,
                    color: scheme.primary,
                    size: 22,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Message Your Care Team',
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Have a question for our dental care team? Send an enquiry directly to ${activeBranch.isNotEmpty ? activeBranch : 'your branch'}.',
                        style: theme.textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Text(
            'Quick Topics',
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: _quickTopics.map((topic) {
              final selected = _selectedTopic == topic;
              return ChoiceChip(
                label: Text(topic),
                selected: selected,
                showCheckmark: false,
                onSelected: (_) => _selectTopic(topic),
              );
            }).toList(),
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: cardColor,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: borderColor),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextField(
                  controller: _messageCtrl,
                  maxLines: 5,
                  textInputAction: TextInputAction.newline,
                  decoration: const InputDecoration(
                    labelText: 'Enquiry Message',
                    hintText:
                        'Describe your question, preferred timing, or request...',
                    alignLabelWithHint: true,
                  ),
                ),
                const SizedBox(height: 16),
                FilledButton.icon(
                  onPressed: _submitting ? null : _submit,
                  style: FilledButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 13),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(13),
                    ),
                  ),
                  icon: _submitting
                      ? const SizedBox(
                          width: 17,
                          height: 17,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Icon(Icons.send_rounded, size: 18),
                  label: Text(
                    _submitting ? 'Submitting...' : 'Submit Enquiry',
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _PatientMiniKpi extends StatelessWidget {
  const _PatientMiniKpi({
    required this.label,
    required this.value,
    required this.color,
    required this.pureDark,
  });

  final String label;
  final String value;
  final Color color;
  final bool pureDark;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: color.withValues(
          alpha: pureDark ? 0.16 : (isDark ? 0.14 : 0.08),
        ),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: color.withValues(alpha: pureDark ? 0.30 : 0.20),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.labelSmall
                ?.copyWith(fontWeight: FontWeight.w600, fontSize: 10.5),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            style: TextStyle(
              color: isDark ? Color.lerp(color, Colors.white, 0.25) : color,
              fontSize: 15.5,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }
}
