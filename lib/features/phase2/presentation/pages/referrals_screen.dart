import 'dart:async' show unawaited;

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';

import '../../../../core/constants/api_endpoints.dart';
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

  @override
  void initState() {
    super.initState();
    final args = Get.arguments;
    if (args is Map && args['patientId'] != null) {
      _prefillPatientId = args['patientId'];
    }
    _loadAll().then((_) {
      if (_prefillPatientId != null && mounted) {
        WidgetsBinding.instance.addPostFrameCallback((_) => _openCreateSheet());
      }
    });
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

    var selectedPatientId =
        _prefillPatientId ??
        (_patients.isNotEmpty ? _patients.first['id'] : null);
    var targetBranchId = targetBranches.isNotEmpty
        ? int.tryParse('${targetBranches.first['id']}')
        : null;
    int? specialistDoctorId;
    var urgency = 'routine';
    final specialtyCtrl = TextEditingController();
    final reasonCtrl = TextEditingController();
    final notesCtrl = TextEditingController();
    DateTime? preferredDate;
    var submitting = false;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) {
          final branchDocs = _doctors
              .where(
                (d) =>
                    targetBranchId == null ||
                    int.tryParse('${d['hospital_id'] ?? ''}') == targetBranchId,
              )
              .toList();

          return Padding(
            padding: EdgeInsets.fromLTRB(
              16,
              16,
              16,
              MediaQuery.of(ctx).viewInsets.bottom + 16,
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Refer Patient to Branch Specialist',
                    style: Theme.of(ctx).textTheme.titleMedium
                        ?.copyWith(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    initialValue: selectedPatientId?.toString(),
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'Patient *',
                      prefixIcon: Icon(Icons.person_outline_rounded),
                    ),
                    items: _patients.map((p) {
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
                    onChanged: (v) =>
                        setModalState(() => selectedPatientId = v),
                  ),
                  const SizedBox(height: 10),
                  DropdownButtonFormField<int>(
                    initialValue: targetBranchId,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'Destination Branch *',
                      prefixIcon: Icon(Icons.apartment_rounded),
                    ),
                    items: targetBranches
                        .map(
                          (b) => DropdownMenuItem<int>(
                            value: int.tryParse('${b['id']}'),
                            child: Text((b['name'] ?? 'Branch').toString()),
                          ),
                        )
                        .toList(),
                    onChanged: (v) => setModalState(() {
                      targetBranchId = v;
                      specialistDoctorId = null;
                    }),
                  ),
                  const SizedBox(height: 10),
                  if (branchDocs.isNotEmpty)
                    DropdownButtonFormField<int?>(
                      initialValue: specialistDoctorId,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        labelText: 'Specialist Doctor (Optional)',
                        prefixIcon: Icon(Icons.medical_services_outlined),
                      ),
                      items: [
                        const DropdownMenuItem<int?>(
                          child: Text('Any Available Specialist'),
                        ),
                        ...branchDocs.map(
                          (d) => DropdownMenuItem<int?>(
                            value: int.tryParse('${d['id']}'),
                            child: Text(
                              'Dr. ${d['name'] ?? d['first_name'] ?? ''}',
                            ),
                          ),
                        ),
                      ],
                      onChanged: (v) =>
                          setModalState(() => specialistDoctorId = v),
                    ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: specialtyCtrl,
                          decoration: const InputDecoration(
                            labelText: 'Specialty',
                            hintText: 'Endodontics / Implant',
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: DropdownButtonFormField<String>(
                          initialValue: urgency,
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
                              setModalState(() => urgency = v ?? 'routine'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: reasonCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Referral Reason *',
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: notesCtrl,
                    maxLines: 2,
                    decoration: const InputDecoration(
                      labelText: 'Clinical Notes / Findings',
                    ),
                  ),
                  const SizedBox(height: 10),
                  OutlinedButton.icon(
                    onPressed: () async {
                      final picked = await showDatePicker(
                        context: ctx,
                        initialDate: DateTime.now().add(
                          const Duration(days: 1),
                        ),
                        firstDate: DateTime.now(),
                        lastDate: DateTime.now().add(const Duration(days: 90)),
                      );
                      if (picked != null) {
                        setModalState(() => preferredDate = picked);
                      }
                    },
                    icon: const Icon(Icons.event_outlined, size: 16),
                    label: Text(
                      preferredDate == null
                          ? 'Optional: Auto-book Preferred Date'
                          : 'Preferred: ${DateFormat('dd MMM yyyy').format(preferredDate!)}',
                    ),
                  ),
                  const SizedBox(height: 14),
                  FilledButton(
                    onPressed: submitting
                        ? null
                        : () async {
                            if (selectedPatientId == null ||
                                targetBranchId == null ||
                                reasonCtrl.text.trim().isEmpty) {
                              Get.snackbar(
                                'Validation',
                                'Patient, destination branch, and reason are required.',
                              );
                              return;
                            }
                            setModalState(() => submitting = true);
                            try {
                              final res = await _api.post(
                                ApiEndpoints.referrals,
                                data: {
                                  'patient_id': selectedPatientId,
                                  'target_hospital_id': targetBranchId,
                                  if (specialistDoctorId != null)
                                    'specialist_doctor_id': specialistDoctorId,
                                  'specialty': specialtyCtrl.text.trim(),
                                  'urgency': urgency,
                                  'reason': reasonCtrl.text.trim(),
                                  'clinical_notes': notesCtrl.text.trim(),
                                  if (preferredDate != null)
                                    'preferred_date': DateFormat('yyyy-MM-dd')
                                        .format(preferredDate!),
                                },
                              );
                              if (res.data is Map &&
                                  res.data['status'] == true) {
                                if (ctx.mounted) Navigator.pop(ctx);
                                HapticUtils.medium();
                                Get.snackbar(
                                  'Referral Created',
                                  'Inter-branch specialist referral submitted.',
                                );
                                _prefillPatientId = null;
                                unawaited(_loadAll());
                              } else {
                                Get.snackbar(
                                  'Error',
                                  '${(res.data is Map ? res.data['message'] : null) ?? 'Failed to create referral'}',
                                );
                              }
                            } catch (e) {
                              Get.snackbar(
                                'Error',
                                'Unable to submit referral',
                              );
                            } finally {
                              if (ctx.mounted) {
                                setModalState(() => submitting = false);
                              }
                            }
                          },
                    child: Text(
                      submitting ? 'Submitting...' : 'Submit Referral',
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Future<void> _advanceStatus(
    Map<String, dynamic> referral,
    String next,
  ) async {
    final notesCtrl = TextEditingController();
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Update to ${next.toUpperCase()}'),
        content: TextField(
          controller: notesCtrl,
          maxLines: 3,
          decoration: const InputDecoration(
            labelText: 'Specialist / Handoff Summary',
            hintText: 'Clinical findings or post-consultation instructions',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Confirm'),
          ),
        ],
      ),
    );
    if (confirm != true) return;
    try {
      final id = referral['id'];
      final res = await _api.put(
        '${ApiEndpoints.referrals}/$id/status',
        data: {
          'status': next,
          if (notesCtrl.text.trim().isNotEmpty)
            'response_notes': notesCtrl.text.trim(),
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
    final canCreate = _auth.isAdmin || _auth.isDoctor || _auth.isStaff;

    return Scaffold(
      drawer: const RoleBasedDrawer(),
      appBar: AppBar(
        leadingWidth: AppLogoDrawerButton.barLeadingWidth,
        titleSpacing: AppLogoDrawerButton.barTitleSpacing,
        leading: AppLogoDrawerButton.auto(context),
        title: const Text('Inter-Branch Referrals'),
        actions: [
          const HospitalThemeAction(),
          IconButton(
            icon: const Icon(Icons.refresh_rounded),
            onPressed: _loadAll,
          ),
        ],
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
                      onSelected: (_) {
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
                      onSelected: (_) {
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
                          child: Card(
                            margin: const EdgeInsets.only(bottom: 10),
                            child: Padding(
                              padding: const EdgeInsets.all(14),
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
