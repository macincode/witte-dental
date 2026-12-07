import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../core/constants/api_endpoints.dart';
import '../../core/constants/app_constants.dart';
import '../../core/services/dio_service.dart';
import '../../core/utils/treatment_formatter.dart';
import '../auth/presentation/controllers/auth_controller.dart';
import '../shared/widgets/hospital_ui.dart';
import '../shared/widgets/role_based_drawer.dart';

class PatientDashboard extends StatefulWidget {
  const PatientDashboard({super.key});

  @override
  State<PatientDashboard> createState() => _PatientDashboardState();
}

class _PatientDashboardState extends State<PatientDashboard> {
  static const Color _primaryBlue = Color(0xFF145BD9);
  static const Color _lightBlue = Color(0xFF0EA5E9);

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

  Future<void> _openBookAppointment() async {
    final booked = await Get.toNamed(AppConstants.patientBookAppointmentRoute);
    if (booked == true) {
      await _loadDashboard();
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardColor = isDark ? const Color(0xFF1E1E1E) : Colors.white;
    final borderColor = isDark ? Colors.grey.shade800 : Colors.grey.shade200;

    return Scaffold(
      backgroundColor: isDark
          ? const Color(0xFF121212)
          : const Color(0xFFF8F9FD),
      drawer: const RoleBasedDrawer(),
      appBar: AppBar(
        elevation: 0,
        backgroundColor: cardColor,
        foregroundColor: isDark ? Colors.white : Colors.black87,
        title: Text(
          'patient_dashboard'.tr,
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        actions: [
          const HospitalThemeAction(),
          IconButton(
            tooltip: 'Refresh',
            icon: const Icon(Icons.refresh_rounded),
            onPressed: _loadDashboard,
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _openBookAppointment,
        backgroundColor: _primaryBlue,
        foregroundColor: Colors.white,
        elevation: 4,
        icon: const Icon(Icons.calendar_month_rounded),
        label: const Text(
          'Book Appointment',
          style: TextStyle(fontWeight: FontWeight.w600),
        ),
      ),
      body: Obx(() {
        final members = _auth.patientMembers;
        final selectedMember = _auth.selectedMember;
        final uhid =
            selectedMember?['global_patient_id']?.toString() ??
            _auth.currentUser?.globalPatientId ??
            _auth.currentUser?.patientRegNo;
        final activeBranch = (_auth.currentHospital?['name'] ?? '')
            .toString()
            .trim();

        return RefreshIndicator(
          color: _primaryBlue,
          onRefresh: _loadDashboard,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
            children: [
              // Patient Hero Card
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(22),
                  gradient: LinearGradient(
                    colors: isDark
                        ? const [Color(0xFF10203A), Color(0xFF1B3A6B)]
                        : const [_primaryBlue, _lightBlue],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: _primaryBlue.withValues(alpha: 0.28),
                      blurRadius: 18,
                      offset: const Offset(0, 8),
                    ),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.18),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: const Text(
                            'PATIENT PORTAL',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                              letterSpacing: 0.6,
                            ),
                          ),
                        ),
                        const Spacer(),
                        if (activeBranch.isNotEmpty)
                          Flexible(
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.14),
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(
                                    Icons.local_hospital_rounded,
                                    size: 12,
                                    color: Colors.white,
                                  ),
                                  const SizedBox(width: 4),
                                  Flexible(
                                    child: Text(
                                      activeBranch,
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 11,
                                        fontWeight: FontWeight.w500,
                                      ),
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Text(
                      '${'welcome'.tr}, ${_activeMemberName()}',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 21,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    if (uhid != null && uhid.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.16),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          'UHID: $uhid',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        Expanded(
                          child: ElevatedButton.icon(
                            onPressed: () =>
                                Get.toNamed(AppConstants.patientDetailsRoute),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.white,
                              foregroundColor: _primaryBlue,
                              elevation: 0,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                              padding: const EdgeInsets.symmetric(vertical: 11),
                            ),
                            icon: const Icon(
                              Icons.assignment_ind_rounded,
                              size: 18,
                            ),
                            label: const Text(
                              'Clinical Record',
                              style: TextStyle(fontWeight: FontWeight.w600),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: () => Get.toNamed(
                              AppConstants.patientAppointmentsRoute,
                            ),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: Colors.white,
                              side: BorderSide(
                                color: Colors.white.withValues(alpha: 0.55),
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                              padding: const EdgeInsets.symmetric(vertical: 11),
                            ),
                            icon: const Icon(
                              Icons.event_available_rounded,
                              size: 18,
                            ),
                            label: const Text(
                              'My Visits',
                              style: TextStyle(fontWeight: FontWeight.w600),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),

              if (members.length > 1) ...[
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: cardColor,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: borderColor),
                  ),
                  child: DropdownButtonFormField<dynamic>(
                    initialValue: selectedMember?['id'],
                    decoration: const InputDecoration(
                      labelText: 'Active Family Profile',
                      prefixIcon: Icon(Icons.family_restroom_rounded),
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
              ],

              const SizedBox(height: 16),
              if (_isLoading)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 20),
                  child: Center(
                    child: CircularProgressIndicator(color: _primaryBlue),
                  ),
                )
              else ...[
                _buildNextAppointmentCard(
                  context,
                  cardColor: cardColor,
                  borderColor: borderColor,
                  isDark: isDark,
                ),
                const SizedBox(height: 14),
                if (_upcomingAppointments.isNotEmpty || _stats.isNotEmpty)
                  Row(
                    children: [
                      Expanded(
                        child: _buildStatCard(
                          context,
                          cardColor: cardColor,
                          borderColor: borderColor,
                          icon: Icons.event_available_rounded,
                          color: _primaryBlue,
                          value: '${_upcomingAppointments.length}',
                          label: 'Active Visits',
                          onTap: () => Get.toNamed(
                            AppConstants.patientAppointmentsRoute,
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _buildStatCard(
                          context,
                          cardColor: cardColor,
                          borderColor: borderColor,
                          icon: Icons.family_restroom_rounded,
                          color: const Color(0xFF7B61FF),
                          value: '${members.isEmpty ? 1 : members.length}',
                          label: 'Family Profiles',
                          onTap: () =>
                              Get.toNamed(AppConstants.patientFamilyRoute),
                        ),
                      ),
                    ],
                  ),
              ],

              const SizedBox(height: 20),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Patient Services',
                    style: Theme.of(context).textTheme.titleMedium
                        ?.copyWith(fontWeight: FontWeight.bold),
                  ),
                  TextButton(
                    onPressed: _openBookAppointment,
                    child: const Text('New Booking'),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              GridView.count(
                crossAxisCount: 2,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                crossAxisSpacing: 12,
                mainAxisSpacing: 12,
                childAspectRatio: 1.48,
                children: [
                  _PatientActionTile(
                    icon: Icons.event_available_rounded,
                    accentColor: _primaryBlue,
                    title: 'My Appointments',
                    subtitle: 'Schedule & status',
                    cardColor: cardColor,
                    borderColor: borderColor,
                    onTap: () =>
                        Get.toNamed(AppConstants.patientAppointmentsRoute),
                  ),
                  _PatientActionTile(
                    icon: Icons.assignment_ind_rounded,
                    accentColor: const Color(0xFF0EA5E9),
                    title: 'My Details (UHID)',
                    subtitle: 'Full clinical summary',
                    cardColor: cardColor,
                    borderColor: borderColor,
                    onTap: () => Get.toNamed(AppConstants.patientDetailsRoute),
                  ),
                  _PatientActionTile(
                    icon: Icons.medication_rounded,
                    accentColor: const Color(0xFF10B981),
                    title: 'Prescriptions',
                    subtitle: 'Active medications',
                    cardColor: cardColor,
                    borderColor: borderColor,
                    onTap: () =>
                        Get.toNamed(AppConstants.patientPrescriptionsRoute),
                  ),
                  _PatientActionTile(
                    icon: Icons.image_search_rounded,
                    accentColor: const Color(0xFF7B61FF),
                    title: 'DICOM & Labs',
                    subtitle: 'Dental X-rays & scans',
                    cardColor: cardColor,
                    borderColor: borderColor,
                    onTap: () => Get.toNamed(AppConstants.patientDicomRoute),
                  ),
                  _PatientActionTile(
                    icon: Icons.history_rounded,
                    accentColor: const Color(0xFFF59E0B),
                    title: 'Medical History',
                    subtitle: 'Past notes & allergies',
                    cardColor: cardColor,
                    borderColor: borderColor,
                    onTap: () => Get.toNamed(AppConstants.patientHistoryRoute),
                  ),
                  _PatientActionTile(
                    icon: Icons.biotech_rounded,
                    accentColor: const Color(0xFF06B6D4),
                    title: 'Lab Cases',
                    subtitle: 'Crowns & prosthetic status',
                    cardColor: cardColor,
                    borderColor: borderColor,
                    onTap: () => Get.toNamed(AppConstants.labCasesRoute),
                  ),
                  _PatientActionTile(
                    icon: Icons.payment_rounded,
                    accentColor: const Color(0xFF16A34A),
                    title: 'Payments & Bills',
                    subtitle: 'Invoices & receipts',
                    cardColor: cardColor,
                    borderColor: borderColor,
                    onTap: () => Get.toNamed(AppConstants.patientPaymentsRoute),
                  ),
                  _PatientActionTile(
                    icon: Icons.support_agent_rounded,
                    accentColor: scheme.secondary,
                    title: 'Clinic Enquiry',
                    subtitle: 'Ask our dental team',
                    cardColor: cardColor,
                    borderColor: borderColor,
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

  Widget _buildNextAppointmentCard(
    BuildContext context, {
    required Color cardColor,
    required Color borderColor,
    required bool isDark,
  }) {
    if (_upcomingAppointments.isEmpty) {
      return Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: cardColor,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: borderColor),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: _primaryBlue.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(14),
              ),
              child: const Icon(
                Icons.calendar_today_rounded,
                color: _primaryBlue,
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'No Upcoming Visits',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Tap "Book Appointment" anytime to schedule your next dental check-up.',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    }

    final next = _upcomingAppointments.first;
    final treatment = formatTreatmentSummary(next);
    final doctor = formatDoctorName(
      next['doctor_name'] ?? next['doctor_first_name'],
    );
    final date = formatAppointmentDate(next['appointment_date']);
    final status = (next['appointment_status'] ?? 'Scheduled').toString();

    return Material(
      color: cardColor,
      borderRadius: BorderRadius.circular(18),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => Get.toNamed(AppConstants.patientAppointmentsRoute),
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: _primaryBlue.withValues(alpha: 0.25)),
          ),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: _primaryBlue.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Icon(
                  Icons.event_note_rounded,
                  color: _primaryBlue,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Text(
                          'NEXT APPOINTMENT',
                          style: TextStyle(
                            color: _primaryBlue,
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                            letterSpacing: 0.6,
                          ),
                        ),
                        const Spacer(),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.green.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            status,
                            style: const TextStyle(
                              color: Colors.green,
                              fontSize: 10.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      treatment,
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 15,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '$doctor • $date',
                      style: TextStyle(
                        fontSize: 12.5,
                        color: isDark ? Colors.grey[400] : Colors.grey[600],
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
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

  Widget _buildStatCard(
    BuildContext context, {
    required Color cardColor,
    required Color borderColor,
    required IconData icon,
    required Color color,
    required String value,
    required String label,
    required VoidCallback onTap,
  }) {
    return Material(
      color: cardColor,
      borderRadius: BorderRadius.circular(16),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: borderColor),
          ),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, color: color, size: 20),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      value,
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 18,
                      ),
                    ),
                    Text(
                      label,
                      style: Theme.of(context).textTheme.bodySmall,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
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
}

class _PatientActionTile extends StatelessWidget {
  const _PatientActionTile({
    required this.icon,
    required this.accentColor,
    required this.title,
    required this.subtitle,
    required this.cardColor,
    required this.borderColor,
    required this.onTap,
  });

  final IconData icon;
  final Color accentColor;
  final String title;
  final String subtitle;
  final Color cardColor;
  final Color borderColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: cardColor,
      borderRadius: BorderRadius.circular(18),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: borderColor),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: accentColor.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, color: accentColor, size: 20),
              ),
              const Spacer(),
              Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 13.5,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.bodySmall
                    ?.copyWith(fontSize: 11),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
