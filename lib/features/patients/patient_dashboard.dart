import 'dart:async' show unawaited;

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';

import '../../core/constants/api_endpoints.dart';
import '../../core/constants/app_constants.dart';
import '../../core/controllers/theme_controller.dart';
import '../../core/services/dio_service.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/haptic_utils.dart';
import '../../core/utils/treatment_formatter.dart';
import '../auth/presentation/controllers/auth_controller.dart';
import '../phase2/presentation/widgets/witte_copilot_scanner_widgets.dart';
import '../settings/profile_security_screen.dart';
import '../shared/widgets/admin_bottom_nav.dart';
import '../shared/widgets/app_avatar.dart';
import '../shared/widgets/hospital_ui.dart';
import '../shared/widgets/role_based_drawer.dart';
import '../shared/widgets/theme_aware_app_bar.dart';
import '../tour/data/role_tour_definitions.dart';
import '../tour/services/app_tour_service.dart';
import '../tour/widgets/app_tour_overlay.dart';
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
  int _tabReloadToken = 0;
  bool _isLoading = true;
  Map<String, dynamic> _stats = {};
  List<Map<String, dynamic>> _upcomingAppointments = [];
  Worker? _tourReplayWorker;
  bool _autoTourChecked = false;

  final GlobalKey _tourDrawerKey = GlobalKey();
  final GlobalKey _tourDrawerHeaderKey = GlobalKey();
  final GlobalKey _tourDrawerMenuKey = GlobalKey();
  final GlobalKey _tourBottomNavKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    if (Get.arguments is Map && Get.arguments['tabIndex'] is int) {
      final idx = (Get.arguments['tabIndex'] as int).clamp(0, 4);
      _selectedTab = _canAccessTab(idx) ? idx : 0;
      _visitedTabs.add(_selectedTab);
    }
    _tourReplayWorker = ever(AppTourService.replayNonce, (_) {
      if (mounted) unawaited(_startTour(markCompleted: true));
    });
    _loadDashboard();
  }

  @override
  void dispose() {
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
    const labels = ['Home', 'Visits', 'Clinical', 'Meds', 'Profile'];
    final visibleTabLabels = List<int>.generate(
      5,
      (i) => i,
    ).where(_canAccessTab).map((i) => labels[i]).toList();
    final steps = RoleTourDefinitions.patientSteps(
      hasMultipleFamilyMembers: _auth.patientMembers.length > 1,
      visibleTabLabels: visibleTabLabels,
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
      'profile',
    ];
    return index == 0 ||
        index == 4 ||
        (index >= 0 &&
            index < modules.length &&
            _auth.hasModuleAccess(modules[index]));
  }

  void _openDrawer() {
    _scaffoldKey.currentState?.openDrawer();
  }

  bool _isPureDark(BuildContext context) {
    if (Get.isRegistered<ThemeController>() &&
        Get.find<ThemeController>().isPureDark) {
      return true;
    }
    return Theme.of(context).scaffoldBackgroundColor ==
        AppTheme.pureDarkBackgroundColor;
  }

  String _greetingLabel() {
    final hour = DateTime.now().hour;
    if (hour < 12) return 'GOOD MORNING';
    if (hour < 17) return 'GOOD AFTERNOON';
    return 'GOOD EVENING';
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
          final rawList = (apptBody['data'] as List)
              .whereType<Map>()
              .map(Map<String, dynamic>.from)
              .toList();
          _upcomingAppointments =
              rawList.where((item) {
                final status = formatWebAppointmentStatus(
                  item,
                  allAppointments: rawList,
                ).label.toLowerCase();
                return !status.contains('complete') &&
                    !status.contains('cancel');
              }).toList()..sort((a, b) {
                final da = formatAppointmentDate(
                  a['appointment_date'] ?? a['date'],
                );
                final db = formatAppointmentDate(
                  b['appointment_date'] ?? b['date'],
                );
                return da.compareTo(db);
              });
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
        unawaited(_maybeStartTour());
      }
    }
  }

  Future<void> _openBookAppointment() async {
    HapticUtils.medium();
    final booked = await Get.toNamed(AppConstants.patientBookAppointmentRoute);
    if (booked == true) {
      if (mounted) {
        setState(() => _tabReloadToken++);
      }
      await _loadDashboard();
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final pureDark = _isPureDark(context);
    final cardColor = pureDark ? AppTheme.pureDarkSurfaceColor : scheme.surface;
    final borderColor = pureDark
        ? AppTheme.pureDarkBorderColor
        : scheme.outlineVariant;
    const allDestinations = <NavigationDestination>[
      NavigationDestination(
        icon: Icon(Icons.home_outlined),
        selectedIcon: Icon(Icons.home_rounded),
        label: 'Home',
      ),
      NavigationDestination(
        icon: Icon(Icons.event_available_outlined),
        selectedIcon: Icon(Icons.event_available_rounded),
        label: 'Visits',
      ),
      NavigationDestination(
        icon: Icon(Icons.assignment_ind_outlined),
        selectedIcon: Icon(Icons.assignment_ind_rounded),
        label: 'Clinical',
      ),
      NavigationDestination(
        icon: Icon(Icons.medication_outlined),
        selectedIcon: Icon(Icons.medication_rounded),
        label: 'Meds',
      ),
      NavigationDestination(
        icon: Icon(Icons.person_outline_rounded),
        selectedIcon: Icon(Icons.person_rounded),
        label: 'Profile',
      ),
    ];
    final visibleTabIndexes = List<int>.generate(
      5,
      (index) => index,
    ).where(_canAccessTab).toList();
    final selectedNavigationIndex = visibleTabIndexes.indexOf(_selectedTab);

    return Scaffold(
      key: _scaffoldKey,
      backgroundColor: theme.scaffoldBackgroundColor,
      drawer: RoleBasedDrawer(
        tourHeaderKey: _tourDrawerHeaderKey,
        tourMenuKey: _tourDrawerMenuKey,
      ),
      floatingActionButton: const FloatingCopilotFab(
        circular: true,
        label: 'Ask AI',
      ),
      bottomNavigationBar: KeyedSubtree(
        key: _tourBottomNavKey,
        child: HospitalBottomNavBar(
          selectedIndex: selectedNavigationIndex < 0
              ? 0
              : selectedNavigationIndex,
          onDestinationSelected: (index) =>
              _selectTab(visibleTabIndexes[index]),
          destinations: visibleTabIndexes
              .map((index) => allDestinations[index])
              .toList(),
        ),
      ),
      body: Obx(() {
        final profileKey =
            '${_auth.selectedMember?['id'] ?? _auth.currentUser?.id ?? '0'}';
        return HospitalAnimatedTabStack(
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
                reloadToken: _tabReloadToken,
                onOpenDrawer: _openDrawer,
              )
            else
              const SizedBox.shrink(),
            if (_visitedTabs.contains(2))
              PatientMyDetailsScreen(
                key: ValueKey('patient-clinical-$profileKey'),
                embedded: true,
                reloadToken: _tabReloadToken,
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
              ProfileSecurityScreen(
                key: ValueKey('patient-profile-$profileKey'),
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
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final pureDark = _isPureDark(context);

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        elevation: 0,
        scrolledUnderElevation: 1,
        surfaceTintColor: Colors.transparent,
        backgroundColor: pureDark
            ? AppTheme.pureDarkSurfaceColor
            : scheme.surface,
        leadingWidth: AppLogoDrawerButton.barLeadingWidth,
        titleSpacing: AppLogoDrawerButton.barTitleSpacing,
        leading: KeyedSubtree(
          key: _tourDrawerKey,
          child: AppLogoDrawerButton(onPressed: _openDrawer),
        ),
        title: Obx(() {
          final branch = (_auth.currentHospital?['name'] ?? '')
              .toString()
              .trim();
          final subtitle = branch.isNotEmpty ? branch : 'Patient Care Portal';
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'patient_dashboard'.tr,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.titleMedium?.copyWith(
                  color: scheme.onSurface,
                  fontSize: 17.5,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.3,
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
                      subtitle,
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
          );
        }),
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
          // AppBarActionButton(
          //   tooltip: 'Refresh',
          //   icon: Icons.refresh_rounded,
          //   onPressed: () {
          //     HapticUtils.light();
          //     _loadDashboard();
          //   },
          // ),
          SizedBox(width: 12),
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
        final activeName = _activeMemberName();
        final activePhoto = _auth.activeProfileImage;

        return RefreshIndicator(
          color: scheme.primary,
          onRefresh: _loadDashboard,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(
              parent: BouncingScrollPhysics(),
            ),
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 136),
            children: [
              // Modern Patient Care Hero Card
              DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(24),
                  gradient: LinearGradient(
                    colors: pureDark
                        ? const [Color(0xFF0E1B33), Color(0xFF132C59)]
                        : isDark
                        ? const [
                            Color(0xFF0F2D6B),
                            Color(0xFF145BD9),
                            Color(0xFF0284C7),
                          ]
                        : const [_primaryBlue, _lightBlue],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  border: pureDark
                      ? Border.all(
                          color: scheme.primary.withValues(alpha: 0.35),
                        )
                      : null,
                  boxShadow: isDark
                      ? null
                      : [
                          BoxShadow(
                            color: _primaryBlue.withValues(alpha: 0.24),
                            blurRadius: 20,
                            offset: const Offset(0, 8),
                          ),
                        ],
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(24),
                  child: Stack(
                    children: [
                      Positioned(
                        right: -28,
                        top: -28,
                        child: Container(
                          width: 132,
                          height: 132,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: Colors.white.withValues(alpha: 0.08),
                          ),
                        ),
                      ),
                      Positioned(
                        left: -24,
                        bottom: -36,
                        child: Container(
                          width: 100,
                          height: 100,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: Colors.white.withValues(alpha: 0.06),
                          ),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.all(20),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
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
                                      fontWeight: FontWeight.w700,
                                      letterSpacing: 0.6,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                if (activeBranch.isNotEmpty)
                                  Flexible(
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 10,
                                        vertical: 4,
                                      ),
                                      decoration: BoxDecoration(
                                        color: Colors.white.withValues(
                                          alpha: 0.15,
                                        ),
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
                                                fontWeight: FontWeight.w600,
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
                            const SizedBox(height: 16),
                            Row(
                              children: [
                                AppAvatar(
                                  imageUrl: activePhoto,
                                  name: activeName,
                                  size: 48,
                                  enablePreview: true,
                                  backgroundColor: Colors.white.withValues(
                                    alpha: 0.2,
                                  ),
                                  foregroundColor: Colors.white,
                                  borderColor: Colors.white.withValues(
                                    alpha: 0.4,
                                  ),
                                  borderWidth: 1.5,
                                  fontSize: 20,
                                ),
                                const SizedBox(width: 14),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        _greetingLabel(),
                                        style: TextStyle(
                                          color: Colors.white.withValues(
                                            alpha: 0.82,
                                          ),
                                          fontSize: 10.5,
                                          fontWeight: FontWeight.w700,
                                          letterSpacing: 0.7,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        '${'welcome'.tr}, $activeName',
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 20,
                                          fontWeight: FontWeight.w800,
                                          letterSpacing: -0.3,
                                        ),
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                      if (uhid != null && uhid.isNotEmpty) ...[
                                        const SizedBox(height: 5),
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 9,
                                            vertical: 3,
                                          ),
                                          decoration: BoxDecoration(
                                            color: Colors.white.withValues(
                                              alpha: 0.16,
                                            ),
                                            borderRadius: BorderRadius.circular(
                                              8,
                                            ),
                                          ),
                                          child: Text(
                                            'UHID: $uhid',
                                            style: const TextStyle(
                                              color: Colors.white,
                                              fontSize: 11.5,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 18),
                            SizedBox(
                              width: double.infinity,
                              child: ElevatedButton.icon(
                                onPressed: () {
                                  if (_auth.hasModuleAccess('appointments')) {
                                    _openBookAppointment();
                                  } else {
                                    HapticUtils.light();
                                    Get.toNamed(
                                      AppConstants.patientEnquiryRoute,
                                    );
                                  }
                                },
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: Colors.white,
                                  foregroundColor: _primaryBlue,
                                  elevation: 0,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(13),
                                  ),
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 12,
                                  ),
                                ),
                                icon: Icon(
                                  _auth.hasModuleAccess('appointments')
                                      ? Icons.calendar_month_rounded
                                      : Icons.support_agent_rounded,
                                  size: 18,
                                ),
                                label: Text(
                                  _auth.hasModuleAccess('appointments')
                                      ? 'Book Appointment'
                                      : 'Clinic Enquiry',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              if (members.length > 1) ...[
                const SizedBox(height: 14),
                _buildFamilySwitcherCard(
                  context,
                  members: members,
                  selectedMember: selectedMember,
                  activeName: activeName,
                  uhid: uhid,
                  cardColor: cardColor,
                  borderColor: borderColor,
                  pureDark: pureDark,
                ),
              ],

              const SizedBox(height: 16),
              if (_isLoading)
                _buildLoadingSkeleton(
                  context,
                  cardColor: cardColor,
                  borderColor: borderColor,
                  pureDark: pureDark,
                )
              else ...[
                _buildNextAppointmentCard(
                  context,
                  cardColor: cardColor,
                  borderColor: borderColor,
                  isDark: isDark,
                  pureDark: pureDark,
                ),
                const SizedBox(height: 14),
                if (_upcomingAppointments.isNotEmpty || _stats.isNotEmpty) ...[
                  Row(
                    children: [
                      Expanded(
                        child: _buildStatCard(
                          context,
                          cardColor: cardColor,
                          borderColor: borderColor,
                          icon: Icons.event_available_rounded,
                          color: scheme.primary,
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
                          color: AppTheme.tertiaryColor,
                          value: '${members.isEmpty ? 1 : members.length}',
                          label: 'Family Profiles',
                          onTap: () {
                            HapticUtils.light();
                            Get.toNamed(AppConstants.patientFamilyRoute);
                          },
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                ],
                _buildQuickCareGrid(
                  context,
                  cardColor: cardColor,
                  borderColor: borderColor,
                  pureDark: pureDark,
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

  Widget _buildFamilySwitcherCard(
    BuildContext context, {
    required List<dynamic> members,
    required dynamic selectedMember,
    required String activeName,
    required String? uhid,
    required Color cardColor,
    required Color borderColor,
    required bool pureDark,
  }) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final initial = activeName.isNotEmpty ? activeName[0].toUpperCase() : 'P';

    return Material(
      color: cardColor,
      borderRadius: BorderRadius.circular(18),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => _showFamilyMemberSheet(
          context,
          members: members,
          selectedMember: selectedMember,
          pureDark: pureDark,
        ),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: borderColor),
          ),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: scheme.primary.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Center(
                  child: Text(
                    initial,
                    style: TextStyle(
                      color: scheme.primary,
                      fontWeight: FontWeight.w800,
                      fontSize: 16,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Active Family Profile',
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 1),
                    Text(
                      uhid != null && uhid.isNotEmpty
                          ? '$activeName • $uhid'
                          : activeName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: scheme.primary.withValues(alpha: 0.10),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.swap_horiz_rounded,
                      size: 14,
                      color: scheme.primary,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      'Switch',
                      style: TextStyle(
                        color: scheme.primary,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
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

  Future<void> _showFamilyMemberSheet(
    BuildContext context, {
    required List<dynamic> members,
    required dynamic selectedMember,
    required bool pureDark,
  }) async {
    HapticUtils.selection();
    final scheme = Theme.of(context).colorScheme;
    final selectedId = selectedMember?['id'];

    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      backgroundColor: pureDark
          ? AppTheme.pureDarkSurfaceColor
          : scheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetCtx) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Switch Family Profile',
                  style: Theme.of(sheetCtx).textTheme.titleMedium
                      ?.copyWith(fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 10),
                ...members.whereType<Map>().map((member) {
                  final name =
                      '${member['first_name'] ?? ''} ${member['surname'] ?? ''}'
                          .trim();
                  final displayName = name.isNotEmpty
                      ? name
                      : (member['name'] ?? 'Family Member').toString();
                  final memberUhid =
                      (member['global_patient_id'] ??
                              member['patient_reg_no'] ??
                              '')
                          .toString();
                  final isSelected = member['id'] == selectedId;
                  return ListTile(
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                    selected: isSelected,
                    selectedTileColor: scheme.primary.withValues(alpha: 0.10),
                    leading: CircleAvatar(
                      backgroundColor: isSelected
                          ? scheme.primary
                          : scheme.surfaceContainerHighest,
                      child: Icon(
                        Icons.family_restroom_rounded,
                        size: 18,
                        color: isSelected
                            ? scheme.onPrimary
                            : scheme.onSurfaceVariant,
                      ),
                    ),
                    title: Text(
                      displayName,
                      style: TextStyle(
                        fontWeight: isSelected
                            ? FontWeight.w700
                            : FontWeight.w500,
                      ),
                    ),
                    subtitle: memberUhid.isNotEmpty ? Text(memberUhid) : null,
                    trailing: isSelected
                        ? Icon(
                            Icons.check_circle_rounded,
                            color: scheme.primary,
                          )
                        : null,
                    onTap: () async {
                      Navigator.pop(sheetCtx);
                      await _auth.selectPatientMember(
                        Map<String, dynamic>.from(member),
                      );
                      await _loadDashboard();
                    },
                  );
                }),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildLoadingSkeleton(
    BuildContext context, {
    required Color cardColor,
    required Color borderColor,
    required bool pureDark,
  }) {
    final scheme = Theme.of(context).colorScheme;
    final shimmerColor = pureDark
        ? AppTheme.pureDarkContainerHigh
        : scheme.surfaceContainerHighest.withValues(alpha: 0.65);

    return Column(
      children: [
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: cardColor,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: borderColor),
          ),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: shimmerColor,
                  borderRadius: BorderRadius.circular(13),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 110,
                      height: 10,
                      decoration: BoxDecoration(
                        color: shimmerColor,
                        borderRadius: BorderRadius.circular(6),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Container(
                      width: 180,
                      height: 14,
                      decoration: BoxDecoration(
                        color: shimmerColor,
                        borderRadius: BorderRadius.circular(6),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        const LinearProgressIndicator(minHeight: 2),
      ],
    );
  }

  Widget _buildQuickCareGrid(
    BuildContext context, {
    required Color cardColor,
    required Color borderColor,
    required bool pureDark,
  }) {
    final items = <_CareShortcut>[
      if (_auth.hasModuleAccess('medical-records'))
        _CareShortcut(
          label: 'Tooth & Plans',
          icon: Icons.medical_information_rounded,
          color: AppTheme.warningColor,
          onTap: () {
            HapticUtils.light();
            Get.toNamed(
              AppConstants.patientDetailsRoute,
              arguments: const {'tabIndex': 2},
            );
          },
        ),
      _CareShortcut(
        label: 'Tele-Care',
        icon: Icons.videocam_rounded,
        color: AppTheme.primaryColor,
        onTap: () {
          HapticUtils.light();
          Get.toNamed(AppConstants.teleDentistryRoute);
        },
      ),
      if (_auth.hasModuleAccess('lab-cases'))
        _CareShortcut(
          label: 'Lab Cases',
          icon: Icons.biotech_rounded,
          color: AppTheme.tertiaryColor,
          onTap: () {
            HapticUtils.light();
            Get.toNamed(AppConstants.labCasesRoute);
          },
        ),
      if (_auth.hasModuleAccess('loyalty'))
        _CareShortcut(
          label: 'Loyalty & Refills',
          icon: Icons.loyalty_rounded,
          color: AppTheme.tealAccent,
          onTap: () {
            HapticUtils.light();
            Get.toNamed(AppConstants.loyaltyWalletRoute);
          },
        ),
    ];

    if (items.isEmpty) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const HospitalSectionHeader(
          title: 'Care Shortcuts',
          subtitle: 'Quick access to tooth plans, tele-care, labs & refills',
        ),
        const SizedBox(height: 10),
        LayoutBuilder(
          builder: (context, constraints) {
            final columns = constraints.maxWidth >= 560 ? 4 : 2;
            const spacing = 10.0;
            final tileWidth =
                (constraints.maxWidth - spacing * (columns - 1)) / columns;
            return Wrap(
              spacing: spacing,
              runSpacing: spacing,
              children: items.map((item) {
                return SizedBox(
                  width: tileWidth,
                  child: Material(
                    color: cardColor,
                    borderRadius: BorderRadius.circular(16),
                    clipBehavior: Clip.antiAlias,
                    child: InkWell(
                      onTap: item.onTap,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 12,
                        ),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: borderColor),
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 34,
                              height: 34,
                              decoration: BoxDecoration(
                                color: item.color.withValues(
                                  alpha: pureDark ? 0.22 : 0.12,
                                ),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Icon(
                                item.icon,
                                size: 18,
                                color: item.color,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                item.label,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: Theme.of(context).textTheme.labelLarge
                                    ?.copyWith(fontWeight: FontWeight.w700),
                              ),
                            ),
                            Icon(
                              Icons.chevron_right_rounded,
                              size: 18,
                              color: Theme.of(context)
                                  .colorScheme
                                  .onSurfaceVariant,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                );
              }).toList(),
            );
          },
        ),
      ],
    );
  }

  Widget _buildNextAppointmentCard(
    BuildContext context, {
    required Color cardColor,
    required Color borderColor,
    required bool isDark,
    required bool pureDark,
  }) {
    final scheme = Theme.of(context).colorScheme;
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
                color: scheme.primary.withValues(alpha: pureDark ? 0.2 : 0.1),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Icon(Icons.calendar_today_rounded, color: scheme.primary),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'No Upcoming Visits',
                    style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Schedule your next dental check-up anytime.',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ),
            ),
            if (_auth.hasModuleAccess('appointments')) ...[
              const SizedBox(width: 10),
              FilledButton.tonal(
                onPressed: _openBookAppointment,
                style: FilledButton.styleFrom(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: const Text(
                  'Book',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ],
        ),
      );
    }

    final next = _upcomingAppointments.first;
    final treatment = formatTreatmentSummary(next);
    final doctor = formatDoctorName(
      next['doctor_name'] ?? next['doctor_first_name'],
    );
    final rawDate = formatAppointmentDate(next['appointment_date']);
    final parsedDate = DateTime.tryParse(rawDate);
    final date = parsedDate != null
        ? DateFormat('dd MMM yyyy').format(parsedDate)
        : rawDate;
    final time = (next['appointment_time'] ?? next['time_slot'] ?? '')
        .toString()
        .trim();
    final dateTime = time.isNotEmpty && time != 'null' ? '$date • $time' : date;
    final branch = (next['hospital_name'] ?? '').toString().trim();
    final tooth = (next['tooth_no'] ?? next['tooth_number'] ?? '')
        .toString()
        .trim();
    final status = (next['appointment_status'] ?? 'Scheduled').toString();
    final metaSurface = pureDark
        ? AppTheme.pureDarkContainerHigh
        : scheme.surfaceContainerHighest.withValues(
            alpha: isDark ? 0.35 : 0.45,
          );

    return Material(
      color: cardColor,
      borderRadius: BorderRadius.circular(18),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () {
          HapticUtils.light();
          _selectTab(1);
        },
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: scheme.primary.withValues(alpha: isDark ? 0.38 : 0.25),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 9,
                ),
                decoration: BoxDecoration(
                  color: scheme.primary.withValues(
                    alpha: pureDark ? 0.14 : (isDark ? 0.12 : 0.06),
                  ),
                  border: Border(
                    bottom: BorderSide(
                      color: borderColor.withValues(alpha: 0.65),
                    ),
                  ),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.event_note_rounded,
                      size: 16,
                      color: scheme.primary,
                    ),
                    const SizedBox(width: 7),
                    Expanded(
                      child: Text(
                        'NEXT APPOINTMENT',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: scheme.primary,
                          fontSize: 10.5,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.65,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    HospitalStatusBadge(label: status),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            treatment,
                            style: Theme.of(context).textTheme.titleMedium
                                ?.copyWith(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 15.5,
                                  height: 1.25,
                                ),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          width: 30,
                          height: 30,
                          decoration: BoxDecoration(
                            color: metaSurface,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Icon(
                            Icons.chevron_right_rounded,
                            size: 18,
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 11,
                        vertical: 9,
                      ),
                      decoration: BoxDecoration(
                        color: metaSurface,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: borderColor.withValues(alpha: 0.5),
                        ),
                      ),
                      child: Wrap(
                        spacing: 12,
                        runSpacing: 6,
                        children: [
                          _miniVisitMeta(
                            context,
                            Icons.calendar_today_rounded,
                            dateTime,
                          ),
                          _miniVisitMeta(
                            context,
                            Icons.person_outline_rounded,
                            doctor,
                          ),
                          if (tooth.isNotEmpty && tooth != 'null')
                            _miniVisitMeta(
                              context,
                              Icons.medical_services_outlined,
                              'Tooth $tooth',
                            ),
                          if (branch.isNotEmpty && branch != 'null')
                            _miniVisitMeta(
                              context,
                              Icons.local_hospital_outlined,
                              branch,
                            ),
                        ],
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

  Widget _miniVisitMeta(BuildContext context, IconData icon, String label) {
    final scheme = Theme.of(context).colorScheme;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 13.5, color: scheme.primary),
        const SizedBox(width: 5),
        Flexible(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: scheme.onSurfaceVariant,
            ),
          ),
        ),
      ],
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
    final scheme = Theme.of(context).colorScheme;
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
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      value,
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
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
              Icon(
                Icons.chevron_right_rounded,
                size: 18,
                color: scheme.onSurfaceVariant,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CareShortcut {
  const _CareShortcut({
    required this.label,
    required this.icon,
    required this.color,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;
}
