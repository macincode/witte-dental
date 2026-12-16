import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';

import '../../core/constants/api_endpoints.dart';
import '../../core/services/dio_service.dart';
import '../admin/presentation/pages/patient_screen.dart';
import '../auth/presentation/controllers/auth_controller.dart';
import '../clinical_ops/presentation/pages/clinical_ops_screen.dart';
import '../phase2/presentation/widgets/witte_copilot_scanner_widgets.dart';
import '../shared/widgets/clinical_activity_timeline.dart';
import '../shared/widgets/hospital_ui.dart';
import '../shared/widgets/role_based_drawer.dart';
import 'doctor_appointments_screen.dart';
import 'doctor_earnings_screen.dart';

class DoctorDashboard extends StatefulWidget {
  const DoctorDashboard({super.key});

  @override
  State<DoctorDashboard> createState() => _DoctorDashboardState();
}

class _DoctorDashboardState extends State<DoctorDashboard> {
  static const Color _primaryBlue = Color(0xFF145BD9);

  final ApiServices _api = Get.find<ApiServices>();
  final AuthController _auth = Get.find<AuthController>();
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();

  int _selectedTab = 0;
  final Set<int> _visitedTabs = <int>{0};
  int _timelineReloadToken = 0;
  bool _isLoading = true;
  Map<String, dynamic> _stats = {};
  List<Map<String, dynamic>> _todayAppointments = [];

  @override
  void initState() {
    super.initState();
    _loadDashboard();
  }

  void _selectTab(int index) {
    if (!_canAccessTab(index)) return;
    setState(() {
      _selectedTab = index;
      _visitedTabs.add(index);
    });
  }

  bool _canAccessTab(int index) {
    const modules = [
      'dashboard',
      'appointments',
      'patients',
      'lab-cases',
      'accounts',
    ];
    return index >= 0 &&
        index < modules.length &&
        (index == 0 || _auth.hasModuleAccess(modules[index]));
  }

  void _openDrawer() {
    _scaffoldKey.currentState?.openDrawer();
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
              .map(Map<String, dynamic>.from)
              .toList();
        } else {
          _todayAppointments = [];
        }
      }
    } catch (_) {
      // Fall back to cached user info gracefully
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
          _timelineReloadToken++;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    const allDestinations = <NavigationDestination>[
      NavigationDestination(
        icon: Icon(Icons.home_outlined),
        selectedIcon: Icon(Icons.home_rounded, color: _primaryBlue),
        label: 'Home',
      ),
      NavigationDestination(
        icon: Icon(Icons.calendar_today_outlined),
        selectedIcon: Icon(Icons.calendar_today_rounded, color: _primaryBlue),
        label: 'Schedule',
      ),
      NavigationDestination(
        icon: Icon(Icons.groups_outlined),
        selectedIcon: Icon(Icons.groups_rounded, color: _primaryBlue),
        label: 'Patients',
      ),
      NavigationDestination(
        icon: Icon(Icons.biotech_outlined),
        selectedIcon: Icon(Icons.biotech_rounded, color: _primaryBlue),
        label: 'Lab Cases',
      ),
      NavigationDestination(
        icon: Icon(Icons.monetization_on_outlined),
        selectedIcon: Icon(Icons.monetization_on_rounded, color: _primaryBlue),
        label: 'Earnings',
      ),
    ];
    final visibleTabIndexes = List<int>.generate(
      5,
      (index) => index,
    ).where(_canAccessTab).toList();
    final selectedNavigationIndex = visibleTabIndexes.indexOf(_selectedTab);

    return Scaffold(
      key: _scaffoldKey,
      drawer: const RoleBasedDrawer(),
      floatingActionButton: const Padding(
        padding: EdgeInsets.only(bottom: 84),
        child: FloatingCopilotFab(compact: true),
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
      body: Column(
        children: [
          Expanded(
            child: IndexedStack(
              index: _selectedTab,
              children: [
                _buildHomeTab(context),
                if (_visitedTabs.contains(1))
                  DoctorAppointmentsScreen(
                    embedded: true,
                    onOpenDrawer: _openDrawer,
                  )
                else
                  const SizedBox.shrink(),
                if (_visitedTabs.contains(2))
                  PatientScreen(embedded: true, onOpenDrawer: _openDrawer)
                else
                  const SizedBox.shrink(),
                if (_visitedTabs.contains(3))
                  ClinicalOpsScreen(
                    module: 'lab_cases',
                    embedded: true,
                    onOpenDrawer: _openDrawer,
                  )
                else
                  const SizedBox.shrink(),
                if (_visitedTabs.contains(4))
                  DoctorEarningsScreen(
                    embedded: true,
                    onOpenDrawer: _openDrawer,
                  )
                else
                  const SizedBox.shrink(),
              ],
            ),
          ),
          const WitteScannerBottomDockBar(),
        ],
      ),
    );
  }

  Widget _buildHomeTab(BuildContext context) {
    final user = _auth.currentUser;

    return Scaffold(
      appBar: AppBar(
        leadingWidth: AppLogoDrawerButton.barLeadingWidth,
        titleSpacing: AppLogoDrawerButton.barTitleSpacing,
        leading: AppLogoDrawerButton(onPressed: _openDrawer),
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
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
          children: [
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(20),
                gradient: const LinearGradient(
                  colors: [_primaryBlue, Color(0xFF0EA5E9)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${'welcome'.tr}, Dr. ${user?.name ?? 'Doctor'}',
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    _auth.currentHospital?['name']?.toString() ??
                        user?.email ??
                        '',
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.9),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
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
                      label: "Today's Visits",
                      value:
                          (_stats['today_appointments'] ??
                                  _todayAppointments.length)
                              .toString(),
                      icon: Icons.event_available,
                      onTap: () => _selectTab(1),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _DoctorMetricCard(
                      label: 'Total Patients',
                      value: (_stats['total_patients'] ?? '-').toString(),
                      icon: Icons.people_outline,
                      onTap: () => _selectTab(2),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              if (_auth.hasModuleAccess('timeline'))
                ClinicalActivityTimeline(
                  mode: ClinicalTimelineMode.doctor,
                  doctorId: user?.id,
                  title: 'Consultation Timeline',
                  subtitle:
                      'Chronological patient visits with inline status actions',
                  reloadToken: _timelineReloadToken,
                  onAppointmentUpdated: _loadDashboard,
                ),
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
