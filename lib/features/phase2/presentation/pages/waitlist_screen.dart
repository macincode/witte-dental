import 'dart:async' show unawaited;

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../../core/constants/api_endpoints.dart';
import '../../../../core/services/dio_service.dart';
import '../../../../core/utils/haptic_utils.dart';
import '../../../auth/presentation/controllers/auth_controller.dart';
import '../../../shared/widgets/hospital_ui.dart';
import '../../../shared/widgets/role_based_drawer.dart';

class WaitlistScreen extends StatefulWidget {
  const WaitlistScreen({super.key});

  @override
  State<WaitlistScreen> createState() => _WaitlistScreenState();
}

class _WaitlistScreenState extends State<WaitlistScreen> {
  final ApiServices _api = Get.find<ApiServices>();
  final AuthController _auth = Get.find<AuthController>();

  bool _loading = true;
  List<Map<String, dynamic>> _entries = [];
  List<Map<String, dynamic>> _patients = [];
  List<Map<String, dynamic>> _doctors = [];
  Worker? _hospitalWorker;

  @override
  void initState() {
    super.initState();
    _hospitalWorker = ever(_auth.hospitalSwitchVersion, (_) {
      if (mounted) unawaited(_loadData());
    });
    _loadData();
  }

  @override
  void dispose() {
    _hospitalWorker?.dispose();
    super.dispose();
  }

  Future<void> _loadData() async {
    setState(() => _loading = true);
    try {
      final res = await _api.get('${ApiEndpoints.waitlist}/overview');
      if (res.data is Map && res.data['data'] is Map) {
        final d = res.data['data'] as Map;
        _entries = ((d['entries'] as List?) ?? const [])
            .whereType<Map>()
            .map(Map<String, dynamic>.from)
            .toList();
        _patients = ((d['patients'] as List?) ?? const [])
            .whereType<Map>()
            .map(Map<String, dynamic>.from)
            .toList();
        _doctors = ((d['doctors'] as List?) ?? const [])
            .whereType<Map>()
            .map(Map<String, dynamic>.from)
            .toList();
      }
    } catch (_) {
      if (mounted) {
        Get.snackbar(
          'Standby Waitlist',
          'Could not load waitlist queue.',
          snackPosition: SnackPosition.BOTTOM,
        );
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _updateStatus(int id, String status) async {
    try {
      final res = await _api.put(
        '${ApiEndpoints.waitlist}/$id/status',
        data: {'status': status},
      );
      if (res.data is Map && res.data['status'] == true) {
        HapticUtils.medium();
        unawaited(_loadData());
      }
    } catch (_) {
      Get.snackbar('Waitlist', 'Unable to update entry.');
    }
  }

  Future<void> _openAddSheet() async {
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => _AddWaitlistSheet(
        api: _api,
        isPatient: _auth.isPatient,
        patients: _patients,
        doctors: _doctors,
      ),
    );
    if (saved == true && mounted) unawaited(_loadData());
  }

  @override
  Widget build(BuildContext context) {
    final isClinic = !_auth.isPatient;
    return Scaffold(
      drawer: const RoleBasedDrawer(),
      appBar: AppBar(
        leadingWidth: AppLogoDrawerButton.barLeadingWidth,
        titleSpacing: AppLogoDrawerButton.barTitleSpacing,
        leading: AppLogoDrawerButton.auto(context),
        title: const Text('Standby Waitlist'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded),
            onPressed: _loadData,
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _openAddSheet,
        icon: const Icon(Icons.add_rounded),
        label: const Text('Add Waitlist'),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _entries.isEmpty
          ? const HospitalEmptyState(
              icon: Icons.hourglass_empty_rounded,
              title: 'Standby waitlist is empty',
            )
          : ListView.builder(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 84),
              itemCount: _entries.length,
              itemBuilder: (_, idx) {
                final w = _entries[idx];
                final st = (w['status'] ?? 'waiting').toString();
                final id = int.tryParse('${w['id']}') ?? 0;
                return Card(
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
                                '${w['patient_name'] ?? 'Patient'} • ${(w['priority'] ?? 'normal').toString().toUpperCase()}',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            HospitalStatusBadge(label: st),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '${w['preferred_date'] ?? 'Flexible'} • ${w['preferred_slot'] ?? 'Any Slot'}${w['doctor_name'] != null ? ' • Dr. ${w['doctor_name']}' : ''}',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                        if (isClinic && (st == 'waiting' || st == 'notified'))
                          Row(
                            mainAxisAlignment: MainAxisAlignment.end,
                            children: [
                              if (st == 'waiting')
                                TextButton.icon(
                                  onPressed: () =>
                                      _updateStatus(id, 'notified'),
                                  icon: const Icon(
                                    Icons.notifications_active_outlined,
                                    size: 16,
                                  ),
                                  label: const Text('Notify Slot'),
                                ),
                              FilledButton.tonalIcon(
                                onPressed: () => _updateStatus(id, 'booked'),
                                icon: const Icon(
                                  Icons.check_circle_outline,
                                  size: 16,
                                ),
                                label: const Text('Mark Booked'),
                              ),
                            ],
                          ),
                      ],
                    ),
                  ),
                );
              },
            ),
    );
  }
}

