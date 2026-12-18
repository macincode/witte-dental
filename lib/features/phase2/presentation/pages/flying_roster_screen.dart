import 'dart:async' show unawaited;

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../../core/constants/api_endpoints.dart';
import '../../../../core/controllers/theme_controller.dart';
import '../../../../core/services/dio_service.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/haptic_utils.dart';
import '../../../auth/presentation/controllers/auth_controller.dart';
import '../../../shared/widgets/hospital_ui.dart';
import '../../../shared/widgets/role_based_drawer.dart';

class FlyingRosterScreen extends StatefulWidget {
  const FlyingRosterScreen({super.key});

  @override
  State<FlyingRosterScreen> createState() => _FlyingRosterScreenState();
}

class _FlyingRosterScreenState extends State<FlyingRosterScreen>
    with SingleTickerProviderStateMixin {
  final ApiServices _api = Get.find<ApiServices>();
  final AuthController _auth = Get.find<AuthController>();
  late TabController _tabController;

  bool _loading = true;
  bool _clocking = false;
  List<Map<String, dynamic>> _rosters = [];
  List<Map<String, dynamic>> _attendances = [];
  List<Map<String, dynamic>> _doctors = [];
  List<Map<String, dynamic>> _branches = [];
  Worker? _hospitalWorker;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _hospitalWorker = ever(_auth.hospitalSwitchVersion, (_) {
      if (mounted) unawaited(_loadData());
    });
    _loadData();
  }

  @override
  void dispose() {
    _hospitalWorker?.dispose();
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _loadData() async {
    setState(() => _loading = true);
    try {
      final res = await _api.get('${ApiEndpoints.flyingRoster}/overview');
      if (res.data is Map && res.data['data'] is Map) {
        final d = res.data['data'] as Map;
        _rosters = ((d['rosters'] as List?) ?? const [])
            .whereType<Map>()
            .map(Map<String, dynamic>.from)
            .toList();
        _attendances = ((d['attendances'] as List?) ?? const [])
            .whereType<Map>()
            .map(Map<String, dynamic>.from)
            .toList();
        _doctors = ((d['doctors'] as List?) ?? const [])
            .whereType<Map>()
            .map(Map<String, dynamic>.from)
            .toList();
        _branches = ((d['branches'] as List?) ?? const [])
            .whereType<Map>()
            .map(Map<String, dynamic>.from)
            .toList();
      }
    } catch (_) {
      if (mounted) {
        Get.snackbar(
          'Flying Roster',
          'Could not load specialist roster or attendance logs.',
          snackPosition: SnackPosition.BOTTOM,
        );
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _clock(String action) async {
    setState(() => _clocking = true);
    try {
      final res = await _api.post(
        '${ApiEndpoints.flyingRoster}/attendance',
        data: {'action': action, 'method': 'gps_mobile'},
      );
      if (res.data is Map && res.data['status'] == true) {
        HapticUtils.medium();
        Get.snackbar(
          'Attendance',
          '${res.data['message'] ?? 'Updated'}',
          snackPosition: SnackPosition.BOTTOM,
        );
        unawaited(_loadData());
      } else {
        Get.snackbar(
          'Attendance',
          '${res.data is Map ? res.data['message'] : 'Action failed'}',
          snackPosition: SnackPosition.BOTTOM,
        );
      }
    } finally {
      if (mounted) setState(() => _clocking = false);
    }
  }

  Future<void> _openAssignSheet() async {
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) =>
          _AssignShiftSheet(api: _api, doctors: _doctors, branches: _branches),
    );
    if (saved == true && mounted) unawaited(_loadData());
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
    final canAssign = _auth.isSuperAdmin || _auth.isAdmin || _auth.isStaff;

    return Scaffold(
      drawer: const RoleBasedDrawer(),
      appBar: AppBar(
        backgroundColor: cardColor,
        surfaceTintColor: Colors.transparent,
        leadingWidth: AppLogoDrawerButton.barLeadingWidth,
        titleSpacing: AppLogoDrawerButton.barTitleSpacing,
        leading: AppLogoDrawerButton.auto(context),
        title: const Text('Flying Roster & Attendance'),
        // Preserved Refresh action for reuse (with theme_aware_app_bar import):
        // actions: [
        //   AppBarActionButton(
        //     icon: Icons.refresh_rounded,
        //     tooltip: 'Refresh',
        //     onPressed: () {
        //       HapticUtils.light();
        //       _loadData();
        //     },
        //   ),
        //   const SizedBox(width: 12),
        // ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(kTextTabBarHeight + 1),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TabBar(
                controller: _tabController,
                tabs: const [
                  Tab(text: 'Specialist Roster'),
                  Tab(text: 'Clock-In / Hours'),
                ],
              ),
              Divider(
                height: 1,
                thickness: 0.8,
                color: borderColor.withValues(alpha: 0.65),
              ),
            ],
          ),
        ),
      ),
      floatingActionButton: canAssign
          ? FloatingActionButton.extended(
              onPressed: _openAssignSheet,
              icon: const Icon(Icons.add_rounded),
              label: const Text('Assign Shift'),
            )
          : null,
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : TabBarView(
              controller: _tabController,
              children: [
                if (_rosters.isEmpty)
                  const HospitalEmptyState(
                    icon: Icons.swap_calls_rounded,
                    title: 'No flying consultant shifts scheduled yet',
                  )
                else
                  ListView.builder(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 84),
                    itemCount: _rosters.length,
                    itemBuilder: (_, idx) {
                      final r = _rosters[idx];
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: Material(
                          color: cardColor,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                            side: BorderSide(color: borderColor),
                          ),
                          clipBehavior: Clip.antiAlias,
                          child: ListTile(
                            leading: Container(
                              width: 42,
                              height: 42,
                              decoration: BoxDecoration(
                                color: scheme.primary.withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Icon(
                                Icons.medical_services_rounded,
                                color: scheme.primary,
                                size: 20,
                              ),
                            ),
                            title: Text(
                              'Dr. ${r['doctor_name'] ?? ''} • ${r['branch_name'] ?? ''}',
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            subtitle: Text(
                              '${r['shift_date'] ?? ''} • ${r['start_time'] ?? ''}-${r['end_time'] ?? ''}\n${r['role_notes'] ?? ''}',
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                      child: Row(
                        children: [
                          Expanded(
                            child: FilledButton.icon(
                              style: FilledButton.styleFrom(
                                minimumSize: const Size.fromHeight(46),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                              ),
                              onPressed: _clocking
                                  ? null
                                  : () => _clock('check_in'),
                              icon: const Icon(Icons.login_rounded, size: 18),
                              label: const Text('Clock In'),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: OutlinedButton.icon(
                              style: OutlinedButton.styleFrom(
                                minimumSize: const Size.fromHeight(46),
                                side: BorderSide(color: borderColor),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                              ),
                              onPressed: _clocking
                                  ? null
                                  : () => _clock('check_out'),
                              icon: const Icon(Icons.logout_rounded, size: 18),
                              label: const Text('Clock Out'),
                            ),
                          ),
                        ],
                      ),
                    ),
                    Expanded(
                      child: _attendances.isEmpty
                          ? const HospitalEmptyState(
                              icon: Icons.fingerprint_rounded,
                              title: 'No shift attendance recorded yet',
                            )
                          : ListView.builder(
                              padding: const EdgeInsets.fromLTRB(16, 4, 16, 84),
                              itemCount: _attendances.length,
                              itemBuilder: (_, idx) {
                                final a = _attendances[idx];
                                return Padding(
                                  padding: const EdgeInsets.only(bottom: 10),
                                  child: Material(
                                    color: cardColor,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(16),
                                      side: BorderSide(color: borderColor),
                                    ),
                                    clipBehavior: Clip.antiAlias,
                                    child: ListTile(
                                      title: Text(
                                        '${a['user_name'] ?? 'Staff'}',
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                      subtitle: Text(
                                        '${a['work_date'] ?? ''} • In: ${a['check_in_at'] ?? ''}${a['check_out_at'] != null ? ' • Out: ${a['check_out_at']}' : ''}',
                                      ),
                                      trailing: HospitalStatusBadge(
                                        label: '${a['hours_worked'] ?? 0}h',
                                        color: scheme.primary,
                                      ),
                                    ),
                                  ),
                                );
                              },
                            ),
                    ),
                  ],
                ),
              ],
            ),
    );
  }
}

