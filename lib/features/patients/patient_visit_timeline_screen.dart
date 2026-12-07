import 'dart:math' as math;

import 'package:dio/dio.dart' show DioException, DioExceptionType, Options;
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';

import '../../core/constants/api_endpoints.dart';
import '../../core/constants/app_constants.dart';
import '../../core/services/dio_service.dart';
import '../../core/utils/treatment_formatter.dart';
import '../auth/presentation/controllers/auth_controller.dart';
import '../shared/widgets/hospital_ui.dart';
import '../shared/widgets/role_based_drawer.dart';

enum _TimelineFilter { all, upcoming, completed, cancelled }

class PatientVisitTimelineScreen extends StatelessWidget {
  const PatientVisitTimelineScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const PatientVisitTimelineContent();
  }
}

/// Reusable animated historical visit timeline that can either render
/// standalone (`embedded: false`) or inline inside `PatientDashboard` (`embedded: true`).
class PatientVisitTimelineContent extends StatefulWidget {
  const PatientVisitTimelineContent({
    super.key,
    this.embedded = false,
    this.reloadToken = 0,
    this.onAppointmentBooked,
  });

  final bool embedded;
  final int reloadToken;
  final VoidCallback? onAppointmentBooked;

  @override
  State<PatientVisitTimelineContent> createState() =>
      _PatientVisitTimelineContentState();
}

