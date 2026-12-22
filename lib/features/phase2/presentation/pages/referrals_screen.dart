import 'dart:async' show unawaited;

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';

import '../../../../core/constants/api_endpoints.dart';
import '../../../../core/controllers/theme_controller.dart';
import '../../../../core/services/dio_service.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/haptic_utils.dart';
import '../../../auth/presentation/controllers/auth_controller.dart';
import '../../../shared/widgets/hospital_ui.dart';
import '../../../shared/widgets/role_based_drawer.dart';

class ReferralsScreen extends StatefulWidget {
  const ReferralsScreen({super.key});

  @override
  State<ReferralsScreen> createState() => _ReferralsScreenState();
}

class _ReferralsScreenState extends State<ReferralsScreen> {
  static const List<String> _stages = [
    'referred',
    'accepted',
    'consulted',
    'returned',
  ];

  final ApiServices _api = Get.find<ApiServices>();
  final AuthController _auth = Get.find<AuthController>();

  bool _loading = true;
  String _direction = 'all';
  String _statusFilter = 'all';
  String _searchQuery = '';
  List<Map<String, dynamic>> _referrals = [];
  int? _currentHospitalId;
  List<Map<String, dynamic>> _branches = [];
  List<Map<String, dynamic>> _doctors = [];
  List<Map<String, dynamic>> _patients = [];

  dynamic _prefillPatientId;
  Worker? _hospitalWorker;

  @override
  void initState() {
    super.initState();
    final args = Get.arguments;
    if (args is Map && args['patientId'] != null) {
      _prefillPatientId = args['patientId'];
    }
    _hospitalWorker = ever(_auth.hospitalSwitchVersion, (_) {
      if (mounted) unawaited(_loadAll());
    });
    _loadAll().then((_) {
      if (_prefillPatientId != null && mounted) {
        WidgetsBinding.instance.addPostFrameCallback((_) => _openCreateSheet());
      }
    });
  }

  @override
  void dispose() {
    _hospitalWorker?.dispose();
    super.dispose();
  }

  bool _isPureDark(BuildContext context) {
    final theme = Theme.of(context);
    return (Get.isRegistered<ThemeController>() &&
            Get.find<ThemeController>().isPureDark) ||
        theme.scaffoldBackgroundColor == AppTheme.pureDarkBackgroundColor;
  }