class _AssignShiftSheet extends StatefulWidget {
  const _AssignShiftSheet({
    required this.api,
    required this.doctors,
    required this.branches,
  });
  final ApiServices api;
  final List<Map<String, dynamic>> doctors;
  final List<Map<String, dynamic>> branches;

  @override
  State<_AssignShiftSheet> createState() => _AssignShiftSheetState();
}

class _AssignShiftSheetState extends State<_AssignShiftSheet> {
  final _notesCtrl = TextEditingController(text: 'Visiting Specialist Session');
  String? _doctorId;
  String? _branchId;
  String _start = '09:00';
  String _end = '13:00';
  bool _saving = false;

  @override
  void dispose() {
    _notesCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_doctorId == null || _branchId == null) return;
    setState(() => _saving = true);
    try {
      final res = await widget.api.post(
        '${ApiEndpoints.flyingRoster}/shifts',
        data: {
          'hospital_id': int.parse(_branchId!),
          'doctor_id': int.parse(_doctorId!),
          'shift_date': DateTime.now().toIso8601String().split('T').first,
          'start_time': _start,
          'end_time': _end,
          'role_notes': _notesCtrl.text.trim(),
        },
      );
      if (res.data is Map && res.data['status'] == true) {
        HapticUtils.medium();
        if (mounted) Navigator.pop(context, true);
      } else {
        Get.snackbar(
          'Roster Conflict',
          '${res.data is Map ? res.data['message'] : 'Conflict'}',
          snackPosition: SnackPosition.BOTTOM,
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(
        16,
        16,
        16,
        MediaQuery.of(context).viewInsets.bottom + 16,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Assign Cross-Branch Specialist Shift',
            style: Theme.of(context).textTheme.titleMedium
                ?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(
            initialValue: _branchId,
            decoration: const InputDecoration(labelText: 'Target Branch *'),
            items: widget.branches
                .map(
                  (b) => DropdownMenuItem(
                    value: '${b['id']}',
                    child: Text('${b['name'] ?? ''}'),
                  ),
                )
                .toList(),
            onChanged: (v) => setState(() => _branchId = v),
          ),
          const SizedBox(height: 10),
          DropdownButtonFormField<String>(
            initialValue: _doctorId,
            decoration: const InputDecoration(labelText: 'Doctor *'),
            items: widget.doctors
                .map(
                  (d) => DropdownMenuItem(
                    value: '${d['id']}',
                    child: Text('Dr. ${d['name'] ?? ''}'),
                  ),
                )
                .toList(),
            onChanged: (v) => setState(() => _doctorId = v),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: DropdownButtonFormField<String>(
                  initialValue: _start,
                  decoration: const InputDecoration(labelText: 'Start'),
                  items: const [
                    DropdownMenuItem(value: '09:00', child: Text('09:00')),
                    DropdownMenuItem(value: '13:00', child: Text('13:00')),
                    DropdownMenuItem(value: '16:00', child: Text('16:00')),
                  ],
                  onChanged: (v) {
                    if (v != null) setState(() => _start = v);
                  },
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: DropdownButtonFormField<String>(
                  initialValue: _end,
                  decoration: const InputDecoration(labelText: 'End'),
                  items: const [
                    DropdownMenuItem(value: '13:00', child: Text('13:00')),
                    DropdownMenuItem(value: '17:00', child: Text('17:00')),
                    DropdownMenuItem(value: '20:00', child: Text('20:00')),
                  ],
                  onChanged: (v) {
                    if (v != null) setState(() => _end = v);
                  },
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _notesCtrl,
            decoration: const InputDecoration(labelText: 'Notes'),
          ),
          const SizedBox(height: 14),
          FilledButton(
            onPressed: _saving ? null : _save,
            child: Text(_saving ? 'Assigning…' : 'Assign Shift'),
          ),
        ],
      ),
    );
  }
}
