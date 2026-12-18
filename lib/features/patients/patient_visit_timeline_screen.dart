import 'package:dio/dio.dart' show DioException, DioExceptionType, Options;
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
import '../shared/widgets/animated_timeline_widgets.dart';
import '../shared/widgets/hospital_ui.dart';
import '../shared/widgets/role_based_drawer.dart';
import '../shared/widgets/theme_aware_app_bar.dart';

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
  final ScrollController _scrollController = ScrollController();
  final TextEditingController _searchController = TextEditingController();

  bool _isLoading = true;
  String? _error;
  bool _newestFirst = true;
  String _searchQuery = '';
  int _visibleLimit = 25;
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
    _scrollController.addListener(_onScroll);
    _loadTimeline();
  }

  void _onScroll() {
    if (widget.embedded || !_scrollController.hasClients) return;
    if (_scrollController.position.pixels >=
        _scrollController.position.maxScrollExtent - 320) {
      final total = _visibleItems.length;
      if (_visibleLimit < total) {
        setState(() {
          _visibleLimit = (_visibleLimit + 25).clamp(0, total);
        });
      }
    }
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
    _scrollController
      ..removeListener(_onScroll)
      ..dispose();
    _searchController.dispose();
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
    if (!_auth.hasModuleAccess('timeline')) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _error = 'Timeline access is not enabled for your account.';
        _rawVisits = [];
        _prescriptionsByDate = {};
        _prescriptionsByAppointmentId = {};
      });
      return;
    }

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
    final query = _searchQuery.trim().toLowerCase();
    for (var i = 0; i < ordered.length; i++) {
      final raw = ordered[i];
      if (!_matchesFilter(raw, _filter)) continue;
      if (query.isNotEmpty) {
        final info = extractWebAppointmentInfo(raw);
        final statusInfo = formatWebAppointmentStatus(
          raw,
          allAppointments: _rawVisits,
        );
        final blob =
            '${info.diagnosisName} ${info.doctorName} ${info.treatmentMethod} ${info.typeOrTooth} ${info.branchName} ${info.aptId} ${statusInfo.label} ${info.dateDisplay}'
                .toLowerCase();
        if (!blob.contains(query)) continue;
      }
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

  Future<void> _openBookFollowUp([Map<String, dynamic>? visit]) async {
    final booked = await Get.toNamed(
      AppConstants.patientBookAppointmentRoute,
      arguments: visit == null ? null : {'followUpVisit': visit},
    );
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

  bool _isPureDark(BuildContext context) {
    if (Get.isRegistered<ThemeController>() &&
        Get.find<ThemeController>().isPureDark) {
      return true;
    }
    return Theme.of(context).scaffoldBackgroundColor ==
        AppTheme.pureDarkBackgroundColor;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final pureDark = _isPureDark(context);
    final cardColor = pureDark ? AppTheme.pureDarkSurfaceColor : scheme.surface;
    final borderColor = pureDark
        ? AppTheme.pureDarkBorderColor
        : scheme.outlineVariant;
    final visible = _visibleItems;
    final capped = widget.embedded
        ? visible.take(8).toList()
        : visible.take(_visibleLimit).toList();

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

    Widget buildHeaderBlock() {
      return Column(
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
            const SizedBox(height: 12),
            HospitalSearchField(
              controller: _searchController,
              hintText: 'Search visits by diagnosis, doctor, branch, or ID...',
              onChanged: (v) {
                setState(() {
                  _searchQuery = v;
                  _visibleLimit = 25;
                });
              },
            ),
            const SizedBox(height: 10),
          ] else ...[
            _buildEmbeddedSectionHeader(
              context,
              scheme: scheme,
              cardColor: cardColor,
              borderColor: borderColor,
              completed: completedCount,
              upcoming: upcomingCount,
            ),
            const SizedBox(height: 10),
          ],
          _buildFilterChips(
            scheme,
            isDark: isDark,
            pureDark: pureDark,
            cardColor: cardColor,
            borderColor: borderColor,
          ),
          if (!widget.embedded && visible.length > capped.length) ...[
            const SizedBox(height: 6),
            Text(
              'Showing ${capped.length} of ${visible.length} visits • Scroll for more',
              style: Theme.of(context).textTheme.labelSmall
                  ?.copyWith(color: scheme.onSurfaceVariant),
            ),
          ],
          const SizedBox(height: 12),
        ],
      );
    }

    Widget buildVisitStep(int index, List<_TimelineVisitItem> list) {
      final entry = list[index];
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
      final isLast = index == list.length - 1;
      final nextDotColor = !isLast
          ? _colorForStatus(
              formatWebAppointmentStatus(
                list[index + 1].raw,
                allAppointments: _rawVisits,
              ).label,
            )
          : dotColor;
      final isExpanded = _expandedIndices.contains(index);

      return AnimatedTimelineStep(
        key: ValueKey(
          'timeline-visit-${entry.visitNumber}-${info.aptId}-$index',
        ),
        index: index % 25,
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
            entry.raw,
            info,
            statusInfo,
            _prescriptionsForVisit(entry.raw),
          ),
          onBookFollowUp: () => _openBookFollowUp(entry.raw),
        ),
      );
    }

    if (widget.embedded) {
      if (_isLoading) {
        return Container(
          padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 16),
          decoration: BoxDecoration(
            color: cardColor,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: borderColor),
          ),
          child: const Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(strokeWidth: 2.4),
              ),
              SizedBox(width: 12),
              Flexible(
                child: Text(
                  'Loading visit timeline...',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        );
      }
      if (_error != null) {
        return _buildErrorState(
          scheme,
          cardColor: cardColor,
          borderColor: borderColor,
        );
      }
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          buildHeaderBlock(),
          if (capped.isEmpty)
            _buildEmptyState(
              context,
              scheme,
              cardColor: cardColor,
              borderColor: borderColor,
              pureDark: pureDark,
            )
          else ...[
            ...List.generate(capped.length, (i) => buildVisitStep(i, capped)),
            if (visible.length > capped.length)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Center(
                  child: FilledButton.tonalIcon(
                    onPressed: () {
                      HapticUtils.light();
                      Get.toNamed(AppConstants.patientVisitTimelineRoute);
                    },
                    icon: const Icon(Icons.timeline_rounded, size: 17),
                    label: Text('View Full Visit Timeline (${visible.length})'),
                  ),
                ),
              ),
          ],
        ],
      );
    }

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      drawer: RoleBasedDrawer.forScreen(context),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: _primaryBlue,
        foregroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        onPressed: _openBookFollowUp,
        icon: const Icon(Icons.calendar_month_rounded),
        label: const Text(
          'Book Visit',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
      appBar: ThemeAwareAppBar(
        title: 'Visit Timeline',
        subtitle: _rawVisits.isEmpty
            ? 'Care journey & clinical history'
            : '${_rawVisits.length} visit${_rawVisits.length == 1 ? '' : 's'} recorded',
        showDrawerLogo: true,
        actions: [
          AppBarActionButton(
            tooltip: _newestFirst
                ? 'Newest First'
                : 'Chronological (Oldest First)',
            icon: _newestFirst
                ? Icons.vertical_align_top_rounded
                : Icons.vertical_align_bottom_rounded,
            isAccent: true,
            onPressed: () {
              HapticUtils.selection();
              _toggleSortOrder();
            },
          ),
          const SizedBox(width: 8),
          AppBarActionButton(
            tooltip: 'Refresh',
            icon: Icons.refresh_rounded,
            onPressed: () {
              HapticUtils.light();
              _loadTimeline();
            },
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _loadTimeline,
        child: _isLoading
            ? ListView(
                children: const [
                  Padding(
                    padding: EdgeInsets.symmetric(vertical: 64),
                    child: Center(child: CircularProgressIndicator()),
                  ),
                ],
              )
            : _error != null
            ? ListView(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 100),
                children: [
                  _buildErrorState(
                    scheme,
                    cardColor: cardColor,
                    borderColor: borderColor,
                  ),
                ],
              )
            : ListView.builder(
                controller: _scrollController,
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 100),
                itemCount: capped.isEmpty
                    ? 2
                    : 1 +
                          capped.length +
                          (capped.length < visible.length ? 1 : 0),
                itemBuilder: (context, idx) {
                  if (idx == 0) return buildHeaderBlock();
                  if (capped.isEmpty) {
                    return _buildEmptyState(
                      context,
                      scheme,
                      cardColor: cardColor,
                      borderColor: borderColor,
                      pureDark: pureDark,
                    );
                  }
                  final itemIdx = idx - 1;
                  if (itemIdx >= capped.length) {
                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      child: Center(
                        child: OutlinedButton.icon(
                          onPressed: () {
                            setState(() {
                              _visibleLimit = (_visibleLimit + 25).clamp(
                                0,
                                visible.length,
                              );
                            });
                          },
                          icon: const Icon(Icons.expand_more_rounded, size: 18),
                          label: Text(
                            'Load Next 25 (${visible.length - capped.length} remaining)',
                          ),
                        ),
                      ),
                    );
                  }
                  return buildVisitStep(itemIdx, capped);
                },
              ),
      ),
    );
  }

  Widget _buildEmbeddedSectionHeader(
    BuildContext context, {
    required ColorScheme scheme,
    required Color cardColor,
    required Color borderColor,
    required int completed,
    required int upcoming,
  }) {
    final pureDark = _isPureDark(context);
    final subtleText = _rawVisits.isEmpty
        ? 'Care progression & clinical records'
        : '$completed completed • $upcoming upcoming';

    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(9),
          decoration: BoxDecoration(
            color: _primaryBlue.withValues(alpha: pureDark ? 0.2 : 0.12),
            borderRadius: BorderRadius.circular(11),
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
                      'Visit Timeline',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: _primaryBlue.withValues(
                        alpha: pureDark ? 0.2 : 0.1,
                      ),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      '${_rawVisits.length}',
                      style: const TextStyle(
                        color: _primaryBlue,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 1),
              Text(
                subtleText,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                  fontSize: 11.5,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        Material(
          color: cardColor,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
            side: BorderSide(color: borderColor),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () {
              HapticUtils.selection();
              _toggleSortOrder();
            },
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 7),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    _newestFirst
                        ? Icons.vertical_align_top_rounded
                        : Icons.vertical_align_bottom_rounded,
                    size: 14,
                    color: _primaryBlue,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    _newestFirst ? 'Newest' : 'Oldest',
                    style: const TextStyle(
                      color: _primaryBlue,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(width: 6),
        Material(
          color: _primaryBlue.withValues(alpha: pureDark ? 0.2 : 0.1),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
            side: BorderSide(color: _primaryBlue.withValues(alpha: 0.28)),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () {
              HapticUtils.light();
              Get.toNamed(AppConstants.patientVisitTimelineRoute);
            },
            child: const Padding(
              padding: EdgeInsets.symmetric(horizontal: 9, vertical: 7),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Full',
                    style: TextStyle(
                      color: _primaryBlue,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  SizedBox(width: 2),
                  Icon(
                    Icons.arrow_forward_rounded,
                    size: 13,
                    color: _primaryBlue,
                  ),
                ],
              ),
            ),
          ),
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
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final pureDark = _isPureDark(context);

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: isDark
              ? const [Color(0xFF0A1D45), Color(0xFF145BD9), Color(0xFF0284C7)]
              : const [Color(0xFF0F2D6B), _primaryBlue, _lightBlue],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
        border: pureDark
            ? Border.all(color: Colors.white.withValues(alpha: 0.12))
            : null,
        boxShadow: isDark
            ? null
            : [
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
                  color: Colors.white.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.2),
                  ),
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
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      _uhid.isNotEmpty
                          ? 'UHID: $_uhid • ${_newestFirst ? 'Newest → Oldest' : 'Oldest → Newest'}'
                          : (_newestFirst
                                ? 'Newest → Oldest visits'
                                : 'Chronological care progression'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.86),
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

  Widget _buildFilterChips(
    ColorScheme scheme, {
    required bool isDark,
    required bool pureDark,
    required Color cardColor,
    required Color borderColor,
  }) {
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
              showCheckmark: false,
              visualDensity: VisualDensity.compact,
              label: Text('$label ($count)'),
              selectedColor: _primaryBlue.withValues(
                alpha: pureDark ? 0.22 : (isDark ? 0.2 : 0.14),
              ),
              backgroundColor: cardColor,
              labelStyle: TextStyle(
                color: selected ? _primaryBlue : scheme.onSurface,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                fontSize: 12.5,
              ),
              side: BorderSide(
                color: selected ? _primaryBlue : borderColor,
              ),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              onSelected: (_) {
                HapticUtils.selection();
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

  Widget _buildErrorState(
    ColorScheme scheme, {
    required Color cardColor,
    required Color borderColor,
  }) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: borderColor),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: scheme.error.withValues(alpha: 0.12),
              shape: BoxShape.circle,
            ),
            child: Icon(Icons.cloud_off_rounded, size: 32, color: scheme.error),
          ),
          const SizedBox(height: 12),
          Text(
            _error!,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 13.5),
          ),
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: _loadTimeline,
            icon: const Icon(Icons.refresh_rounded, size: 18),
            label: const Text('Try Again'),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState(
    BuildContext context,
    ColorScheme scheme, {
    required Color cardColor,
    required Color borderColor,
    required bool pureDark,
  }) {
    return Container(
      margin: const EdgeInsets.only(top: 12),
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: borderColor),
      ),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: _primaryBlue.withValues(alpha: pureDark ? 0.2 : 0.12),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.timeline_rounded,
              size: 32,
              color: _primaryBlue,
            ),
          ),
          const SizedBox(height: 14),
          Text(
            _filter == _TimelineFilter.all
                ? 'No dental visits recorded yet'
                : 'No visits in this category',
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w800,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 6),
          Text(
            'Your consultations, treatment progress notes, and follow-up visits will appear along this timeline.',
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: scheme.onSurfaceVariant,
              height: 1.4,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 18),
          FilledButton.icon(
            onPressed: _openBookFollowUp,
            icon: const Icon(Icons.calendar_month_rounded, size: 18),
            label: const Text('Book Appointment'),
          ),
        ],
      ),
    );
  }

  void _showVisitDetailSheet(
    BuildContext context,
    int visitNumber,
    Map<String, dynamic> rawVisit,
    WebAppointmentInfo info,
    WebAppointmentStatus statusInfo,
    List<Map<String, dynamic>> prescriptions,
  ) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final pureDark = _isPureDark(context);
    final isDark = theme.brightness == Brightness.dark;
    final sheetBg = pureDark ? AppTheme.pureDarkSurfaceColor : scheme.surface;
    final tileColor = pureDark
        ? AppTheme.pureDarkContainerHigh
        : scheme.surfaceContainerHighest.withValues(alpha: isDark ? 0.35 : 0.45);
    final borderColor = pureDark
        ? AppTheme.pureDarkBorderColor
        : scheme.outlineVariant;

    final fields = <(IconData, String, String)>[
      (
        Icons.calendar_today_outlined,
        'Visit Date & Time',
        info.timeDisplay.isNotEmpty
            ? '${info.dateDisplay} at ${info.timeDisplay}'
            : info.dateDisplay,
      ),
      (Icons.person_outline_rounded, 'Consulting Doctor', info.doctorName),
      if (info.treatmentMethod != '-')
        (Icons.healing_outlined, 'Procedure / Method', info.treatmentMethod),
      (Icons.biotech_outlined, 'Area / Tooth', info.typeOrTooth),
      if (info.branchName.isNotEmpty)
        (Icons.local_hospital_outlined, 'Clinic Branch', info.branchName),
      if (info.totalDisplay != '-')
        (Icons.payments_outlined, 'Treatment Value', info.totalDisplay),
    ];

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: sheetBg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetCtx) {
        final maxHeight = MediaQuery.of(sheetCtx).size.height * 0.88;
        return SafeArea(
          top: false,
          child: ConstrainedBox(
            constraints: BoxConstraints(maxHeight: maxHeight),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 2, 20, 14),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(11),
                        decoration: BoxDecoration(
                          color: scheme.primary.withValues(
                            alpha: pureDark ? 0.2 : 0.12,
                          ),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Icon(
                          Icons.medical_services_rounded,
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
                              'Visit #$visitNumber • ${info.diagnosisName}',
                              style: theme.textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '${info.aptId} • ${info.dateDisplay}',
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: scheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      HospitalStatusBadge(label: statusInfo.label),
                    ],
                  ),
                ),
                Divider(height: 1, color: borderColor.withValues(alpha: 0.7)),
                Flexible(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(20, 14, 20, 18),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (fields.isNotEmpty)
                          LayoutBuilder(
                            builder: (_, constraints) {
                              const spacing = 8.0;
                              final twoCol = constraints.maxWidth >= 320;
                              final tileW = twoCol
                                  ? (constraints.maxWidth - spacing) / 2
                                  : constraints.maxWidth;
                              return Wrap(
                                spacing: spacing,
                                runSpacing: spacing,
                                children: fields.map((f) {
                                  final isLong = f.$3.length > 26;
                                  return Container(
                                    width: isLong ? constraints.maxWidth : tileW,
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                      vertical: 10,
                                    ),
                                    decoration: BoxDecoration(
                                      color: tileColor,
                                      borderRadius: BorderRadius.circular(13),
                                      border: Border.all(
                                        color: borderColor.withValues(
                                          alpha: 0.65,
                                        ),
                                      ),
                                    ),
                                    child: Row(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Padding(
                                          padding: const EdgeInsets.only(
                                            top: 2,
                                          ),
                                          child: Icon(
                                            f.$1,
                                            size: 16,
                                            color: scheme.primary,
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                f.$2,
                                                style: theme
                                                    .textTheme
                                                    .labelSmall
                                                    ?.copyWith(
                                                      color: scheme
                                                          .onSurfaceVariant,
                                                    ),
                                              ),
                                              const SizedBox(height: 2),
                                              Text(
                                                f.$3,
                                                style: theme
                                                    .textTheme
                                                    .bodyMedium
                                                    ?.copyWith(
                                                      fontWeight:
                                                          FontWeight.w700,
                                                      fontSize: 13.5,
                                                    ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ],
                                    ),
                                  );
                                }).toList(),
                              );
                            },
                          ),
                        if (info.summaries.isNotEmpty) ...[
                          const SizedBox(height: 14),
                          Text(
                            'Clinical Visit Notes (${info.summaries.length})',
                            style: theme.textTheme.labelMedium?.copyWith(
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 8),
                          ...info.summaries.map((s) {
                            final stage =
                                (s['stage'] ?? s['treatment_stage'] ?? '')
                                    .toString()
                                    .trim();
                            final rawNote = (s['summary'] ?? s['notes'] ?? '')
                                .toString()
                                .trim();
                            return Container(
                              margin: const EdgeInsets.only(bottom: 8),
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: tileColor,
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(
                                  color: borderColor.withValues(alpha: 0.7),
                                ),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  if (stage.isNotEmpty) ...[
                                    Text(
                                      stage,
                                      style: TextStyle(
                                        color: scheme.primary,
                                        fontSize: 12,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                  ],
                                  if (rawNote.isNotEmpty)
                                    HospitalFormattedSummary(
                                      rawSummary: rawNote,
                                    ),
                                ],
                              ),
                            );
                          }),
                        ],
                        if (prescriptions.isNotEmpty) ...[
                          const SizedBox(height: 12),
                          Text(
                            'Prescribed Medications (${prescriptions.length})',
                            style: theme.textTheme.labelMedium?.copyWith(
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 8),
                          ...prescriptions.map((p) {
                            final med =
                                (p['medicine_name'] ??
                                        p['subcategory_name'] ??
                                        p['prescription_name'] ??
                                        p['medicine'] ??
                                        'Medication')
                                    .toString()
                                    .trim();
                            final dosage = (p['dosage'] ?? p['timing'] ?? '')
                                .toString()
                                .trim();
                            final qty = (p['quantity'] ?? '').toString().trim();
                            final medColor = isDark
                                ? const Color(0xFF34D399)
                                : const Color(0xFF047857);
                            return Container(
                              margin: const EdgeInsets.only(bottom: 8),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 10,
                              ),
                              decoration: BoxDecoration(
                                color: tileColor,
                                borderRadius: BorderRadius.circular(13),
                                border: Border.all(
                                  color: borderColor.withValues(alpha: 0.65),
                                ),
                              ),
                              child: Row(
                                children: [
                                  Container(
                                    padding: const EdgeInsets.all(8),
                                    decoration: BoxDecoration(
                                      color: medColor.withValues(alpha: 0.14),
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                    child: Icon(
                                      Icons.medication_rounded,
                                      size: 16,
                                      color: medColor,
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          med,
                                          style: theme.textTheme.bodyMedium
                                              ?.copyWith(
                                                fontWeight: FontWeight.w700,
                                              ),
                                        ),
                                        if (dosage.isNotEmpty)
                                          Text(
                                            dosage,
                                            style: theme.textTheme.bodySmall
                                                ?.copyWith(
                                                  color:
                                                      scheme.onSurfaceVariant,
                                                ),
                                          ),
                                      ],
                                    ),
                                  ),
                                  if (qty.isNotEmpty && qty != 'null')
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 3,
                                      ),
                                      decoration: BoxDecoration(
                                        color: medColor.withValues(alpha: 0.12),
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      child: Text(
                                        'x$qty',
                                        style: TextStyle(
                                          color: medColor,
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            );
                          }),
                        ],
                      ],
                    ),
                  ),
                ),
                Divider(height: 1, color: borderColor.withValues(alpha: 0.7)),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      OutlinedButton.icon(
                        onPressed: () {
                          Navigator.of(sheetCtx).pop();
                          _openBookFollowUp(rawVisit);
                        },
                        icon: const Icon(Icons.event_repeat_rounded, size: 17),
                        label: const Text('Book Follow-up'),
                      ),
                      if (prescriptions.isNotEmpty)
                        FilledButton.tonalIcon(
                          onPressed: () {
                            Navigator.of(sheetCtx).pop();
                            Get.toNamed(AppConstants.patientPrescriptionsRoute);
                          },
                          icon: const Icon(Icons.medication_rounded, size: 17),
                          label: const Text('Prescriptions'),
                        ),
                      TextButton.icon(
                        onPressed: () {
                          Navigator.of(sheetCtx).pop();
                          Get.toNamed(AppConstants.patientPaymentsRoute);
                        },
                        icon: const Icon(Icons.payments_outlined, size: 17),
                        label: const Text('Payments'),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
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
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final pureDark =
        (Get.isRegistered<ThemeController>() &&
            Get.find<ThemeController>().isPureDark) ||
        theme.scaffoldBackgroundColor == AppTheme.pureDarkBackgroundColor;
    final cardColor = pureDark ? AppTheme.pureDarkSurfaceColor : scheme.surface;
    final borderColor = pureDark
        ? AppTheme.pureDarkBorderColor
        : scheme.outlineVariant;
    final innerSurface = pureDark
        ? AppTheme.pureDarkContainerHigh
        : scheme.surfaceContainerHighest.withValues(alpha: isDark ? 0.35 : 0.45);
    final medColor = isDark
        ? const Color(0xFF34D399)
        : const Color(0xFF047857);

    final dateText = _prettyDate(info.dateDisplay);
    final dateTimeLabel = info.timeDisplay.isNotEmpty
        ? '$dateText • ${info.timeDisplay}'
        : dateText;

    return Material(
      color: cardColor,
      borderRadius: BorderRadius.circular(18),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onToggle,
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: isExpanded
                  ? scheme.primary.withValues(alpha: pureDark ? 0.45 : 0.35)
                  : borderColor,
              width: isExpanded ? 1.3 : 1.0,
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Subtle top header band
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 13,
                  vertical: 9,
                ),
                decoration: BoxDecoration(
                  color: scheme.primary.withValues(
                    alpha: pureDark ? 0.14 : (isDark ? 0.12 : 0.06),
                  ),
                  border: Border(
                    bottom: BorderSide(
                      color: borderColor.withValues(alpha: 0.6),
                    ),
                  ),
                ),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: scheme.primary.withValues(
                          alpha: pureDark ? 0.24 : 0.14,
                        ),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        'Visit #$visitNumber',
                        style: TextStyle(
                          color: scheme.primary,
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    if (info.aptId.isNotEmpty && info.aptId != '-') ...[
                      const SizedBox(width: 6),
                      Flexible(
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: cardColor.withValues(alpha: 0.85),
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(
                              color: borderColor.withValues(alpha: 0.6),
                            ),
                          ),
                          child: Text(
                            info.aptId,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: scheme.onSurfaceVariant,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),
                    ],
                    const Spacer(),
                    const SizedBox(width: 6),
                    HospitalStatusBadge(label: statusLabel),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(13, 12, 13, 13),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          Icons.calendar_today_rounded,
                          size: 13,
                          color: scheme.primary,
                        ),
                        const SizedBox(width: 5),
                        Expanded(
                          child: Text(
                            dateTimeLabel,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodySmall?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        if (statusSubtext != null) ...[
                          const SizedBox(width: 8),
                          Flexible(
                            child: Text(
                              statusSubtext!,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              textAlign: TextAlign.end,
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: scheme.primary,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            info.diagnosisName,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w800,
                              fontSize: 15,
                              height: 1.25,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          width: 28,
                          height: 28,
                          decoration: BoxDecoration(
                            color: innerSurface,
                            borderRadius: BorderRadius.circular(9),
                          ),
                          child: AnimatedRotation(
                            turns: isExpanded ? 0.5 : 0.0,
                            duration: const Duration(milliseconds: 220),
                            child: Icon(
                              Icons.keyboard_arrow_down_rounded,
                              size: 19,
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: innerSurface,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: borderColor.withValues(alpha: 0.5),
                        ),
                      ),
                      child: Wrap(
                        spacing: 12,
                        runSpacing: 6,
                        children: [
                          _chip(
                            context,
                            Icons.person_outline_rounded,
                            info.doctorName,
                            scheme.primary,
                          ),
                          _chip(
                            context,
                            Icons.medical_services_outlined,
                            info.typeOrTooth,
                            scheme.primary,
                          ),
                          if (info.branchName.isNotEmpty)
                            _chip(
                              context,
                              Icons.local_hospital_outlined,
                              info.branchName,
                              scheme.primary,
                            ),
                          if (!isExpanded && info.totalDisplay != '-')
                            _chip(
                              context,
                              Icons.payments_outlined,
                              info.totalDisplay,
                              scheme.primary,
                            ),
                        ],
                      ),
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
                                  if (info.treatmentMethod != '-') ...[
                                    Row(
                                      children: [
                                        Text(
                                          'Procedure / Treatment:',
                                          overflow: TextOverflow.ellipsis,
                                           style: theme.textTheme.titleSmall?.copyWith(
                                                                      fontWeight: FontWeight.w700,
                                                                      fontSize: 12,
                                              ),
                                        ),
                                        const SizedBox(width: 3),
                                    Expanded(
                                      child: Text(
                                        info.treatmentMethod,
                                        overflow: TextOverflow.ellipsis,
                                        style: theme.textTheme.bodySmall,
                                      ),
                                    ),
                                      ],
                                    ),
                                    
                                    const SizedBox(height: 10),
                                  ],
                                  if (info.summaries.isNotEmpty) ...[
                                    Text(
                                      'Doctor Visit Notes (${info.summaries.length}):',
                                      style: theme.textTheme.labelSmall
                                          ?.copyWith(
                                            color: scheme.onSurfaceVariant,
                                            fontWeight: FontWeight.w800,
                                          ),
                                    ),
                                    const SizedBox(height: 6),
                                    ...info.summaries.map((s) {
                                      final stage =
                                          (s['stage'] ??
                                                  s['treatment_stage'] ??
                                                  '')
                                              .toString()
                                              .trim();
                                      final note =
                                          (s['summary'] ?? s['notes'] ?? '')
                                              .toString()
                                              .trim();
                                      return Container(
                                        width: double.infinity,
                                        margin: const EdgeInsets.only(
                                          bottom: 6,
                                        ),
                                        padding: const EdgeInsets.all(10),
                                        decoration: BoxDecoration(
                                          color: innerSurface,
                                          borderRadius: BorderRadius.circular(
                                            11,
                                          ),
                                          border: Border.all(
                                            color: borderColor.withValues(
                                              alpha: 0.6,
                                            ),
                                          ),
                                        ),
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            if (stage.isNotEmpty) ...[
                                              Text(
                                                stage,
                                                style: TextStyle(
                                                  color: scheme.primary,
                                                  fontSize: 11.5,
                                                  fontWeight: FontWeight.w800,
                                                ),
                                              ),
                                              const SizedBox(height: 2),
                                            ],
                                            if (note.isNotEmpty)
                                              HospitalFormattedSummary(
                                                rawSummary: note,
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
                                      style: theme.textTheme.labelSmall
                                          ?.copyWith(
                                            color: scheme.onSurfaceVariant,
                                            fontWeight: FontWeight.w800,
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
                                            color: const Color(
                                              0xFF10B981,
                                            ).withValues(alpha: 0.14),
                                            borderRadius: BorderRadius.circular(
                                              8,
                                            ),
                                            border: Border.all(
                                              color: const Color(
                                                0xFF10B981,
                                              ).withValues(alpha: 0.28),
                                            ),
                                          ),
                                          child: Text(
                                            med,
                                            style: TextStyle(
                                              color: medColor,
                                              fontSize: 11.5,
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                        );
                                      }).toList(),
                                    ),
                                    const SizedBox(height: 10),
                                  ],
                                  Divider(
                                    height: 1,
                                    color: borderColor.withValues(alpha: 0.6),
                                  ),
                                  const SizedBox(height: 10),
                                  SizedBox(
                                    width: double.infinity,
                                    child: Wrap(
                                      alignment: WrapAlignment.spaceBetween,
                                      crossAxisAlignment:
                                          WrapCrossAlignment.center,
                                      spacing: 8,
                                      runSpacing: 8,
                                      children: [
                                        if (info.totalDisplay != '-')
                                          Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 10,
                                              vertical: 5,
                                            ),
                                            decoration: BoxDecoration(
                                              color: scheme.primary.withValues(
                                                alpha: pureDark ? 0.2 : 0.1,
                                              ),
                                              borderRadius:
                                                  BorderRadius.circular(9),
                                            ),
                                            child: Text(
                                              info.totalDisplay,
                                              style: TextStyle(
                                                color: scheme.primary,
                                                fontSize: 12,
                                                fontWeight: FontWeight.w800,
                                              ),
                                            ),
                                          ),
                                        Wrap(
                                          spacing: 6,
                                          runSpacing: 6,
                                          children: [
                                            OutlinedButton.icon(
                                              style: OutlinedButton.styleFrom(
                                                visualDensity:
                                                    VisualDensity.compact,
                                                side: BorderSide(
                                                  color: borderColor,
                                                ),
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                      horizontal: 10,
                                                      vertical: 6,
                                                    ),
                                                shape: RoundedRectangleBorder(
                                                  borderRadius:
                                                      BorderRadius.circular(10),
                                                ),
                                              ),
                                              onPressed: onOpenDetails,
                                              icon: const Icon(
                                                Icons.open_in_new_rounded,
                                                size: 15,
                                              ),
                                              label: const Text('Details'),
                                            ),
                                            FilledButton.tonalIcon(
                                              style: FilledButton.styleFrom(
                                                visualDensity:
                                                    VisualDensity.compact,
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                      horizontal: 10,
                                                      vertical: 6,
                                                    ),
                                                shape: RoundedRectangleBorder(
                                                  borderRadius:
                                                      BorderRadius.circular(10),
                                                ),
                                              ),
                                              onPressed: onBookFollowUp,
                                              icon: const Icon(
                                                Icons.event_repeat_rounded,
                                                size: 15,
                                              ),
                                              label: const Text('Follow-up'),
                                            ),
                                          ],
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            )
                          : const SizedBox.shrink(),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _chip(
    BuildContext context,
    IconData icon,
    String text,
    Color iconColor,
  ) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 13.5, color: iconColor),
        const SizedBox(width: 4),
        Flexible(
          child: Text(
            text,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              fontWeight: FontWeight.w500,
            ),
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }
}
