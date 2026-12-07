import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../core/constants/api_endpoints.dart';
import '../../core/constants/app_constants.dart';
import '../../core/services/dio_service.dart';
import '../auth/presentation/controllers/auth_controller.dart';
import '../shared/widgets/hospital_ui.dart';
import '../shared/widgets/role_based_drawer.dart';

class PatientDashboard extends StatefulWidget {
  const PatientDashboard({super.key});

  @override
  State<PatientDashboard> createState() => _PatientDashboardState();
}

class _PatientDashboardState extends State<PatientDashboard> {
  final ApiServices _api = Get.find<ApiServices>();
  final AuthController _auth = Get.find<AuthController>();

  bool _isLoading = true;
  Map<String, dynamic> _stats = {};
  List<Map<String, dynamic>> _upcomingAppointments = [];

  @override
  void initState() {
    super.initState();
    _loadDashboard();
  }

  String _activeMemberName() {
    final m = _auth.selectedMember;
    if (m != null) {
      final full = '${m['first_name'] ?? ''} ${m['surname'] ?? ''}'.trim();
      if (full.isNotEmpty) return full;
      if ((m['name'] ?? '').toString().trim().isNotEmpty) {
        return m['name'].toString().trim();
      }
    }
    return _auth.currentUser?.name ?? 'Patient';
  }

  dynamic _activePatientIdentifier() {
    final m = _auth.selectedMember;
    final globalId =
        m?['global_patient_id']?.toString() ??
        _auth.currentUser?.globalPatientId ??
        _auth.currentUser?.patientRegNo;
    if (globalId != null && globalId.startsWith('UHID')) {
      return globalId;
    }
    return m?['id'] ?? _auth.currentUser?.id;
  }

