import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';

import '../../core/constants/api_endpoints.dart';
import '../../core/constants/app_constants.dart';
import '../../core/services/dio_service.dart';
import '../auth/presentation/controllers/auth_controller.dart';
import '../shared/widgets/hospital_ui.dart';
import '../shared/widgets/role_based_drawer.dart';

class DoctorDashboard extends StatefulWidget {
  const DoctorDashboard({super.key});

  @override
  State<DoctorDashboard> createState() => _DoctorDashboardState();
}

class _DoctorDashboardState extends State<DoctorDashboard> {
  final ApiServices _api = Get.find<ApiServices>();
  final AuthController _auth = Get.find<AuthController>();

  bool _isLoading = true;
  Map<String, dynamic> _stats = {};
  List<Map<String, dynamic>> _todayAppointments = [];

  @override
  void initState() {
    super.initState();
    _loadDashboard();
  }

  Future<void> _loadDashboard() async {
    setState(() => _isLoading = true);
    try {
      final user = _auth.currentUser;
      final today = DateFormat('yyyy-MM-dd').format(DateTime.now());

      final responses = await Future.wait([
        _api.get(ApiEndpoints.roleBasedDashboard),
        if (user != null)
          _api.post(
            ApiEndpoints.doctorAppointments,
            data: {'doctor_id': user.id, 'appointment_date': today},
          ),
      ]);

      final dashData = responses[0].data;
      if (dashData is Map) {
        final rawStats =
            dashData['dashboard_stats'] ??
            (dashData['data'] is Map
                ? (dashData['data'] as Map)['dashboard_stats']
                : null);
        if (rawStats is Map) {
          _stats = Map<String, dynamic>.from(rawStats);
        }
      }

      if (responses.length > 1) {
        final apptBody = responses[1].data;
        if (apptBody is Map && apptBody['data'] is List) {
          _todayAppointments = (apptBody['data'] as List)
              .whereType<Map>()
              .map((e) => Map<String, dynamic>.from(e))
              .toList();
        } else {
          _todayAppointments = [];
        }
      }
    } catch (_) {
      // Fall back to cached user info gracefully
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = _auth.currentUser;
    final colorScheme = Theme.of(context).colorScheme;

    return Scaffold(
      drawer: const RoleBasedDrawer(),
      appBar: AppBar(
        title: Text('doctor_dashboard'.tr),
        actions: [
          const HospitalThemeAction(),
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _loadDashboard,
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _loadDashboard,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Card(
              color: colorScheme.primaryContainer,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${'welcome'.tr}, Dr. ${user?.name ?? 'Doctor'}',
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.bold,
                        color: colorScheme.onPrimaryContainer,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      _auth.currentHospital?['name']?.toString() ??
                          user?.email ??
                          '',
                      style: TextStyle(color: colorScheme.onPrimaryContainer),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            if (_isLoading)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 20),
                child: Center(child: CircularProgressIndicator()),
              )
            else ...[
              Row(
                children: [
                  Expanded(
                    child: _DoctorMetricCard(
                      label: "Today's Appointments",
                      value:
                          (_stats['today_appointments'] ??
                                  _todayAppointments.length)
                              .toString(),
                      icon: Icons.event_available,
                      onTap: () =>
                          Get.toNamed(AppConstants.doctorAppointmentsRoute),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _DoctorMetricCard(
                      label: 'Total Patients',
                      value: (_stats['total_patients'] ?? '-').toString(),
                      icon: Icons.people_outline,
                      onTap: () => Get.toNamed(AppConstants.patientScreen),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Text(
                'Quick Actions',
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
                  _QuickActionTile(
                    icon: Icons.calendar_today,
                    title: 'My Appointments',
                    onTap: () =>
                        Get.toNamed(AppConstants.doctorAppointmentsRoute),
                  ),
                  _QuickActionTile(
                    icon: Icons.group,
                    title: 'Patients & AI Summary',
                    onTap: () => Get.toNamed(AppConstants.patientScreen),
                  ),
                  _QuickActionTile(
                    icon: Icons.biotech,
                    title: 'Lab Cases',
                    onTap: () => Get.toNamed(AppConstants.labCasesRoute),
                  ),
                  _QuickActionTile(
                    icon: Icons.monetization_on,
                    title: 'My Earnings',
                    onTap: () => Get.toNamed(AppConstants.doctorEarningsRoute),
                  ),
                  _QuickActionTile(
                    icon: Icons.receipt_long_rounded,
                    title: 'My Payslip',
                    onTap: () => Get.toNamed(AppConstants.payslipRoute),
                  ),
                  _QuickActionTile(
                    icon: Icons.cleaning_services,
                    title: 'Sterilization Logs',
                    onTap: () =>
                        Get.toNamed(AppConstants.sterilizationLogsRoute),
                  ),
                  _QuickActionTile(
                    icon: Icons.all_inbox,
                    title: 'Inquiries',
                    onTap: () => Get.toNamed(AppConstants.inquiryScreen),
                  ),
                ],
              ),
              if (_todayAppointments.isNotEmpty) ...[
                const SizedBox(height: 18),
                Text(
                  "Today's Schedule",
                  style: Theme.of(context).textTheme.titleMedium
                      ?.copyWith(fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 8),
                ..._todayAppointments.take(5).map((appt) {
                  final patientName =
                      '${appt['patient_first_name'] ?? ''} ${appt['patient_surname'] ?? ''}'
                          .trim();
                  return Card(
                    child: ListTile(
                      leading: const CircleAvatar(
                        child: Icon(Icons.person_outline),
                      ),
                      title: Text(
                        patientName.isNotEmpty ? patientName : 'Patient',
                      ),
                      subtitle: Text(
                        '${appt['treatment_plan'] ?? appt['treatment_method'] ?? 'Consultation'} • ${appt['appointment_time'] ?? ''}',
                      ),
                    ),
                  );
                }),
              ],
            ],
          ],
        ),
      ),
    );
  }
}

class _DoctorMetricCard extends StatelessWidget {
  const _DoctorMetricCard({
    required this.label,
    required this.value,
    required this.icon,
    required this.onTap,
  });

  final String label;
  final String value;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              Icon(icon, color: Theme.of(context).colorScheme.primary),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      value,
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    Text(label, style: Theme.of(context).textTheme.bodySmall),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _QuickActionTile extends StatelessWidget {
  const _QuickActionTile({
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
