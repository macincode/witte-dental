import 'package:cached_network_image/cached_network_image.dart';
import 'package:dio/dio.dart' show Options;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:witte_dental_pms/core/constants/api_endpoints.dart';
import 'package:witte_dental_pms/core/constants/app_constants.dart';
import 'package:witte_dental_pms/core/services/dio_service.dart';
import 'package:witte_dental_pms/features/admin/presentation/controllers/admin_dashboard_controller.dart';
import 'package:witte_dental_pms/features/auth/data/models/hospital_model.dart';
import 'package:witte_dental_pms/features/auth/presentation/controllers/auth_controller.dart';
import 'package:witte_dental_pms/features/dashboard/data/models/hospital_dashboard_response.dart';
import 'package:witte_dental_pms/features/dashboard/presentation/screens/hospital_dashboard_screen.dart';
import 'package:witte_dental_pms/features/dashboard/presentation/widgets/appointment_calendar_card.dart';
import 'package:witte_dental_pms/features/phase2/presentation/widgets/witte_copilot_scanner_widgets.dart';
import 'package:witte_dental_pms/features/shared/widgets/admin_bottom_nav.dart';
import 'package:witte_dental_pms/features/shared/widgets/clinical_activity_timeline.dart';
import 'package:witte_dental_pms/features/shared/widgets/network_aware_widget.dart';
import 'package:witte_dental_pms/features/shared/widgets/role_based_drawer.dart';

class AdminHomeScreen extends StatefulWidget {
  const AdminHomeScreen({super.key});

  @override
  State<AdminHomeScreen> createState() => _AdminHomeScreenState();
}

class _AdminHomeScreenState extends State<AdminHomeScreen> {
  final authController = Get.find<AuthController>();
  DateTime? _lastBackPressed;

  bool _loadingCalendarStats = false;
  HospitalDashboardData? _branchHomeData;
  Map<String, List<Map<String, dynamic>>> _appointmentsByDate = {};
  int? _loadedHospitalId;
  String? _loadedHospitalName;
  int _timelineReloadToken = 0;
  Worker? _hospitalSwitchWorker;

  // Brand Colors
  final Color _primaryBlue = const Color(0xFF145BD9);
  final Color _lightBlue = const Color(0xFF07BDFF);

