import 'dart:async' show unawaited;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:dio/dio.dart' show Options;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:witte_dental_pms/core/constants/api_endpoints.dart';
import 'package:witte_dental_pms/core/constants/app_constants.dart';
import 'package:witte_dental_pms/core/controllers/theme_controller.dart';
import 'package:witte_dental_pms/core/services/dio_service.dart';
import 'package:witte_dental_pms/core/theme/app_theme.dart';
import 'package:witte_dental_pms/core/utils/haptic_utils.dart';
import 'package:witte_dental_pms/features/admin/data/services/admin_api_service.dart';
import 'package:witte_dental_pms/features/admin/presentation/controllers/admin_dashboard_controller.dart';
import 'package:witte_dental_pms/features/auth/data/models/hospital_model.dart';
import 'package:witte_dental_pms/features/auth/presentation/controllers/auth_controller.dart';
import 'package:witte_dental_pms/features/dashboard/data/models/hospital_dashboard_response.dart';
import 'package:witte_dental_pms/features/dashboard/presentation/screens/hospital_dashboard_screen.dart';
import 'package:witte_dental_pms/features/dashboard/presentation/widgets/appointment_calendar_card.dart';
import 'package:witte_dental_pms/features/phase2/presentation/widgets/witte_copilot_scanner_widgets.dart';
import 'package:witte_dental_pms/features/shared/widgets/admin_bottom_nav.dart';
import 'package:witte_dental_pms/features/shared/widgets/app_avatar.dart';
import 'package:witte_dental_pms/features/shared/widgets/clinical_activity_timeline.dart';
import 'package:witte_dental_pms/features/shared/widgets/hospital_ui.dart';
import 'package:witte_dental_pms/features/shared/widgets/network_aware_widget.dart';
import 'package:witte_dental_pms/features/shared/widgets/role_based_drawer.dart';
import 'package:witte_dental_pms/features/shared/widgets/theme_aware_app_bar.dart';
import 'package:witte_dental_pms/features/tour/data/role_tour_definitions.dart';
import 'package:witte_dental_pms/features/tour/services/app_tour_service.dart';
import 'package:witte_dental_pms/features/tour/widgets/app_tour_overlay.dart';

class AdminHomeScreen extends StatefulWidget {
  const AdminHomeScreen({super.key});

  @override
  State<AdminHomeScreen> createState() => _AdminHomeScreenState();
}

class _AdminHomeScreenState extends State<AdminHomeScreen> {
  final authController = Get.find<AuthController>();
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  DateTime? _lastBackPressed;

  bool _loadingCalendarStats = false;
  HospitalDashboardData? _branchHomeData;
  Map<String, List<Map<String, dynamic>>> _appointmentsByDate = {};
  int? _loadedHospitalId;
  String? _loadedHospitalName;
  int _timelineReloadToken = 0;
  Worker? _hospitalSwitchWorker;
  Worker? _tourReplayWorker;
  bool _autoTourChecked = false;

