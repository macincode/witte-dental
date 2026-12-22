import 'dart:async' show unawaited;

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';

import '../../../../core/constants/api_endpoints.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../../core/controllers/theme_controller.dart';
import '../../../../core/navigation/role_based_navigation.dart';
import '../../../../core/services/dio_service.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/haptic_utils.dart';
import '../../../admin/presentation/pages/appointment_screen.dart';
import '../../../admin/presentation/pages/inquiries_screen.dart';
import '../../../admin/presentation/pages/patient_screen.dart';
import '../../../auth/presentation/controllers/auth_controller.dart';
import '../../../clinical_ops/presentation/pages/clinical_ops_screen.dart';
import '../../../payroll/payslip_screen.dart';
import '../../../phase2/presentation/widgets/witte_copilot_scanner_widgets.dart';
import '../../../settings/profile_security_screen.dart';
import '../../../shared/widgets/admin_bottom_nav.dart';
import '../../../shared/widgets/app_avatar.dart';
import '../../../shared/widgets/clinical_activity_timeline.dart';
import '../../../shared/widgets/hospital_ui.dart';
import '../../../shared/widgets/role_based_drawer.dart';
import '../../../shared/widgets/theme_aware_app_bar.dart';
import '../../../tour/data/role_tour_definitions.dart';
import '../../../tour/services/app_tour_service.dart';
import '../../../tour/widgets/app_tour_overlay.dart';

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
  Worker? _hospitalWorker;
  Worker? _tourReplayWorker;
  bool _autoTourChecked = false;

  final GlobalKey _tourDrawerKey = GlobalKey();
  final GlobalKey _tourDrawerHeaderKey = GlobalKey();
  final GlobalKey _tourDrawerMenuKey = GlobalKey();
  final GlobalKey _tourBottomNavKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    _hospitalWorker = ever(_auth.hospitalSwitchVersion, (_) {
      if (mounted) unawaited(_loadDashboard());
    });
    _tourReplayWorker = ever(AppTourService.replayNonce, (_) {
      if (mounted) unawaited(_startTour(markCompleted: true));
    });
    _loadDashboard();
  }

  @override
  void dispose() {
    _hospitalWorker?.dispose();
    _tourReplayWorker?.dispose();
    super.dispose();
  }

  Future<void> _maybeStartTour() async {
    if (!mounted || _isLoading) return;
    final pendingReplay = AppTourService.consumePendingReplay(_auth);
    if (!pendingReplay) {
      if (_autoTourChecked) return;
      _autoTourChecked = true;
      if (!AppTourService.shouldAutoStart(_auth)) return;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && (ModalRoute.of(context)?.isCurrent ?? true)) {
        unawaited(_startTour(markCompleted: true));
      }
    });
  }

  Future<void> _openDrawerForTour() async {
    final state = _scaffoldKey.currentState;
    if (state == null || state.isDrawerOpen) return;
    state.openDrawer();
    await Future<void>.delayed(const Duration(milliseconds: 280));
  }

  Future<void> _closeDrawerForTour() async {
    final state = _scaffoldKey.currentState;
    if (state == null || !state.isDrawerOpen) return;
    state.closeDrawer();
    await Future<void>.delayed(const Duration(milliseconds: 240));
  }

  Future<void> _startTour({required bool markCompleted}) async {
    if (!mounted || AppTourService.isTourActive) return;
    if (_selectedTab != 0) {
      setState(() => _selectedTab = 0);
      await WidgetsBinding.instance.endOfFrame;
      if (!mounted) return;
    }
    final user = _auth.currentUser;
    final categoryName = _auth.staffCategoryName.isNotEmpty
        ? _auth.staffCategoryName
        : 'Staff Member';
    final navItems = RoleBasedNavigation.getNavigationItemsForUser(
      roleId: user?.roleId ?? AppConstants.roleIdStaff,
      staffCategoryId: _auth.effectiveStaffCategoryId,
      isOwner: _auth.isOwner,
      rolePermissions: user?.rolePermissions,
      staffPermissions: user?.permissions,
      isAdminStaff: _auth.isAdminStaff,
    ).where((item) => item.route != AppConstants.staffDashboard).toList();
    final visibleTabs = _buildStaffTabs(navItems)
        .map((t) => (label: t.label, route: t.route))
        .toList();

    final steps = RoleTourDefinitions.staffSteps(
      categoryName: categoryName,
      visibleTabs: visibleTabs,
      drawerButtonKey: _tourDrawerKey,
      drawerHeaderKey: _tourDrawerHeaderKey,
      drawerMenuKey: _tourDrawerMenuKey,
      bottomNavKey: _tourBottomNavKey,
      openDrawer: _openDrawerForTour,
      closeDrawer: _closeDrawerForTour,
    );
    await AppTourOverlay.show(
      context,
      tourKey: AppTourService.tourKeyFor(_auth),
      steps: steps,
      markCompletedOnClose: markCompleted,
      onClose: _closeDrawerForTour,
    );
  }

  bool _isPureDark(BuildContext context) {
    if (Get.isRegistered<ThemeController>() &&
        Get.find<ThemeController>().isPureDark) {
      return true;
    }
    return Theme.of(context).scaffoldBackgroundColor ==
        AppTheme.pureDarkBackgroundColor;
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

    // Pick up to 3 role-permitted primary destinations and pin Profile as the
    // final tab so every staff category gets an adaptive 2-5 tab
    // BottomNavigationBar, while remaining modules stay in the Side Menu.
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
      if (tabs.length >= 4) break;
      final icons = _tabIconPair(item);
      tabs.add(
        _StaffBottomTabSpec(
          label: _shortTabLabel(item),
          icon: icons.icon,
          selectedIcon: icons.selectedIcon,
          route: item.route,
        ),
      );
    }

    tabs.add(
      const _StaffBottomTabSpec(
        label: 'Profile',
        icon: Icons.person_outline_rounded,
        selectedIcon: Icons.person_rounded,
        route: AppConstants.profileSecurityRoute,
      ),
    );

    return tabs;
  }

  ({IconData icon, IconData selectedIcon}) _tabIconPair(NavigationItem item) {
    switch (item.route) {
      case AppConstants.appointmentScreen:
        return (
          icon: Icons.calendar_today_outlined,
          selectedIcon: Icons.calendar_today_rounded,
        );
      case AppConstants.patientScreen:
        return (
          icon: Icons.groups_outlined,
          selectedIcon: Icons.groups_rounded,
        );
      case AppConstants.inquiryScreen:
        return (
          icon: Icons.all_inbox_outlined,
          selectedIcon: Icons.all_inbox_rounded,
        );
      case AppConstants.labCasesRoute:
        return (
          icon: Icons.biotech_outlined,
          selectedIcon: Icons.biotech_rounded,
        );
      case AppConstants.sterilizationLogsRoute:
        return (
          icon: Icons.cleaning_services_outlined,
          selectedIcon: Icons.cleaning_services_rounded,
        );
      case AppConstants.pharmacyScreen:
        return (
          icon: Icons.local_pharmacy_outlined,
          selectedIcon: Icons.local_pharmacy_rounded,
        );
      case AppConstants.inventoryScreen:
        return (
          icon: Icons.inventory_2_outlined,
          selectedIcon: Icons.inventory_2_rounded,
        );
      case AppConstants.billings:
        return (
          icon: Icons.account_balance_wallet_outlined,
          selectedIcon: Icons.account_balance_wallet_rounded,
        );
      case AppConstants.auditLogsRoute:
        return (
          icon: Icons.fact_check_outlined,
          selectedIcon: Icons.fact_check_rounded,
        );
      case AppConstants.payslipRoute:
        return (
          icon: Icons.receipt_long_outlined,
          selectedIcon: Icons.receipt_long_rounded,
        );
      default:
        return (icon: item.icon, selectedIcon: item.icon);
    }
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
      case AppConstants.profileSecurityRoute:
        return 'Profile';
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
      case AppConstants.profileSecurityRoute:
        return ProfileSecurityScreen(embedded: true, onOpenDrawer: _openDrawer);
      default:
        return null;
    }
  }

  void _navigateToRoute(String route, List<_StaffBottomTabSpec> tabs) {
    HapticUtils.selection();
    final tabIdx = tabs.indexWhere((t) => t.route == route);
    if (tabIdx > 0 && _buildEmbeddedPageForRoute(route) != null) {
      setState(() {
        _selectedTab = tabIdx;
        _visitedTabs.add(tabIdx);
      });
      return;
    }
    Get.toNamed(route);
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
        unawaited(_maybeStartTour());
      }
    }
  }

  @override
  Widget build(BuildContext context) {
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
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        drawer: RoleBasedDrawer(
          tourHeaderKey: _tourDrawerHeaderKey,
          tourMenuKey: _tourDrawerMenuKey,
        ),
        floatingActionButton: const FloatingCopilotFab(
          circular: true,
          dockAware: true,
          label: 'Ask AI',
        ),
        bottomNavigationBar: tabs.length >= 2
            ? KeyedSubtree(
                key: _tourBottomNavKey,
                child: HospitalBottomNavBar(
                  selectedIndex: safeTabIndex,
                  onDestinationSelected: (idx) {
                    HapticUtils.selection();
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
                ),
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
                      userName: user?.name ?? 'Team Member',
                      categoryName: categoryName,
                      hospitalName: hospitalName,
                      navItems: navItems,
                      tabs: tabs,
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
    required String userName,
    required String categoryName,
    required String hospitalName,
    required List<NavigationItem> navItems,
    required List<_StaffBottomTabSpec> tabs,
    required bool allowAppointments,
  }) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final pureDark = _isPureDark(context);
    final cardColor = pureDark ? AppTheme.pureDarkSurfaceColor : scheme.surface;
    final tileBg = pureDark
        ? AppTheme.pureDarkContainerHigh
        : scheme.surfaceContainerHighest.withValues(
            alpha: isDark ? 0.38 : 0.45,
          );
    final borderColor = pureDark
        ? AppTheme.pureDarkBorderColor
        : scheme.outlineVariant;

    final navRoutes = {for (final item in navItems) item.route};
    final statEntries = _stats.entries
        .where((e) => e.value is num || e.value is String)
        .toList();

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        backgroundColor: cardColor,
        surfaceTintColor: Colors.transparent,
        leadingWidth: AppLogoDrawerButton.barLeadingWidth,
        titleSpacing: AppLogoDrawerButton.barTitleSpacing,
        leading: KeyedSubtree(
          key: _tourDrawerKey,
          child: AppLogoDrawerButton(onPressed: _openDrawer),
        ),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Staff Workspace',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 1),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 6,
                  height: 6,
                  decoration: const BoxDecoration(
                    color: AppTheme.successColor,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 5),
                Flexible(
                  child: Text(
                    hospitalName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                      fontWeight: FontWeight.w600,
                      fontSize: 11,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Divider(
            height: 1,
            thickness: 0.8,
            color: borderColor.withValues(alpha: 0.65),
          ),
        ),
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
        color: scheme.primary,
        onRefresh: _loadDashboard,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(
            parent: BouncingScrollPhysics(),
          ),
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 108),
          children: [
            _buildHeroCard(
              context,
              userName: userName,
              categoryName: categoryName,
              hospitalName: hospitalName,
              navRoutes: navRoutes,
              tabs: tabs,
              isDark: isDark,
              pureDark: pureDark,
            ),
            const SizedBox(height: 16),
            if (_isLoading)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 28),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (_error != null)
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: cardColor,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: scheme.error.withValues(alpha: 0.4),
                  ),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.error_outline_rounded,
                      color: scheme.error,
                      size: 20,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        _error!,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: scheme.error,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    TextButton(
                      onPressed: _loadDashboard,
                      child: const Text('Retry'),
                    ),
                  ],
                ),
              )
            else if (statEntries.isNotEmpty) ...[
              const HospitalSectionHeader(
                title: 'Department Overview',
                subtitle: 'Live clinic metrics for your active branch',
              ),
              const SizedBox(height: 10),
              _buildMetricsGrid(
                context,
                statEntries: statEntries,
                navRoutes: navRoutes,
                tabs: tabs,
                cardColor: cardColor,
                borderColor: borderColor,
                pureDark: pureDark,
              ),
            ],
            const SizedBox(height: 18),
            _buildShortcutsSection(
              context,
              navItems: navItems,
              navRoutes: navRoutes,
              tabs: tabs,
              tileBg: tileBg,
              borderColor: borderColor,
              pureDark: pureDark,
            ),
            if (_auth.hasModuleAccess('timeline')) ...[
              const SizedBox(height: 20),
              ClinicalActivityTimeline(
                mode: ClinicalTimelineMode.staff,
                title: 'Clinic Operations Timeline',
                subtitle:
                    'Live patient visits, lab cases, sterilization & audit activity',
                allowAppointments: allowAppointments,
                reloadToken: _timelineReloadToken,
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildHeroCard(
    BuildContext context, {
    required String userName,
    required String categoryName,
    required String hospitalName,
    required Set<String> navRoutes,
    required List<_StaffBottomTabSpec> tabs,
    required bool isDark,
    required bool pureDark,
  }) {
    final theme = Theme.of(context);
    final todayLabel = DateFormat('EEE, d MMM yyyy').format(DateTime.now());
    final cleanName = userName.trim().isNotEmpty
        ? userName.trim()
        : 'Team Member';

    final primaryAction = navRoutes.contains(AppConstants.chairsideQueueRoute)
        ? (
            label: 'Chair Queue',
            icon: Icons.queue_play_next_rounded,
            route: AppConstants.chairsideQueueRoute,
          )
        : navRoutes.contains(AppConstants.appointmentScreen)
        ? (
            label: 'Visits',
            icon: Icons.calendar_today_rounded,
            route: AppConstants.appointmentScreen,
          )
        : null;

    final secondaryAction = navRoutes.contains(AppConstants.inquiryScreen)
        ? (
            label: 'Inquiries',
            icon: Icons.support_agent_rounded,
            route: AppConstants.inquiryScreen,
          )
        : navRoutes.contains(AppConstants.flyingRosterRoute)
        ? (
            label: 'Shift Clock',
            icon: Icons.fingerprint_rounded,
            route: AppConstants.flyingRosterRoute,
          )
        : navRoutes.contains(AppConstants.patientScreen)
        ? (
            label: 'Patients',
            icon: Icons.groups_rounded,
            route: AppConstants.patientScreen,
          )
        : navRoutes.contains(AppConstants.labCasesRoute)
        ? (
            label: 'Lab Cases',
            icon: Icons.biotech_rounded,
            route: AppConstants.labCasesRoute,
          )
        : navRoutes.contains(AppConstants.sterilizationLogsRoute)
        ? (
            label: 'Sterilize',
            icon: Icons.cleaning_services_rounded,
            route: AppConstants.sterilizationLogsRoute,
          )
        : navRoutes.contains(AppConstants.pharmacyScreen)
        ? (
            label: 'Pharmacy',
            icon: Icons.local_pharmacy_outlined,
            route: AppConstants.pharmacyScreen,
          )
        : null;

    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        gradient: LinearGradient(
          colors: pureDark
              ? const [Color(0xFF0F213E), Color(0xFF091426)]
              : isDark
              ? const [Color(0xFF162B4D), Color(0xFF0F1F38)]
              : const [_primaryBlue, Color(0xFF0EA5E9)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        border: Border.all(
          color: pureDark
              ? AppTheme.pureDarkBorderColor
              : Colors.white.withValues(alpha: isDark ? 0.14 : 0.16),
        ),
      ),
      child: Stack(
        children: [
          Positioned(
            right: -24,
            top: -28,
            child: Container(
              width: 118,
              height: 118,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.white.withValues(alpha: pureDark ? 0.04 : 0.09),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 9,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.18),
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.22),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.badge_outlined,
                            size: 12,
                            color: Colors.white,
                          ),
                          const SizedBox(width: 5),
                          Text(
                            categoryName.toUpperCase(),
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 10,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 0.6,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        todayLabel,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.end,
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.86),
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    AppAvatar(
                      imageUrl: _auth.activeProfileImage,
                      name: cleanName,
                      size: 46,
                      enablePreview: true,
                      backgroundColor: Colors.white.withValues(alpha: 0.2),
                      foregroundColor: Colors.white,
                      borderColor: Colors.white.withValues(alpha: 0.4),
                      borderWidth: 1.5,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Welcome, $cleanName',
                            style: theme.textTheme.titleLarge?.copyWith(
                              fontWeight: FontWeight.w800,
                              color: Colors.white,
                              letterSpacing: -0.3,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Row(
                            children: [
                              Icon(
                                Icons.local_hospital_outlined,
                                size: 14,
                                color: Colors.white.withValues(alpha: 0.85),
                              ),
                              const SizedBox(width: 5),
                              Expanded(
                                child: Text(
                                  hospitalName,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: Colors.white.withValues(alpha: 0.88),
                                    fontSize: 13,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                if (primaryAction != null || secondaryAction != null) ...[
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      if (primaryAction != null)
                        Expanded(
                          child: FilledButton.icon(
                            onPressed: () =>
                                _navigateToRoute(primaryAction.route, tabs),
                            style: FilledButton.styleFrom(
                              backgroundColor: Colors.white,
                              foregroundColor: const Color(0xFF0F172A),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 11,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                            icon: Icon(primaryAction.icon, size: 16),
                            label: Text(
                              primaryAction.label,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 12.5,
                              ),
                            ),
                          ),
                        ),
                      if (primaryAction != null && secondaryAction != null)
                        const SizedBox(width: 10),
                      if (secondaryAction != null)
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: () =>
                                _navigateToRoute(secondaryAction.route, tabs),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: Colors.white,
                              side: BorderSide(
                                color: Colors.white.withValues(alpha: 0.45),
                              ),
                              backgroundColor: Colors.white.withValues(
                                alpha: 0.12,
                              ),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 11,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                            icon: Icon(secondaryAction.icon, size: 16),
                            label: Text(
                              secondaryAction.label,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 12.5,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  ({IconData icon, Color accent, String? route}) _metaForStatKey(
    String rawKey,
    ColorScheme scheme,
    Set<String> navRoutes,
  ) {
    final k = rawKey.toLowerCase();
    if (k.contains('appointment') || k.contains('visit')) {
      return (
        icon: Icons.event_available_rounded,
        accent: scheme.primary,
        route: navRoutes.contains(AppConstants.appointmentScreen)
            ? AppConstants.appointmentScreen
            : null,
      );
    }
    if (k.contains('patient')) {
      return (
        icon: Icons.people_alt_rounded,
        accent: AppTheme.tealAccent,
        route: navRoutes.contains(AppConstants.patientScreen)
            ? AppConstants.patientScreen
            : null,
      );
    }
    if (k.contains('inquir') || k.contains('pending')) {
      return (
        icon: Icons.support_agent_rounded,
        accent: AppTheme.warningColor,
        route: navRoutes.contains(AppConstants.inquiryScreen)
            ? AppConstants.inquiryScreen
            : null,
      );
    }
    if (k.contains('lab') || k.contains('steril') || k.contains('ops')) {
      return (
        icon: Icons.biotech_rounded,
        accent: AppTheme.tertiaryColor,
        route: navRoutes.contains(AppConstants.labCasesRoute)
            ? AppConstants.labCasesRoute
            : null,
      );
    }
    if (k.contains('revenue') ||
        k.contains('bill') ||
        k.contains('collection')) {
      return (
        icon: Icons.payments_outlined,
        accent: AppTheme.successColor,
        route: navRoutes.contains(AppConstants.billings)
            ? AppConstants.billings
            : null,
      );
    }
    return (icon: Icons.insights_rounded, accent: scheme.primary, route: null);
  }

  Widget _buildMetricsGrid(
    BuildContext context, {
    required List<MapEntry<String, dynamic>> statEntries,
    required Set<String> navRoutes,
    required List<_StaffBottomTabSpec> tabs,
    required Color cardColor,
    required Color borderColor,
    required bool pureDark,
  }) {
    final scheme = Theme.of(context).colorScheme;
    final rows = <Widget>[];
    for (var i = 0; i < statEntries.length; i += 2) {
      final left = statEntries[i];
      final right = i + 1 < statEntries.length ? statEntries[i + 1] : null;
      final leftMeta = _metaForStatKey(left.key, scheme, navRoutes);
      final rightMeta = right != null
          ? _metaForStatKey(right.key, scheme, navRoutes)
          : null;

      rows.add(
        Row(
          children: [
            Expanded(
              child: _StaffMetricCard(
                label: _formatStatLabel(left.key),
                value: left.value.toString(),
                icon: leftMeta.icon,
                accent: leftMeta.accent,
                cardColor: cardColor,
                borderColor: borderColor,
                pureDark: pureDark,
                onTap: leftMeta.route != null
                    ? () => _navigateToRoute(leftMeta.route!, tabs)
                    : null,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: right != null && rightMeta != null
                  ? _StaffMetricCard(
                      label: _formatStatLabel(right.key),
                      value: right.value.toString(),
                      icon: rightMeta.icon,
                      accent: rightMeta.accent,
                      cardColor: cardColor,
                      borderColor: borderColor,
                      pureDark: pureDark,
                      onTap: rightMeta.route != null
                          ? () => _navigateToRoute(rightMeta.route!, tabs)
                          : null,
                    )
                  : const SizedBox.shrink(),
            ),
          ],
        ),
      );
      if (i + 2 < statEntries.length) {
        rows.add(const SizedBox(height: 10));
      }
    }
    return Column(children: rows);
  }

  String _formatStatLabel(String rawKey) {
    final words = rawKey
        .split('_')
        .where((w) => w.isNotEmpty)
        .map((w) => '${w[0].toUpperCase()}${w.substring(1).toLowerCase()}');
    return words.join(' ');
  }

  Widget _buildShortcutsSection(
    BuildContext context, {
    required List<NavigationItem> navItems,
    required Set<String> navRoutes,
    required List<_StaffBottomTabSpec> tabs,
    required Color tileBg,
    required Color borderColor,
    required bool pureDark,
  }) {
    final scheme = Theme.of(context).colorScheme;
    final candidates = <_StaffShortcut>[
      if (navRoutes.contains(AppConstants.chairsideQueueRoute))
        _StaffShortcut(
          label: 'Chair Queue',
          icon: Icons.queue_play_next_rounded,
          color: scheme.primary,
          route: AppConstants.chairsideQueueRoute,
        ),
      if (navRoutes.contains(AppConstants.flyingRosterRoute))
        const _StaffShortcut(
          label: 'Shift Clock',
          icon: Icons.fingerprint_rounded,
          color: AppTheme.tertiaryColor,
          route: AppConstants.flyingRosterRoute,
        ),
      if (navRoutes.contains(AppConstants.waitlistRoute))
        const _StaffShortcut(
          label: 'Waitlist',
          icon: Icons.hourglass_top_rounded,
          color: AppTheme.warningColor,
          route: AppConstants.waitlistRoute,
        ),
      if (navRoutes.contains(AppConstants.teleDentistryRoute))
        const _StaffShortcut(
          label: 'Tele-Care',
          icon: Icons.videocam_rounded,
          color: AppTheme.tealAccent,
          route: AppConstants.teleDentistryRoute,
        ),
      if (navRoutes.contains(AppConstants.specialtyVitalsRoute))
        const _StaffShortcut(
          label: 'Vitals',
          icon: Icons.monitor_heart_rounded,
          color: AppTheme.errorColor,
          route: AppConstants.specialtyVitalsRoute,
        ),
      if (navRoutes.contains(AppConstants.supplyChainRoute))
        const _StaffShortcut(
          label: 'Supply FEFO',
          icon: Icons.local_shipping_outlined,
          color: Color(0xFF0EA5E9),
          route: AppConstants.supplyChainRoute,
        ),
      if (navRoutes.contains(AppConstants.referralsRoute))
        const _StaffShortcut(
          label: 'Referrals',
          icon: Icons.swap_horiz_rounded,
          color: AppTheme.tertiaryColor,
          route: AppConstants.referralsRoute,
        ),
      if (navRoutes.contains(AppConstants.labCasesRoute))
        const _StaffShortcut(
          label: 'Lab Cases',
          icon: Icons.biotech_rounded,
          color: AppTheme.tealAccent,
          route: AppConstants.labCasesRoute,
        ),
      if (navRoutes.contains(AppConstants.sterilizationLogsRoute))
        const _StaffShortcut(
          label: 'Sterilize',
          icon: Icons.cleaning_services_rounded,
          color: AppTheme.successColor,
          route: AppConstants.sterilizationLogsRoute,
        ),
      if (navRoutes.contains(AppConstants.pharmacyScreen))
        const _StaffShortcut(
          label: 'Pharmacy',
          icon: Icons.local_pharmacy_outlined,
          color: AppTheme.tealAccent,
          route: AppConstants.pharmacyScreen,
        ),
      if (navRoutes.contains(AppConstants.inventoryScreen))
        const _StaffShortcut(
          label: 'Inventory',
          icon: Icons.inventory_2_outlined,
          color: AppTheme.warningColor,
          route: AppConstants.inventoryScreen,
        ),
      if (navRoutes.contains(AppConstants.payslipRoute))
        const _StaffShortcut(
          label: 'My Payslip',
          icon: Icons.receipt_long_rounded,
          color: AppTheme.successColor,
          route: AppConstants.payslipRoute,
        ),
    ];

    if (candidates.isEmpty && navItems.isEmpty) {
      return const SizedBox.shrink();
    }

    final shortcuts =
        (candidates.isNotEmpty
                ? candidates
                : navItems.map(
                    (i) => _StaffShortcut(
                      label: _shortTabLabel(i),
                      icon: i.icon,
                      color: scheme.primary,
                      route: i.route,
                    ),
                  ))
            .take(6)
            .toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const HospitalSectionHeader(
          title: 'Workspace Shortcuts',
          subtitle: 'Quick access to your daily workflows',
        ),
        const SizedBox(height: 10),
        SizedBox(
          height: 92,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: shortcuts.length,
            separatorBuilder: (_, __) => const SizedBox(width: 10),
            itemBuilder: (_, idx) {
              final s = shortcuts[idx];
              return SizedBox(
                width: 88,
                child: Material(
                  color: tileBg,
                  borderRadius: BorderRadius.circular(16),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: () => _navigateToRoute(s.route, tabs),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: borderColor),
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Container(
                            width: 34,
                            height: 34,
                            decoration: BoxDecoration(
                              color: s.color.withValues(
                                alpha: pureDark ? 0.22 : 0.12,
                              ),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Icon(s.icon, size: 18, color: s.color),
                          ),
                          const SizedBox(height: 7),
                          Text(
                            s.label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            textAlign: TextAlign.center,
                            style: Theme.of(context).textTheme.labelSmall
                                ?.copyWith(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 11,
                                ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

class _StaffMetricCard extends StatelessWidget {
  const _StaffMetricCard({
    required this.label,
    required this.value,
    required this.icon,
    required this.accent,
    required this.cardColor,
    required this.borderColor,
    required this.pureDark,
    this.onTap,
  });

  final String label;
  final String value;
  final IconData icon;
  final Color accent;
  final Color cardColor;
  final Color borderColor;
  final bool pureDark;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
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
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: pureDark ? 0.22 : 0.12),
                  borderRadius: BorderRadius.circular(11),
                ),
                child: Icon(icon, color: accent, size: 19),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      value,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                        fontSize: 18,
                      ),
                    ),
                    const SizedBox(height: 1),
                    Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                        fontWeight: FontWeight.w600,
                        fontSize: 11,
                      ),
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

class _StaffShortcut {
  const _StaffShortcut({
    required this.label,
    required this.icon,
    required this.color,
    required this.route,
  });

  final String label;
  final IconData icon;
  final Color color;
  final String route;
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