  Future<void> _loadDashboard() async {
    setState(() => _isLoading = true);
    try {
      final patientKey = _activePatientIdentifier();
      final responses = await Future.wait([
        _api.get(ApiEndpoints.roleBasedDashboard),
        if (patientKey != null)
          _api.post(
            ApiEndpoints.patientAppointment,
            data: {'patient_id': patientKey},
          ),
      ]);

      final dash = responses[0].data;
      if (dash is Map) {
        final rawStats =
            dash['dashboard_stats'] ??
            (dash['data'] is Map
                ? (dash['data'] as Map)['dashboard_stats']
                : null);
        if (rawStats is Map) {
          _stats = Map<String, dynamic>.from(rawStats);
        }
      }

      if (responses.length > 1) {
        final apptBody = responses[1].data;
        if (apptBody is Map && apptBody['data'] is List) {
          _upcomingAppointments = (apptBody['data'] as List)
              .whereType<Map>()
              .map((e) => Map<String, dynamic>.from(e))
              .toList();
        } else {
          _upcomingAppointments = [];
        }
      }
    } catch (_) {
      // Keep UI usable with offline/cached data
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      drawer: const RoleBasedDrawer(),
      appBar: AppBar(
        title: Text('patient_dashboard'.tr),
        actions: [
          const HospitalThemeAction(),
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _loadDashboard,
          ),
        ],
      ),
      body: Obx(() {
        final members = _auth.patientMembers;
        final selectedMember = _auth.selectedMember;
        final uhid =
            selectedMember?['global_patient_id']?.toString() ??
            _auth.currentUser?.globalPatientId ??
            _auth.currentUser?.patientRegNo;

        return RefreshIndicator(
          onRefresh: _loadDashboard,
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Card(
                color: scheme.primaryContainer,
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${'welcome'.tr}, ${_activeMemberName()}',
                        style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.bold,
                          color: scheme.onPrimaryContainer,
                        ),
                      ),
                      if (uhid != null && uhid.isNotEmpty) ...[
                        const SizedBox(height: 6),
                        Chip(
                          label: Text('UHID: $uhid'),
                          visualDensity: VisualDensity.compact,
                        ),
                      ],
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          FilledButton.icon(
                            onPressed: () async {
                              final booked = await Get.toNamed(
                                AppConstants.patientBookAppointmentRoute,
                              );
                              if (booked == true) {
                                await _loadDashboard();
                              }
                            },
                            icon: const Icon(
                              Icons.add_circle_outline_rounded,
                              size: 18,
                            ),
                            label: const Text('Book Appointment'),
                          ),
                          FilledButton.tonalIcon(
                            onPressed: () =>
                                Get.toNamed(AppConstants.patientDetailsRoute),
                            icon: const Icon(
                              Icons.assignment_ind_rounded,
                              size: 18,
                            ),
                            label: const Text('My Clinical Details'),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              if (members.length > 1) ...[
                const SizedBox(height: 12),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 8,
                    ),
                    child: DropdownButtonFormField<dynamic>(
                      initialValue: selectedMember?['id'],
                      decoration: const InputDecoration(
                        labelText: 'Active Family Profile',
                        border: InputBorder.none,
                      ),
                      items: members
                          .whereType<Map>()
                          .map(
                            (m) => DropdownMenuItem(
                              value: m['id'],
                              child: Text(
                                '${m['first_name'] ?? ''} ${m['surname'] ?? ''}'
                                    .trim(),
                              ),
                            ),
                          )
                          .toList(),
                      onChanged: (val) async {
                        final chosen = members
                            .whereType<Map>()
                            .cast<Map?>()
                            .firstWhere(
                              (m) => m?['id'] == val,
                              orElse: () => null,
                            );
                        if (chosen != null) {
                          await _auth.selectPatientMember(
                            Map<String, dynamic>.from(chosen),
                          );
                          await _loadDashboard();
                        }
                      },
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 14),
              if (_isLoading)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 16),
                  child: Center(child: CircularProgressIndicator()),
                )
              else if (_upcomingAppointments.isNotEmpty || _stats.isNotEmpty)
                Row(
                  children: [
                    Expanded(
                      child: Card(
                        child: ListTile(
                          leading: Icon(Icons.event, color: scheme.primary),
                          title: Text(
                            '${_upcomingAppointments.length}',
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 18,
                            ),
                          ),
                          subtitle: const Text('Active Visits'),
                          onTap: () => Get.toNamed(
                            AppConstants.patientAppointmentsRoute,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Card(
                        child: ListTile(
                          leading: Icon(
                            Icons.family_restroom,
                            color: scheme.primary,
                          ),
                          title: Text(
                            '${members.isEmpty ? 1 : members.length}',
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 18,
                            ),
                          ),
                          subtitle: const Text('Family Profiles'),
                          onTap: () =>
                              Get.toNamed(AppConstants.patientFamilyRoute),
                        ),
                      ),
                    ),
                  ],
                ),
              const SizedBox(height: 14),
              Text(
                'Patient Services',
                style: Theme.of(context).textTheme.titleMedium
                    ?.copyWith(fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 8),
              GridView.count(
                crossAxisCount: 2,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                crossAxisSpacing: 10,
                mainAxisSpacing: 10,
                childAspectRatio: 1.55,
                children: [
                  _PatientActionTile(
                    icon: Icons.add_circle_outline_rounded,
                    title: 'Book Appointment',
                    onTap: () async {
                      final booked = await Get.toNamed(
                        AppConstants.patientBookAppointmentRoute,
                      );
                      if (booked == true) {
                        await _loadDashboard();
                      }
                    },
                  ),
                  _PatientActionTile(
                    icon: Icons.assignment_ind_rounded,
                    title: 'My Details (UHID)',
                    onTap: () => Get.toNamed(AppConstants.patientDetailsRoute),
                  ),
                  _PatientActionTile(
                    icon: Icons.image_search_rounded,
                    title: 'DICOM & Labs',
                    onTap: () => Get.toNamed(AppConstants.patientDicomRoute),
                  ),
                  _PatientActionTile(
                    icon: Icons.event_rounded,
                    title: 'Appointments',
                    onTap: () =>
                        Get.toNamed(AppConstants.patientAppointmentsRoute),
                  ),
                  _PatientActionTile(
                    icon: Icons.medication_rounded,
                    title: 'Prescriptions',
                    onTap: () =>
                        Get.toNamed(AppConstants.patientPrescriptionsRoute),
                  ),
                  _PatientActionTile(
                    icon: Icons.history_rounded,
                    title: 'Medical History',
                    onTap: () => Get.toNamed(AppConstants.patientHistoryRoute),
                  ),
                  _PatientActionTile(
                    icon: Icons.biotech_rounded,
                    title: 'Lab Cases',
                    onTap: () => Get.toNamed(AppConstants.labCasesRoute),
                  ),
                  _PatientActionTile(
                    icon: Icons.payment_rounded,
                    title: 'Payments',
                    onTap: () => Get.toNamed(AppConstants.patientPaymentsRoute),
                  ),
                  _PatientActionTile(
                    icon: Icons.support_agent_rounded,
                    title: 'Send Enquiry',
                    onTap: () => Get.toNamed(AppConstants.patientEnquiryRoute),
                  ),
                ],
              ),
            ],
          ),
        );
      }),
    );
  }
}

class _PatientActionTile extends StatelessWidget {
  const _PatientActionTile({
    required this.icon,
    required this.title,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, color: Theme.of(context).colorScheme.primary),
              const SizedBox(height: 8),
              Text(
                title,
                textAlign: TextAlign.center,
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
