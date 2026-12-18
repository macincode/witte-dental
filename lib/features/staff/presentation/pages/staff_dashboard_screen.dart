import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../../core/constants/api_endpoints.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../../core/navigation/role_based_navigation.dart';
import '../../../../core/services/dio_service.dart';
import '../../../admin/presentation/pages/appointment_screen.dart';
import '../../../admin/presentation/pages/inquiries_screen.dart';
import '../../../admin/presentation/pages/patient_screen.dart';
import '../../../auth/presentation/controllers/auth_controller.dart';
import '../../../clinical_ops/presentation/pages/clinical_ops_screen.dart';
import '../../../payroll/payslip_screen.dart';
import '../../../phase2/presentation/widgets/witte_copilot_scanner_widgets.dart';
import '../../../shared/widgets/admin_bottom_nav.dart';
import '../../../shared/widgets/clinical_activity_timeline.dart';
// import '../../../shared/widgets/hospital_ui.dart';
import '../../../shared/widgets/role_based_drawer.dart';
import '../../../shared/widgets/theme_aware_app_bar.dart';

class StaffDashboardScreen extends StatefulWidget {
  const StaffDashboardScreen({super.key});

  @override
  State<StaffDashboardScreen> createState() => _StaffDashboardScreenState();
}

class _StaffDashboardScreenState extends State<StaffDashboardScreen> {
  static const Color _primaryBlue = Color(0xFF145BD9);

  final ApiServices _api = Get.find<ApiServices>();
  final AuthController _auth = Get.find<AuthController>();
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();