class _PatientVisitTimelineContentState
    extends State<PatientVisitTimelineContent>
    with TickerProviderStateMixin {
  static const Color _primaryBlue = Color(0xFF145BD9);
  static const Color _lightBlue = Color(0xFF0EA5E9);
  static const Color _completedGreen = Color(0xFF16A34A);
  static const Color _cancelledRed = Color(0xFFDC2626);
  static const Color _rescheduledAmber = Color(0xFFD97706);

  final ApiServices _api = Get.find<ApiServices>();
  final AuthController _auth = Get.find<AuthController>();

  late final AnimationController _entranceController;
  late final AnimationController _pulseController;

  bool _isLoading = true;
  String? _error;
  bool _newestFirst = true;
  _TimelineFilter _filter = _TimelineFilter.all;

  List<Map<String, dynamic>> _rawVisits = [];
  Map<String, List<Map<String, dynamic>>> _prescriptionsByDate = {};
  Map<int, List<Map<String, dynamic>>> _prescriptionsByAppointmentId = {};
  final Set<int> _expandedIndices = <int>{0};

  @override
  void initState() {
    super.initState();
    _entranceController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 950),
    );
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2400),
    )..repeat();
    _loadTimeline();
  }

  @override
  void didUpdateWidget(covariant PatientVisitTimelineContent oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.reloadToken != widget.reloadToken) {
      _loadTimeline();
    }
  }

  @override
  void dispose() {
    _entranceController.dispose();
    _pulseController.dispose();
    super.dispose();
  }

  int? get _numericMemberId {
    final raw = _auth.selectedMember?['id'] ?? _auth.currentUser?.id;
    if (raw is int) return raw;
    return int.tryParse('${raw ?? ''}');
  }

  String get _uhid {
    return (_auth.selectedMember?['global_patient_id'] ??
            _auth.currentUser?.globalPatientId ??
            _auth.currentUser?.patientRegNo ??
            '')
        .toString()
        .trim();
  }

  String get _patientDisplayName {
    final member = _auth.selectedMember;
    if (member != null) {
      final full = '${member['first_name'] ?? ''} ${member['surname'] ?? ''}'
          .trim();
      if (full.isNotEmpty) return full;
    }
    return _auth.currentUser?.name ?? 'Patient';
  }

  Future<void> _loadTimeline() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final memberId = _numericMemberId;
      final uhid = _uhid;
      final patientParam = uhid.startsWith('UHID') ? uhid : memberId;

      final requestOptions = Options(
        validateStatus: (status) => status != null && status <= 422,
        sendTimeout: const Duration(seconds: 30),
        receiveTimeout: const Duration(seconds: 30),
        extra: const {
          'suppressErrorPage': true,
          'retryOnConnectionReset': true,
        },
      );

      var list = <dynamic>[];

      if (memberId != null && memberId > 0) {
        final response = await _api.post(
          ApiEndpoints.patientAppointmentList,
          data: {'patient_id': memberId},
          options: requestOptions,
        );
        final body = response.data;
        if (body is Map && body['data'] is List) {
          list = body['data'] as List;
        }
      }

      if (list.isEmpty && uhid.startsWith('UHID')) {
        try {
          final crossRes = await _api.post(
            ApiEndpoints.crossBranchPatientData,
            data: {'patient_id': uhid, 'data_type': 'appointments'},
            options: requestOptions,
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

      if (list.isEmpty && patientParam != null) {
        final response = await _api.post(
          ApiEndpoints.patientAppointment,
          data: {'patient_id': patientParam},
          options: requestOptions,
        );
        final body = response.data;
        if (body is Map && body['data'] is List) {
          list = body['data'] as List;
        }
      }

      final normalizedVisits =
          list.whereType<Map>().map(Map<String, dynamic>.from).toList()
            ..sort(_compareVisitsDesc);

      // Load prescriptions optionally to correlate medications onto visit nodes.
      final byDate = <String, List<Map<String, dynamic>>>{};
      final byAptId = <int, List<Map<String, dynamic>>>{};
      if (patientParam != null) {
        try {
          final prescRes = await _api.post(
            ApiEndpoints.patientPrescriptionListMapping,
            data: {'patient_id': patientParam},
            options: requestOptions,
          );
          final pBody = prescRes.data;
          if (pBody is Map && pBody['data'] is List) {
            for (final group in (pBody['data'] as List).whereType<Map>()) {
              final gDate = formatAppointmentDate(
                group['date'] ?? group['created_at'],
              );
              final nested = group['prescription'] is List
                  ? (group['prescription'] as List).whereType<Map>().toList()
                  : [group];
              for (final item in nested) {
                final map = Map<String, dynamic>.from(item);
                final aptId = int.tryParse('${map['appointment_id'] ?? ''}');
                if (aptId != null && aptId > 0) {
                  byAptId.putIfAbsent(aptId, () => []).add(map);
                }
                final itemDate = formatAppointmentDate(
                  map['date'] ?? map['created_at'] ?? gDate,
                );
                if (itemDate.isNotEmpty) {
                  byDate.putIfAbsent(itemDate, () => []).add(map);
                }
              }
            }
          }
        } catch (_) {}
      }

      if (!mounted) return;
      setState(() {
        _rawVisits = normalizedVisits;
        _prescriptionsByDate = byDate;
        _prescriptionsByAppointmentId = byAptId;
        _expandedIndices
          ..clear()
          ..add(0);
      });
      _replayEntrance();
    } catch (e) {
      if (mounted) {
        setState(() => _error = _formatError(e));
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _replayEntrance() {
    _entranceController
      ..reset()
      ..forward();
  }

  String _formatError(Object error) {
    if (error is DioException) {
      final raw = '${error.message ?? ''} ${error.error ?? ''}'.toLowerCase();
      if (raw.contains('connection closed before full header was received') ||
          error.type == DioExceptionType.connectionError) {
        return 'Connection interrupted while loading your visit timeline. Please tap Try Again.';
      }
      if (error.type == DioExceptionType.connectionTimeout ||
          error.type == DioExceptionType.receiveTimeout) {
        return 'Timed out while loading your visit timeline. Please tap Try Again.';
      }
      return ApiServices.extractErrorMessage(
        error.response?.data,
        fallback: error.message ?? 'Could not load visit timeline.',
      );
    }
    return error.toString().replaceFirst('Exception: ', '');
  }

  static int _compareVisitsDesc(
    Map<String, dynamic> a,
    Map<String, dynamic> b,
  ) {
    final da = formatAppointmentDate(a['appointment_date'] ?? a['date']);
    final db = formatAppointmentDate(b['appointment_date'] ?? b['date']);
    final cmp = db.compareTo(da);
    if (cmp != 0) return cmp;
    final ia = int.tryParse('${a['id'] ?? ''}') ?? 0;
    final ib = int.tryParse('${b['id'] ?? ''}') ?? 0;
    return ib.compareTo(ia);
  }

  bool _matchesFilter(Map<String, dynamic> visit, _TimelineFilter filter) {
    if (filter == _TimelineFilter.all) return true;
    final status = formatWebAppointmentStatus(
      visit,
      allAppointments: _rawVisits,
    ).label.toLowerCase();
    if (filter == _TimelineFilter.completed) {
      return status.contains('complete');
    }
    if (filter == _TimelineFilter.cancelled) {
      return status.contains('cancel');
    }
    return !status.contains('complete') && !status.contains('cancel');
  }

  List<_TimelineVisitItem> get _visibleItems {
    // Assign canonical visit numbers chronologically (earliest visit = Visit #1).
    final chronological = List<Map<String, dynamic>>.from(_rawVisits)
      ..sort((a, b) => _compareVisitsDesc(b, a));
    final numberByKey = <String, int>{};
    for (var i = 0; i < chronological.length; i++) {
      final key = _visitIdentityKey(chronological[i], i);
      numberByKey[key] = i + 1;
    }

    final ordered = _newestFirst
        ? _rawVisits
        : List<Map<String, dynamic>>.from(chronological);

    final filtered = <_TimelineVisitItem>[];
    for (var i = 0; i < ordered.length; i++) {
      final raw = ordered[i];
      if (!_matchesFilter(raw, _filter)) continue;
      final visitNumber = numberByKey[_visitIdentityKey(raw, i)] ?? (i + 1);
      filtered.add(_TimelineVisitItem(raw: raw, visitNumber: visitNumber));
    }
    return filtered;
  }

  String _visitIdentityKey(Map<String, dynamic> v, int fallbackIndex) {
    final id = v['id']?.toString() ?? '';
    final date = formatAppointmentDate(v['appointment_date'] ?? v['date']);
    return id.isNotEmpty ? '$id-$date' : 'idx-$fallbackIndex-$date';
  }

  Color _colorForStatus(String statusLabel) {
    final lower = statusLabel.toLowerCase();
    if (lower.contains('complete')) return _completedGreen;
    if (lower.contains('cancel')) return _cancelledRed;
    if (lower.contains('resched')) return _rescheduledAmber;
    return _primaryBlue;
  }

  IconData _iconForStatus(String statusLabel) {
    final lower = statusLabel.toLowerCase();
    if (lower.contains('complete')) return Icons.check_rounded;
    if (lower.contains('cancel')) return Icons.close_rounded;
    if (lower.contains('resched')) return Icons.update_rounded;
    return Icons.event_available_rounded;
  }

  List<Map<String, dynamic>> _prescriptionsForVisit(
    Map<String, dynamic> visit,
  ) {
    final rawAptId = int.tryParse('${visit['id'] ?? ''}');
    if (rawAptId != null &&
        _prescriptionsByAppointmentId.containsKey(rawAptId)) {
      return _prescriptionsByAppointmentId[rawAptId]!;
    }
    final visitDate = formatAppointmentDate(
      visit['appointment_date'] ?? visit['date'],
    );
    if (visitDate.isNotEmpty && _prescriptionsByDate.containsKey(visitDate)) {
      return _prescriptionsByDate[visitDate]!;
    }
    return const [];
  }

  Future<void> _openBookFollowUp() async {
    final booked = await Get.toNamed(AppConstants.patientBookAppointmentRoute);
    if (booked == true) {
      await _loadTimeline();
      widget.onAppointmentBooked?.call();
    }
  }

  void _toggleSortOrder() {
    setState(() {
      _newestFirst = !_newestFirst;
      _expandedIndices
        ..clear()
        ..add(0);
    });
    _replayEntrance();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final visible = _visibleItems;

    final completedCount = _rawVisits
        .where((v) => _matchesFilter(v, _TimelineFilter.completed))
        .length;
    final upcomingCount = _rawVisits
        .where((v) => _matchesFilter(v, _TimelineFilter.upcoming))
        .length;
    final branchCount = _rawVisits
        .map((v) => (v['hospital_name'] ?? '').toString().trim())
        .where((s) => s.isNotEmpty)
        .toSet()
        .length;

    final timelineBody = _isLoading
        ? Padding(
            padding: EdgeInsets.symmetric(vertical: widget.embedded ? 28 : 64),
            child: const Center(child: CircularProgressIndicator()),
          )
        : _error != null
        ? _buildErrorState(scheme)
        : Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              if (!widget.embedded) ...[
                _buildJourneyHeader(
                  context,
                  total: _rawVisits.length,
                  completed: completedCount,
                  upcoming: upcomingCount,
                  branches: branchCount,
                ),
                const SizedBox(height: 14),
              ] else ...[
                _buildEmbeddedSectionHeader(context, scheme),
                const SizedBox(height: 10),
              ],
              _buildFilterChips(scheme, isDark),
              const SizedBox(height: 14),
              if (visible.isEmpty)
                _buildEmptyState(context, scheme)
              else
                ...List.generate(visible.length, (index) {
                  final entry = visible[index];
                  final info = extractWebAppointmentInfo(entry.raw);
                  final statusInfo = formatWebAppointmentStatus(
                    entry.raw,
                    allAppointments: _rawVisits,
                  );
                  final dotColor = _colorForStatus(statusInfo.label);
                  final isActiveVisit =
                      !statusInfo.label.toLowerCase().contains('complete') &&
                      !statusInfo.label.toLowerCase().contains('cancel');
                  final isFirst = index == 0;
                  final isLast = index == visible.length - 1;
                  final nextDotColor = !isLast
                      ? _colorForStatus(
                          formatWebAppointmentStatus(
                            visible[index + 1].raw,
                            allAppointments: _rawVisits,
                          ).label,
                        )
                      : dotColor;
                  final isExpanded = _expandedIndices.contains(index);

                  return _AnimatedTimelineStep(
                    key: ValueKey(
                      'timeline-visit-${entry.visitNumber}-${info.aptId}',
                    ),
                    index: index,
                    entranceAnimation: _entranceController,
                    pulseAnimation: _pulseController,
                    isFirst: isFirst,
                    isLast: isLast,
                    isExpanded: isExpanded,
                    isActiveNode: isActiveVisit,
                    dotColor: dotColor,
                    nextDotColor: nextDotColor,
                    dotIcon: _iconForStatus(statusInfo.label),
                    onToggle: () {
                      setState(() {
                        if (isExpanded) {
                          _expandedIndices.remove(index);
                        } else {
                          _expandedIndices.add(index);
                        }
                      });
                    },
                    card: _TimelineVisitCard(
                      visitNumber: entry.visitNumber,
                      info: info,
                      statusLabel: statusInfo.label,
                      statusSubtext: statusInfo.subtext,
                      accentColor: dotColor,
                      prescriptions: _prescriptionsForVisit(entry.raw),
                      isExpanded: isExpanded,
                      onToggle: () {
                        setState(() {
                          if (isExpanded) {
                            _expandedIndices.remove(index);
                          } else {
                            _expandedIndices.add(index);
                          }
                        });
                      },
                      onOpenDetails: () => _showVisitDetailSheet(
                        context,
                        entry.visitNumber,
                        info,
                        statusInfo,
                        _prescriptionsForVisit(entry.raw),
                      ),
                      onBookFollowUp: _openBookFollowUp,
                    ),
                  );
                }),
            ],
          );

    if (widget.embedded) {
      return timelineBody;
    }

    return Scaffold(
      drawer: const RoleBasedDrawer(),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: _primaryBlue,
        foregroundColor: Colors.white,
        onPressed: _openBookFollowUp,
        icon: const Icon(Icons.calendar_month_rounded),
        label: const Text(
          'Book Visit',
          style: TextStyle(fontWeight: FontWeight.w600),
        ),
      ),
      appBar: AppBar(
        title: const Text('Visit Timeline'),
        actions: [
          const HospitalThemeAction(),
          Tooltip(
            message: _newestFirst
                ? 'Newest First'
                : 'Chronological (Oldest First)',
            child: IconButton(
              icon: Icon(
                _newestFirst
                    ? Icons.vertical_align_top_rounded
                    : Icons.vertical_align_bottom_rounded,
              ),
              onPressed: _toggleSortOrder,
            ),
          ),
          IconButton(icon: const Icon(Icons.refresh), onPressed: _loadTimeline),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _loadTimeline,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 100),
          children: [timelineBody],
        ),
      ),
    );
  }

  Widget _buildEmbeddedSectionHeader(BuildContext context, ColorScheme scheme) {
    return Row(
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
                  Text(
                    'Visit Timeline',
                    style: Theme.of(context).textTheme.titleMedium
                        ?.copyWith(fontWeight: FontWeight.bold),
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
                      '${_rawVisits.length}',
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
                _newestFirst
                    ? 'Latest visits at top • Tap any visit to expand'
                    : 'Visit #1 → Latest • Tap any visit to expand',
                style: Theme.of(context).textTheme.bodySmall
                    ?.copyWith(color: scheme.onSurfaceVariant, fontSize: 11.5),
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
          onPressed: _toggleSortOrder,
        ),
      ],
    );
  }

  Widget _buildJourneyHeader(
    BuildContext context, {
    required int total,
    required int completed,
    required int upcoming,
    required int branches,
  }) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [_primaryBlue, _lightBlue],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: _primaryBlue.withValues(alpha: 0.24),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.18),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(
                  Icons.timeline_rounded,
                  color: Colors.white,
                  size: 22,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      "$_patientDisplayName's Care Journey",
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      _uhid.isNotEmpty
                          ? 'UHID: $_uhid • ${_newestFirst ? 'Newest → Oldest' : 'Oldest → Newest'}'
                          : (_newestFirst
                                ? 'Newest → Oldest visits'
                                : 'Chronological care progression'),
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.85),
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              _JourneyStatPill(label: 'Total', value: '$total'),
              const SizedBox(width: 8),
              _JourneyStatPill(label: 'Completed', value: '$completed'),
              const SizedBox(width: 8),
              _JourneyStatPill(label: 'Upcoming', value: '$upcoming'),
              if (branches > 0) ...[
                const SizedBox(width: 8),
                _JourneyStatPill(label: 'Branches', value: '$branches'),
              ],
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildFilterChips(ColorScheme scheme, bool isDark) {
    final items = [
      (_TimelineFilter.all, 'All', _rawVisits.length),
      (
        _TimelineFilter.upcoming,
        'Upcoming',
        _rawVisits
            .where((v) => _matchesFilter(v, _TimelineFilter.upcoming))
            .length,
      ),
      (
        _TimelineFilter.completed,
        'Completed',
        _rawVisits
            .where((v) => _matchesFilter(v, _TimelineFilter.completed))
            .length,
      ),
      (
        _TimelineFilter.cancelled,
        'Cancelled',
        _rawVisits
            .where((v) => _matchesFilter(v, _TimelineFilter.cancelled))
            .length,
      ),
    ];

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: items.map((entry) {
          final filter = entry.$1;
          final label = entry.$2;
          final count = entry.$3;
          final selected = _filter == filter;
          return Padding(
            padding: const EdgeInsets.only(right: 8),
            child: ChoiceChip(
              selected: selected,
              label: Text('$label ($count)'),
              selectedColor: _primaryBlue.withValues(alpha: 0.16),
              backgroundColor: isDark
                  ? scheme.surfaceContainerHigh
                  : scheme.surfaceContainerLow,
              labelStyle: TextStyle(
                color: selected ? _primaryBlue : scheme.onSurface,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                fontSize: 12.5,
              ),
              side: BorderSide(
                color: selected ? _primaryBlue : scheme.outlineVariant,
              ),
              onSelected: (_) {
                setState(() {
                  _filter = filter;
                  _expandedIndices
                    ..clear()
                    ..add(0);
                });
                _replayEntrance();
              },
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _buildErrorState(ColorScheme scheme) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.cloud_off_rounded, size: 52, color: scheme.outline),
            const SizedBox(height: 12),
            Text(
              _error!,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 14),
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: _loadTimeline,
              icon: const Icon(Icons.refresh),
              label: const Text('Try Again'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEmptyState(BuildContext context, ColorScheme scheme) {
    return Container(
      margin: const EdgeInsets.only(top: 32),
      padding: const EdgeInsets.all(28),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: scheme.outlineVariant),
      ),
      child: Column(
        children: [
          Icon(
            Icons.timeline_rounded,
            size: 56,
            color: _primaryBlue.withValues(alpha: 0.75),
          ),
          const SizedBox(height: 14),
          Text(
            _filter == _TimelineFilter.all
                ? 'No dental visits recorded yet'
                : 'No visits in this category',
            style: Theme.of(context).textTheme.titleMedium
                ?.copyWith(fontWeight: FontWeight.bold),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 6),
          Text(
            'Your consultations, treatment progress notes, and follow-up visits will appear along this timeline.',
            style: Theme.of(context).textTheme.bodySmall,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 18),
          FilledButton.icon(
            onPressed: _openBookFollowUp,
            icon: const Icon(Icons.calendar_month_rounded),
            label: const Text('Book Appointment'),
          ),
        ],
      ),
    );
  }

  void _showVisitDetailSheet(
    BuildContext context,
    int visitNumber,
    WebAppointmentInfo info,
    WebAppointmentStatus statusInfo,
    List<Map<String, dynamic>> prescriptions,
  ) {
    final notesBuffer = StringBuffer();
    for (final s in info.summaries) {
      final stage = (s['stage'] ?? s['treatment_stage'] ?? '')
          .toString()
          .trim();
      final text = (s['summary'] ?? s['notes'] ?? '').toString().trim();
      if (stage.isNotEmpty || text.isNotEmpty) {
        if (notesBuffer.isNotEmpty) notesBuffer.writeln('\n');
        if (stage.isNotEmpty) notesBuffer.write('[$stage] ');
        notesBuffer.write(text);
      }
    }
    if (prescriptions.isNotEmpty) {
      if (notesBuffer.isNotEmpty) notesBuffer.writeln('\n');
      notesBuffer.writeln('Prescriptions (${prescriptions.length}):');
      for (final p in prescriptions) {
        final med =
            (p['medicine_name'] ??
                    p['subcategory_name'] ??
                    p['prescription_name'] ??
                    p['medicine'] ??
                    'Medication')
                .toString()
                .trim();
        final dosage = (p['dosage'] ?? p['timing'] ?? '').toString().trim();
        notesBuffer.writeln(dosage.isNotEmpty ? '• $med — $dosage' : '• $med');
      }
    }

    HospitalDetailSheet.show(
      context,
      title: 'Visit #$visitNumber • ${info.diagnosisName}',
      subtitle: '${info.aptId} • ${info.dateDisplay}',
      icon: Icons.medical_services_rounded,
      badge: statusInfo.label,
      fields: [
        HospitalDetailField(
          label: 'Visit Date & Time',
          value: info.timeDisplay.isNotEmpty
              ? '${info.dateDisplay} at ${info.timeDisplay}'
              : info.dateDisplay,
          icon: Icons.calendar_today_outlined,
        ),
        HospitalDetailField(
          label: 'Consulting Doctor',
          value: info.doctorName,
          icon: Icons.person_outline_rounded,
        ),
        HospitalDetailField(
          label: 'Procedure / Method',
          value: info.treatmentMethod,
          icon: Icons.healing_outlined,
        ),
        HospitalDetailField(
          label: 'Area / Tooth',
          value: info.typeOrTooth,
          icon: Icons.biotech_outlined,
        ),
        if (info.branchName.isNotEmpty)
          HospitalDetailField(
            label: 'Clinic Branch',
            value: info.branchName,
            icon: Icons.local_hospital_outlined,
          ),
        if (info.totalDisplay != '-')
          HospitalDetailField(
            label: 'Treatment Value',
            value: info.totalDisplay,
            icon: Icons.payments_outlined,
          ),
      ],
      notes: notesBuffer.toString().trim(),
    );
  }
}

class _TimelineVisitItem {
  const _TimelineVisitItem({required this.raw, required this.visitNumber});

  final Map<String, dynamic> raw;
  final int visitNumber;
}

class _JourneyStatPill extends StatelessWidget {
  const _JourneyStatPill({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 6),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.16),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          children: [
            Text(
              value,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 16,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 1),
            Text(
              label,
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.85),
                fontSize: 11,
                fontWeight: FontWeight.w500,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }
}

class _AnimatedTimelineStep extends StatelessWidget {
  const _AnimatedTimelineStep({
    super.key,
    required this.index,
    required this.entranceAnimation,
    required this.pulseAnimation,
    required this.isFirst,
    required this.isLast,
    required this.isExpanded,
    required this.isActiveNode,
    required this.dotColor,
    required this.nextDotColor,
    required this.dotIcon,
    required this.onToggle,
    required this.card,
  });

  final int index;
  final Animation<double> entranceAnimation;
  final Animation<double> pulseAnimation;
  final bool isFirst;
  final bool isLast;
  final bool isExpanded;
  final bool isActiveNode;
  final Color dotColor;
  final Color nextDotColor;
  final IconData dotIcon;
  final VoidCallback onToggle;
  final Widget card;

  @override
  Widget build(BuildContext context) {
    final start = math.min<double>(index * 0.09, 0.55);
    final end = math.min<double>(start + 0.45, 1);
    final curved = CurvedAnimation(
      parent: entranceAnimation,
      curve: Interval(start, end, curve: Curves.easeOutCubic),
    );

    return FadeTransition(
      opacity: curved,
      child: SlideTransition(
        position: Tween<Offset>(
          begin: const Offset(0.06, 0),
          end: Offset.zero,
        ).animate(curved),
        child: AnimatedBuilder(
          animation: Listenable.merge([curved, pulseAnimation]),
          builder: (context, child) {
            return CustomPaint(
              painter: _AnimatedTimelineRailPainter(
                progress: curved.value,
                pulseValue: pulseAnimation.value,
                dotColor: dotColor,
                nextDotColor: nextDotColor,
                isFirst: isFirst,
                isLast: isLast,
                isExpanded: isExpanded,
                isActiveNode: isActiveNode,
                index: index,
              ),
              child: child,
            );
          },
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: 44,
                child: Padding(
                  padding: const EdgeInsets.only(top: 18),
                  child: Center(
                    child: GestureDetector(
                      onTap: onToggle,
                      child: AnimatedScale(
                        duration: const Duration(milliseconds: 220),
                        scale: isExpanded ? 1.15 : 1.0,
                        child: Container(
                          width: 24,
                          height: 24,
                          decoration: BoxDecoration(
                            color: dotColor,
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: Theme.of(context).colorScheme.surface,
                              width: 2.5,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: dotColor.withValues(
                                  alpha: isExpanded || isActiveNode
                                      ? 0.45
                                      : 0.2,
                                ),
                                blurRadius: isExpanded ? 10 : 6,
                                spreadRadius: isExpanded ? 2 : 0,
                              ),
                            ],
                          ),
                          child: Icon(dotIcon, size: 12.5, color: Colors.white),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 16),
                  child: card,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AnimatedTimelineRailPainter extends CustomPainter {
  const _AnimatedTimelineRailPainter({
    required this.progress,
    required this.pulseValue,
    required this.dotColor,
    required this.nextDotColor,
    required this.isFirst,
    required this.isLast,
    required this.isExpanded,
    required this.isActiveNode,
    required this.index,
  });

  final double progress;
  final double pulseValue;
  final Color dotColor;
  final Color nextDotColor;
  final bool isFirst;
  final bool isLast;
  final bool isExpanded;
  final bool isActiveNode;
  final int index;

  @override
  void paint(Canvas canvas, Size size) {
    // Center of the 44px-wide timeline gutter & top:18 + 12px dot radius.
    const centerX = 22.0;
    const dotCenterY = 30.0;

    // 1. Expanding radar pulse ring around upcoming/active or selected dot.
    if (isActiveNode || isExpanded) {
      final phase = (pulseValue + index * 0.17) % 1.0;
      final haloRadius = 12.0 + phase * 11.0;
      final haloAlpha = (1.0 - phase) * (isExpanded ? 0.45 : 0.34);
      final haloPaint = Paint()
        ..color = dotColor.withValues(alpha: haloAlpha)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0;
      canvas.drawCircle(
        const Offset(centerX, dotCenterY),
        haloRadius,
        haloPaint,
      );
    }

    // 2. Top incoming connector segment (from top edge to this dot).
    if (!isFirst && progress > 0.05) {
      final topPaint = Paint()
        ..color = dotColor.withValues(alpha: 0.25)
        ..strokeWidth = 2.5
        ..strokeCap = StrokeCap.round;
      canvas.drawLine(
        const Offset(centerX, 0),
        Offset(centerX, (dotCenterY - 14) * progress.clamp(0.0, 1.0)),
        topPaint,
      );
    }

    // 3. Bottom outgoing dashed connector + animated traveling dot pulse.
    if (!isLast && progress > 0.12) {
      const startY = dotCenterY + 14;
      final fullBottom = size.height;
      final currentBottom = startY + (fullBottom - startY) * progress;

      if (currentBottom > startY + 2) {
        final lineGradient = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            dotColor.withValues(alpha: 0.42),
            nextDotColor.withValues(alpha: 0.32),
          ],
        );

        final linePaint = Paint()
          ..shader = lineGradient.createShader(
            Rect.fromLTRB(centerX - 2, startY, centerX + 2, currentBottom),
          )
          ..strokeWidth = 2.6
          ..strokeCap = StrokeCap.round;

        // Draw smooth dashed connecting segments.
        const dashHeight = 6.0;
        const dashGap = 4.5;
        var y = startY;
        while (y < currentBottom) {
          final segEnd = math.min(y + dashHeight, currentBottom);
          canvas.drawLine(
            Offset(centerX, y),
            Offset(centerX, segEnd),
            linePaint,
          );
          y += dashHeight + dashGap;
        }

        // Animated traveling glowing bead moving from dot to next dot.
        if (progress > 0.85) {
          final travelT = (pulseValue + index * 0.23) % 1.0;
          final beadY = startY + (currentBottom - startY) * travelT;
          final beadColor =
              Color.lerp(dotColor, nextDotColor, travelT) ?? dotColor;

          final glowPaint = Paint()
            ..color = beadColor.withValues(alpha: 0.35)
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4);
          canvas.drawCircle(Offset(centerX, beadY), 5, glowPaint);

          final corePaint = Paint()..color = beadColor;
          canvas.drawCircle(Offset(centerX, beadY), 2.7, corePaint);
        }
      }
    }
  }

  @override
  bool shouldRepaint(covariant _AnimatedTimelineRailPainter oldDelegate) {
    return oldDelegate.progress != progress ||
        oldDelegate.pulseValue != pulseValue ||
        oldDelegate.dotColor != dotColor ||
        oldDelegate.nextDotColor != nextDotColor ||
        oldDelegate.isExpanded != isExpanded ||
        oldDelegate.isActiveNode != isActiveNode;
  }
}

class _TimelineVisitCard extends StatelessWidget {
  const _TimelineVisitCard({
    required this.visitNumber,
    required this.info,
    required this.statusLabel,
    required this.statusSubtext,
    required this.accentColor,
    required this.prescriptions,
    required this.isExpanded,
    required this.onToggle,
    required this.onOpenDetails,
    required this.onBookFollowUp,
  });

  final int visitNumber;
  final WebAppointmentInfo info;
  final String statusLabel;
  final String? statusSubtext;
  final Color accentColor;
  final List<Map<String, dynamic>> prescriptions;
  final bool isExpanded;
  final VoidCallback onToggle;
  final VoidCallback onOpenDetails;
  final VoidCallback onBookFollowUp;

  String _prettyDate(String rawDate) {
    final parsed = DateTime.tryParse(rawDate.trim());
    if (parsed == null) return rawDate;
    return DateFormat('dd MMM yyyy').format(parsed);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final dateText = _prettyDate(info.dateDisplay);
    final dateTimeLabel = info.timeDisplay.isNotEmpty
        ? '$dateText • ${info.timeDisplay}'
        : dateText;

    return Card(
      margin: EdgeInsets.zero,
      elevation: isExpanded ? 3 : 1,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color: isExpanded
              ? accentColor.withValues(alpha: 0.45)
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
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: accentColor.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      'Visit #$visitNumber',
                      style: TextStyle(
                        color: accentColor,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          dateTimeLabel,
                          style: Theme.of(context).textTheme.bodySmall
                              ?.copyWith(fontWeight: FontWeight.w600),
                        ),
                        if (info.aptId.isNotEmpty && info.aptId != '-')
                          Text(
                            info.aptId,
                            style: Theme.of(context).textTheme.labelSmall
                                ?.copyWith(color: scheme.onSurfaceVariant),
                          ),
                      ],
                    ),
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      HospitalStatusBadge(label: statusLabel),
                      if (statusSubtext != null) ...[
                        const SizedBox(height: 3),
                        Text(
                          statusSubtext!,
                          style: Theme.of(context).textTheme.labelSmall
                              ?.copyWith(color: scheme.onSurfaceVariant),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      info.diagnosisName,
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
              const SizedBox(height: 6),
              Wrap(
                spacing: 12,
                runSpacing: 4,
                children: [
                  _chip(context, Icons.person_outline_rounded, info.doctorName),
                  _chip(
                    context,
                    Icons.medical_services_outlined,
                    info.typeOrTooth,
                  ),
                  if (info.branchName.isNotEmpty)
                    _chip(
                      context,
                      Icons.local_hospital_outlined,
                      info.branchName,
                    ),
                ],
              ),
              AnimatedSize(
                duration: const Duration(milliseconds: 260),
                curve: Curves.easeOutCubic,
                alignment: Alignment.topCenter,
                child: isExpanded
                    ? Padding(
                        padding: const EdgeInsets.only(top: 12),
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
                            const SizedBox(height: 10),
                            if (info.treatmentMethod != '-') ...[
                              Text(
                                'Procedure / Treatment',
                                style: Theme.of(context).textTheme.labelSmall
                                    ?.copyWith(
                                      color: scheme.onSurfaceVariant,
                                      fontWeight: FontWeight.w700,
                                    ),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                info.treatmentMethod,
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                              const SizedBox(height: 10),
                            ],
                            if (info.summaries.isNotEmpty) ...[
                              Text(
                                'Doctor Visit Notes (${info.summaries.length})',
                                style: Theme.of(context).textTheme.labelSmall
                                    ?.copyWith(
                                      color: scheme.onSurfaceVariant,
                                      fontWeight: FontWeight.w700,
                                    ),
                              ),
                              const SizedBox(height: 6),
                              ...info.summaries.map((s) {
                                final stage =
                                    (s['stage'] ?? s['treatment_stage'] ?? '')
                                        .toString()
                                        .trim();
                                final note = (s['summary'] ?? s['notes'] ?? '')
                                    .toString()
                                    .trim();
                                return Container(
                                  width: double.infinity,
                                  margin: const EdgeInsets.only(bottom: 6),
                                  padding: const EdgeInsets.all(10),
                                  decoration: BoxDecoration(
                                    color: scheme.surfaceContainerLow,
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      if (stage.isNotEmpty)
                                        Text(
                                          stage,
                                          style: TextStyle(
                                            color: accentColor,
                                            fontSize: 11.5,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      if (note.isNotEmpty)
                                        Text(
                                          note,
                                          style: Theme.of(context)
                                              .textTheme
                                              .bodySmall,
                                        ),
                                    ],
                                  ),
                                );
                              }),
                              const SizedBox(height: 4),
                            ],
                            if (prescriptions.isNotEmpty) ...[
                              Text(
                                'Prescribed Medications',
                                style: Theme.of(context).textTheme.labelSmall
                                    ?.copyWith(
                                      color: scheme.onSurfaceVariant,
                                      fontWeight: FontWeight.w700,
                                    ),
                              ),
                              const SizedBox(height: 6),
                              Wrap(
                                spacing: 6,
                                runSpacing: 6,
                                children: prescriptions.take(4).map((p) {
                                  final med =
                                      (p['medicine_name'] ??
                                              p['subcategory_name'] ??
                                              p['prescription_name'] ??
                                              p['medicine'] ??
                                              'Medication')
                                          .toString()
                                          .trim();
                                  return Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 4,
                                    ),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFF10B981)
                                          .withValues(alpha: 0.12),
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: Text(
                                      med,
                                      style: const TextStyle(
                                        color: Color(0xFF047857),
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  );
                                }).toList(),
                              ),
                              const SizedBox(height: 10),
                            ],
                            Row(
                              children: [
                                if (info.totalDisplay != '-')
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 5,
                                    ),
                                    decoration: BoxDecoration(
                                      color: scheme.primary.withValues(
                                        alpha: 0.08,
                                      ),
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: Text(
                                      info.totalDisplay,
                                      style: TextStyle(
                                        color: scheme.primary,
                                        fontSize: 12,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                const Spacer(),
                                TextButton.icon(
                                  onPressed: onOpenDetails,
                                  icon: const Icon(
                                    Icons.open_in_new_rounded,
                                    size: 16,
                                  ),
                                  label: const Text('Details'),
                                ),
                                const SizedBox(width: 4),
                                FilledButton.tonalIcon(
                                  onPressed: onBookFollowUp,
                                  icon: const Icon(
                                    Icons.event_repeat_rounded,
                                    size: 16,
                                  ),
                                  label: const Text('Follow-up'),
                                ),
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

  Widget _chip(BuildContext context, IconData icon, String text) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 14, color: Theme.of(context).colorScheme.primary),
        const SizedBox(width: 4),
        Flexible(
          child: Text(
            text,
            style: Theme.of(context).textTheme.bodySmall,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }
}