  Future<void> _loadAll() async {
    setState(() => _loading = true);
    try {
      final results = await Future.wait([
        _api.get(
          ApiEndpoints.referrals,
          queryParameters: {'direction': _direction, 'status': _statusFilter},
        ),
        _api.get(ApiEndpoints.referralsMeta),
        _api.get(ApiEndpoints.getPatientList),
      ]);

      final refBody = results[0].data;
      if (refBody is Map && refBody['data'] is List) {
        _referrals = (refBody['data'] as List)
            .whereType<Map>()
            .map(Map<String, dynamic>.from)
            .toList();
      }
      final metaBody = results[1].data;
      if (metaBody is Map && metaBody['data'] is Map) {
        final d = metaBody['data'] as Map;
        _currentHospitalId = int.tryParse('${d['current_hospital_id'] ?? ''}');
        _branches = ((d['branches'] as List?) ?? const [])
            .whereType<Map>()
            .map(Map<String, dynamic>.from)
            .toList();
        _doctors = ((d['doctors'] as List?) ?? const [])
            .whereType<Map>()
            .map(Map<String, dynamic>.from)
            .toList();
      }
      final patBody = results[2].data;
      if (patBody is Map && patBody['data'] is List) {
        _patients = (patBody['data'] as List)
            .whereType<Map>()
            .map(Map<String, dynamic>.from)
            .toList();
      }
    } catch (_) {
      if (mounted) {
        Get.snackbar(
          'Referrals',
          'Unable to load inter-branch referrals.',
          snackPosition: SnackPosition.BOTTOM,
        );
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _openCreateSheet() async {
    final targetBranches = _branches
        .where((b) => int.tryParse('${b['id']}') != _currentHospitalId)
        .toList();
    final pureDark = _isPureDark(context);

    final created = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: pureDark
          ? AppTheme.pureDarkSurfaceColor
          : Theme.of(context).colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => _CreateReferralSheet(
        api: _api,
        patients: _patients,
        targetBranches: targetBranches,
        doctors: _doctors,
        prefillPatientId: _prefillPatientId,
      ),
    );
    _prefillPatientId = null;
    if (created == true && mounted) {
      unawaited(_loadAll());
    }
  }

  Future<void> _advanceStatus(
    Map<String, dynamic> referral,
    String next,
  ) async {
    final feedback = await showDialog<String>(
      context: context,
      builder: (_) => _StatusNotesDialog(nextStatus: next),
    );
    if (feedback == null) return;
    try {
      final id = referral['id'];
      final res = await _api.put(
        '${ApiEndpoints.referrals}/$id/status',
        data: {
          'status': next,
          if (feedback.trim().isNotEmpty)
            (next == 'returned' ? 'outcome_summary' : 'consultation_feedback'):
                feedback.trim(),
        },
      );
      if (res.data is Map && res.data['status'] == true) {
        HapticUtils.medium();
        unawaited(_loadAll());
      } else {
        Get.snackbar(
          'Error',
          '${(res.data is Map ? res.data['message'] : null) ?? 'Update failed'}',
        );
      }
    } catch (_) {
      Get.snackbar('Error', 'Unable to update referral status.');
    }
  }

  String? _nextStage(String current) {
    final idx = _stages.indexOf(current);
    if (idx >= 0 && idx < _stages.length - 1) return _stages[idx + 1];
    return null;
  }

  List<Map<String, dynamic>> get _visibleReferrals {
    final q = _searchQuery.trim().toLowerCase();
    if (q.isEmpty) return _referrals;
    return _referrals.where((r) {
      final patient = (r['patient_name'] ?? '').toString().toLowerCase();
      final source = (r['source_hospital_name'] ?? '').toString().toLowerCase();
      final target = (r['target_hospital_name'] ?? '').toString().toLowerCase();
      final reason = (r['reason'] ?? '').toString().toLowerCase();
      final specialty = (r['specialty'] ?? '').toString().toLowerCase();
      return patient.contains(q) ||
          source.contains(q) ||
          target.contains(q) ||
          reason.contains(q) ||
          specialty.contains(q);
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final pureDark = _isPureDark(context);
    final cardColor = pureDark ? AppTheme.pureDarkSurfaceColor : scheme.surface;
    final containerHigh = pureDark
        ? AppTheme.pureDarkContainerHigh
        : scheme.surfaceContainerHighest.withValues(alpha: 0.55);
    final borderColor = pureDark
        ? AppTheme.pureDarkBorderColor
        : scheme.outlineVariant;
    final canCreate = _auth.isAdmin || _auth.isDoctor || _auth.isStaff;

    final visible = _visibleReferrals;
    final activeCount = _referrals.where((r) {
      final s = (r['status'] ?? 'referred').toString().toLowerCase();
      return s != 'returned';
    }).length;
    final urgentCount = _referrals.where((r) {
      final u = (r['urgency'] ?? '').toString().toLowerCase();
      return u == 'emergency' || u == 'urgent';
    }).length;
    final returnedCount = _referrals.length - activeCount;

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      drawer: RoleBasedDrawer.forScreen(context),
      appBar: AppBar(
        backgroundColor: cardColor,
        surfaceTintColor: Colors.transparent,
        leadingWidth: AppLogoDrawerButton.barLeadingWidth,
        titleSpacing: AppLogoDrawerButton.barTitleSpacing,
        leading: AppLogoDrawerButton.auto(context),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Inter-Branch Referrals',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
            Text(
              'Cross-branch specialist handoffs',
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
        // Preserved Refresh action for reuse (with theme_aware_app_bar import):
        // actions: [
        //   AppBarActionButton(
        //     icon: Icons.refresh_rounded,
        //     tooltip: 'Refresh',
        //     onPressed: () {
        //       HapticUtils.light();
        //       _loadAll();
        //     },
        //   ),
        //   const SizedBox(width: 12),
        // ],
      ),
      floatingActionButton: canCreate
          ? FloatingActionButton.extended(
              onPressed: () {
                HapticUtils.medium();
                _openCreateSheet();
              },
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              icon: const Icon(Icons.add_rounded),
              label: const Text(
                'Refer Patient',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
            )
          : null,
      body: RefreshIndicator(
        color: scheme.primary,
        onRefresh: _loadAll,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(
            parent: BouncingScrollPhysics(),
          ),
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 96),
          children: [
            _buildSummaryStrip(
              context,
              total: _referrals.length,
              active: activeCount,
              urgent: urgentCount,
              returned: returnedCount,
              cardColor: cardColor,
              borderColor: borderColor,
            ),
            const SizedBox(height: 12),
            HospitalSearchField(
              hintText: 'Search patient, branch, specialty, or reason...',
              onChanged: (v) => setState(() => _searchQuery = v),
            ),
            const SizedBox(height: 10),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (final dir in const ['all', 'outgoing', 'incoming'])
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        label: Text(
                          dir == 'all'
                              ? 'All Directions'
                              : (dir == 'outgoing' ? 'Outgoing' : 'Incoming'),
                        ),
                        selected: _direction == dir,
                        showCheckmark: false,
                        backgroundColor: containerHigh,
                        selectedColor: scheme.primary.withValues(alpha: 0.14),
                        side: BorderSide(
                          color: _direction == dir
                              ? scheme.primary
                              : borderColor,
                        ),
                        labelStyle: TextStyle(
                          fontSize: 12,
                          fontWeight: _direction == dir
                              ? FontWeight.w700
                              : FontWeight.w600,
                          color: _direction == dir
                              ? scheme.primary
                              : scheme.onSurface,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        onSelected: (_) {
                          HapticUtils.selection();
                          setState(() => _direction = dir);
                          _loadAll();
                        },
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (final st in const ['all', ..._stages])
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: FilterChip(
                        label: Text(st.toUpperCase()),
                        selected: _statusFilter == st,
                        showCheckmark: false,
                        backgroundColor: containerHigh,
                        selectedColor: scheme.primary.withValues(alpha: 0.14),
                        side: BorderSide(
                          color: _statusFilter == st
                              ? scheme.primary
                              : borderColor,
                        ),
                        labelStyle: TextStyle(
                          fontSize: 11.5,
                          fontWeight: _statusFilter == st
                              ? FontWeight.w700
                              : FontWeight.w600,
                          color: _statusFilter == st
                              ? scheme.primary
                              : scheme.onSurface,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        onSelected: (_) {
                          HapticUtils.selection();
                          setState(() => _statusFilter = st);
                          _loadAll();
                        },
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            if (_loading)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 48),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (visible.isEmpty)
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 30,
                ),
                decoration: BoxDecoration(
                  color: cardColor,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: borderColor),
                ),
                child: HospitalEmptyState(
                  icon: Icons.swap_horiz_rounded,
                  title: _referrals.isEmpty
                      ? 'No inter-branch referrals found'
                      : 'No matching referrals found',
                  subtitle: _referrals.isEmpty
                      ? 'Tap Refer Patient to route a patient to a branch specialist.'
                      : 'Try adjusting your search query or stage filter.',
                ),
              )
            else ...[
              HospitalSectionHeader(
                title: 'Referral Pipeline (${visible.length})',
                subtitle: 'Tap a card for specialist notes & handoff timeline',
              ),
              const SizedBox(height: 10),
              for (var idx = 0; idx < visible.length; idx++) ...[
                _buildReferralCard(
                  context,
                  r: visible[idx],
                  cardColor: cardColor,
                  borderColor: borderColor,
                  isDark: isDark,
                ),
                if (idx < visible.length - 1) const SizedBox(height: 10),
              ],
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildSummaryStrip(
    BuildContext context, {
    required int total,
    required int active,
    required int urgent,
    required int returned,
    required Color cardColor,
    required Color borderColor,
  }) {
    final scheme = Theme.of(context).colorScheme;
    final items = [
      ('Total', total, scheme.primary),
      ('In Flow', active, AppTheme.tealAccent),
      ('Urgent', urgent, AppTheme.errorColor),
      ('Returned', returned, AppTheme.successColor),
    ];

    return Row(
      children: [
        for (var i = 0; i < items.length; i++) ...[
          if (i > 0) const SizedBox(width: 8),
          Expanded(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
              decoration: BoxDecoration(
                color: cardColor,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: borderColor),
              ),
              child: Column(
                children: [
                  Text(
                    '${items[i].$2}',
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                      color: items[i].$3,
                    ),
                  ),
                  const SizedBox(height: 1),
                  Text(
                    items[i].$1,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                      fontWeight: FontWeight.w600,
                      fontSize: 10.5,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildReferralCard(
    BuildContext context, {
    required Map<String, dynamic> r,
    required Color cardColor,
    required Color borderColor,
    required bool isDark,
  }) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final status = (r['status'] ?? 'referred').toString();
    final stageIdx = _stages.indexOf(status);
    final next = _nextStage(status);
    final urgency = (r['urgency'] ?? 'routine').toString();
    final urgencyLower = urgency.toLowerCase();
    final isUrgent = urgencyLower == 'emergency' || urgencyLower == 'urgent';
    final patientName = (r['patient_name'] ?? 'Patient').toString();
    final sourceBranch = (r['source_hospital_name'] ?? 'Origin').toString();
    final targetBranch = (r['target_hospital_name'] ?? 'Target').toString();
    final specialty = (r['specialty'] ?? '').toString().trim();
    final reason = (r['reason'] ?? '').toString().trim();
    final notes =
        (r['outcome_summary'] ??
                r['consultation_feedback'] ??
                r['clinical_notes'] ??
                '')
            .toString()
            .trim();

    return Material(
      color: cardColor,
      borderRadius: BorderRadius.circular(18),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => HospitalDetailSheet.show(
          context,
          title: patientName,
          subtitle: '$sourceBranch → $targetBranch',
          badge: status.toUpperCase(),
          icon: Icons.swap_horiz_rounded,
          fields: [
            HospitalDetailField(
              label: 'Urgency',
              value: urgency.toUpperCase(),
              icon: Icons.priority_high_rounded,
            ),
            if (specialty.isNotEmpty)
              HospitalDetailField(
                label: 'Specialty',
                value: specialty,
                icon: Icons.medical_services_outlined,
              ),
            if ((r['specialist_doctor_name'] ?? '')
                .toString()
                .trim()
                .isNotEmpty)
              HospitalDetailField(
                label: 'Specialist Doctor',
                value: 'Dr. ${r['specialist_doctor_name']}',
                icon: Icons.person_outline_rounded,
              ),
            if (reason.isNotEmpty)
              HospitalDetailField(
                label: 'Referral Reason',
                value: reason,
                icon: Icons.notes_rounded,
              ),
          ],
          notesTitle: 'Clinical / Handoff Summary',
          notes: notes,
          actions: [
            if (next != null)
              FilledButton.icon(
                onPressed: () {
                  Navigator.of(context).pop();
                  _advanceStatus(r, next);
                },
                icon: const Icon(Icons.arrow_forward_rounded, size: 17),
                label: Text('Mark ${next.toUpperCase()}'),
              ),
          ],
        ),
        child: Container(
          padding: const EdgeInsets.all(14),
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
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: (isUrgent ? AppTheme.errorColor : scheme.primary)
                          .withValues(alpha: isDark ? 0.18 : 0.1),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(
                      Icons.swap_horiz_rounded,
                      size: 20,
                      color: isUrgent ? AppTheme.errorColor : scheme.primary,
                    ),
                  ),
                  const SizedBox(width: 11),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          patientName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '$sourceBranch → $targetBranch',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: scheme.primary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  HospitalStatusBadge(
                    label: urgency.toUpperCase(),
                    color: isUrgent ? AppTheme.errorColor : scheme.primary,
                  ),
                  const SizedBox(width: 4),
                  Icon(
                    Icons.chevron_right_rounded,
                    size: 19,
                    color: scheme.onSurfaceVariant,
                  ),
                ],
              ),
              if (specialty.isNotEmpty || reason.isNotEmpty) ...[
                const SizedBox(height: 8),
                Text(
                  [
                    if (specialty.isNotEmpty) specialty,
                    if (reason.isNotEmpty) reason,
                  ].join(' • '),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
              const SizedBox(height: 12),
              Row(
                children: _stages.asMap().entries.map((e) {
                  final done = stageIdx >= e.key;
                  return Expanded(
                    child: Column(
                      children: [
                        AnimatedContainer(
                          duration: const Duration(milliseconds: 250),
                          height: 4,
                          margin: const EdgeInsets.symmetric(horizontal: 2),
                          decoration: BoxDecoration(
                            color: done
                                ? AppTheme.successColor
                                : borderColor.withValues(alpha: 0.7),
                            borderRadius: BorderRadius.circular(4),
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          e.value,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 9.5,
                            fontWeight: done
                                ? FontWeight.w700
                                : FontWeight.w500,
                            color: done
                                ? scheme.onSurface
                                : scheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  );
                }).toList(),
              ),
              if (next != null) ...[
                const SizedBox(height: 10),
                Align(
                  alignment: Alignment.centerRight,
                  child: FilledButton.tonalIcon(
                    style: FilledButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    onPressed: () => _advanceStatus(r, next),
                    icon: const Icon(Icons.arrow_forward_rounded, size: 16),
                    label: Text('Mark ${next.toUpperCase()}'),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _CreateReferralSheet extends StatefulWidget {
  const _CreateReferralSheet({
    required this.api,
    required this.patients,
    required this.targetBranches,
    required this.doctors,
    this.prefillPatientId,
  });

  final ApiServices api;
  final List<Map<String, dynamic>> patients;
  final List<Map<String, dynamic>> targetBranches;
  final List<Map<String, dynamic>> doctors;
  final dynamic prefillPatientId;

  @override
  State<_CreateReferralSheet> createState() => _CreateReferralSheetState();
}

class _CreateReferralSheetState extends State<_CreateReferralSheet> {
  final _specialtyCtrl = TextEditingController();
  final _reasonCtrl = TextEditingController();
  final _notesCtrl = TextEditingController();

  String? _selectedPatientId;
  int? _targetBranchId;
  int? _specialistDoctorId;
  String _urgency = 'routine';
  DateTime? _preferredDate;
  TimeOfDay? _preferredTime;
  bool _submitting = false;

  @override
  void initState() {
    super.initState();
    final pre = widget.prefillPatientId?.toString();
    if (pre != null && widget.patients.isNotEmpty) {
      final matched = widget.patients.firstWhereOrNull(
        (p) =>
            '${p['id']}' == pre ||
            '${p['global_patient_id'] ?? ''}' == pre ||
            '${p['patient_reg_no'] ?? ''}' == pre,
      );
      _selectedPatientId = matched != null ? '${matched['id']}' : null;
    }
    _selectedPatientId ??= widget.patients.isNotEmpty
        ? '${widget.patients.first['id']}'
        : null;
    _targetBranchId = widget.targetBranches.isNotEmpty
        ? int.tryParse('${widget.targetBranches.first['id']}')
        : null;
  }

  @override
  void dispose() {
    _specialtyCtrl.dispose();
    _reasonCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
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
    final cardBg = pureDark
        ? AppTheme.pureDarkContainerHigh
        : scheme.surfaceContainerHighest.withValues(alpha: 0.35);
    final borderColor = pureDark
        ? AppTheme.pureDarkBorderColor
        : scheme.outlineVariant;

    final validPatient =
        widget.patients.any((p) => '${p['id']}' == _selectedPatientId)
        ? _selectedPatientId
        : null;
    final branchDocs = widget.doctors
        .where(
          (d) =>
              _targetBranchId == null ||
              int.tryParse('${d['hospital_id'] ?? ''}') == _targetBranchId,
        )
        .toList();

    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: 10),
          Center(
            child: Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: borderColor,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 14, 12, 12),
            child: Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: scheme.primary.withValues(
                      alpha: isDark ? 0.18 : 0.12,
                    ),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    Icons.swap_horiz_rounded,
                    color: scheme.primary,
                    size: 21,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Refer Patient to Specialist',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      Text(
                        'Select destination branch, urgency & clinical brief',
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
                  tooltip: 'Close',
                  onPressed: () => Navigator.of(context).pop(),
                  style: IconButton.styleFrom(
                    backgroundColor: cardBg,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  icon: const Icon(Icons.close_rounded, size: 19),
                ),
              ],
            ),
          ),
          Divider(height: 1, thickness: 0.8, color: borderColor),
          Flexible(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  DropdownButtonFormField<String>(
                    initialValue: validPatient,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'Patient *',
                      prefixIcon: Icon(Icons.person_outline_rounded),
                    ),
                    items: widget.patients.map((p) {
                      final name =
                          '${p['first_name'] ?? p['name'] ?? ''} ${p['surname'] ?? ''}'
                              .trim();
                      final reg =
                          (p['global_patient_id'] ?? p['patient_reg_no'] ?? '')
                              .toString();
                      return DropdownMenuItem<String>(
                        value: '${p['id']}',
                        child: Text(
                          reg.isNotEmpty ? '$name ($reg)' : name,
                          overflow: TextOverflow.ellipsis,
                        ),
                      );
                    }).toList(),
                    onChanged: (v) => setState(() => _selectedPatientId = v),
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<int>(
                    initialValue: _targetBranchId,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'Destination Branch *',
                      prefixIcon: Icon(Icons.apartment_rounded),
                    ),
                    items: widget.targetBranches
                        .map(
                          (b) => DropdownMenuItem<int>(
                            value: int.tryParse('${b['id']}'),
                            child: Text((b['name'] ?? 'Branch').toString()),
                          ),
                        )
                        .toList(),
                    onChanged: (v) => setState(() {
                      _targetBranchId = v;
                      _specialistDoctorId = null;
                    }),
                  ),
                  if (branchDocs.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    DropdownButtonFormField<int?>(
                      initialValue: _specialistDoctorId,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        labelText: 'Specialist Doctor (Optional)',
                        prefixIcon: Icon(Icons.medical_services_outlined),
                      ),
                      items: [
                        const DropdownMenuItem<int?>(
                          child: Text('Any Available Specialist'),
                        ),
                        ...branchDocs.map((d) {
                          final locked = d['bookable'] == false;
                          return DropdownMenuItem<int?>(
                            value: int.tryParse('${d['id']}'),
                            enabled: !locked,
                            child: Text(
                              'Dr. ${d['name'] ?? d['first_name'] ?? ''}${locked ? ' — [Locked]' : ''}',
                              overflow: TextOverflow.ellipsis,
                              style: locked
                                  ? TextStyle(color: scheme.error)
                                  : null,
                            ),
                          );
                        }),
                      ],
                      onChanged: (v) => setState(() => _specialistDoctorId = v),
                    ),
                  ],
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _specialtyCtrl,
                          decoration: const InputDecoration(
                            labelText: 'Specialty',
                            hintText: 'Endodontics / Implant',
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: DropdownButtonFormField<String>(
                          initialValue: _urgency,
                          isExpanded: true,
                          decoration: const InputDecoration(
                            labelText: 'Urgency',
                          ),
                          items: const [
                            DropdownMenuItem(
                              value: 'routine',
                              child: Text('Routine'),
                            ),
                            DropdownMenuItem(
                              value: 'urgent',
                              child: Text('Urgent'),
                            ),
                            DropdownMenuItem(
                              value: 'emergency',
                              child: Text('Emergency'),
                            ),
                          ],
                          onChanged: (v) =>
                              setState(() => _urgency = v ?? 'routine'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _reasonCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Referral Reason *',
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _notesCtrl,
                    maxLines: 2,
                    decoration: const InputDecoration(
                      labelText: 'Clinical Notes / Findings',
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () async {
                            final picked = await showDatePicker(
                              context: context,
                              initialDate: DateTime.now().add(
                                const Duration(days: 1),
                              ),
                              firstDate: DateTime.now(),
                              lastDate: DateTime.now().add(
                                const Duration(days: 90),
                              ),
                            );
                            if (picked != null && mounted) {
                              setState(() {
                                _preferredDate = picked;
                                _preferredTime ??= const TimeOfDay(
                                  hour: 10,
                                  minute: 30,
                                );
                              });
                            }
                          },
                          icon: const Icon(Icons.event_outlined, size: 16),
                          label: Text(
                            _preferredDate == null
                                ? 'Preferred Date'
                                : DateFormat('dd MMM').format(_preferredDate!),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: _preferredDate == null
                              ? null
                              : () async {
                                  final t = await showTimePicker(
                                    context: context,
                                    initialTime:
                                        _preferredTime ??
                                        const TimeOfDay(hour: 10, minute: 30),
                                  );
                                  if (t != null && mounted) {
                                    setState(() => _preferredTime = t);
                                  }
                                },
                          icon: const Icon(Icons.access_time_rounded, size: 16),
                          label: Text(
                            _preferredTime == null
                                ? 'Auto-book Time'
                                : _preferredTime!.format(context),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          SafeArea(
            top: false,
            child: Container(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
              decoration: BoxDecoration(
                border: Border(top: BorderSide(color: borderColor)),
              ),
              child: FilledButton.icon(
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(48),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                onPressed: _submitting
                    ? null
                    : () async {
                        final pid =
                            validPatient ?? widget.prefillPatientId?.toString();
                        if (pid == null ||
                            _targetBranchId == null ||
                            _reasonCtrl.text.trim().isEmpty) {
                          Get.snackbar(
                            'Validation',
                            'Patient, destination branch, and reason are required.',
                          );
                          return;
                        }
                        setState(() => _submitting = true);
                        try {
                          final res = await widget.api.post(
                            ApiEndpoints.referrals,
                            data: {
                              'patient_id': pid,
                              'target_hospital_id': _targetBranchId,
                              if (_specialistDoctorId != null)
                                'specialist_doctor_id': _specialistDoctorId,
                              'specialty': _specialtyCtrl.text.trim(),
                              'urgency': _urgency,
                              'reason': _reasonCtrl.text.trim(),
                              'clinical_notes': _notesCtrl.text.trim(),
                              if (_preferredDate != null)
                                'preferred_date': DateFormat('yyyy-MM-dd')
                                    .format(_preferredDate!),
                              if (_preferredDate != null &&
                                  _preferredTime != null)
                                'preferred_time':
                                    '${_preferredTime!.hour.toString().padLeft(2, '0')}:${_preferredTime!.minute.toString().padLeft(2, '0')}',
                            },
                          );
                          if (res.data is Map && res.data['status'] == true) {
                            if (context.mounted) Navigator.pop(context, true);
                            HapticUtils.medium();
                            Get.snackbar(
                              'Referral Created',
                              'Inter-branch specialist referral submitted.',
                            );
                          } else {
                            Get.snackbar(
                              'Error',
                              '${(res.data is Map ? res.data['message'] : null) ?? 'Failed to create referral'}',
                            );
                          }
                        } catch (_) {
                          Get.snackbar('Error', 'Unable to submit referral.');
                        } finally {
                          if (mounted) setState(() => _submitting = false);
                        }
                      },
                icon: const Icon(Icons.send_rounded, size: 18),
                label: Text(_submitting ? 'Submitting...' : 'Submit Referral'),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _StatusNotesDialog extends StatefulWidget {
  const _StatusNotesDialog({required this.nextStatus});
  final String nextStatus;

  @override
  State<_StatusNotesDialog> createState() => _StatusNotesDialogState();
}

class _StatusNotesDialogState extends State<_StatusNotesDialog> {
  final _notesCtrl = TextEditingController();

  @override
  void dispose() {
    _notesCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final pureDark =
        (Get.isRegistered<ThemeController>() &&
            Get.find<ThemeController>().isPureDark) ||
        theme.scaffoldBackgroundColor == AppTheme.pureDarkBackgroundColor;

    return AlertDialog(
      backgroundColor: pureDark
          ? AppTheme.pureDarkSurfaceColor
          : scheme.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(
          color: pureDark
              ? AppTheme.pureDarkBorderColor
              : scheme.outlineVariant,
        ),
      ),
      title: Text(
        'Update to ${widget.nextStatus.toUpperCase()}',
        style: theme.textTheme.titleMedium?.copyWith(
          fontWeight: FontWeight.w800,
        ),
      ),
      content: TextField(
        controller: _notesCtrl,
        maxLines: 3,
        decoration: const InputDecoration(
          labelText: 'Specialist / Handoff Summary',
          hintText: 'Clinical findings or post-consultation instructions',
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, _notesCtrl.text),
          child: const Text('Confirm'),
        ),
      ],
    );
  }
}