  int _selectedTab = 0;
  final Set<int> _visitedTabs = <int>{0};
  int _timelineReloadToken = 0;
  bool _isLoading = true;
  Map<String, dynamic> _stats = {};
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadDashboard();
  }

  void _openDrawer() {
    _scaffoldKey.currentState?.openDrawer();
  }

  List<_StaffBottomTabSpec> _buildStaffTabs(List<NavigationItem> navItems) {
    final tabs = <_StaffBottomTabSpec>[
      const _StaffBottomTabSpec(
        label: 'Home',
        icon: Icons.home_outlined,
        selectedIcon: Icons.home_rounded,
        route: AppConstants.staffDashboard,
      ),
    ];

    // Pick up to 4 role-permitted primary destinations so every staff category
    // gets an adaptive 4-5 tab BottomNavigationBar, while all remaining modules
    // stay neatly accessible from the Side Menu.
    const priorityOrder = [
      AppConstants.appointmentScreen,
      AppConstants.patientScreen,
      AppConstants.inquiryScreen,
      AppConstants.labCasesRoute,
      AppConstants.sterilizationLogsRoute,
      AppConstants.pharmacyScreen,
      AppConstants.inventoryScreen,
      AppConstants.billings,
      AppConstants.auditLogsRoute,
      AppConstants.payslipRoute,
    ];

    final navByRoute = {for (final item in navItems) item.route: item};
    for (final route in priorityOrder) {
      final item = navByRoute[route];
      if (item == null) continue;
      if (tabs.length >= 5) break;
      tabs.add(
        _StaffBottomTabSpec(
          label: _shortTabLabel(item),
          icon: item.icon,
          selectedIcon: item.icon,
          route: item.route,
        ),
      );
    }

    return tabs;
  }

  String _shortTabLabel(NavigationItem item) {
    switch (item.route) {
      case AppConstants.appointmentScreen:
        return 'Visits';
      case AppConstants.patientScreen:
        return 'Patients';
      case AppConstants.inquiryScreen:
        return 'Inquiries';
      case AppConstants.labCasesRoute:
        return 'Lab Cases';
      case AppConstants.sterilizationLogsRoute:
        return 'Sterilize';
      case AppConstants.pharmacyScreen:
        return 'Pharmacy';
      case AppConstants.inventoryScreen:
        return 'Inventory';
      case AppConstants.billings:
        return 'Accounts';
      case AppConstants.auditLogsRoute:
        return 'Audit';
      case AppConstants.payslipRoute:
        return 'Payslip';
      default:
        return item.title;
    }
  }

  Widget? _buildEmbeddedPageForRoute(String route) {
    switch (route) {
      case AppConstants.appointmentScreen:
        return AppointmentScreen(embedded: true, onOpenDrawer: _openDrawer);
      case AppConstants.patientScreen:
        return PatientScreen(embedded: true, onOpenDrawer: _openDrawer);
      case AppConstants.inquiryScreen:
        return InquiryScreen(embedded: true, onOpenDrawer: _openDrawer);
      case AppConstants.labCasesRoute:
        return ClinicalOpsScreen(
          module: 'lab_cases',
          embedded: true,
          onOpenDrawer: _openDrawer,
        );
      case AppConstants.sterilizationLogsRoute:
        return ClinicalOpsScreen(
          module: 'sterilization_logs',
          embedded: true,
          onOpenDrawer: _openDrawer,
        );
      case AppConstants.auditLogsRoute:
        return ClinicalOpsScreen(
          module: 'audit_logs',
          embedded: true,
          onOpenDrawer: _openDrawer,
        );
      case AppConstants.payslipRoute:
        return PayslipScreen(embedded: true, onOpenDrawer: _openDrawer);
      default:
        return null;
    }
  }

  Future<void> _loadDashboard() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final response = await _api.get(ApiEndpoints.roleBasedDashboard);
      final body = response.data;
      if (body is Map) {
        final rawStats =
            body['dashboard_stats'] ??
            (body['data'] is Map
                ? (body['data'] as Map)['dashboard_stats']
                : null);
        if (rawStats is Map) {
          setState(() => _stats = Map<String, dynamic>.from(rawStats));
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() => _error = 'Could not load dashboard metrics: $e');
      }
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
    final colorScheme = Theme.of(context).colorScheme;

    return Obx(() {
      final user = _auth.currentUser;
      final categoryName = _auth.staffCategoryName.isNotEmpty
          ? _auth.staffCategoryName
          : 'Staff Member';
      final hospitalName =
          _auth.currentHospital?['name']?.toString() ?? 'Active Branch';

      final navItems = RoleBasedNavigation.getNavigationItemsForUser(
        roleId: user?.roleId ?? AppConstants.roleIdStaff,
        staffCategoryId: _auth.effectiveStaffCategoryId,
        isOwner: _auth.isOwner,
        rolePermissions: user?.rolePermissions,
        staffPermissions: user?.permissions,
        isAdminStaff: _auth.isAdminStaff,
      ).where((item) => item.route != AppConstants.staffDashboard).toList();

      final tabs = _buildStaffTabs(navItems);
      final safeTabIndex = _selectedTab < tabs.length ? _selectedTab : 0;
      final allowAppointments = navItems.any(
        (i) =>
            i.route == AppConstants.appointmentScreen ||
            i.route == AppConstants.patientScreen,
      );

      return Scaffold(
        key: _scaffoldKey,
        drawer: const RoleBasedDrawer(),
        floatingActionButton: const FloatingCopilotFab(
          circular: true,
          dockAware: true,
          label: 'Ask AI',
        ),
        bottomNavigationBar: tabs.length >= 2
            ? HospitalBottomNavBar(
                selectedIndex: safeTabIndex,
                onDestinationSelected: (idx) {
                  if (idx == 0) {
                    setState(() {
                      _selectedTab = 0;
                      _visitedTabs.add(0);
                    });
                    return;
                  }
                  final targetRoute = tabs[idx].route;
                  if (_buildEmbeddedPageForRoute(targetRoute) != null) {
                    setState(() {
                      _selectedTab = idx;
                      _visitedTabs.add(idx);
                    });
                  } else {
                    Get.toNamed(targetRoute);
                  }
                },
                destinations: tabs
                    .map(
                      (t) => NavigationDestination(
                        icon: Icon(t.icon),
                        selectedIcon: Icon(t.selectedIcon),
                        label: t.label,
                      ),
                    )
                    .toList(),
              )
            : null,
        body: Column(
          children: [
            Expanded(
              child: HospitalAnimatedTabStack(
                index: safeTabIndex,
                children: List.generate(tabs.length, (index) {
                  if (index == 0) {
                    return _buildHomeTab(
                      context,
                      colorScheme: colorScheme,
                      userName: user?.name ?? 'Team Member',
                      categoryName: categoryName,
                      hospitalName: hospitalName,
                      allowAppointments: allowAppointments,
                    );
                  }
                  if (!_visitedTabs.contains(index)) {
                    return const SizedBox.shrink();
                  }
                  return _buildEmbeddedPageForRoute(tabs[index].route) ??
                      const SizedBox.shrink();
                }),
              ),
            ),
            const WitteScannerBottomDockBar(),
          ],
        ),
      );
    });
  }

  Widget _buildHomeTab(
    BuildContext context, {
    required ColorScheme colorScheme,
    required String userName,
    required String categoryName,
    required String hospitalName,
    required bool allowAppointments,
  }) {
    return Scaffold(
      appBar: AppBar(
        leadingWidth: AppLogoDrawerButton.barLeadingWidth,
        titleSpacing: AppLogoDrawerButton.barTitleSpacing,
        leading: AppLogoDrawerButton(onPressed: _openDrawer),
        title: const Text('Staff Workspace'),
        actions: const [
          AppBarNotificationButton(),
          // Preserved Refresh action for reuse:
          // IconButton(
          //   tooltip: 'Refresh',
          //   icon: const Icon(Icons.refresh),
          //   onPressed: _loadDashboard,
          // ),
          SizedBox(width: 12),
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
                    'Welcome, $userName',
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.2),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          categoryName,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.16),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.local_hospital_outlined,
                              size: 13,
                              color: Colors.white,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              hospitalName,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 12,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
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
            else if (_error != null)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Text(
                  _error!,
                  style: TextStyle(color: colorScheme.error),
                ),
              )
            else if (_stats.isNotEmpty) ...[
              Text(
                'Department Overview',
                style: Theme.of(context).textTheme.titleMedium
                    ?.copyWith(fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: _stats.entries
                    .where((e) => e.value is num || e.value is String)
                    .map(
                      (e) => SizedBox(
                        width: (MediaQuery.of(context).size.width - 40) / 2,
                        child: Card(
                          child: Padding(
                            padding: const EdgeInsets.all(12),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  e.value.toString(),
                                  style: const TextStyle(
                                    fontSize: 20,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  e.key.replaceAll('_', ' ').toUpperCase(),
                                  style: Theme.of(context).textTheme.labelSmall,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    )
                    .toList(),
              ),
              const SizedBox(height: 16),
            ],
            if (_auth.hasModuleAccess('timeline'))
              ClinicalActivityTimeline(
                mode: ClinicalTimelineMode.staff,
                title: 'Clinic Operations Timeline',
                subtitle: 'Live patient visits, lab cases, sterilization & audit activity',
                allowAppointments: allowAppointments,
                reloadToken: _timelineReloadToken,
              ),
          ],
        ),
      ),
    );
  }
}

class _StaffBottomTabSpec {
  const _StaffBottomTabSpec({
    required this.label,
    required this.icon,
    required this.selectedIcon,
    required this.route,
  });

  final String label;
  final IconData icon;
  final IconData selectedIcon;
  final String route;
}
