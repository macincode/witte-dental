import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../core/constants/api_endpoints.dart';
import '../../core/constants/app_constants.dart';
import '../../core/services/dio_service.dart';
import '../../core/utils/haptic_utils.dart';
import '../../core/utils/treatment_formatter.dart';
import '../auth/presentation/controllers/auth_controller.dart';
import '../phase2/presentation/widgets/witte_copilot_scanner_widgets.dart';
import '../shared/widgets/hospital_ui.dart';
import '../shared/widgets/role_based_drawer.dart';
import 'patient_my_details_screen.dart';
import 'patient_portal_screens.dart';
import 'patient_visit_timeline_screen.dart';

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
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();

  int _selectedTab = 0;
  final Set<int> _visitedTabs = <int>{0};
  int _timelineReloadToken = 0;
  bool _isLoading = true;
  Map<String, dynamic> _stats = {};
  List<Map<String, dynamic>> _upcomingAppointments = [];

  @override
  void initState() {
    super.initState();
    if (Get.arguments is Map && Get.arguments['tabIndex'] is int) {
      final idx = (Get.arguments['tabIndex'] as int).clamp(0, 4);
      _selectedTab = _canAccessTab(idx) ? idx : 0;
      _visitedTabs.add(_selectedTab);
    }
    _loadDashboard();
  }

  void _selectTab(int index) {
    if (!_canAccessTab(index)) return;
    if (_selectedTab == index) return;
    HapticUtils.selection();
    setState(() {
      _selectedTab = index;
      _visitedTabs.add(index);
    });
  }

  bool _canAccessTab(int index) {
    const modules = [
      'dashboard',
      'appointments',
      'medical-records',
      'prescriptions',
      'accounts',
    ];
    return index == 0 ||
        (index >= 0 &&
            index < modules.length &&
            _auth.hasModuleAccess(modules[index]));
  }

  void _openDrawer() {
    _scaffoldKey.currentState?.openDrawer();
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
              .map(Map<String, dynamic>.from)
              .toList();
        } else {
          _upcomingAppointments = [];
        }
      }
    } catch (_) {
      // Keep UI usable with offline/cached data
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
          _timelineReloadToken++;
        });
      }
    }
  }

  Future<void> _openBookAppointment() async {
    HapticUtils.medium();
    final booked = await Get.toNamed(AppConstants.patientBookAppointmentRoute);
    if (booked == true) {
      await _loadDashboard();
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardColor = isDark
        ? Theme.of(context).colorScheme.surface
        : Colors.white;
    final borderColor = isDark
        ? Theme.of(context).colorScheme.outlineVariant
        : Colors.grey.shade200;
    const allDestinations = <NavigationDestination>[
      NavigationDestination(
        icon: Icon(Icons.home_outlined),
        selectedIcon: Icon(Icons.home_rounded, color: _primaryBlue),
        label: 'Home',
      ),
      NavigationDestination(
        icon: Icon(Icons.event_available_outlined),
        selectedIcon: Icon(Icons.event_available_rounded, color: _primaryBlue),
        label: 'Visits',
      ),
      NavigationDestination(
        icon: Icon(Icons.assignment_ind_outlined),
        selectedIcon: Icon(Icons.assignment_ind_rounded, color: _primaryBlue),
        label: 'Clinical',
      ),
      NavigationDestination(
        icon: Icon(Icons.medication_outlined),
        selectedIcon: Icon(Icons.medication_rounded, color: _primaryBlue),
        label: 'Meds',
      ),
      NavigationDestination(
        icon: Icon(Icons.payment_outlined),
        selectedIcon: Icon(Icons.payment_rounded, color: _primaryBlue),
        label: 'Payments',
      ),
    ];
    final visibleTabIndexes = List<int>.generate(
      5,
      (index) => index,
    ).where(_canAccessTab).toList();
    final selectedNavigationIndex = visibleTabIndexes.indexOf(_selectedTab);

    return Scaffold(
      key: _scaffoldKey,
      backgroundColor: isDark
          ? Theme.of(context).scaffoldBackgroundColor
          : const Color(0xFFF8F9FD),
      drawer: const RoleBasedDrawer(),
      floatingActionButton: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          const FloatingCopilotFab(compact: true),
          if (_selectedTab != 4 && _auth.hasModuleAccess('appointments')) ...[
            const SizedBox(height: 10),
            FloatingActionButton.extended(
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
          ],
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: selectedNavigationIndex < 0
            ? 0
            : selectedNavigationIndex,
        onDestinationSelected: (index) => _selectTab(visibleTabIndexes[index]),
        indicatorColor: _primaryBlue.withValues(alpha: 0.14),
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        destinations: visibleTabIndexes
            .map((index) => allDestinations[index])
            .toList(),
      ),
      body: Obx(() {
        final profileKey =
            '${_auth.selectedMember?['id'] ?? _auth.currentUser?.id ?? '0'}';
        return IndexedStack(
          index: _selectedTab,
          children: [
            _buildHomeTab(
              context,
              cardColor: cardColor,
              borderColor: borderColor,
              isDark: isDark,
            ),
            if (_visitedTabs.contains(1))
              PatientAppointmentsScreen(
                key: ValueKey('patient-visits-$profileKey'),
                embedded: true,
                onOpenDrawer: _openDrawer,
              )
            else
              const SizedBox.shrink(),
            if (_visitedTabs.contains(2))
              PatientMyDetailsScreen(
                key: ValueKey('patient-clinical-$profileKey'),
                embedded: true,
                onOpenDrawer: _openDrawer,
              )
            else
              const SizedBox.shrink(),
            if (_visitedTabs.contains(3))
              PatientPrescriptionsScreen(
                key: ValueKey('patient-meds-$profileKey'),
                embedded: true,
                onOpenDrawer: _openDrawer,
              )
            else
              const SizedBox.shrink(),
            if (_visitedTabs.contains(4))
              PatientPaymentsScreen(
                key: ValueKey('patient-payments-$profileKey'),
                embedded: true,
                onOpenDrawer: _openDrawer,
              )
            else
              const SizedBox.shrink(),
          ],
        );
      }),
    );
  }

  Widget _buildHomeTab(
    BuildContext context, {
    required Color cardColor,
    required Color borderColor,
    required bool isDark,
  }) {
    return Scaffold(
      backgroundColor: isDark
          ? Theme.of(context).scaffoldBackgroundColor
          : const Color(0xFFF8F9FD),
      appBar: AppBar(
        elevation: 0,
        backgroundColor: cardColor,
        foregroundColor: isDark ? Colors.white : Colors.black87,
        leadingWidth: AppLogoDrawerButton.barLeadingWidth,
        titleSpacing: AppLogoDrawerButton.barTitleSpacing,
        leading: AppLogoDrawerButton(onPressed: _openDrawer),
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
                            onPressed: () => _selectTab(2),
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
                            onPressed: () => _selectTab(1),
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
                          onTap: () => _selectTab(1),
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
              if (_auth.hasModuleAccess('timeline'))
                PatientVisitTimelineContent(
                  embedded: true,
                  reloadToken: _timelineReloadToken,
                  onAppointmentBooked: _loadDashboard,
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
        onTap: () => _selectTab(1),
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
