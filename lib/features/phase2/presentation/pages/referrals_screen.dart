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

    final created = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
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

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final pureDark =
        (Get.isRegistered<ThemeController>() &&
            Get.find<ThemeController>().isPureDark) ||
        theme.scaffoldBackgroundColor == AppTheme.pureDarkBackgroundColor;
    final cardColor = pureDark ? AppTheme.pureDarkSurfaceColor : scheme.surface;
    final borderColor = pureDark
        ? AppTheme.pureDarkBorderColor
        : scheme.outlineVariant;
    final canCreate = _auth.isAdmin || _auth.isDoctor || _auth.isStaff;

    return Scaffold(
      drawer: const RoleBasedDrawer(),
      appBar: AppBar(
        backgroundColor: cardColor,
        surfaceTintColor: Colors.transparent,
        leadingWidth: AppLogoDrawerButton.barLeadingWidth,
        titleSpacing: AppLogoDrawerButton.barTitleSpacing,
        leading: AppLogoDrawerButton.auto(context),
        title: const Text('Inter-Branch Referrals'),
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
              onPressed: _openCreateSheet,
              icon: const Icon(Icons.add_rounded),
              label: const Text('Refer Patient'),
            )
          : null,
      body: Column(
        children: [
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
            child: Row(
              children: [
                for (final dir in ['all', 'outgoing', 'incoming'])
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(dir.toUpperCase()),
                      selected: _direction == dir,
                      showCheckmark: false,
                      backgroundColor: cardColor,
                      selectedColor: scheme.primary.withValues(alpha: 0.14),
                      side: BorderSide(
                        color: _direction == dir ? scheme.primary : borderColor,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(20),
                      ),
                      onSelected: (_) {
                        HapticUtils.selection();
                        setState(() => _direction = dir);
                        _loadAll();
                      },
                    ),
                  ),
                const SizedBox(width: 8),
                for (final st in ['all', ..._stages])
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: FilterChip(
                      label: Text(st.toUpperCase()),
                      selected: _statusFilter == st,
                      showCheckmark: false,
                      backgroundColor: cardColor,
                      selectedColor: scheme.primary.withValues(alpha: 0.14),
                      side: BorderSide(
                        color: _statusFilter == st
                            ? scheme.primary
                            : borderColor,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(20),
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
          Expanded(
            child: RefreshIndicator(
              onRefresh: _loadAll,
              child: _loading
                  ? const Center(child: CircularProgressIndicator())
                  : _referrals.isEmpty
                  ? const HospitalEmptyState(
                      icon: Icons.swap_horiz_rounded,
                      title: 'No inter-branch referrals found',
                    )
                  : ListView.builder(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 84),
                      itemCount: _referrals.length,
                      itemBuilder: (_, idx) {
                        final r = _referrals[idx];
                        final status = (r['status'] ?? 'referred').toString();
                        final stageIdx = _stages.indexOf(status);
                        final next = _nextStage(status);
                        final urgency = (r['urgency'] ?? 'routine').toString();

                        return TweenAnimationBuilder<double>(
                          tween: Tween(begin: 0, end: 1),
                          duration: Duration(milliseconds: 200 + idx * 40),
                          builder: (_, t, child) => Opacity(
                            opacity: t,
                            child: Transform.translate(
                              offset: Offset(0, (1 - t) * 10),
                              child: child,
                            ),
                          ),
                          child: Container(
                            margin: const EdgeInsets.only(bottom: 10),
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: cardColor,
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(color: borderColor),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          (r['patient_name'] ?? 'Patient')
                                              .toString(),
                                          style: const TextStyle(
                                            fontWeight: FontWeight.w700,
                                            fontSize: 15,
                                          ),
                                        ),
                                      ),
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 8,
                                          vertical: 3,
                                        ),
                                        decoration: BoxDecoration(
                                          color: urgency == 'emergency'
                                              ? AppTheme.errorColor.withValues(
                                                  alpha: 0.14,
                                                )
                                              : Colors.indigo.withValues(
                                                  alpha: 0.12,
                                                ),
                                          borderRadius: BorderRadius.circular(
                                            20,
                                          ),
                                        ),
                                        child: Text(
                                          urgency.toUpperCase(),
                                          style: TextStyle(
                                            fontSize: 10,
                                            fontWeight: FontWeight.w700,
                                            color: urgency == 'emergency'
                                                ? AppTheme.errorColor
                                                : Colors.indigo,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 6),
                                      HospitalStatusBadge(label: status),
                                    ],
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    '${r['source_hospital_name'] ?? 'Origin'} → ${r['target_hospital_name'] ?? 'Target'}',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                      color: Theme.of(context)
                                          .colorScheme
                                          .primary,
                                    ),
                                  ),
                                  if ((r['reason'] ?? '')
                                      .toString()
                                      .isNotEmpty) ...[
                                    const SizedBox(height: 4),
                                    Text(
                                      r['reason'].toString(),
                                      style: Theme.of(context)
                                          .textTheme
                                          .bodySmall,
                                    ),
                                  ],
                                  const SizedBox(height: 10),
                                  Row(
                                    children: _stages.asMap().entries.map((e) {
                                      final done = stageIdx >= e.key;
                                      return Expanded(
                                        child: Column(
                                          children: [
                                            AnimatedContainer(
                                              duration: const Duration(
                                                milliseconds: 250,
                                              ),
                                              height: 4,
                                              margin:
                                                  const EdgeInsets.symmetric(
                                                    horizontal: 2,
                                                  ),
                                              decoration: BoxDecoration(
                                                color: done
                                                    ? AppTheme.successColor
                                                    : Colors.grey.withValues(
                                                        alpha: 0.25,
                                                      ),
                                                borderRadius:
                                                    BorderRadius.circular(4),
                                              ),
                                            ),
                                            const SizedBox(height: 4),
                                            Text(
                                              e.value,
                                              style: TextStyle(
                                                fontSize: 9,
                                                fontWeight: done
                                                    ? FontWeight.w700
                                                    : FontWeight.w400,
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
                                        onPressed: () =>
                                            _advanceStatus(r, next),
                                        icon: const Icon(
                                          Icons.arrow_forward_rounded,
                                          size: 16,
                                        ),
                                        label: Text(
                                          'Mark ${next.toUpperCase()}',
                                        ),
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                        );
                      },
                    ),
            ),
          ),
        ],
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
      padding: EdgeInsets.fromLTRB(
        16,
        16,
        16,
        MediaQuery.of(context).viewInsets.bottom + 16,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Refer Patient to Branch Specialist',
              style: Theme.of(context).textTheme.titleMedium
                  ?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 12),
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
            const SizedBox(height: 10),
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
              const SizedBox(height: 10),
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
                            ? TextStyle(
                                color: Theme.of(context).colorScheme.error,
                              )
                            : null,
                      ),
                    );
                  }),
                ],
                onChanged: (v) => setState(() => _specialistDoctorId = v),
              ),
            ],
            const SizedBox(height: 10),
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
                    decoration: const InputDecoration(labelText: 'Urgency'),
                    items: const [
                      DropdownMenuItem(
                        value: 'routine',
                        child: Text('Routine'),
                      ),
                      DropdownMenuItem(value: 'urgent', child: Text('Urgent')),
                      DropdownMenuItem(
                        value: 'emergency',
                        child: Text('Emergency'),
                      ),
                    ],
                    onChanged: (v) => setState(() => _urgency = v ?? 'routine'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _reasonCtrl,
              decoration: const InputDecoration(labelText: 'Referral Reason *'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _notesCtrl,
              maxLines: 2,
              decoration: const InputDecoration(
                labelText: 'Clinical Notes / Findings',
              ),
            ),
            const SizedBox(height: 10),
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
                        lastDate: DateTime.now().add(const Duration(days: 90)),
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
            const SizedBox(height: 14),
            FilledButton(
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
              child: Text(_submitting ? 'Submitting...' : 'Submit Referral'),
            ),
          ],
        ),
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
    return AlertDialog(
      title: Text('Update to ${widget.nextStatus.toUpperCase()}'),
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