  @override
  void initState() {
    super.initState();
    Get.put(AdminDashboardController(Get.find()));
    _hospitalSwitchWorker = ever(authController.hospitalSwitchVersion, (_) {
      if (mounted) {
        _loadActiveBranchOverview();
      }
    });
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await authController.loadAdminDashboard();
      await _loadActiveBranchOverview();
    });
  }

  @override
  void dispose() {
    _hospitalSwitchWorker?.dispose();
    super.dispose();
  }

  Future<void> _loadActiveBranchOverview({String? month}) async {
    final hospitals = authController.adminDashboard?.data.hospitals ?? const [];
    final activeId =
        authController.activeHospitalId ??
        (hospitals.isNotEmpty ? hospitals.first.id : null);
    if (activeId == null) return;

    var branchName = 'Branch Overview';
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
      // Non-fatal; admin overview still works
    } finally {
      if (mounted) setState(() => _loadingCalendarStats = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final backgroundColor = Theme.of(context).scaffoldBackgroundColor;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) {
          _handleBackPress();
        }
      },
      child: NetworkAwareWidget(
        child: Scaffold(
          backgroundColor: backgroundColor,
          drawer: const RoleBasedDrawer(),
          floatingActionButton: const FloatingCopilotFab(
            compact: true,
            dockAware: true,
          ),
          bottomNavigationBar: AdminBottomNavBar.forCurrentUser(),
          body: Column(
            children: [
              Expanded(
                child: Obx(() {
                  if (authController.isLoading) {
                    return Center(
                      child: CircularProgressIndicator(color: _primaryBlue),
                    );
                  }

                  if (authController.errorMessage.isNotEmpty) {
                    return _buildErrorState(context);
                  }

                  final adminDashboard = authController.adminDashboard;
                  if (adminDashboard == null) {
                    return _buildEmptyState(context);
                  }

                  return RefreshIndicator(
                    onRefresh: () async {
                      await authController.loadAdminDashboard();
                      await _loadActiveBranchOverview();
                    },
                    color: _primaryBlue,
                    child: CustomScrollView(
                      physics: const BouncingScrollPhysics(),
                      slivers: [
                        _buildSliverAppBar(context, isDark),
                        SliverPadding(
                          padding: const EdgeInsets.fromLTRB(20, 10, 20, 20),
                          sliver: SliverList(
                            delegate: SliverChildListDelegate([
                              _buildGreetingHeader(
                                context,
                                adminDashboard.data.business.ownerName,
                              ),
                              const SizedBox(height: 12),
                              _buildBusinessHero(
                                context,
                                adminDashboard.data.business,
                              ),
                              const SizedBox(height: 16),
                              _buildSectionTitle(context, 'Analytics Overview'),
                              _buildModernStatsGrid(
                                context,
                                adminDashboard.data.stats,
                                isDark,
                              ),
                              if (_branchHomeData != null ||
                                  _loadingCalendarStats) ...[
                                const SizedBox(height: 16),
                                _buildBranchSnapshotHeader(context),
                                const SizedBox(height: 10),
                                if (_branchHomeData != null) ...[
                                  _buildBranchQuickMetrics(_branchHomeData!),
                                  const SizedBox(height: 12),
                                  _buildWebInsightsSection(
                                    context,
                                    _branchHomeData!,
                                    isDark,
                                  ),
                                ],
                                const SizedBox(height: 12),
                                AppointmentCalendarCard(
                                  appointmentsByDate: _appointmentsByDate,
                                  isLoading: _loadingCalendarStats,
                                  onMonthChanged: (m) =>
                                      _loadActiveBranchOverview(month: m),
                                ),
                              ],
                              const SizedBox(height: 22),
                              if (authController.hasModuleAccess('timeline'))
                                ClinicalActivityTimeline(
                                  mode: ClinicalTimelineMode.admin,
                                  title: 'Live Clinic Activity Timeline',
                                  subtitle:
                                      'Recent visits and audit trail for ${_loadedHospitalName ?? 'active branch'}',
                                  reloadToken: _timelineReloadToken,
                                ),
                              const SizedBox(height: 24),
                              _buildSectionTitle(context, 'Hospital Branches'),
                              _buildHospitalsList(
                                context,
                                adminDashboard.data.hospitals,
                                isDark,
                              ),
                              const SizedBox(height: 40),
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

  // --- UI Components ---

  Widget _buildSliverAppBar(BuildContext context, bool isDark) {
    return SliverAppBar(
      floating: true,
      pinned: true,
      elevation: 0,
      backgroundColor: Theme.of(context).colorScheme.surface,
      iconTheme: IconThemeData(color: Theme.of(context).colorScheme.onSurface),
      leadingWidth: AppLogoDrawerButton.barLeadingWidth,
      titleSpacing: AppLogoDrawerButton.barTitleSpacing,
      leading: AppLogoDrawerButton.auto(context),
      title: Text(
        'Dashboard',
        style: TextStyle(
          color: Theme.of(context).colorScheme.onSurface,
          fontWeight: FontWeight.bold,
        ),
      ),
      actions: [
        IconButton(
          onPressed: () => _showLogoutDialog(context),
          icon: const Icon(Icons.logout_rounded),
          tooltip: 'logout'.tr,
        ),
        const SizedBox(width: 8),
      ],
    );
  }

  Widget _buildGreetingHeader(BuildContext context, String? ownerName) {
    final hour = DateTime.now().hour;
    var greeting = 'Good Morning';
    if (hour >= 12 && hour < 17) greeting = 'Good Afternoon';
    if (hour >= 17) greeting = 'Good Evening';

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Text(
            '$greeting, ${ownerName ?? 'Admin'}',
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: Theme.of(context).textTheme.bodySmall?.color,
              fontSize: 18,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildBusinessHero(BuildContext context, dynamic business) {
    // Safe data extraction (assuming your Business model maps these fields)
    final sub = business.subscription;
    final planName = sub?.plan?.name ?? 'Standard Plan';
    final status = sub?.status ?? 'inactive';
    final isActive = status == 'active';

    // Parse date safely
    var expiryText = 'N/A';
    if (sub?.currentPeriodEnd != null) {
      final date = DateTime.tryParse(sub.currentPeriodEnd.toString());
      if (date != null) {
        expiryText = '${date.day}/${date.month}/${date.year}';
      }
    }

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        gradient: LinearGradient(
          colors: [_primaryBlue, _lightBlue],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        boxShadow: [
          BoxShadow(
            color: _primaryBlue.withValues(alpha: 0.3),
            blurRadius: 20,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Stack(
        children: [
          // Background Decor
          Positioned(
            right: -20,
            top: -20,
            child: Icon(
              Icons.business,
              size: 150,
              color: Colors.white.withValues(alpha: 0.1),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Top Row: Type and Status Badge
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.2),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        (business.businessType ?? 'Business')
                            .toString()
                            .toUpperCase()
                            .replaceAll('_', ' '),
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    // Subscription Status Badge
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: isActive
                            ? Colors.greenAccent.shade400
                            : Colors.orangeAccent,
                        borderRadius: BorderRadius.circular(20),
                        boxShadow: const [
                          BoxShadow(
                            color: Colors.black12,
                            blurRadius: 4,
                            offset: Offset(0, 2),
                          ),
                        ],
                      ),
                      child: Row(
                        children: [
                          Icon(
                            isActive ? Icons.check_circle : Icons.warning,
                            size: 12,
                            color: Colors.black87,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            status.toString().toUpperCase(),
                            style: const TextStyle(
                              color: Colors.black87,
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),

                // Business Name
                Text(
                  business.name ?? 'Unknown Business',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 4),

                // Owner Info
                Row(
                  children: [
                    const Icon(
                      Icons.verified_user_outlined,
                      color: Colors.white70,
                      size: 16,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        'Owner: ${business.ownerName ?? 'N/A'}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white70,
                          fontSize: 14,
                        ),
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 20),
                Divider(color: Colors.white.withValues(alpha: 0.2)),
                const SizedBox(height: 10),

                // Plan & Expiry Footer
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'CURRENT PLAN',
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.6),
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          planName,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          'RENEWS ON',
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.6),
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          expiryText,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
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

  Widget _buildBranchSnapshotHeader(BuildContext context) {
    final name = _loadedHospitalName ?? 'Active Branch';
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Schedule & Stats',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 0.4,
                ),
              ),
              Text(
                name,
                style: Theme.of(context).textTheme.bodySmall,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
        if (_loadedHospitalId != null)
          TextButton.icon(
            onPressed: () {
              Get.to(
                () => HospitalDashboardScreen(
                  hospitalId: _loadedHospitalId!,
                  hospitalName: name,
                ),
              );
            },
            icon: const Icon(Icons.analytics_outlined, size: 18),
            label: const Text('Full Stats'),
          ),
      ],
    );
  }

  String _formatInrCompact(double amount) {
    if (amount >= 100000) {
      return '₹${(amount / 100000).toStringAsFixed(1)}L';
    }
    if (amount >= 1000) {
      return '₹${(amount / 1000).toStringAsFixed(1)}k';
    }
    return '₹${amount.round()}';
  }

  Widget _buildBranchQuickMetrics(HospitalDashboardData data) {
    final fmt = NumberFormat.compactCurrency(
      locale: 'en_IN',
      symbol: '₹',
      decimalDigits: 1,
    );
    final pay = data.paymentStats;
    return Column(
      children: [
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _buildMetricTile(
                fmt.format(data.stats.monthlyRevenue),
                'Monthly Revenue',
                _primaryBlue,
              ),
              const SizedBox(width: 8),
              _buildMetricTile(
                '${data.stats.monthlyAppointments}',
                'Month Visits',
                const Color(0xFF10B981),
              ),
              const SizedBox(width: 8),
              _buildMetricTile(
                '${data.delayStats.onTimePercentage}%',
                'On-Time Rate',
                const Color(0xFF8B5CF6),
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
                _formatInrCompact(pay.collectedThisMonth),
                'Paid (Month)',
                const Color(0xFF16A34A),
              ),
              const SizedBox(width: 8),
              _buildMetricTile(
                _formatInrCompact(pay.pendingPayments),
                'Unpaid / Due',
                const Color(0xFFD97706),
              ),
              const SizedBox(width: 8),
              _buildMetricTile(
                '${pay.collectionRate.toStringAsFixed(0)}%',
                'Collection Rate',
                _primaryBlue,
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildMetricTile(String value, String label, Color color) {
    return Expanded(
      child: Card(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 11),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  value,
                  maxLines: 1,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: color,
                  ),
                ),
              ),
              const SizedBox(height: 2),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSectionTitle(BuildContext context, String title) {
    return Text(
      title,
      style: const TextStyle(
        fontSize: 18,
        fontWeight: FontWeight.bold,
        letterSpacing: 0.5,
      ),
    );
  }

  Widget _buildModernStatsGrid(
    BuildContext context,
    dynamic stats,
    bool isDark,
  ) {
    return Column(
      children: [
        const SizedBox(height: 10),
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: _buildStatItem(
                  context,
                  'Hospitals',
                  stats.totalHospitals.toString(),
                  Icons.domain_add_rounded,
                  _lightBlue,
                  isDark,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _buildStatItem(
                  context,
                  'Patients',
                  stats.totalPatients.toString(),
                  Icons.people_alt_rounded,
                  _primaryBlue,
                  isDark,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: _buildStatItem(
                  context,
                  'Staff',
                  stats.totalStaff.toString(),
                  Icons.badge_rounded,
                  _primaryBlue,
                  isDark,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _buildStatItem(
                  context,
                  'Today',
                  stats.appointmentsToday.toString(),
                  Icons.calendar_month_rounded,
                  _lightBlue,
                  isDark,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildStatItem(
    BuildContext context,
    String title,
    String value,
    IconData icon,
    Color accentColor,
    bool isDark,
  ) {
    return GestureDetector(
      onTap: () {
        if (title == 'Patients') {
          Get.toNamed(AppConstants.patientListManagement);
        } else if (title == 'Staff') {
          Get.toNamed(AppConstants.staffListManagement);
        } else if (title == 'Today') {
          Get.toNamed(
            AppConstants.appointmentListManagement,
            arguments: const {'statusFilter': 'Today'},
          );
        } else if (title == 'Hospitals') {
          Get.toNamed(AppConstants.hospitalsListRoute);
        }
      },
      child: Container(
        padding: const EdgeInsets.all(11),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: Theme.of(context).colorScheme.outlineVariant,
          ),
          boxShadow: [
            if (!isDark)
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.04),
                blurRadius: 15,
                offset: const Offset(0, 5),
              ),
          ],
        ),
        child: Stack(
          children: [
            Positioned(
              right: -10,
              bottom: -10,
              child: Icon(
                icon,
                size: 50,
                color: accentColor.withValues(alpha: 0.1),
              ),
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  padding: const EdgeInsets.all(7),
                  decoration: BoxDecoration(
                    color: accentColor.withValues(alpha: 0.1),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(icon, color: accentColor, size: 18),
                ),
                const SizedBox(height: 8),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    value,
                    maxLines: 1,
                    style: TextStyle(
                      fontSize: 19,
                      fontWeight: FontWeight.bold,
                      color: Theme.of(context).colorScheme.onSurface,
                    ),
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11.5,
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHospitalsList(
    BuildContext context,
    List<dynamic> hospitals,
    bool isDark,
  ) {
    return ListView.separated(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: hospitals.length,
      separatorBuilder: (c, i) => const SizedBox(height: 12),
      itemBuilder: (context, index) {
        final hospital = hospitals[index];

        final bool isMain;
        final String city;
        final String state;
        final int hospitalId;
        final String hospitalName;
        final String hospitalCode;

        if (hospital is Map<String, dynamic>) {
          isMain = hospital['is_main'] ?? false;
          final address = hospital['address'] as Map<String, dynamic>?;
          city = address?['city'] ?? 'Unknown City';
          state = address?['state'] ?? '';
          hospitalId = hospital['id'];
          hospitalName = hospital['name'];
          hospitalCode = hospital['code']?.toString() ?? '';
        } else {
          // Assume it's a Hospital object
          isMain = hospital.isMain;
          city = hospital.address?['city'] ?? 'Unknown City';
          state = hospital.address?['state'] ?? '';
          hospitalId = hospital.id;
          hospitalName = hospital.name;
          hospitalCode = hospital.code?.toString() ?? '';
        }

        return DecoratedBox(
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: isMain
                  ? Theme.of(context).colorScheme.primary
                        .withValues(alpha: 0.45)
                  : Theme.of(context).colorScheme.outlineVariant,
              width: 1.5,
            ),
            boxShadow: [
              if (!isDark)
                BoxShadow(
                  color: Colors.grey.withValues(alpha: 0.05),
                  blurRadius: 10,
                  offset: const Offset(0, 4),
                ),
            ],
          ),
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              borderRadius: BorderRadius.circular(16),
              onTap: () async {
                final Map<String, dynamic> hospitalMap;
                if (hospital is Map) {
                  hospitalMap = Map<String, dynamic>.from(hospital);
                } else if (hospital is Hospital) {
                  hospitalMap = hospital.toJson();
                } else {
                  hospitalMap = {
                    'id': hospitalId,
                    'name': hospitalName,
                    'code': hospitalCode,
                    'is_main': isMain,
                  };
                }
                final switched = await authController.switchHospital(
                  hospitalMap,
                );
                if (!switched) return;
                await Get.to(
                  () => HospitalDashboardScreen(
                    hospitalId: hospitalId,
                    hospitalName: hospitalName,
                  ),
                );
                if (mounted) {
                  await authController.loadAdminDashboard();
                  await _loadActiveBranchOverview();
                }
              },
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    // Icon Container
                    Container(
                      width: 50,
                      height: 50,
                      decoration: BoxDecoration(
                        color: isMain
                            ? _primaryBlue.withValues(alpha: 0.1)
                            : _lightBlue.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: _buildHospitalLogo(hospital, isMain),
                    ),
                    const SizedBox(width: 16),
                    // Info Column
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Flexible(
                                child: Text(
                                  hospitalName,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 15,
                                  ),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              if (isMain) ...[
                                const SizedBox(width: 8),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 6,
                                    vertical: 2,
                                  ),
                                  decoration: BoxDecoration(
                                    color: _primaryBlue,
                                    borderRadius: BorderRadius.circular(4),
                                  ),
                                  child: const Text(
                                    'MAIN',
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontSize: 9,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                          const SizedBox(height: 4),
                          // Location Row
                          Row(
                            children: [
                              Icon(
                                Icons.location_on_outlined,
                                size: 12,
                                color: isDark
                                    ? Colors.grey[400]
                                    : Colors.grey[600],
                              ),
                              const SizedBox(width: 4),
                              Expanded(
                                child: Text(
                                  '$city, $state',
                                  style: TextStyle(
                                    color: isDark
                                        ? Colors.grey[400]
                                        : Colors.grey[600],
                                    fontSize: 12,
                                  ),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          // Code & License
                          Text(
                            'Code: $hospitalCode',
                            style: TextStyle(
                              color: isDark
                                  ? Colors.grey[500]
                                  : Colors.grey[500],
                              fontSize: 11,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Icon(
                      Icons.arrow_forward_ios_rounded,
                      size: 16,
                      color: isDark ? Colors.grey[600] : Colors.grey[300],
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildEmptyState(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: _primaryBlue.withValues(alpha: 0.1),
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.dashboard_outlined,
                size: 40,
                color: _primaryBlue,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'No data available',
              style: Theme.of(context).textTheme.titleMedium
                  ?.copyWith(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            Text(
              'Dashboard data is currently unavailable. Please reload to continue.',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 24),
            SizedBox(
              width: double.infinity,
              height: 45,
              child: ElevatedButton.icon(
                onPressed: () {
                  authController
                    ..clearError()
                    ..loadAdminDashboard();
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: _primaryBlue,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  elevation: 0,
                ),
                icon: const Icon(Icons.dashboard_rounded),
                label: const Text('Go to Dashboard'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildErrorState(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.error
                    .withValues(alpha: 0.1),
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.error_outline_rounded,
                size: 40,
                color: Theme.of(context).colorScheme.error,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'Unable to load dashboard',
              style: Theme.of(context).textTheme.titleMedium
                  ?.copyWith(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            Text(
              authController.errorMessage,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 24),
            SizedBox(
              width: double.infinity,
              height: 45,
              child: ElevatedButton.icon(
                onPressed: () {
                  authController
                    ..clearError()
                    ..loadAdminDashboard();
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: _primaryBlue,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  elevation: 0,
                ),
                icon: const Icon(Icons.refresh_rounded),
                label: const Text('Try Again'),
              ),
            ),
          ],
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

  Widget _buildHospitalLogo(dynamic hospital, bool isMain) {
    String? logoUrl;

    if (hospital is Map<String, dynamic>) {
      logoUrl = hospital['logo'] as String?;
    } else {
      logoUrl = hospital.logo;
    }

    if (logoUrl != null && logoUrl.isNotEmpty) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: CachedNetworkImage(
          imageUrl: logoUrl,
          fit: BoxFit.cover,
          width: 50,
          height: 50,
          placeholder: (context, url) => Center(
            child: Icon(
              isMain ? Icons.star_rounded : Icons.local_hospital_rounded,
              color: isMain ? _primaryBlue : _lightBlue,
              size: 26,
            ),
          ),
          errorWidget: (context, url, error) => Center(
            child: Icon(
              isMain ? Icons.star_rounded : Icons.local_hospital_rounded,
              color: isMain ? _primaryBlue : _lightBlue,
              size: 26,
            ),
          ),
        ),
      );
    }

    return Center(
      child: Icon(
        isMain ? Icons.star_rounded : Icons.local_hospital_rounded,
        color: isMain ? _primaryBlue : _lightBlue,
        size: 26,
      ),
    );
  }

  Widget _buildWebInsightsSection(
    BuildContext context,
    HospitalDashboardData data,
    bool isDark,
  ) {
    final pulse = data.enterprisePulse;
    final retention = data.patientRetention;
    final scheme = Theme.of(context).colorScheme;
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
              '${pulse.expiringMemberships30d} exp • ${_formatInrCompact(pulse.walletCreditLiability)} wallet',
          icon: Icons.card_membership_rounded,
          accent: const Color(0xFF8B5CF6),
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
          accent: _primaryBlue,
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
          accent: const Color(0xFF10B981),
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
          accent: const Color(0xFFD97706),
          onTap: () => Get.toNamed(AppConstants.supplyChainRoute),
        ),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (canAccounts && revTotal > 0) ...[
          Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Revenue Stream Mix',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        _formatInrCompact(revTotal),
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w800,
                          color: _primaryBlue,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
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
                              child: ColoredBox(color: _primaryBlue),
                            ),
                          if (pulse.pharmacyRevenueMonth > 0)
                            Flexible(
                              flex: (pulse.pharmacyRevenueMonth * 10)
                                  .round()
                                  .clamp(1, 1000000),
                              child: const ColoredBox(color: Color(0xFF14B8A6)),
                            ),
                          if (pulse.membershipRevenueMonth > 0)
                            Flexible(
                              flex: (pulse.membershipRevenueMonth * 10)
                                  .round()
                                  .clamp(1, 1000000),
                              child: const ColoredBox(color: Color(0xFF8B5CF6)),
                            ),
                          if (pulse.emiRevenueMonth > 0)
                            Flexible(
                              flex: (pulse.emiRevenueMonth * 10).round().clamp(
                                1,
                                1000000,
                              ),
                              child: const ColoredBox(color: Color(0xFFF59E0B)),
                            ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 12,
                    runSpacing: 4,
                    children: [
                      _mixLegend(
                        'Clinic',
                        _formatInrCompact(pulse.clinicRevenueMonth),
                        _primaryBlue,
                      ),
                      _mixLegend(
                        'Pharmacy',
                        _formatInrCompact(pulse.pharmacyRevenueMonth),
                        const Color(0xFF14B8A6),
                      ),
                      _mixLegend(
                        'Memberships',
                        _formatInrCompact(pulse.membershipRevenueMonth),
                        const Color(0xFF8B5CF6),
                      ),
                      if (pulse.emiRevenueMonth > 0)
                        _mixLegend(
                          'EMI',
                          _formatInrCompact(pulse.emiRevenueMonth),
                          const Color(0xFFF59E0B),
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
          GridView.count(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            crossAxisCount: 2,
            crossAxisSpacing: 10,
            mainAxisSpacing: 10,
            childAspectRatio: 1.65,
            children: insightTiles,
          ),
        if (pulse.postOpRedFlags > 0 && canQueue) ...[
          const SizedBox(height: 10),
          InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: () => Get.toNamed(AppConstants.teleDentistryRoute),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
              decoration: BoxDecoration(
                color: scheme.error.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: scheme.error.withValues(alpha: 0.35)),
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
        ],
        if (data.topTreatments.isNotEmpty) ...[
          const SizedBox(height: 10),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Top Treatments',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 6),
                  ...data.topTreatments
                      .take(3)
                      .map(
                        (t) => Padding(
                          padding: const EdgeInsets.symmetric(vertical: 3),
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  t.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ),
                              Text(
                                '${t.count}x • ${_formatInrCompact(t.revenue)}',
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                  color: _primaryBlue,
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
        const SizedBox(width: 4),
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
    required VoidCallback onTap,
  }) {
    final scheme = Theme.of(context).colorScheme;
    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(10),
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
                    fontSize: 13.5,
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

  void _showLogoutDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          title: const Text('Logout'),
          content: const Text('Are you sure you want to Logout?'),
          actionsPadding: const EdgeInsets.symmetric(
            horizontal: 16,
            vertical: 16,
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Cancel', style: TextStyle(color: Colors.grey)),
            ),
            ElevatedButton(
              onPressed: () {
                Navigator.of(context).pop();
                authController.logout();
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: Theme.of(context).colorScheme.error,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              child: const Text('Logout'),
            ),
          ],
        );
      },
    );
  }
}