  final GlobalKey _tourDrawerKey = GlobalKey();
  final GlobalKey _tourDrawerHeaderKey = GlobalKey();
  final GlobalKey _tourDrawerMenuKey = GlobalKey();
  final GlobalKey _tourBottomNavKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    if (!Get.isRegistered<AdminDashboardController>() &&
        Get.isRegistered<AdminApiService>()) {
      Get.put(AdminDashboardController(Get.find<AdminApiService>()));
    }
    _hospitalSwitchWorker = ever(authController.hospitalSwitchVersion, (_) {
      if (mounted) {
        _loadActiveBranchOverview();
      }
    });
    _tourReplayWorker = ever(AppTourService.replayNonce, (_) {
      if (mounted) unawaited(_startTour(markCompleted: true));
    });
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await authController.loadAdminDashboard();
      await _loadActiveBranchOverview();
      if (mounted) unawaited(_maybeStartTour());
    });
  }

  @override
  void dispose() {
    _hospitalSwitchWorker?.dispose();
    _tourReplayWorker?.dispose();
    super.dispose();
  }

  Future<void> _maybeStartTour() async {
    if (!mounted || authController.adminDashboard == null) return;
    final pendingReplay = AppTourService.consumePendingReplay(authController);
    if (!pendingReplay) {
      if (_autoTourChecked) return;
      _autoTourChecked = true;
      if (!AppTourService.shouldAutoStart(authController)) return;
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
    final steps = RoleTourDefinitions.adminSteps(
      auth: authController,
      drawerButtonKey: _tourDrawerKey,
      drawerHeaderKey: _tourDrawerHeaderKey,
      drawerMenuKey: _tourDrawerMenuKey,
      bottomNavKey: _tourBottomNavKey,
      openDrawer: _openDrawerForTour,
      closeDrawer: _closeDrawerForTour,
    );
    await AppTourOverlay.show(
      context,
      tourKey: AppTourService.tourKeyFor(authController),
      steps: steps,
      markCompletedOnClose: markCompleted,
      onClose: _closeDrawerForTour,
    );
  }

  Future<void> _loadActiveBranchOverview({String? month}) async {
    final hospitals = authController.adminDashboard?.data.hospitals ?? const [];
    final activeId =
        authController.activeHospitalId ??
        (hospitals.isNotEmpty ? hospitals.first.id : null);
    if (activeId == null) return;

    var branchName =
        authController.currentHospital?['name']?.toString() ??
        'Branch Overview';
    for (final h in hospitals) {
      if (h.id == activeId) {
        branchName = h.name;
        break;
      }
    }

    if (mounted) {
      setState(() {
        _loadingCalendarStats = true;
        _loadedHospitalId = activeId;
        _loadedHospitalName = branchName;
      });
    }

    try {
      final homeRes = await authController.loadHospitalDashboard(
        activeId,
        month: month,
      );
      List<dynamic>? rawList;
      if (Get.isRegistered<ApiServices>()) {
        try {
          final aptRes = await Get.find<ApiServices>().get(
            ApiEndpoints.getAppointmentList,
            options: Options(
              validateStatus: (s) => s != null && s <= 499,
              extra: const {
                'suppressErrorPage': true,
                'retryOnConnectionReset': true,
              },
            ),
          );
          final body = aptRes.data;
          if (body is Map && body['data'] is List) {
            rawList = body['data'] as List;
          } else if (body is List) {
            rawList = body;
          }
        } catch (_) {}
      }

      if (mounted) {
        setState(() {
          _branchHomeData = homeRes.data;
          _appointmentsByDate = buildCalendarAppointmentsMap(
            rawAppointments: rawList,
            calendarDataRaw: homeRes.data.calendarData.appointmentsByDate,
          );
          _timelineReloadToken++;
        });
      }
    } catch (_) {
      // Non-fatal; admin overview remains functional
    } finally {
      if (mounted) setState(() => _loadingCalendarStats = false);
    }
  }

  bool _isPureDarkSurface(ThemeData theme) {
    if (Get.isRegistered<ThemeController>() &&
        Get.find<ThemeController>().isPureDark) {
      return true;
    }
    return theme.scaffoldBackgroundColor == AppTheme.pureDarkBackgroundColor;
  }

  String _formatMoneyCompact(double amount) {
    final sym = authController.currencySymbol;
    final spacer = sym.length > 2 && !sym.endsWith(' ') ? ' ' : '';
    final abs = amount.abs();
    final sign = amount < 0 ? '-' : '';
    if (sym == '₹') {
      if (abs >= 100000) {
        return '$sign$sym${(abs / 100000).toStringAsFixed(1)}L';
      }
      if (abs >= 1000) {
        return '$sign$sym${(abs / 1000).toStringAsFixed(1)}k';
      }
      return '$sign$sym${abs.round()}';
    }
    if (abs >= 1000000) {
      return '$sign$sym$spacer${(abs / 1000000).toStringAsFixed(1)}M';
    }
    if (abs >= 1000) {
      return '$sign$sym$spacer${(abs / 1000).toStringAsFixed(1)}k';
    }
    return '$sign$sym$spacer${abs.round()}';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final isPureDark = _isPureDarkSurface(theme);

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) {
          _handleBackPress();
        }
      },
      child: NetworkAwareWidget(
        child: Scaffold(
          key: _scaffoldKey,
          backgroundColor: theme.scaffoldBackgroundColor,
          drawer: RoleBasedDrawer(
            tourHeaderKey: _tourDrawerHeaderKey,
            tourMenuKey: _tourDrawerMenuKey,
          ),
          floatingActionButton: const FloatingCopilotFab(
            circular: true,
            dockAware: true,
            label: 'Ask AI',
          ),
          bottomNavigationBar: () {
            final nav = AdminBottomNavBar.forCurrentUser();
            if (nav == null) return null;
            return KeyedSubtree(key: _tourBottomNavKey, child: nav);
          }(),
          body: Column(
            children: [
              Expanded(
                child: Obx(() {
                  if (authController.isLoading &&
                      authController.adminDashboard == null) {
                    return _buildLoadingState(context);
                  }

                  if (authController.errorMessage.isNotEmpty &&
                      authController.adminDashboard == null) {
                    return _buildErrorState(context);
                  }

                  final adminDashboard = authController.adminDashboard;
                  if (adminDashboard == null) {
                    return _buildEmptyState(context);
                  }

                  final hospitals = adminDashboard.data.hospitals;

                  return RefreshIndicator(
                    onRefresh: () async {
                      await authController.loadAdminDashboard();
                      await _loadActiveBranchOverview();
                    },
                    color: colorScheme.primary,
                    child: CustomScrollView(
                      physics: const BouncingScrollPhysics(),
                      slivers: [
                        _buildSliverAppBar(context),
                        SliverPadding(
                          padding: const EdgeInsets.fromLTRB(18, 14, 18, 28),
                          sliver: SliverList(
                            delegate: SliverChildListDelegate([
                              _buildExecutiveHeader(
                                context,
                                ownerName:
                                    adminDashboard.data.business.ownerName,
                                hospitals: hospitals,
                                isDark: isDark,
                                isPureDark: isPureDark,
                              ),
                              const SizedBox(height: 14),
                              _buildBusinessHero(
                                context,
                                business: adminDashboard.data.business,
                                branchCount: hospitals.length,
                                isDark: isDark,
                              ),
                              const SizedBox(height: 20),
                              _buildQuickActionsSection(
                                context,
                                isDark: isDark,
                                isPureDark: isPureDark,
                              ),
                              const SizedBox(height: 20),
                              const HospitalSectionHeader(
                                title: 'Analytics Overview',
                                subtitle: 'Tap any metric to open management',
                              ),
                              const SizedBox(height: 10),
                              _buildModernStatsGrid(
                                context,
                                adminDashboard.data.stats,
                                isDark: isDark,
                                isPureDark: isPureDark,
                              ),
                              if (_branchHomeData != null ||
                                  _loadingCalendarStats) ...[
                                const SizedBox(height: 22),
                                _buildBranchSnapshotHeader(context),
                                const SizedBox(height: 10),
                                if (_branchHomeData != null) ...[
                                  _buildBranchQuickMetrics(
                                    context,
                                    _branchHomeData!,
                                    isDark: isDark,
                                    isPureDark: isPureDark,
                                  ),
                                  const SizedBox(height: 14),
                                  _buildWebInsightsSection(
                                    context,
                                    _branchHomeData!,
                                    isDark: isDark,
                                    isPureDark: isPureDark,
                                  ),
                                ],
                                const SizedBox(height: 14),
                                AppointmentCalendarCard(
                                  appointmentsByDate: _appointmentsByDate,
                                  isLoading: _loadingCalendarStats,
                                  onMonthChanged: (m) =>
                                      _loadActiveBranchOverview(month: m),
                                ),
                              ],
                              if (authController.hasModuleAccess(
                                'timeline',
                              )) ...[
                                const SizedBox(height: 22),
                                ClinicalActivityTimeline(
                                  mode: ClinicalTimelineMode.admin,
                                  title: 'Live Clinic Activity Timeline',
                                  subtitle:
                                      'Recent visits and audit trail for ${_loadedHospitalName ?? 'active branch'}',
                                  reloadToken: _timelineReloadToken,
                                ),
                              ],
                              const SizedBox(height: 24),
                              HospitalSectionHeader(
                                title: 'Hospital Branches',
                                subtitle:
                                    '${hospitals.length} ${hospitals.length == 1 ? 'branch' : 'branches'} connected',
                                actionLabel: hospitals.length > 1
                                    ? 'Manage'
                                    : null,
                                onAction: hospitals.length > 1
                                    ? () => Get.toNamed(
                                        AppConstants.hospitalsListRoute,
                                      )
                                    : null,
                              ),
                              const SizedBox(height: 10),
                              _buildHospitalsList(
                                context,
                                hospitals,
                                isDark: isDark,
                                isPureDark: isPureDark,
                              ),
                              const SizedBox(height: 36),
                            ]),
                          ),
                        ),
                      ],
                    ),
                  );
                }),
              ),
              const WitteScannerBottomDockBar(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSliverAppBar(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isPureDark = _isPureDarkSurface(theme);

    return SliverAppBar(
      floating: true,
      pinned: true,
      elevation: 0,
      scrolledUnderElevation: 1,
      backgroundColor: isPureDark
          ? AppTheme.pureDarkSurfaceColor
          : colorScheme.surface,
      surfaceTintColor: Colors.transparent,
      iconTheme: IconThemeData(color: colorScheme.onSurface),
      leadingWidth: AppLogoDrawerButton.barLeadingWidth,
      titleSpacing: AppLogoDrawerButton.barTitleSpacing,
      leading: KeyedSubtree(
        key: _tourDrawerKey,
        child: AppLogoDrawerButton.auto(context),
      ),
      title: Obx(() {
        final activeBranch = (authController.currentHospital?['name'] ?? '')
            .toString()
            .trim();
        final branchLabel = activeBranch.isNotEmpty
            ? activeBranch
            : 'Clinical Workspace';
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Admin Dashboard',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.titleMedium?.copyWith(
                color: colorScheme.onSurface,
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
                    branchLabel,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: colorScheme.onSurfaceVariant,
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
          color:
              (isPureDark
                      ? AppTheme.pureDarkBorderColor
                      : colorScheme.outlineVariant)
                  .withValues(alpha: 0.65),
        ),
      ),
      actions: const [
        AppBarNotificationButton(),
        // Preserved Refresh action for reuse:
        // AppBarActionButton(
        //   onPressed: () async {
        //     HapticUtils.light();
        //     await authController.loadAdminDashboard();
        //     await _loadActiveBranchOverview();
        //   },
        //   icon: Icons.refresh_rounded,
        //   tooltip: 'Refresh',
        // ),
        SizedBox(width: 12),
      ],
    );
  }

  Widget _buildExecutiveHeader(
    BuildContext context, {
    required String? ownerName,
    required List<Hospital> hospitals,
    required bool isDark,
    required bool isPureDark,
  }) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final hour = DateTime.now().hour;
    var greeting = 'Good Morning';
    if (hour >= 12 && hour < 17) greeting = 'Good Afternoon';
    if (hour >= 17) greeting = 'Good Evening';

    final displayName =
        (ownerName ?? authController.currentUser?.name ?? 'Admin').trim();
    final roleBadge = authController.isOwner
        ? 'OWNER'
        : (authController.isAdmin ? 'ADMIN' : 'ADMIN STAFF');
    final todayLabel = DateFormat('EEE, d MMM').format(DateTime.now());
    final activeBranchName =
        _loadedHospitalName ??
        authController.currentHospital?['name']?.toString() ??
        (hospitals.isNotEmpty ? hospitals.first.name : null);
    final canSwitchBranch = hospitals.length > 1;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8.5, vertical: 3),
              decoration: BoxDecoration(
                color: colorScheme.primary.withValues(
                  alpha: isDark ? 0.2 : 0.1,
                ),
                borderRadius: BorderRadius.circular(999),
                border: Border.all(
                  color: colorScheme.primary.withValues(
                    alpha: isDark ? 0.4 : 0.22,
                  ),
                ),
              ),
              child: Text(
                roleBadge,
                style: TextStyle(
                  color: colorScheme.primary,
                  fontSize: 10,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.7,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Text(
              todayLabel,
              style: theme.textTheme.bodySmall?.copyWith(
                color: colorScheme.onSurfaceVariant,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: Text(
                '$greeting, ${displayName.isNotEmpty ? displayName : 'Admin'}',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.headlineSmall?.copyWith(
                  fontSize: 21,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.4,
                  color: colorScheme.onSurface,
                ),
              ),
            ),
            const SizedBox(width: 10),
            GestureDetector(
              onTap: () {
                HapticUtils.selection();
                Get.toNamed(AppConstants.profileSecurityRoute);
              },
              child: AppAvatar(
                imageUrl: authController.activeProfileImage,
                name: displayName,
                size: 42,
              ),
            ),
          ],
        ),
        if (activeBranchName != null && activeBranchName.isNotEmpty) ...[
          const SizedBox(height: 10),
          Material(
            color: isPureDark
                ? AppTheme.pureDarkContainerHigh
                : colorScheme.surface,
            borderRadius: BorderRadius.circular(12),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: canSwitchBranch
                  ? () => _showBranchSwitcherSheet(context, hospitals)
                  : null,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 9,
                ),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: isPureDark
                        ? AppTheme.pureDarkBorderColor
                        : colorScheme.outlineVariant,
                  ),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 28,
                      height: 28,
                      decoration: BoxDecoration(
                        color: AppTheme.tealAccent.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Icon(
                        Icons.local_hospital_rounded,
                        size: 16,
                        color: AppTheme.tealAccent,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'ACTIVE BRANCH',
                            style: theme.textTheme.labelSmall?.copyWith(
                              fontSize: 9.5,
                              letterSpacing: 0.6,
                              fontWeight: FontWeight.w700,
                              color: colorScheme.onSurfaceVariant,
                            ),
                          ),
                          Text(
                            activeBranchName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodyMedium?.copyWith(
                              fontWeight: FontWeight.w700,
                              color: colorScheme.onSurface,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (canSwitchBranch)
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            'Switch',
                            style: theme.textTheme.labelMedium?.copyWith(
                              color: colorScheme.primary,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(width: 2),
                          Icon(
                            Icons.unfold_more_rounded,
                            size: 18,
                            color: colorScheme.primary,
                          ),
                        ],
                      ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }

  Future<void> _showBranchSwitcherSheet(
    BuildContext context,
    List<Hospital> hospitals,
  ) async {
    HapticUtils.selection();
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final activeId = authController.activeHospitalId;

    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheetCtx) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(18, 4, 18, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Switch Active Branch',
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Updates branch metrics, calendar, and live clinic timeline.',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 14),
                Flexible(
                  child: ListView.separated(
                    shrinkWrap: true,
                    itemCount: hospitals.length,
                    separatorBuilder: (c, i) => const SizedBox(height: 8),
                    itemBuilder: (c, index) {
                      final h = hospitals[index];
                      final isSelected = h.id == activeId;
                      return Material(
                        color: isSelected
                            ? colorScheme.primary.withValues(alpha: 0.1)
                            : colorScheme.surfaceContainerHighest.withValues(
                                alpha: 0.4,
                              ),
                        borderRadius: BorderRadius.circular(14),
                        clipBehavior: Clip.antiAlias,
                        child: InkWell(
                          onTap: () async {
                            Navigator.of(sheetCtx).pop();
                            if (!isSelected) {
                              await authController.switchHospital(h.toJson());
                            }
                          },
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 12,
                            ),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: isSelected
                                    ? colorScheme.primary
                                    : colorScheme.outlineVariant,
                                width: isSelected ? 1.5 : 1,
                              ),
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  h.isMain
                                      ? Icons.star_rounded
                                      : Icons.local_hospital_rounded,
                                  color: isSelected
                                      ? colorScheme.primary
                                      : colorScheme.onSurfaceVariant,
                                  size: 20,
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        h.name,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: theme.textTheme.titleSmall
                                            ?.copyWith(
                                              fontWeight: FontWeight.w700,
                                            ),
                                      ),
                                      if (h.code.isNotEmpty)
                                        Text(
                                          'Code: ${h.code}',
                                          style: theme.textTheme.bodySmall,
                                        ),
                                    ],
                                  ),
                                ),
                                if (isSelected)
                                  Icon(
                                    Icons.check_circle_rounded,
                                    color: colorScheme.primary,
                                    size: 20,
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
            ),
          ),
        );
      },
    );
  }

  Widget _buildBusinessHero(
    BuildContext context, {
    required dynamic business,
    required int branchCount,
    required bool isDark,
  }) {
    final sub = business.subscription;
    final planName = sub?.plan?.name ?? 'Standard Plan';
    final status = (sub?.status ?? 'inactive').toString();
    final isActive = status.toLowerCase() == 'active';

    var expiryText = 'N/A';
    if (sub?.currentPeriodEnd != null) {
      final date = DateTime.tryParse(sub.currentPeriodEnd.toString());
      if (date != null) {
        expiryText = DateFormat('d MMM yyyy').format(date);
      }
    }

    final gradientColors = isDark
        ? const [Color(0xFF0A1D45), Color(0xFF145BD9), Color(0xFF0284C7)]
        : const [Color(0xFF0F2D6B), Color(0xFF145BD9), Color(0xFF0EA5E9)];

    return ClipRRect(
      borderRadius: BorderRadius.circular(22),
      child: Container(
        width: double.infinity,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: gradientColors,
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          boxShadow: isDark
              ? null
              : [
                  BoxShadow(
                    color: AppTheme.primaryColor.withValues(alpha: 0.24),
                    blurRadius: 18,
                    offset: const Offset(0, 8),
                  ),
                ],
        ),
        child: Stack(
          children: [
            Positioned(
              right: -36,
              top: -40,
              child: IgnorePointer(
                child: Container(
                  width: 150,
                  height: 150,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: Colors.white.withValues(alpha: 0.08),
                  ),
                ),
              ),
            ),
            Positioned(
              left: -28,
              bottom: -44,
              child: IgnorePointer(
                child: Container(
                  width: 120,
                  height: 120,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: Colors.white.withValues(alpha: 0.06),
                  ),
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
                          vertical: 4.5,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.16),
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.24),
                          ),
                        ),
                        child: Text(
                          (business.businessType ?? 'Business')
                              .toString()
                              .toUpperCase()
                              .replaceAll('_', ' '),
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.7,
                          ),
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4.5,
                        ),
                        decoration: BoxDecoration(
                          color: isActive
                              ? const Color(0xFF10B981).withValues(alpha: 0.24)
                              : const Color(0xFFF59E0B).withValues(alpha: 0.26),
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(
                            color: isActive
                                ? const Color(0xFF6EE7B7)
                                : const Color(0xFFFCD34D),
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              isActive
                                  ? Icons.verified_rounded
                                  : Icons.schedule_rounded,
                              size: 12.5,
                              color: Colors.white,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              status.toUpperCase(),
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 10,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 0.5,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Text(
                    business.name ?? 'Unknown Business',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 21,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.3,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      Icon(
                        Icons.verified_user_outlined,
                        color: Colors.white.withValues(alpha: 0.8),
                        size: 15,
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          'Owner: ${business.ownerName ?? 'N/A'}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.85),
                            fontSize: 13.5,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 11,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.18),
                      ),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: _buildHeroMetaColumn(
                            label: 'CURRENT PLAN',
                            value: planName.toString(),
                          ),
                        ),
                        Container(
                          width: 1,
                          height: 26,
                          color: Colors.white.withValues(alpha: 0.2),
                        ),
                        Expanded(
                          child: _buildHeroMetaColumn(
                            label: 'RENEWS ON',
                            value: expiryText,
                            paddingLeft: 12,
                          ),
                        ),
                        Container(
                          width: 1,
                          height: 26,
                          color: Colors.white.withValues(alpha: 0.2),
                        ),
                        Padding(
                          padding: const EdgeInsets.only(left: 12),
                          child: _buildHeroMetaColumn(
                            label: 'BRANCHES',
                            value: '$branchCount',
                            alignEnd: true,
                          ),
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
    );
  }

  Widget _buildHeroMetaColumn({
    required String label,
    required String value,
    bool alignEnd = false,
    double paddingLeft = 0,
  }) {
    return Padding(
      padding: EdgeInsets.only(left: paddingLeft),
      child: Column(
        crossAxisAlignment: alignEnd
            ? CrossAxisAlignment.end
            : CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.7),
              fontSize: 9.5,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.5,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildQuickActionsSection(
    BuildContext context, {
    required bool isDark,
    required bool isPureDark,
  }) {
    final actions = <_QuickActionItem>[
      if (authController.hasModuleAccess('appointments'))
        _QuickActionItem(
          label: 'Queue',
          icon: Icons.queue_play_next_rounded,
          color: Theme.of(context).colorScheme.primary,
          onTap: () => Get.toNamed(AppConstants.chairsideQueueRoute),
        ),
      if (authController.hasModuleAccess('appointments'))
        _QuickActionItem(
          label: 'Inquiries',
          icon: Icons.all_inbox_rounded,
          color: AppTheme.tealAccent,
          onTap: () => Get.toNamed(AppConstants.inquiryScreen),
        ),
      if (authController.hasModuleAccess('doctors'))
        _QuickActionItem(
          label: 'Doctors',
          icon: Icons.medical_information_rounded,
          color: AppTheme.tertiaryColor,
          onTap: () => Get.toNamed(AppConstants.doctorListManagement),
        ),
      if (authController.hasModuleAccess('staff'))
        _QuickActionItem(
          label: 'Staff',
          icon: Icons.badge_rounded,
          color: AppTheme.warningColor,
          onTap: () => Get.toNamed(AppConstants.staffListManagement),
        ),
      if (authController.hasModuleAccess('pharmacy'))
        _QuickActionItem(
          label: 'Pharmacy',
          icon: Icons.local_pharmacy_rounded,
          color: AppTheme.successColor,
          onTap: () => Get.toNamed(AppConstants.pharmacyScreen),
        ),
      if (authController.hasModuleAccess('inventory'))
        _QuickActionItem(
          label: 'Inventory',
          icon: Icons.inventory_2_rounded,
          color: const Color(0xFF0EA5E9),
          onTap: () => Get.toNamed(AppConstants.inventoryScreen),
        ),
      if (authController.isAdmin || authController.isOwner)
        _QuickActionItem(
          label: 'HQ Command',
          icon: Icons.hub_rounded,
          color: const Color(0xFF0284C7),
          onTap: () => Get.toNamed(AppConstants.hqCommandRoute),
        ),
    ];

    if (actions.isEmpty) return const SizedBox.shrink();

    final colorScheme = Theme.of(context).colorScheme;
    final cardSurface = isPureDark
        ? AppTheme.pureDarkContainerHigh
        : colorScheme.surface;
    final cardBorder = isPureDark
        ? AppTheme.pureDarkBorderColor
        : colorScheme.outlineVariant;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const HospitalSectionHeader(title: 'Quick Actions'),
        const SizedBox(height: 10),
        SizedBox(
          height: 82,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            itemCount: actions.length,
            separatorBuilder: (c, i) => const SizedBox(width: 10),
            itemBuilder: (context, index) {
              final item = actions[index];
              return Material(
                color: cardSurface,
                borderRadius: BorderRadius.circular(14),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: () {
                    HapticUtils.selection();
                    item.onTap();
                  },
                  child: Container(
                    width: 84,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: cardBorder),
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
                          style: Theme.of(context).textTheme.labelSmall
                              ?.copyWith(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: colorScheme.onSurface,
                              ),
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

  Widget _buildBranchSnapshotHeader(BuildContext context) {
    final name = _loadedHospitalName ?? 'Active Branch';
    return HospitalSectionHeader(
      title: 'Schedule & Stats',
      subtitle: name,
      actionLabel: _loadedHospitalId != null ? 'Full Stats' : null,
      onAction: _loadedHospitalId != null
          ? () {
              Get.to(
                () => HospitalDashboardScreen(
                  hospitalId: _loadedHospitalId!,
                  hospitalName: name,
                ),
              );
            }
          : null,
    );
  }

  Widget _buildBranchQuickMetrics(
    BuildContext context,
    HospitalDashboardData data, {
    required bool isDark,
    required bool isPureDark,
  }) {
    final pay = data.paymentStats;
    final colorScheme = Theme.of(context).colorScheme;

    return Column(
      children: [
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _buildMetricTile(
                context,
                _formatMoneyCompact(data.stats.monthlyRevenue),
                'Monthly Revenue',
                colorScheme.primary,
                isDark: isDark,
                isPureDark: isPureDark,
              ),
              const SizedBox(width: 8),
              _buildMetricTile(
                context,
                '${data.stats.monthlyAppointments}',
                'Month Visits',
                AppTheme.tealAccent,
                isDark: isDark,
                isPureDark: isPureDark,
              ),
              const SizedBox(width: 8),
              _buildMetricTile(
                context,
                '${data.delayStats.onTimePercentage}%',
                'On-Time Rate',
                AppTheme.tertiaryColor,
                isDark: isDark,
                isPureDark: isPureDark,
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _buildMetricTile(
                context,
                _formatMoneyCompact(pay.collectedThisMonth),
                'Paid (Month)',
                AppTheme.successColor,
                isDark: isDark,
                isPureDark: isPureDark,
              ),
              const SizedBox(width: 8),
              _buildMetricTile(
                context,
                _formatMoneyCompact(pay.pendingPayments),
                'Unpaid / Due',
                AppTheme.warningColor,
                isDark: isDark,
                isPureDark: isPureDark,
              ),
              const SizedBox(width: 8),
              _buildMetricTile(
                context,
                '${pay.collectionRate.toStringAsFixed(0)}%',
                'Collection Rate',
                colorScheme.primary,
                isDark: isDark,
                isPureDark: isPureDark,
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildMetricTile(
    BuildContext context,
    String value,
    String label,
    Color color, {
    required bool isDark,
    required bool isPureDark,
  }) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Expanded(
      child: Container(
        padding: const EdgeInsets.fromLTRB(10, 10, 10, 11),
        decoration: BoxDecoration(
          color: isPureDark
              ? AppTheme.pureDarkContainerHigh
              : colorScheme.surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: isPureDark
                ? AppTheme.pureDarkBorderColor
                : colorScheme.outlineVariant,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 22,
              height: 3,
              decoration: BoxDecoration(
                color: color,
                borderRadius: BorderRadius.circular(999),
              ),
            ),
            const SizedBox(height: 8),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                value,
                maxLines: 1,
                style: TextStyle(
                  fontSize: 15.5,
                  fontWeight: FontWeight.w800,
                  color: isDark ? Color.lerp(color, Colors.white, 0.2) : color,
                ),
              ),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.labelSmall?.copyWith(
                fontSize: 10.5,
                fontWeight: FontWeight.w600,
                color: colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildModernStatsGrid(
    BuildContext context,
    dynamic stats, {
    required bool isDark,
    required bool isPureDark,
  }) {
    final colorScheme = Theme.of(context).colorScheme;
    final items = [
      _StatCardData(
        title: 'Hospitals',
        value: stats.totalHospitals.toString(),
        icon: Icons.domain_add_rounded,
        accent: colorScheme.primary,
        onTap: () => Get.toNamed(AppConstants.hospitalsListRoute),
      ),
      _StatCardData(
        title: 'Patients',
        value: stats.totalPatients.toString(),
        icon: Icons.people_alt_rounded,
        accent: AppTheme.tealAccent,
        onTap: () => Get.toNamed(AppConstants.patientListManagement),
      ),
      _StatCardData(
        title: 'Staff',
        value: stats.totalStaff.toString(),
        icon: Icons.badge_rounded,
        accent: AppTheme.tertiaryColor,
        onTap: () => Get.toNamed(AppConstants.staffListManagement),
      ),
      _StatCardData(
        title: 'Today',
        value: stats.appointmentsToday.toString(),
        icon: Icons.calendar_month_rounded,
        accent: AppTheme.warningColor,
        onTap: () => Get.toNamed(
          AppConstants.appointmentListManagement,
          arguments: const {'statusFilter': 'Today'},
        ),
      ),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        final isWide = constraints.maxWidth >= 660;
        if (isWide) {
          return IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var i = 0; i < items.length; i++) ...[
                  if (i > 0) const SizedBox(width: 10),
                  Expanded(
                    child: _buildStatItem(
                      context,
                      items[i],
                      isDark: isDark,
                      isPureDark: isPureDark,
                    ),
                  ),
                ],
              ],
            ),
          );
        }

        return Column(
          children: [
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(
                    child: _buildStatItem(
                      context,
                      items[0],
                      isDark: isDark,
                      isPureDark: isPureDark,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _buildStatItem(
                      context,
                      items[1],
                      isDark: isDark,
                      isPureDark: isPureDark,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(
                    child: _buildStatItem(
                      context,
                      items[2],
                      isDark: isDark,
                      isPureDark: isPureDark,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _buildStatItem(
                      context,
                      items[3],
                      isDark: isDark,
                      isPureDark: isPureDark,
                    ),
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildStatItem(
    BuildContext context,
    _StatCardData data, {
    required bool isDark,
    required bool isPureDark,
  }) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final cardSurface = isPureDark
        ? AppTheme.pureDarkContainerHigh
        : colorScheme.surface;
    final cardBorder = isPureDark
        ? AppTheme.pureDarkBorderColor
        : colorScheme.outlineVariant;

    return Material(
      color: cardSurface,
      borderRadius: BorderRadius.circular(16),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () {
          HapticUtils.light();
          data.onTap();
        },
        child: Container(
          padding: const EdgeInsets.all(13),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: cardBorder),
            boxShadow: isDark
                ? null
                : [
                    BoxShadow(
                      color: const Color(0xFF0F172A).withValues(alpha: 0.04),
                      blurRadius: 12,
                      offset: const Offset(0, 4),
                    ),
                  ],
          ),
          child: Stack(
            children: [
              Positioned(
                right: -12,
                bottom: -12,
                child: Icon(
                  data.icon,
                  size: 54,
                  color: data.accent.withValues(alpha: isDark ? 0.08 : 0.07),
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: data.accent.withValues(
                            alpha: isDark ? 0.18 : 0.12,
                          ),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Icon(data.icon, color: data.accent, size: 18),
                      ),
                      Icon(
                        Icons.arrow_outward_rounded,
                        size: 15,
                        color: colorScheme.onSurfaceVariant.withValues(
                          alpha: 0.65,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      data.value,
                      maxLines: 1,
                      style: theme.textTheme.headlineMedium?.copyWith(
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                        color: colorScheme.onSurface,
                      ),
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    data.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall?.copyWith(
                      fontSize: 12,
                      color: colorScheme.onSurfaceVariant,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHospitalsList(
    BuildContext context,
    List<Hospital> hospitals, {
    required bool isDark,
    required bool isPureDark,
  }) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final activeId = authController.activeHospitalId;

    if (hospitals.isEmpty) {
      return Card(
        color: isPureDark
            ? AppTheme.pureDarkContainerHigh
            : colorScheme.surface,
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Row(
            children: [
              Icon(
                Icons.local_hospital_outlined,
                color: colorScheme.onSurfaceVariant,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  'No hospital branches linked to this account yet.',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }

    return ListView.separated(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: hospitals.length,
      separatorBuilder: (c, i) => const SizedBox(height: 10),
      itemBuilder: (context, index) {
        final hospital = hospitals[index];
        final isMain = hospital.isMain;
        final isActiveBranch = hospital.id == activeId;
        final city = (hospital.address?['city'] ?? '').toString().trim();
        final state = (hospital.address?['state'] ?? '').toString().trim();
        final location = [
          city,
          state,
        ].where((part) => part.isNotEmpty).join(', ');
        final hospitalCode = hospital.code.trim();

        final borderColor = isActiveBranch
            ? colorScheme.primary.withValues(alpha: 0.65)
            : (isMain
                  ? colorScheme.primary.withValues(alpha: 0.35)
                  : (isPureDark
                        ? AppTheme.pureDarkBorderColor
                        : colorScheme.outlineVariant));

        return Material(
          color: isPureDark
              ? AppTheme.pureDarkContainerHigh
              : colorScheme.surface,
          borderRadius: BorderRadius.circular(16),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () async {
              HapticUtils.selection();
              final switched = await authController.switchHospital(
                hospital.toJson(),
              );
              if (!switched) return;
              await Get.to(
                () => HospitalDashboardScreen(
                  hospitalId: hospital.id,
                  hospitalName: hospital.name,
                ),
              );
              if (mounted) {
                await authController.loadAdminDashboard();
                await _loadActiveBranchOverview();
              }
            },
            child: Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: borderColor,
                  width: isActiveBranch ? 1.6 : 1.1,
                ),
              ),
              child: Row(
                children: [
                  Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      color:
                          (isMain ? colorScheme.primary : AppTheme.tealAccent)
                              .withValues(alpha: isDark ? 0.18 : 0.1),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: _buildHospitalLogo(context, hospital, isMain),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Flexible(
                              child: Text(
                                hospital.name,
                                style: theme.textTheme.titleMedium?.copyWith(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 15,
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            if (isMain) ...[
                              const SizedBox(width: 6),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: colorScheme.primary,
                                  borderRadius: BorderRadius.circular(5),
                                ),
                                child: const Text(
                                  'MAIN',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 9,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                            ],
                            if (isActiveBranch) ...[
                              const SizedBox(width: 6),
                              const HospitalStatusBadge(
                                label: 'Active',
                                color: AppTheme.successColor,
                              ),
                            ],
                          ],
                        ),
                        const SizedBox(height: 4),
                        Row(
                          children: [
                            Icon(
                              Icons.location_on_outlined,
                              size: 13,
                              color: colorScheme.onSurfaceVariant,
                            ),
                            const SizedBox(width: 4),
                            Expanded(
                              child: Text(
                                location.isNotEmpty
                                    ? location
                                    : 'Location not specified',
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: colorScheme.onSurfaceVariant,
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                        if (hospitalCode.isNotEmpty) ...[
                          const SizedBox(height: 3),
                          Text(
                            'Code: $hospitalCode',
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(width: 6),
                  Icon(
                    Icons.chevron_right_rounded,
                    size: 22,
                    color: isActiveBranch
                        ? colorScheme.primary
                        : colorScheme.onSurfaceVariant,
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildLoadingState(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          CircularProgressIndicator(color: colorScheme.primary),
          const SizedBox(height: 14),
          Text(
            'Loading clinic overview...',
            style: theme.textTheme.bodyMedium?.copyWith(
              color: colorScheme.onSurfaceVariant,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState(BuildContext context) {
    return HospitalEmptyState(
      icon: Icons.dashboard_outlined,
      title: 'No data available',
      subtitle:
          'Dashboard data is currently unavailable. Please reload to continue.',
      action: SizedBox(
        width: double.infinity,
        height: 46,
        child: ElevatedButton.icon(
          onPressed: () {
            authController
              ..clearError()
              ..loadAdminDashboard();
          },
          icon: const Icon(Icons.refresh_rounded),
          label: const Text('Reload Dashboard'),
        ),
      ),
    );
  }

  Widget _buildErrorState(BuildContext context) {
    return HospitalEmptyState(
      icon: Icons.error_outline_rounded,
      title: 'Unable to load dashboard',
      subtitle: authController.errorMessage,
      action: SizedBox(
        width: double.infinity,
        height: 46,
        child: ElevatedButton.icon(
          onPressed: () {
            authController
              ..clearError()
              ..loadAdminDashboard();
          },
          icon: const Icon(Icons.refresh_rounded),
          label: const Text('Try Again'),
        ),
      ),
    );
  }

  void _handleBackPress() {
    final now = DateTime.now();
    if (_lastBackPressed == null ||
        now.difference(_lastBackPressed!) > const Duration(seconds: 2)) {
      _lastBackPressed = now;
      Get.snackbar(
        'Press again to exit',
        'Tap back again to close the app',
        snackPosition: SnackPosition.BOTTOM,
        backgroundColor: Colors.black87,
        colorText: Colors.white,
        margin: const EdgeInsets.all(16),
        borderRadius: 12,
        duration: const Duration(seconds: 2),
      );
      return;
    }
    SystemNavigator.pop();
  }

  Widget _buildHospitalLogo(
    BuildContext context,
    Hospital hospital,
    bool isMain,
  ) {
    final colorScheme = Theme.of(context).colorScheme;
    final iconColor = isMain ? colorScheme.primary : AppTheme.tealAccent;
    final fallback = Center(
      child: Icon(
        isMain ? Icons.star_rounded : Icons.local_hospital_rounded,
        color: iconColor,
        size: 24,
      ),
    );

    final logoUrl = hospital.logo;
    if (logoUrl != null && logoUrl.isNotEmpty) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: CachedNetworkImage(
          imageUrl: logoUrl,
          fit: BoxFit.cover,
          width: 48,
          height: 48,
          placeholder: (context, url) => fallback,
          errorWidget: (context, url, error) => fallback,
        ),
      );
    }
    return fallback;
  }

  Widget _buildWebInsightsSection(
    BuildContext context,
    HospitalDashboardData data, {
    required bool isDark,
    required bool isPureDark,
  }) {
    final pulse = data.enterprisePulse;
    final retention = data.patientRetention;
    final scheme = Theme.of(context).colorScheme;
    final cardColor = isPureDark
        ? AppTheme.pureDarkContainerHigh
        : scheme.surface;
    final revTotal =
        pulse.clinicRevenueMonth +
        pulse.pharmacyRevenueMonth +
        pulse.membershipRevenueMonth +
        pulse.emiRevenueMonth;

    final canAccounts = authController.hasModuleAccess('accounts');
    final canMemberships =
        authController.hasModuleAccess('memberships') ||
        authController.hasModuleAccess('loyalty');
    final canQueue = authController.hasModuleAccess('appointments');
    final canPatients = authController.hasModuleAccess('patients');
    final canSupply =
        authController.hasModuleAccess('warehouses') ||
        authController.hasModuleAccess('sterilization');

    final insightTiles = <Widget>[
      if (canMemberships)
        _buildInsightTile(
          context,
          title: 'Memberships & Wallet',
          primary: '${pulse.activeMemberships} Active Plans',
          secondary:
              '${pulse.expiringMemberships30d} exp • ${_formatMoneyCompact(pulse.walletCreditLiability)} wallet',
          icon: Icons.card_membership_rounded,
          accent: AppTheme.tertiaryColor,
          isPureDark: isPureDark,
          onTap: () => Get.toNamed(AppConstants.membershipsRoute),
        ),
      if (canQueue)
        _buildInsightTile(
          context,
          title: 'Chairside & Tele-Care',
          primary:
              '${pulse.chairsideWaiting} wait · ${pulse.chairsideSeated} seated',
          secondary:
              'Waitlist ${pulse.waitlistWaiting} • Tele ${pulse.teleToday} today',
          icon: Icons.chair_alt_rounded,
          accent: scheme.primary,
          isPureDark: isPureDark,
          onTap: () => Get.toNamed(AppConstants.chairsideQueueRoute),
        ),
      if (canPatients)
        _buildInsightTile(
          context,
          title: 'Patient Retention',
          primary: '${retention.retentionRate.toStringAsFixed(0)}% Retained',
          secondary:
              '${retention.newPatientsThisMonth} New • ${retention.returningPatients} Returning',
          icon: Icons.groups_rounded,
          accent: AppTheme.tealAccent,
          isPureDark: isPureDark,
          onTap: () => Get.toNamed(AppConstants.patientListManagement),
        ),
      if (canSupply)
        _buildInsightTile(
          context,
          title: 'Supply, OT & Cash',
          primary: '${pulse.fefoExpiring30d} FEFO · ${pulse.otToday} OT',
          secondary:
              'Bio: ${pulse.biomedicalDueSoon} • Drawer ${pulse.cashShiftStatus.toUpperCase()}',
          icon: Icons.inventory_2_rounded,
          accent: AppTheme.warningColor,
          isPureDark: isPureDark,
          onTap: () => Get.toNamed(AppConstants.supplyChainRoute),
        ),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (canAccounts && revTotal > 0) ...[
          Card(
            color: cardColor,
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Revenue Stream Mix',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        _formatMoneyCompact(revTotal),
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w800,
                          color: scheme.primary,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 9),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(5),
                    child: SizedBox(
                      height: 8,
                      child: Row(
                        children: [
                          if (pulse.clinicRevenueMonth > 0)
                            Flexible(
                              flex: (pulse.clinicRevenueMonth * 10)
                                  .round()
                                  .clamp(1, 1000000),
                              child: ColoredBox(color: scheme.primary),
                            ),
                          if (pulse.pharmacyRevenueMonth > 0)
                            Flexible(
                              flex: (pulse.pharmacyRevenueMonth * 10)
                                  .round()
                                  .clamp(1, 1000000),
                              child: const ColoredBox(
                                color: AppTheme.tealAccent,
                              ),
                            ),
                          if (pulse.membershipRevenueMonth > 0)
                            Flexible(
                              flex: (pulse.membershipRevenueMonth * 10)
                                  .round()
                                  .clamp(1, 1000000),
                              child: const ColoredBox(
                                color: AppTheme.tertiaryColor,
                              ),
                            ),
                          if (pulse.emiRevenueMonth > 0)
                            Flexible(
                              flex: (pulse.emiRevenueMonth * 10).round().clamp(
                                1,
                                1000000,
                              ),
                              child: const ColoredBox(
                                color: AppTheme.warningColor,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 9),
                  Wrap(
                    spacing: 12,
                    runSpacing: 4,
                    children: [
                      _mixLegend(
                        'Clinic',
                        _formatMoneyCompact(pulse.clinicRevenueMonth),
                        scheme.primary,
                      ),
                      _mixLegend(
                        'Pharmacy',
                        _formatMoneyCompact(pulse.pharmacyRevenueMonth),
                        AppTheme.tealAccent,
                      ),
                      _mixLegend(
                        'Memberships',
                        _formatMoneyCompact(pulse.membershipRevenueMonth),
                        AppTheme.tertiaryColor,
                      ),
                      if (pulse.emiRevenueMonth > 0)
                        _mixLegend(
                          'EMI',
                          _formatMoneyCompact(pulse.emiRevenueMonth),
                          AppTheme.warningColor,
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 10),
        ],
        if (insightTiles.isNotEmpty)
          LayoutBuilder(
            builder: (context, constraints) {
              final cols = constraints.maxWidth >= 700 ? 4 : 2;
              return GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: insightTiles.length,
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: cols,
                  crossAxisSpacing: 10,
                  mainAxisSpacing: 10,
                  mainAxisExtent: 108,
                ),
                itemBuilder: (c, i) => insightTiles[i],
              );
            },
          ),
        if (pulse.postOpRedFlags > 0 && canQueue) ...[
          const SizedBox(height: 10),
          Material(
            color: scheme.error.withValues(alpha: isDark ? 0.16 : 0.08),
            borderRadius: BorderRadius.circular(12),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: () => Get.toNamed(AppConstants.teleDentistryRoute),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: scheme.error.withValues(alpha: 0.35),
                  ),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.warning_amber_rounded,
                      size: 18,
                      color: scheme.error,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        '${pulse.postOpRedFlags} Post-Op Red Flag(s) require tele-care review',
                        style: TextStyle(
                          color: scheme.error,
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    Icon(
                      Icons.chevron_right_rounded,
                      size: 18,
                      color: scheme.error,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
        if (data.topTreatments.isNotEmpty) ...[
          const SizedBox(height: 10),
          Card(
            color: cardColor,
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Top Treatments',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 8),
                  ...data.topTreatments
                      .take(3)
                      .map(
                        (t) => Padding(
                          padding: const EdgeInsets.symmetric(vertical: 4),
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  t.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Text(
                                '${t.count}x • ${_formatMoneyCompact(t.revenue)}',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: scheme.primary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }

  Widget _mixLegend(String label, String value, Color color) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        DecoratedBox(
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          child: const SizedBox(width: 7, height: 7),
        ),
        const SizedBox(width: 5),
        Text(
          '$label $value',
          style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600),
        ),
      ],
    );
  }

  Widget _buildInsightTile(
    BuildContext context, {
    required String title,
    required String primary,
    required String secondary,
    required IconData icon,
    required Color accent,
    required bool isPureDark,
    required VoidCallback onTap,
  }) {
    final scheme = Theme.of(context).colorScheme;
    return Card(
      color: isPureDark ? AppTheme.pureDarkContainerHigh : scheme.surface,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () {
          HapticUtils.light();
          onTap();
        },
        child: Padding(
          padding: const EdgeInsets.all(11),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(icon, size: 15, color: accent),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                ],
              ),
              const Spacer(),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  primary,
                  maxLines: 1,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                    color: scheme.onSurface,
                  ),
                ),
              ),
              const SizedBox(height: 2),
              Text(
                secondary,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 10.5,
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _QuickActionItem {
  const _QuickActionItem({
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

class _StatCardData {
  const _StatCardData({
    required this.title,
    required this.value,
    required this.icon,
    required this.accent,
    required this.onTap,
  });

  final String title;
  final String value;
  final IconData icon;
  final Color accent;
  final VoidCallback onTap;
}
