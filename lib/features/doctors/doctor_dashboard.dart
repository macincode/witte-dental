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
import '../admin/presentation/pages/admin_patient_detail_screen.dart';
import '../admin/presentation/pages/patient_screen.dart';
import '../auth/presentation/controllers/auth_controller.dart';
import '../clinical_ops/presentation/pages/clinical_ops_screen.dart';
import '../phase2/presentation/widgets/witte_copilot_scanner_widgets.dart';
import '../settings/profile_security_screen.dart';
import '../shared/widgets/admin_bottom_nav.dart';
import '../shared/widgets/app_avatar.dart';
import '../shared/widgets/clinical_activity_timeline.dart';
import '../shared/widgets/hospital_ui.dart';
import '../shared/widgets/role_based_drawer.dart';
import '../shared/widgets/theme_aware_app_bar.dart';
import '../tour/data/role_tour_definitions.dart';
import '../tour/services/app_tour_service.dart';
import '../tour/widgets/app_tour_overlay.dart';
import 'doctor_appointments_screen.dart';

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
  Worker? _tourReplayWorker;
  bool _autoTourChecked = false;

  final GlobalKey _tourDrawerKey = GlobalKey();
  final GlobalKey _tourDrawerHeaderKey = GlobalKey();
  final GlobalKey _tourDrawerMenuKey = GlobalKey();
  final GlobalKey _tourBottomNavKey = GlobalKey();

  @override
  void initState() {
    super.initState();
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
    const labels = ['Home', 'Schedule', 'Patients', 'Lab Cases', 'Profile'];
    final visibleTabLabels = List<int>.generate(
      5,
      (i) => i,
    ).where(_canAccessTab).map((i) => labels[i]).toList();
    final steps = RoleTourDefinitions.doctorSteps(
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

  bool _isPureDark(BuildContext context) {
    if (Get.isRegistered<ThemeController>() &&
        Get.find<ThemeController>().isPureDark) {
      return true;
    }
    return Theme.of(context).scaffoldBackgroundColor ==
        AppTheme.pureDarkBackgroundColor;
  }

  void _selectTab(int index) {
    if (!_canAccessTab(index)) return;
    HapticUtils.selection();
    setState(() {
      _selectedTab = index;
      _visitedTabs.add(index);
    });
  }

  bool _canAccessTab(int index) {
    const modules = <String?>[
      'dashboard',
      'appointments',
      'patients',
      'lab-cases',
      null,
    ];
    if (index < 0 || index >= modules.length) return false;
    final module = modules[index];
    return index == 0 || module == null || _auth.hasModuleAccess(module);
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
        unawaited(_maybeStartTour());
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    const allDestinations = <NavigationDestination>[
      NavigationDestination(
        icon: Icon(Icons.home_outlined),
        selectedIcon: Icon(Icons.home_rounded),
        label: 'Home',
      ),
      NavigationDestination(
        icon: Icon(Icons.calendar_today_outlined),
        selectedIcon: Icon(Icons.calendar_today_rounded),
        label: 'Schedule',
      ),
      NavigationDestination(
        icon: Icon(Icons.groups_outlined),
        selectedIcon: Icon(Icons.groups_rounded),
        label: 'Patients',
      ),
      NavigationDestination(
        icon: Icon(Icons.biotech_outlined),
        selectedIcon: Icon(Icons.biotech_rounded),
        label: 'Lab Cases',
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
      body: Column(
        children: [
          Expanded(
            child: HospitalAnimatedTabStack(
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
                  ProfileSecurityScreen(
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
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final pureDark = _isPureDark(context);
    final cardBg = pureDark ? AppTheme.pureDarkSurfaceColor : scheme.surface;
    final tileBg = pureDark ? AppTheme.pureDarkContainerHigh : scheme.surface;
    final borderColor = pureDark
        ? AppTheme.pureDarkBorderColor
        : scheme.outlineVariant;
    final activeBranch = (_auth.currentHospital?['name'] ?? '')
        .toString()
        .trim();

    final completedToday = _todayAppointments.where((a) {
      final s = (a['appointment_status'] ?? '').toString().toLowerCase();
      return s.contains('complete');
    }).length;
    final activeQueueCount = _todayAppointments.where((a) {
      final s = (a['appointment_status'] ?? '').toString().toLowerCase();
      return !s.contains('complete') && !s.contains('cancel');
    }).length;
    final nextAppointment = _todayAppointments.firstWhereOrNull((a) {
      final s = (a['appointment_status'] ?? '').toString().toLowerCase();
      return !s.contains('complete') && !s.contains('cancel');
    });

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        backgroundColor: cardBg,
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
              'doctor_dashboard'.tr,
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
                    activeBranch.isNotEmpty
                        ? activeBranch
                        : 'Clinical Workspace',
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
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
          children: [
            _buildHeroCard(
              context,
              userName: user?.name ?? 'Doctor',
              subtitle: activeBranch.isNotEmpty
                  ? activeBranch
                  : (user?.email ?? ''),
              isDark: isDark,
              pureDark: pureDark,
            ),
            const SizedBox(height: 16),
            if (_isLoading)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 28),
                child: Center(child: CircularProgressIndicator()),
              )
            else ...[
              _buildMetricsGrid(
                context,
                todayVisits:
                    (_stats['today_appointments'] ??
                            _todayAppointments.length)
                        .toString(),
                totalPatients: (_stats['total_patients'] ?? '-').toString(),
                activeQueue: '$activeQueueCount',
                completedToday: '$completedToday',
                cardBg: cardBg,
                borderColor: borderColor,
                isDark: isDark,
              ),
              if (nextAppointment != null) ...[
                const SizedBox(height: 18),
                _buildNextConsultationCard(
                  context,
                  appt: nextAppointment,
                  cardBg: cardBg,
                  tileBg: tileBg,
                  borderColor: borderColor,
                  isDark: isDark,
                ),
              ],
              const SizedBox(height: 20),
              _buildQuickActions(
                context,
                tileBg: tileBg,
                borderColor: borderColor,
                isDark: isDark,
              ),
              if (_auth.hasModuleAccess('timeline')) ...[
                const SizedBox(height: 22),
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
          ],
        ),
      ),
    );
  }

  Widget _buildHeroCard(
    BuildContext context, {
    required String userName,
    required String subtitle,
    required bool isDark,
    required bool pureDark,
  }) {
    final theme = Theme.of(context);
    final todayLabel = DateFormat('EEE, d MMM yyyy').format(DateTime.now());
    final cleanName = userName.trim().isNotEmpty ? userName.trim() : 'Doctor';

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
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.medical_services_rounded,
                            size: 12,
                            color: Colors.white,
                          ),
                          SizedBox(width: 5),
                          Text(
                            'CLINICAL PRACTICE',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 10,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 0.65,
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
                Obx(() {
                  final activeName = (_auth.currentUser?.name ?? cleanName)
                      .trim();
                  return Row(
                    children: [
                      AppAvatar(
                        imageUrl: _auth.activeProfileImage,
                        name: activeName,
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
                              '${'welcome'.tr}, Dr. ${activeName.isNotEmpty ? activeName : 'Doctor'}',
                              style: theme.textTheme.titleLarge?.copyWith(
                                fontWeight: FontWeight.w800,
                                color: Colors.white,
                                letterSpacing: -0.3,
                              ),
                            ),
                            if (subtitle.isNotEmpty) ...[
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
                                      subtitle,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        color: Colors.white.withValues(
                                          alpha: 0.88,
                                        ),
                                        fontSize: 13,
                                        fontWeight: FontWeight.w500,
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
                  );
                }),
                const SizedBox(height: 16),
                Row(
                  children: [
                    if (_canAccessTab(1)) ...[
                      Expanded(
                        child: FilledButton.icon(
                          onPressed: () => _selectTab(1),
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
                          icon: const Icon(
                            Icons.calendar_today_rounded,
                            size: 16,
                          ),
                          label: const Text(
                            "Today's Schedule",
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 12.5,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                    ],
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () {
                          HapticUtils.light();
                          Get.toNamed(AppConstants.chairsideQueueRoute);
                        },
                        style: OutlinedButton.styleFrom(
                          foregroundColor: Colors.white,
                          side: BorderSide(
                            color: Colors.white.withValues(alpha: 0.45),
                          ),
                          backgroundColor: Colors.white.withValues(alpha: 0.12),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 11,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        icon: const Icon(
                          Icons.queue_play_next_rounded,
                          size: 16,
                        ),
                        label: const Text(
                          'Chair Queue',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 12.5,
                          ),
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
    );
  }

  Widget _buildMetricsGrid(
    BuildContext context, {
    required String todayVisits,
    required String totalPatients,
    required String activeQueue,
    required String completedToday,
    required Color cardBg,
    required Color borderColor,
    required bool isDark,
  }) {
    final scheme = Theme.of(context).colorScheme;
    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: _DoctorMetricCard(
                label: "Today's Visits",
                value: todayVisits,
                icon: Icons.event_available_rounded,
                accent: scheme.primary,
                cardBg: cardBg,
                borderColor: borderColor,
                isDark: isDark,
                onTap: () => _selectTab(1),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _DoctorMetricCard(
                label: 'Total Patients',
                value: totalPatients,
                icon: Icons.people_alt_rounded,
                accent: AppTheme.tealAccent,
                cardBg: cardBg,
                borderColor: borderColor,
                isDark: isDark,
                onTap: () => _selectTab(2),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: _DoctorMetricCard(
                label: 'Pending / Chair',
                value: activeQueue,
                icon: Icons.pending_actions_rounded,
                accent: AppTheme.warningColor,
                cardBg: cardBg,
                borderColor: borderColor,
                isDark: isDark,
                onTap: () => _selectTab(1),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _DoctorMetricCard(
                label: 'Completed Today',
                value: completedToday,
                icon: Icons.task_alt_rounded,
                accent: AppTheme.successColor,
                cardBg: cardBg,
                borderColor: borderColor,
                isDark: isDark,
                onTap: () => _selectTab(1),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildNextConsultationCard(
    BuildContext context, {
    required Map<String, dynamic> appt,
    required Color cardBg,
    required Color tileBg,
    required Color borderColor,
    required bool isDark,
  }) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final patient =
        '${appt['patient_first_name'] ?? ''} ${appt['patient_surname'] ?? ''}'
            .trim();
    final patientName = patient.isNotEmpty
        ? patient
        : (appt['patient_name'] ?? 'Patient #${appt['patient_id'] ?? ''}')
              .toString();
    final procedure = formatTreatmentSummary(appt);
    final timeText = (appt['appointment_time'] ?? 'Scheduled').toString();
    final status = (appt['appointment_status'] ?? 'Scheduled').toString();
    final hasPatientId = (appt['patient_id'] ?? '').toString().isNotEmpty;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        HospitalSectionHeader(
          title: 'Next Consultation',
          actionLabel: _canAccessTab(1) ? 'Schedule' : null,
          onAction: _canAccessTab(1) ? () => _selectTab(1) : null,
        ),
        const SizedBox(height: 10),
        Container(
          decoration: BoxDecoration(
            color: cardBg,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: borderColor),
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: scheme.primary.withValues(alpha: isDark ? 0.14 : 0.07),
                  border: Border(bottom: BorderSide(color: borderColor)),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.schedule_rounded,
                      size: 15,
                      color: scheme.primary,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        'UP NEXT • $timeText',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.5,
                          color: scheme.primary,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    HospitalStatusBadge(label: status),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      patientName,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      procedure.isNotEmpty ? procedure : 'General Consultation',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        if (hasPatientId)
                          Expanded(
                            child: FilledButton.tonalIcon(
                              onPressed: () {
                                HapticUtils.light();
                                Get.to(
                                  () => AdminPatientDetailScreen(
                                    patient: {
                                      'id': appt['patient_id'],
                                      'first_name':
                                          appt['patient_first_name'] ?? '',
                                      'surname': appt['patient_surname'] ?? '',
                                      'name': patientName,
                                      'phone':
                                          appt['patient_phone'] ??
                                          appt['phone'] ??
                                          '',
                                      'global_patient_id':
                                          appt['global_patient_id'] ?? '',
                                      'patient_reg_no':
                                          appt['patient_reg_no'] ?? '',
                                    },
                                  ),
                                );
                              },
                              icon: const Icon(
                                Icons.biotech_outlined,
                                size: 17,
                              ),
                              label: const Text(
                                'Chart & Plan',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ),
                        if (hasPatientId) const SizedBox(width: 10),
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: () => _selectTab(1),
                            style: OutlinedButton.styleFrom(
                              backgroundColor: tileBg,
                              side: BorderSide(color: borderColor),
                            ),
                            icon: const Icon(
                              Icons.open_in_new_rounded,
                              size: 16,
                            ),
                            label: const Text(
                              'Manage Visit',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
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
        ),
      ],
    );
  }

  Widget _buildQuickActions(
    BuildContext context, {
    required Color tileBg,
    required Color borderColor,
    required bool isDark,
  }) {
    final actions = <_DoctorQuickAction>[
      _DoctorQuickAction(
        label: 'Vitals',
        icon: Icons.monitor_heart_rounded,
        color: AppTheme.errorColor,
        onTap: () => Get.toNamed(AppConstants.specialtyVitalsRoute),
      ),
      _DoctorQuickAction(
        label: 'Tele-Care',
        icon: Icons.videocam_rounded,
        color: AppTheme.tealAccent,
        onTap: () => Get.toNamed(AppConstants.teleDentistryRoute),
      ),
      _DoctorQuickAction(
        label: 'Shift Roster',
        icon: Icons.fingerprint_rounded,
        color: AppTheme.warningColor,
        onTap: () => Get.toNamed(AppConstants.flyingRosterRoute),
      ),
      if (_auth.hasModuleAccess('referrals'))
        _DoctorQuickAction(
          label: 'Referrals',
          icon: Icons.swap_horiz_rounded,
          color: AppTheme.tertiaryColor,
          onTap: () => Get.toNamed(AppConstants.referralsRoute),
        ),
      if (_auth.hasModuleAccess('accounts'))
        _DoctorQuickAction(
          label: 'My Payslip',
          icon: Icons.receipt_long_rounded,
          color: AppTheme.successColor,
          onTap: () => Get.toNamed(AppConstants.payslipRoute),
        ),
      if (_auth.hasModuleAccess('accounts'))
        _DoctorQuickAction(
          label: 'Earnings',
          icon: Icons.monetization_on_rounded,
          color: Theme.of(context).colorScheme.primary,
          onTap: () => Get.toNamed(AppConstants.doctorEarningsRoute),
        ),
    ];

    final scheme = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const HospitalSectionHeader(
          title: 'Clinical Shortcuts',
          subtitle: 'Direct tools for daily chairside workflow',
        ),
        const SizedBox(height: 10),
        SizedBox(
          height: 84,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            itemCount: actions.length,
            separatorBuilder: (_, __) => const SizedBox(width: 10),
            itemBuilder: (context, index) {
              final item = actions[index];
              return Material(
                color: tileBg,
                borderRadius: BorderRadius.circular(14),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: () {
                    HapticUtils.selection();
                    item.onTap();
                  },
                  child: Container(
                    width: 86,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: borderColor),
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Container(
                          width: 34,
                          height: 34,
                          decoration: BoxDecoration(
                            color: item.color.withValues(
                              alpha: isDark ? 0.18 : 0.12,
                            ),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Icon(item.icon, size: 18, color: item.color),
                        ),
                        const SizedBox(height: 7),
                        Text(
                          item.label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.center,
                          style: themeLabelStyle(context, scheme),
                        ),
                      ],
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

  TextStyle? themeLabelStyle(BuildContext context, ColorScheme scheme) {
    return Theme.of(context).textTheme.labelSmall?.copyWith(
      fontSize: 11,
      fontWeight: FontWeight.w700,
      color: scheme.onSurface,
    );
  }
}

class _DoctorQuickAction {
  const _DoctorQuickAction({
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

class _DoctorMetricCard extends StatelessWidget {
  const _DoctorMetricCard({
    required this.label,
    required this.value,
    required this.icon,
    required this.accent,
    required this.cardBg,
    required this.borderColor,
    required this.isDark,
    required this.onTap,
  });

  final String label;
  final String value;
  final IconData icon;
  final Color accent;
  final Color cardBg;
  final Color borderColor;
  final bool isDark;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Material(
      color: cardBg,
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
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: isDark ? 0.18 : 0.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, color: accent, size: 20),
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
                      style: theme.textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.3,
                      ),
                    ),
                    const SizedBox(height: 1),
                    Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                        fontWeight: FontWeight.w600,
                        fontSize: 11.5,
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