class _AddWaitlistSheet extends StatefulWidget {
  const _AddWaitlistSheet({
    required this.api,
    required this.isPatient,
    required this.patients,
    required this.doctors,
  });
  final ApiServices api;
  final bool isPatient;
  final List<Map<String, dynamic>> patients;
  final List<Map<String, dynamic>> doctors;

  @override
  State<_AddWaitlistSheet> createState() => _AddWaitlistSheetState();
}

class _AddWaitlistSheetState extends State<_AddWaitlistSheet> {
  final _slotCtrl = TextEditingController(text: 'Morning (10AM-1PM)');
  final _notesCtrl = TextEditingController();
  String? _patientId;
  String? _doctorId;
  String _priority = 'normal';
  bool _saving = false;

  @override
  void dispose() {
    _slotCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!widget.isPatient && _patientId == null) return;
    setState(() => _saving = true);
    try {
      final res = await widget.api.post(
        ApiEndpoints.waitlist,
        data: {
          if (_patientId != null) 'patient_id': int.parse(_patientId!),
          if (_doctorId != null) 'doctor_id': int.parse(_doctorId!),
          'preferred_slot': _slotCtrl.text.trim(),
          'priority': _priority,
          'service_notes': _notesCtrl.text.trim(),
        },
      );
      if (res.data is Map && res.data['status'] == true) {
        HapticUtils.medium();
        if (mounted) Navigator.pop(context, true);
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
            'Join Standby Waitlist',
            style: Theme.of(context).textTheme.titleMedium
                ?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 12),
          if (!widget.isPatient)
            DropdownButtonFormField<String>(
              initialValue: _patientId,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Patient *'),
              items: widget.patients
                  .map(
                    (p) => DropdownMenuItem(
                      value: '${p['id']}',
                      child: Text(
                        '${p['first_name'] ?? ''} ${p['surname'] ?? ''}'.trim(),
                      ),
                    ),
                  )
                  .toList(),
              onChanged: (v) => setState(() => _patientId = v),
            ),
          if (widget.doctors.isNotEmpty) ...[
            const SizedBox(height: 10),
            DropdownButtonFormField<String?>(
              initialValue: _doctorId,
              decoration: const InputDecoration(
                labelText: 'Preferred Dentist (Optional)',
              ),
              items: [
                const DropdownMenuItem<String?>(child: Text('Any Dentist')),
                ...widget.doctors.map(
                  (d) => DropdownMenuItem(
                    value: '${d['id']}',
                    child: Text('Dr. ${d['name'] ?? ''}'),
                  ),
                ),
              ],
              onChanged: (v) => setState(() => _doctorId = v),
            ),
          ],
          const SizedBox(height: 10),
          DropdownButtonFormField<String>(
            initialValue: _priority,
            decoration: const InputDecoration(labelText: 'Priority'),
            items: const [
              DropdownMenuItem(value: 'normal', child: Text('Normal')),
              DropdownMenuItem(value: 'urgent', child: Text('Urgent (Pain)')),
              DropdownMenuItem(value: 'vip', child: Text('VIP / Membership')),
            ],
            onChanged: (v) {
              if (v != null) setState(() => _priority = v);
            },
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _slotCtrl,
            decoration: const InputDecoration(labelText: 'Preferred Time Slot'),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _notesCtrl,
            decoration: const InputDecoration(labelText: 'Clinical Notes'),
          ),
          const SizedBox(height: 14),
          FilledButton(
            onPressed: _saving ? null : _save,
            child: Text(_saving ? 'Saving…' : 'Add to Waitlist'),
          ),
        ],
      ),
    );
  }
}
