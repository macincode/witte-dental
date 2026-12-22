import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:witte_dental_pms/core/constants/app_constants.dart';
import 'package:witte_dental_pms/core/controllers/theme_controller.dart';
import 'package:witte_dental_pms/core/theme/app_theme.dart';
import 'package:witte_dental_pms/core/utils/haptic_utils.dart';
import 'package:witte_dental_pms/core/utils/treatment_formatter.dart';
import 'package:witte_dental_pms/features/auth/presentation/controllers/auth_controller.dart';
import 'package:witte_dental_pms/features/shared/widgets/hospital_ui.dart';

import '../../data/models/hospital_dashboard_response.dart';
import '../controllers/hospital_dashboard_controller.dart';
import '../widgets/appointment_calendar_card.dart';

class HospitalDashboardScreen extends StatefulWidget {
  const HospitalDashboardScreen({
    required this.hospitalId,
    required this.hospitalName,
    super.key,
  });
  final int hospitalId;
  final String hospitalName;

  @override
  State<HospitalDashboardScreen> createState() =>
      _HospitalDashboardScreenState();
}

class _HospitalDashboardScreenState extends State<HospitalDashboardScreen> {
  // Brand Colors
  final Color _primaryBlue = const Color(0xFF145BD9);
  final Color _lightBlue = const Color(0xFF07BDFF);
  final Color _purple = const Color(0xFF7B61FF);
  final Color _orange = const Color(0xFFFF9F43);

  late HospitalDashboardController _controller;
  late final String _controllerTag;

  @override
  void initState() {
    super.initState();
    _controllerTag = 'hospital_${widget.hospitalId}';
    _controller = Get.put(
      HospitalDashboardController(widget.hospitalId),
      tag: _controllerTag,
    );
  }

  @override
  void dispose() {
    if (Get.isRegistered<HospitalDashboardController>(tag: _controllerTag)) {
      Get.delete<HospitalDashboardController>(tag: _controllerTag);
    }
    super.dispose();
  }

  void _goToDashboard() {
    if (Navigator.of(context).canPop()) {
      Get.back();
      return;
    }
    final authController = Get.find<AuthController>();
    Get.offAllNamed(authController.getDashboardRouteForCurrentUser());
  }

  bool _isPureDark(BuildContext context) {
    return (Get.isRegistered<ThemeController>() &&
            Get.find<ThemeController>().isPureDark) ||
        Theme.of(context).scaffoldBackgroundColor ==
            AppTheme.pureDarkBackgroundColor;
  }

  Color _resolvedCardColor(BuildContext context) {
    final theme = Theme.of(context);
    if (_isPureDark(context)) return AppTheme.pureDarkContainerHigh;
    if (theme.brightness == Brightness.dark) {
      return AppTheme.darkThemeSurfaceColor;
    }
    return AppTheme.lightThemeSurfaceColor;
  }

  Color _resolvedBorderColor(BuildContext context) {
    if (_isPureDark(context)) return AppTheme.pureDarkBorderColor;
    return Theme.of(context).colorScheme.outlineVariant;
  }

  BoxDecoration _dashboardCardDecoration(
    BuildContext context, {
    double radius = 20,
    Color? cardColor,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final pureDark = _isPureDark(context);
    return BoxDecoration(
      color: cardColor ?? _resolvedCardColor(context),
      borderRadius: BorderRadius.circular(radius),
      border: Border.all(color: _resolvedBorderColor(context)),
      boxShadow: isDark || pureDark
          ? null
          : [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.03),
                blurRadius: 12,
                offset: const Offset(0, 4),
              ),
            ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final backgroundColor = Theme.of(context).scaffoldBackgroundColor;
    final cardColor = _resolvedCardColor(context);
    final textColor = Theme.of(context).colorScheme.onSurface;

    return Scaffold(
      backgroundColor: backgroundColor,
      body: Obx(() {
        if (_controller.isLoading) {
          return Scaffold(
            backgroundColor: backgroundColor,
            appBar: _buildFallbackAppBar(context, isDark),
            body: Center(child: CircularProgressIndicator(color: _primaryBlue)),
          );
        }

        if (_controller.errorMessage.isNotEmpty) {
          return Scaffold(
            backgroundColor: backgroundColor,
            appBar: _buildFallbackAppBar(context, isDark),
            body: _buildErrorState(context, _controller.errorMessage),
          );
        }

        final data = _controller.dashboardData;
        if (data == null) {
          return Scaffold(
            backgroundColor: backgroundColor,
            appBar: _buildFallbackAppBar(context, isDark),
            body: _buildEmptyState(context, textColor),
          );
        }

        return RefreshIndicator(
          onRefresh: _controller.loadDashboard,
          color: _primaryBlue,
          child: CustomScrollView(
            physics: const BouncingScrollPhysics(),
            slivers: [
              _buildSliverAppBar(context, isDark, widget.hospitalName),
              SliverPadding(
                padding: const EdgeInsets.all(20),
                sliver: SliverList(
                  delegate: SliverChildListDelegate([
                    _buildHospitalInfoCard(
                      context,
                      widget.hospitalId,
                      widget.hospitalName,
                      cardColor,
                      textColor,
                      isDark,
                    ),
                    const SizedBox(height: 18),
                    _buildSectionHeader(
                      context,
                      'Lifetime Practice Overview',
                      textColor,
                    ),
                    const SizedBox(height: 10),
                    _buildLifetimeStatsRow(
                      context,
                      data.stats,
                      cardColor,
                      textColor,
                      isDark,
                    ),
                    const SizedBox(height: 20),
                    _buildSectionHeader(
                      context,
                      'Performance Trends',
                      textColor,
                    ),
                    _buildTrendsGrid(
                      context,
                      data.stats,
                      cardColor,
                      textColor,
                      isDark,
                    ),
                    const SizedBox(height: 20),
                    _buildSectionHeader(
                      context,
                      'Schedule & Appointment Calendar',
                      textColor,
                    ),
                    const SizedBox(height: 10),
                    AppointmentCalendarCard(
                      appointmentsByDate: _controller.appointmentsByDate,
                      isLoading: _controller.calendarLoading,
                      onMonthChanged: (m) =>
                          _controller.loadDashboard(month: m),
                    ),
                    const SizedBox(height: 18),
                    _buildAppointmentsStrip(
                      context,
                      title:
                          "Today's Appointments (${data.todayAppointments.length})",
                      items: data.todayAppointments,
                      emptyLabel: 'No appointments scheduled today.',
                      accentColor: AppTheme.primaryColor,
                    ),
                    const SizedBox(height: 14),
                    _buildAppointmentsStrip(
                      context,
                      title:
                          'Upcoming 7-Day Visits (${_controller.upcomingAppointments.length})',
                      items: _controller.upcomingAppointments,
                      emptyLabel:
                          'No upcoming appointments in the next 7 days.',
                      accentColor: AppTheme.successColor,
                    ),
                    const SizedBox(height: 20),
                    _buildSectionHeader(
                      context,
                      'Enterprise Command & Revenue Mix',
                      textColor,
                    ),
                    const SizedBox(height: 12),
                    _buildEnterprisePulseSection(
                      context,
                      data.enterprisePulse,
                      cardColor,
                      textColor,
                      isDark,
                    ),
                    const SizedBox(height: 20),
                    _buildSectionHeader(
                      context,
                      'Financial Analytics',
                      textColor,
                    ),
                    const SizedBox(height: 12),
                    _buildRevenueChartCard(
                      context,
                      data.revenueChart,
                      cardColor,
                      textColor,
                      isDark,
                    ),
                    const SizedBox(height: 20),
                    _buildSectionHeader(
                      context,
                      'Operational Efficiency',
                      textColor,
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: _buildEfficiencyCard(
                            context,
                            'On-Time Rate',
                            '${data.delayStats.onTimePercentage}%',
                            Colors.green,
                            data.delayStats.onTimePercentage.toDouble() / 100,
                            cardColor,
                            textColor,
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: _buildEfficiencyCard(
                            context,
                            'Collection Rate',
                            '${data.paymentStats.collectionRate}%',
                            _primaryBlue,
                            data.paymentStats.collectionRate / 100,
                            cardColor,
                            textColor,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 20),
                    _buildSectionHeader(
                      context,
                      'Retention & Collections',
                      textColor,
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: _buildRetentionCard(
                            context,
                            data.patientRetention,
                            cardColor,
                            textColor,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: _buildPaymentCard(
                            context,
                            data.paymentStats,
                            cardColor,
                            textColor,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 20),
                    _buildSectionHeader(context, 'Top Treatments', textColor),
                    const SizedBox(height: 12),
                    _buildTopTreatmentsCard(
                      context,
                      data.topTreatments,
                      cardColor,
                      textColor,
                      isDark,
                    ),
                    const SizedBox(height: 20),
                    _buildSectionHeader(
                      context,
                      'Doctor Performance',
                      textColor,
                    ),
                    const SizedBox(height: 12),
                    _buildDoctorPerformanceCard(
                      context,
                      data.doctorPerformance,
                      cardColor,
                      textColor,
                      isDark,
                    ),
                    const SizedBox(height: 20),
                    _buildSectionHeader(context, 'Peak Hours', textColor),
                    const SizedBox(height: 12),
                    _buildPeakHoursCard(
                      context,
                      data.peakHours,
                      cardColor,
                      textColor,
                      isDark,
                    ),
                    if (data.quickStats.popularTreatments.isNotEmpty) ...[
                      const SizedBox(height: 20),
                      _buildSectionHeader(
                        context,
                        'Most Requested Treatments',
                        textColor,
                      ),
                      const SizedBox(height: 12),
                      _buildPopularTreatmentsWrap(
                        context,
                        data.quickStats.popularTreatments,
                      ),
                    ],
                    const SizedBox(height: 20),
                    _buildSectionHeader(
                      context,
                      'Patient Demographics',
                      textColor,
                    ),
                    const SizedBox(height: 12),
                    _buildDemographicsCard(
                      context,
                      data.quickStats.patientDemographics,
                      cardColor,
                      textColor,
                    ),
                    const SizedBox(height: 20),
                    _buildSectionHeader(context, 'Recent Activity', textColor),
                    const SizedBox(height: 12),
                    _buildActivityList(
                      context,
                      data.recentActivities,
                      cardColor,
                      textColor,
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
    );
  }

  // --- UI Components ---

  Widget _buildSliverAppBar(BuildContext context, bool isDark, String title) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final pureDark = _isPureDark(context);
    final appBarBg = pureDark
        ? AppTheme.pureDarkBackgroundColor
        : scheme.surface;
    final borderColor = _resolvedBorderColor(context);

    return SliverAppBar(
      floating: true,
      pinned: true,
      elevation: 0,
      surfaceTintColor: Colors.transparent,
      backgroundColor: appBarBg,
      leading: IconButton(
        tooltip: 'Back to branches',
        icon: Icon(
          Icons.arrow_back_ios_new_rounded,
          color: scheme.onSurface,
          size: 20,
        ),
        onPressed: () {
          HapticUtils.light();
          Get.back();
        },
      ),
      title: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.titleMedium?.copyWith(
              color: scheme.onSurface,
              fontWeight: FontWeight.w800,
              fontSize: 17.5,
            ),
          ),
          Text(
            'Branch analytics & operations',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.bodySmall?.copyWith(
              color: scheme.onSurfaceVariant,
              fontSize: 11.5,
            ),
          ),
        ],
      ),
      actions: [
        Padding(
          padding: const EdgeInsets.only(right: 12),
          child: Tooltip(
            message: 'Calendar & Schedule',
            child: InkWell(
              onTap: () {
                HapticUtils.light();
                _showCalendarScheduleSheet(context);
              },
              borderRadius: BorderRadius.circular(12),
              child: Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: scheme.primary.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: scheme.primary.withValues(alpha: 0.25),
                  ),
                ),
                child: Icon(
                  Icons.calendar_month_outlined,
                  color: scheme.primary,
                  size: 20,
                ),
              ),
            ),
          ),
        ),
      ],
      bottom: PreferredSize(
        preferredSize: const Size.fromHeight(1),
        child: Divider(
          height: 1,
          thickness: 0.8,
          color: borderColor.withValues(alpha: 0.65),
        ),
      ),
    );
  }

  void _showCalendarScheduleSheet(BuildContext context) {
    final data = _controller.dashboardData;
    final currentMonth = data?.calendarData.currentMonth ?? 'Schedule';
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final sheetBg = _isPureDark(context)
        ? AppTheme.pureDarkBackgroundColor
        : scheme.surface;
    final borderColor = _resolvedBorderColor(context);

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: sheetBg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => SafeArea(
        child: DraggableScrollableSheet(
          expand: false,
          initialChildSize: 0.8,
          minChildSize: 0.45,
          maxChildSize: 0.94,
          builder: (_, scrollCtrl) => Column(
            children: [
              const SizedBox(height: 10),
              Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: scheme.onSurfaceVariant.withValues(alpha: 0.35),
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: scheme.primary.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Icon(
                        Icons.calendar_month_rounded,
                        color: scheme.primary,
                        size: 20,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Branch Schedule • $currentMonth',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(ctx).textTheme.titleMedium
                                ?.copyWith(fontWeight: FontWeight.w800),
                          ),
                          Text(
                            widget.hospitalName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(ctx).textTheme.bodySmall
                                ?.copyWith(color: scheme.onSurfaceVariant),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    FilledButton.icon(
                      onPressed: () {
                        Navigator.of(ctx).pop();
                        Get.toNamed(AppConstants.appointmentListManagement);
                      },
                      icon: const Icon(Icons.list_alt_rounded, size: 16),
                      label: const Text('All Visits'),
                    ),
                  ],
                ),
              ),
              Divider(height: 1, color: borderColor.withValues(alpha: 0.7)),
              Expanded(
                child: ListView(
                  controller: scrollCtrl,
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
                  children: [
                    Obx(
                      () => AppointmentCalendarCard(
                        appointmentsByDate: _controller.appointmentsByDate,
                        isLoading: _controller.calendarLoading,
                        onMonthChanged: (m) =>
                            _controller.loadDashboard(month: m),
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

  Widget _buildLifetimeStatsRow(
    BuildContext context,
    HospitalStats stats,
    Color cardColor,
    Color textColor,
    bool isDark,
  ) {
    final compactFmt = NumberFormat.compactCurrency(
      locale: 'en_IN',
      symbol: '₹',
      decimalDigits: 1,
    );
    return Row(
      children: [
        Expanded(
          child: _LifetimeMiniCard(
            label: 'Lifetime Revenue',
            value: compactFmt.format(stats.lifetimeRevenue),
            icon: Icons.currency_rupee_rounded,
            color: AppTheme.successColor,
            cardColor: cardColor,
            textColor: textColor,
            isDark: isDark,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _LifetimeMiniCard(
            label: 'All Patients',
            value: '${stats.lifetimePatients}',
            icon: Icons.groups_rounded,
            color: _primaryBlue,
            cardColor: cardColor,
            textColor: textColor,
            isDark: isDark,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _LifetimeMiniCard(
            label: 'All Visits',
            value: '${stats.lifetimeAppointments}',
            icon: Icons.event_available_rounded,
            color: _purple,
            cardColor: cardColor,
            textColor: textColor,
            isDark: isDark,
          ),
        ),
      ],
    );
  }

  Widget _buildAppointmentsStrip(
    BuildContext context, {
    required String title,
    required List<dynamic> items,
    required String emptyLabel,
    required Color accentColor,
  }) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final borderColor = _resolvedBorderColor(context);

    return Container(
      decoration: _dashboardCardDecoration(context, radius: 20),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(7),
                decoration: BoxDecoration(
                  color: accentColor.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(
                  Icons.schedule_rounded,
                  size: 16,
                  color: accentColor,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              TextButton(
                onPressed: () =>
                    Get.toNamed(AppConstants.appointmentListManagement),
                child: const Text('View All'),
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (items.isEmpty)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 12),
              decoration: BoxDecoration(
                color: scheme.surfaceContainerHighest.withValues(alpha: 0.45),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                emptyLabel,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
            )
          else
            ...items.take(5).map((raw) {
              final m = raw is Map
                  ? Map<String, dynamic>.from(raw)
                  : <String, dynamic>{};
              final patient =
                  (m['patient_name'] ??
                          '${m['patient_first_name'] ?? ''} ${m['patient_surname'] ?? ''}')
                      .toString()
                      .trim();
              final doctor = formatDoctorName(m['doctor_name']);
              final treatment = formatTreatmentSummary(m);
              final date = formatAppointmentDate(m['appointment_date']);
              final time = (m['appointment_time'] ?? '').toString();
              final status =
                  (m['status'] ?? m['appointment_status'] ?? 'pending')
                      .toString();
              return Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Material(
                  color: scheme.surfaceContainerHighest.withValues(alpha: 0.35),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                    side: BorderSide(color: borderColor.withValues(alpha: 0.6)),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: () => HospitalDetailSheet.show(
                      context,
                      title: patient.isNotEmpty ? patient : 'Patient Visit',
                      subtitle: '$date ${time.isNotEmpty ? '• $time' : ''}',
                      badge: status,
                      icon: Icons.calendar_today_rounded,
                      fields: [
                        HospitalDetailField(
                          label: 'Treatment',
                          value: treatment,
                        ),
                        HospitalDetailField(label: 'Doctor', value: doctor),
                        HospitalDetailField(
                          label: 'Time',
                          value: time.isNotEmpty ? time : 'Scheduled',
                        ),
                      ],
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                      child: Row(
                        children: [
                          CircleAvatar(
                            radius: 17,
                            backgroundColor: accentColor.withValues(
                              alpha: 0.14,
                            ),
                            child: Icon(
                              Icons.person_outline_rounded,
                              size: 16,
                              color: accentColor,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  patient.isNotEmpty ? patient : 'Patient',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: theme.textTheme.bodyMedium?.copyWith(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  [
                                    if (time.isNotEmpty) time,
                                    doctor,
                                    treatment,
                                  ].join(' • '),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: scheme.onSurfaceVariant,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          HospitalStatusBadge(label: status),
                          const SizedBox(width: 4),
                          Icon(
                            Icons.chevron_right_rounded,
                            size: 18,
                            color: scheme.onSurfaceVariant,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            }),
        ],
      ),
    );
  }

  Widget _buildPopularTreatmentsWrap(
    BuildContext context,
    List<PopularTreatment> popular,
  ) {
    final theme = Theme.of(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        final itemWidth = ((constraints.maxWidth - 10) / 2).clamp(120.0, 260.0);
        return Wrap(
          spacing: 10,
          runSpacing: 10,
          children: popular.take(6).map((item) {
            return SizedBox(
              width: itemWidth,
              child: Container(
                decoration: _dashboardCardDecoration(context, radius: 18),
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        CircleAvatar(
                          radius: 14,
                          backgroundColor: _purple.withValues(alpha: 0.14),
                          child: Text(
                            '${item.count}',
                            style: TextStyle(
                              color: _purple,
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        const Spacer(),
                        Text(
                          '${item.percentage.toStringAsFixed(0)}%',
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: _purple,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      item.name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            );
          }).toList(),
        );
      },
    );
  }

  Widget _buildSectionHeader(
    BuildContext context,
    String title,
    Color textColor,
  ) {
    return Row(
      children: [
        Expanded(
          child: Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 16.5,
              fontWeight: FontWeight.w800,
              color: textColor,
              letterSpacing: -0.2,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildTrendsGrid(
    BuildContext context,
    HospitalStats stats,
    Color cardColor,
    Color textColor,
    bool isDark,
  ) {
    return Column(
      children: [
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: _buildTrendCard(
                  'Total Patients',
                  stats.totalPatients.toString(),
                  stats.trends.patients.direction,
                  Icons.people_alt_rounded,
                  _lightBlue,
                  cardColor,
                  textColor,
                  isDark,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _buildTrendCard(
                  'Revenue',
                  '₹${stats.monthlyRevenue}',
                  stats.trends.revenue.direction,
                  Icons.currency_rupee_rounded,
                  const Color(0xFF00C853),
                  cardColor,
                  textColor,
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
                child: _buildTrendCard(
                  'Appointments',
                  stats.todayAppointments.toString(),
                  stats.trends.appointments.direction,
                  Icons.calendar_today_rounded,
                  _purple,
                  cardColor,
                  textColor,
                  isDark,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _buildTrendCard(
                  'Active Staff',
                  stats.activeStaff.toString(),
                  'flat',
                  Icons.medical_services_rounded,
                  _orange,
                  cardColor,
                  textColor,
                  isDark,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildTrendCard(
    String title,
    String value,
    String trend,
    IconData icon,
    Color accentColor,
    Color cardColor,
    Color textColor,
    bool isDark,
  ) {
    final isUp = trend == 'up';
    final trendIcon = isUp
        ? Icons.trending_up_rounded
        : (trend == 'down'
              ? Icons.trending_down_rounded
              : Icons.remove_rounded);
    final trendColor = isUp
        ? AppTheme.successColor
        : (trend == 'down'
              ? AppTheme.errorColor
              : Theme.of(context).colorScheme.onSurfaceVariant);

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: _dashboardCardDecoration(
        context,
        radius: 20,
        cardColor: cardColor,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: accentColor.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, color: accentColor, size: 18),
              ),
              if (trend != 'flat')
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 7,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: trendColor.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Icon(trendIcon, color: trendColor, size: 15),
                ),
            ],
          ),
          const SizedBox(height: 12),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              maxLines: 1,
              style: TextStyle(
                fontSize: 21,
                fontWeight: FontWeight.w800,
                color: textColor,
              ),
            ),
          ),
          const SizedBox(height: 2),
          Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 12,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRevenueChartCard(
    BuildContext context,
    RevenueChart chartData,
    Color cardColor,
    Color textColor,
    bool isDark,
  ) {
    // Transform data for chart
    final spots = chartData.monthlyData.asMap().entries.map((e) {
      return FlSpot(e.key.toDouble(), e.value.revenue);
    }).toList();

    return Container(
      height: 300,
      padding: const EdgeInsets.all(20),
      decoration: _dashboardCardDecoration(
        context,
        radius: 22,
        cardColor: cardColor,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Total Revenue',
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                        fontSize: 12,
                      ),
                    ),
                    const SizedBox(height: 4),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        '₹${chartData.totalRevenue}',
                        maxLines: 1,
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                          color: textColor,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color:
                        (chartData.growthPercentage >= 0
                                ? Colors.green
                                : Colors.red)
                            .withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    '${chartData.growthPercentage >= 0 ? '↑' : '↓'} ${chartData.growthPercentage.abs().toStringAsFixed(1)}% · 6M',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: chartData.growthPercentage >= 0
                          ? Colors.green
                          : Colors.red,
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 24),
          Expanded(
            child: LineChart(
              LineChartData(
                gridData: const FlGridData(show: false),
                titlesData: FlTitlesData(
                  bottomTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      getTitlesWidget: (value, meta) {
                        if (value.toInt() >= 0 &&
                            value.toInt() < chartData.monthlyData.length) {
                          return Padding(
                            padding: const EdgeInsets.only(top: 8),
                            child: Text(
                              chartData.monthlyData[value.toInt()].month,
                              style: TextStyle(
                                color: isDark
                                    ? Colors.grey[500]
                                    : Colors.grey[600],
                                fontSize: 10,
                              ),
                            ),
                          );
                        }
                        return const Text('');
                      },
                      interval: 1,
                    ),
                  ),
                  leftTitles: const AxisTitles(),
                  topTitles: const AxisTitles(),
                  rightTitles: const AxisTitles(),
                ),
                borderData: FlBorderData(show: false),
                minX: 0,
                maxX: (chartData.monthlyData.length - 1).toDouble(),
                minY: 0,
                lineBarsData: [
                  LineChartBarData(
                    spots: spots,
                    isCurved: true,
                    color: _primaryBlue,
                    barWidth: 3,
                    isStrokeCapRound: true,
                    dotData: const FlDotData(show: false),
                    belowBarData: BarAreaData(
                      show: true,
                      gradient: LinearGradient(
                        colors: [
                          _primaryBlue.withValues(alpha: 0.2),
                          _primaryBlue.withValues(alpha: 0),
                        ],
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEfficiencyCard(
    BuildContext context,
    String title,
    String value,
    Color color,
    double percent,
    Color cardColor,
    Color textColor,
  ) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: _dashboardCardDecoration(
        context,
        radius: 20,
        cardColor: cardColor,
      ),
      child: Column(
        children: [
          SizedBox(
            height: 80,
            width: 80,
            child: Stack(
              children: [
                Center(
                  child: SizedBox(
                    width: 80,
                    height: 80,
                    child: CircularProgressIndicator(
                      value: percent,
                      backgroundColor: color.withValues(alpha: 0.12),
                      color: color,
                      strokeWidth: 8,
                      strokeCap: StrokeCap.round,
                    ),
                  ),
                ),
                Center(
                  child: Text(
                    '${(percent * 100).toInt()}%',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      color: textColor,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDemographicsCard(
    BuildContext context,
    PatientDemographics demographics,
    Color cardColor,
    Color textColor,
  ) {
    final male = demographics.genderDistribution.male;
    final female = demographics.genderDistribution.female;
    final ageGroups = demographics.ageGroups;

    if (male.count == 0 && female.count == 0 && ageGroups.isEmpty) {
      return Container(
        padding: const EdgeInsets.all(20),
        decoration: _dashboardCardDecoration(
          context,
          radius: 20,
          cardColor: cardColor,
        ),
        child: Center(
          child: Text(
            'No demographic data yet',
            style: TextStyle(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: _dashboardCardDecoration(
        context,
        radius: 22,
        cardColor: cardColor,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Age Distribution
          if (ageGroups.isNotEmpty) ...[
            Text(
              'Age Distribution',
              style: TextStyle(
                fontWeight: FontWeight.bold,
                color: textColor,
                fontSize: 16,
              ),
            ),
            const SizedBox(height: 16),
            ...ageGroups.map((age) {
              final colors = [_primaryBlue, _lightBlue, _purple, _orange];
              final color = colors[ageGroups.indexOf(age) % colors.length];
              return Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Row(
                  children: [
                    Container(
                      width: 12,
                      height: 12,
                      decoration: BoxDecoration(
                        color: color,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      age.range,
                      style: TextStyle(color: Colors.grey[600], fontSize: 12),
                    ),
                    const Spacer(),
                    Text(
                      '${age.count} (${age.percentage.toStringAsFixed(1)}%)',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: textColor,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              );
            }),
            const SizedBox(height: 20),
          ],
          // Gender Distribution
          if (male.count > 0 || female.count > 0) ...[
            Text(
              'Gender Distribution',
              style: TextStyle(
                fontWeight: FontWeight.bold,
                color: textColor,
                fontSize: 16,
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: _primaryBlue.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Column(
                      children: [
                        Text(
                          male.count.toString(),
                          style: TextStyle(
                            fontSize: 24,
                            fontWeight: FontWeight.bold,
                            color: _primaryBlue,
                          ),
                        ),
                        Text(
                          'Male (${male.percentage.toStringAsFixed(1)}%)',
                          style: TextStyle(
                            color: Colors.grey[600],
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFF6B6B).withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Column(
                      children: [
                        Text(
                          female.count.toString(),
                          style: const TextStyle(
                            fontSize: 24,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFFFF6B6B),
                          ),
                        ),
                        Text(
                          'Female (${female.percentage.toStringAsFixed(1)}%)',
                          style: TextStyle(
                            color: Colors.grey[600],
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildActivityList(
    BuildContext context,
    List<RecentActivity> activities,
    Color cardColor,
    Color textColor,
    bool isDark,
  ) {
    if (activities.isEmpty) {
      return Container(
        padding: const EdgeInsets.all(20),
        decoration: _dashboardCardDecoration(
          context,
          radius: 20,
          cardColor: cardColor,
        ),
        child: Center(
          child: Text(
            'No recent activities',
            style: TextStyle(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
        ),
      );
    }

    final borderColor = _resolvedBorderColor(context);
    return DecoratedBox(
      decoration: _dashboardCardDecoration(
        context,
        radius: 22,
        cardColor: cardColor,
      ),
      child: ListView.separated(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        itemCount: activities.length,
        separatorBuilder: (c, i) =>
            Divider(height: 1, color: borderColor.withValues(alpha: 0.6)),
        itemBuilder: (context, index) {
          final activity = activities[index];
          return Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: _lightBlue.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    Icons.notifications_active_outlined,
                    color: _lightBlue,
                    size: 20,
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        activity.message,
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          color: textColor,
                          fontSize: 14,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        activity.time,
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildTopTreatmentsCard(
    BuildContext context,
    List<TopTreatment> treatments,
    Color cardColor,
    Color textColor,
    bool isDark,
  ) {
    if (treatments.isEmpty) {
      return Container(
        padding: const EdgeInsets.all(20),
        decoration: _dashboardCardDecoration(
          context,
          radius: 20,
          cardColor: cardColor,
        ),
        child: Center(
          child: Text(
            'No treatment data available',
            style: TextStyle(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
        ),
      );
    }

    final colors = [_primaryBlue, _lightBlue, _purple, _orange, Colors.green];

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: _dashboardCardDecoration(
        context,
        radius: 22,
        cardColor: cardColor,
      ),
      child: Column(
        children: treatments.take(5).map((treatment) {
          final index = treatments.indexOf(treatment);
          final color = colors[index % colors.length];
          return Padding(
            padding: const EdgeInsets.only(bottom: 16),
            child: Row(
              children: [
                Container(
                  width: 24,
                  height: 24,
                  decoration: BoxDecoration(
                    color: color,
                    shape: BoxShape.circle,
                  ),
                  child: Center(
                    child: Text(
                      '${index + 1}',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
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
                        treatment.name,
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          color: textColor,
                          fontSize: 14,
                        ),
                      ),
                      Text(
                        '${treatment.count} procedures',
                        style: TextStyle(
                          color: isDark ? Colors.grey[400] : Colors.grey[600],
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
                Text(
                  '₹${(treatment.revenue / 1000).toStringAsFixed(0)}k Revenue',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: color,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _buildDoctorPerformanceCard(
    BuildContext context,
    List<DoctorPerformance> doctors,
    Color cardColor,
    Color textColor,
    bool isDark,
  ) {
    if (doctors.isEmpty) {
      return Container(
        padding: const EdgeInsets.all(20),
        decoration: _dashboardCardDecoration(
          context,
          radius: 20,
          cardColor: cardColor,
        ),
        child: Center(
          child: Text(
            'No doctor performance data',
            style: TextStyle(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: _dashboardCardDecoration(
        context,
        radius: 22,
        cardColor: cardColor,
      ),
      child: Column(
        children: doctors.map((doctor) {
          return Padding(
            padding: const EdgeInsets.only(bottom: 16),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 20,
                  backgroundColor: _primaryBlue.withValues(alpha: 0.1),
                  child: Text(
                    doctor.name
                        .trim()
                        .split(RegExp(r'\s+'))
                        .where((n) => n.isNotEmpty)
                        .map((n) => n[0])
                        .take(2)
                        .join()
                        .toUpperCase(),
                    style: TextStyle(
                      color: _primaryBlue,
                      fontWeight: FontWeight.bold,
                      fontSize: 12,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        doctor.name,
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          color: textColor,
                          fontSize: 14,
                        ),
                      ),
                      Row(
                        children: [
                          const Icon(Icons.star, color: Colors.amber, size: 14),
                          const SizedBox(width: 4),
                          Text(
                            doctor.rating.toStringAsFixed(1),
                            style: TextStyle(
                              color: isDark
                                  ? Colors.grey[400]
                                  : Colors.grey[600],
                              fontSize: 12,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Text(
                            '${doctor.patientsTreated} patients',
                            style: TextStyle(
                              color: isDark
                                  ? Colors.grey[400]
                                  : Colors.grey[600],
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                Text(
                  '₹${(doctor.revenue / 100000).toStringAsFixed(1)}L',
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    color: Colors.green,
                    fontSize: 14,
                  ),
                ),
              ],
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _buildRetentionCard(
    BuildContext context,
    PatientRetention retention,
    Color cardColor,
    Color textColor,
  ) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: _dashboardCardDecoration(
        context,
        radius: 20,
        cardColor: cardColor,
      ),
      child: Column(
        children: [
          Text(
            '${retention.retentionRate.toStringAsFixed(0)}%',
            style: TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.bold,
              color: textColor,
            ),
          ),
          Text(
            'Retention Rate',
            style: TextStyle(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Column(
                children: [
                  Text(
                    retention.newPatientsThisMonth.toString(),
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      color: _lightBlue,
                    ),
                  ),
                  Text(
                    'New Patients',
                    style: TextStyle(fontSize: 10, color: Colors.grey[600]),
                  ),
                ],
              ),
              Column(
                children: [
                  Text(
                    retention.returningPatients.toString(),
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      color: Colors.green,
                    ),
                  ),
                  Text(
                    'Returning',
                    style: TextStyle(fontSize: 10, color: Colors.grey[600]),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }

  String _formatCurrencyShort(double amount) {
    if (amount >= 100000) {
      return '₹${(amount / 100000).toStringAsFixed(1)}L';
    }
    if (amount >= 1000) {
      return '₹${(amount / 1000).toStringAsFixed(1)}k';
    }
    return '₹${amount.round()}';
  }

  Widget _buildPaymentCard(
    BuildContext context,
    PaymentStats payment,
    Color cardColor,
    Color textColor,
  ) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: _dashboardCardDecoration(
        context,
        radius: 20,
        cardColor: cardColor,
      ),
      child: Column(
        children: [
          Text(
            '${payment.collectionRate.toStringAsFixed(0)}%',
            style: TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.bold,
              color: textColor,
            ),
          ),
          Text(
            'Collection Rate',
            style: TextStyle(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Column(
                children: [
                  Text(
                    _formatCurrencyShort(payment.collectedThisMonth),
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      color: Colors.green,
                    ),
                  ),
                  Text(
                    'Collected',
                    style: TextStyle(fontSize: 10, color: Colors.grey[600]),
                  ),
                ],
              ),
              Column(
                children: [
                  Text(
                    _formatCurrencyShort(payment.pendingPayments),
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      color: Colors.red,
                    ),
                  ),
                  Text(
                    'Pending',
                    style: TextStyle(fontSize: 10, color: Colors.grey[600]),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildPeakHoursCard(
    BuildContext context,
    List<PeakHour> peakHours,
    Color cardColor,
    Color textColor,
    bool isDark,
  ) {
    if (peakHours.isEmpty) {
      return Container(
        padding: const EdgeInsets.all(20),
        decoration: _dashboardCardDecoration(
          context,
          radius: 20,
          cardColor: cardColor,
        ),
        child: Center(
          child: Text(
            'No peak hours data',
            style: TextStyle(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
        ),
      );
    }

    final maxAppointments = peakHours
        .map((h) => h.appointments)
        .reduce((a, b) => a > b ? a : b);

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: _dashboardCardDecoration(
        context,
        radius: 22,
        cardColor: cardColor,
      ),
      child: Column(
        children: peakHours.map((hour) {
          final percentage = maxAppointments > 0
              ? hour.appointments / maxAppointments
              : 0.0;
          return Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Row(
              children: [
                SizedBox(
                  width: 80,
                  child: Text(
                    hour.time,
                    style: TextStyle(
                      fontSize: 12,
                      color: isDark ? Colors.grey[400] : Colors.grey[600],
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Container(
                    height: 8,
                    decoration: BoxDecoration(
                      color: isDark ? Colors.grey[800] : Colors.grey[200],
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: FractionallySizedBox(
                      alignment: Alignment.centerLeft,
                      widthFactor: percentage,
                      child: Container(
                        decoration: BoxDecoration(
                          color: _primaryBlue,
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Text(
                  hour.appointments.toString(),
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: textColor,
                    fontSize: 14,
                  ),
                ),
              ],
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _buildHospitalInfoCard(
    BuildContext context,
    int hospitalId,
    String hospitalName,
    Color cardColor,
    Color textColor,
    bool isDark,
  ) {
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
          Positioned(
            right: -20,
            top: -20,
            child: Icon(
              Icons.local_hospital,
              size: 150,
              color: Colors.white.withValues(alpha: 0.1),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Flexible(
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.2),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: const Text(
                          'HOSPITAL DASHBOARD',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.greenAccent.shade400,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.check_circle,
                            size: 12,
                            color: Colors.black87,
                          ),
                          SizedBox(width: 4),
                          Text(
                            'ACTIVE',
                            style: TextStyle(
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
                Text(
                  hospitalName,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 4),
                Row(
                  children: [
                    const Icon(
                      Icons.location_on_outlined,
                      color: Colors.white70,
                      size: 16,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      'Hospital ID: #$hospitalId',
                      style: const TextStyle(
                        color: Colors.white70,
                        fontSize: 14,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                Divider(color: Colors.white.withValues(alpha: 0.22)),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'OPERATIONAL STATUS',
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.7),
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 2),
                          const Text(
                            'Fully Operational',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    InkWell(
                      onTap: () {
                        HapticUtils.light();
                        _showCalendarScheduleSheet(context);
                      },
                      borderRadius: BorderRadius.circular(12),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.18),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.28),
                          ),
                        ),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.calendar_month_rounded,
                              size: 14,
                              color: Colors.white,
                            ),
                            SizedBox(width: 6),
                            Text(
                              'Schedule',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    InkWell(
                      onTap: () {
                        HapticUtils.light();
                        Get.toNamed(AppConstants.appointmentListManagement);
                      },
                      borderRadius: BorderRadius.circular(12),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.list_alt_rounded,
                              size: 14,
                              color: _primaryBlue,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              'Visits',
                              style: TextStyle(
                                color: _primaryBlue,
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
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

  Widget _buildEnterprisePulseSection(
    BuildContext context,
    EnterprisePulse pulse,
    Color cardColor,
    Color textColor,
    bool isDark,
  ) {
    final revTotal =
        pulse.clinicRevenueMonth +
        pulse.pharmacyRevenueMonth +
        pulse.membershipRevenueMonth +
        pulse.emiRevenueMonth;

    return Column(
      children: [
        Container(
          padding: const EdgeInsets.all(16),
          decoration: _dashboardCardDecoration(
            context,
            radius: 20,
            cardColor: cardColor,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(
                      'Revenue Streams (This Month)',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: textColor,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    '₹${revTotal.toStringAsFixed(0)}',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                      color: _primaryBlue,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: SizedBox(
                  height: 10,
                  child: revTotal <= 0
                      ? Container(
                          color: Theme.of(context)
                              .colorScheme
                              .surfaceContainerHighest,
                        )
                      : Row(
                          children: [
                            if (pulse.clinicRevenueMonth > 0)
                              Flexible(
                                flex: (pulse.clinicRevenueMonth * 10)
                                    .round()
                                    .clamp(1, 1000000),
                                child: Container(color: _primaryBlue),
                              ),
                            if (pulse.pharmacyRevenueMonth > 0)
                              Flexible(
                                flex: (pulse.pharmacyRevenueMonth * 10)
                                    .round()
                                    .clamp(1, 1000000),
                                child: Container(color: Colors.teal),
                              ),
                            if (pulse.membershipRevenueMonth > 0)
                              Flexible(
                                flex: (pulse.membershipRevenueMonth * 10)
                                    .round()
                                    .clamp(1, 1000000),
                                child: Container(color: _purple),
                              ),
                            if (pulse.emiRevenueMonth > 0)
                              Flexible(
                                flex: (pulse.emiRevenueMonth * 10)
                                    .round()
                                    .clamp(1, 1000000),
                                child: Container(color: _orange),
                              ),
                          ],
                        ),
                ),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 12,
                runSpacing: 6,
                children: [
                  _pulseLegendDot(
                    'Clinic',
                    '₹${pulse.clinicRevenueMonth.toStringAsFixed(0)}',
                    _primaryBlue,
                    textColor,
                  ),
                  _pulseLegendDot(
                    'Pharmacy',
                    '₹${pulse.pharmacyRevenueMonth.toStringAsFixed(0)}',
                    Colors.teal,
                    textColor,
                  ),
                  _pulseLegendDot(
                    'Memberships',
                    '₹${pulse.membershipRevenueMonth.toStringAsFixed(0)}',
                    _purple,
                    textColor,
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        GridView.count(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          crossAxisCount: 2,
          crossAxisSpacing: 12,
          mainAxisSpacing: 12,
          childAspectRatio: 1.38,
          children: [
            _buildEnterpriseTile(
              title: 'Chairside & Queue',
              primary:
                  '${pulse.chairsideWaiting} wait · ${pulse.chairsideSeated} seated',
              secondary:
                  'Waitlist ${pulse.waitlistWaiting} · Tele ${pulse.teleToday} today',
              icon: Icons.chair_alt_rounded,
              accent: _primaryBlue,
              cardColor: cardColor,
              textColor: textColor,
              isDark: isDark,
              onTap: () => Get.toNamed(AppConstants.chairsideQueueRoute),
            ),
            _buildEnterpriseTile(
              title: 'Memberships & Cash',
              primary: '${pulse.activeMemberships} Active Plans',
              secondary:
                  'Register ${pulse.cashShiftStatus.toUpperCase()} • ₹${pulse.expectedDrawerCash.toStringAsFixed(0)}',
              icon: Icons.card_membership_rounded,
              accent: _purple,
              cardColor: cardColor,
              textColor: textColor,
              isDark: isDark,
              onTap: () => Get.toNamed(AppConstants.loyaltyWalletRoute),
            ),
            _buildEnterpriseTile(
              title: 'CRM Leads & NPS',
              primary: '${pulse.crmActiveLeads} Active · NPS ${pulse.npsScore}',
              secondary:
                  '${pulse.crmOverdueSla} overdue SLA · ${pulse.npsOpenTickets} tickets',
              icon: Icons.support_agent_rounded,
              accent: Colors.teal,
              cardColor: cardColor,
              textColor: textColor,
              isDark: isDark,
              onTap: () => Get.toNamed(AppConstants.billings),
            ),
            _buildEnterpriseTile(
              title: 'OT & FEFO Alerts',
              primary:
                  '${pulse.otToday} OT Today · ${pulse.fefoExpiring30d} Exp',
              secondary:
                  'Bio due: ${pulse.biomedicalDueSoon} · Refills: ${pulse.pendingRefills}',
              icon: Icons.health_and_safety_rounded,
              accent: _orange,
              cardColor: cardColor,
              textColor: textColor,
              isDark: isDark,
              onTap: () => Get.toNamed(AppConstants.sterilizationLogsRoute),
            ),
          ],
        ),
      ],
    );
  }

  Widget _pulseLegendDot(
    String label,
    String value,
    Color dotColor,
    Color textColor,
  ) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(color: dotColor, shape: BoxShape.circle),
        ),
        const SizedBox(width: 5),
        Text(
          '$label: $value',
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w600,
            color: textColor,
          ),
        ),
      ],
    );
  }

  Widget _buildEnterpriseTile({
    required String title,
    required String primary,
    required String secondary,
    required IconData icon,
    required Color accent,
    required Color cardColor,
    required Color textColor,
    required bool isDark,
    required VoidCallback onTap,
  }) {
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: cardColor,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: _resolvedBorderColor(context)),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(13),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(
                      color: accent.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(9),
                    ),
                    child: Icon(icon, size: 15, color: accent),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                  Icon(
                    Icons.chevron_right_rounded,
                    size: 16,
                    color: scheme.onSurfaceVariant,
                  ),
                ],
              ),
              Text(
                primary,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w800,
                  color: textColor,
                ),
              ),
              Text(
                secondary,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w600,
                  color: accent,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  PreferredSizeWidget _buildFallbackAppBar(BuildContext context, bool isDark) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final appBarBg = _isPureDark(context)
        ? AppTheme.pureDarkBackgroundColor
        : scheme.surface;
    final borderColor = _resolvedBorderColor(context);

    return AppBar(
      elevation: 0,
      surfaceTintColor: Colors.transparent,
      backgroundColor: appBarBg,
      leading: IconButton(
        tooltip: 'Back to branches',
        icon: Icon(
          Icons.arrow_back_ios_new_rounded,
          color: scheme.onSurface,
          size: 20,
        ),
        onPressed: _goToDashboard,
      ),
      title: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            widget.hospitalName,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.titleMedium?.copyWith(
              color: scheme.onSurface,
              fontWeight: FontWeight.w800,
              fontSize: 17.5,
            ),
          ),
          Text(
            'Branch analytics & operations',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.bodySmall?.copyWith(
              color: scheme.onSurfaceVariant,
              fontSize: 11.5,
            ),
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
    );
  }

  Widget _buildEmptyState(BuildContext context, Color textColor) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 72,
              height: 72,
              decoration: BoxDecoration(
                color: _primaryBlue.withValues(alpha: 0.12),
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.dashboard_outlined,
                size: 36,
                color: _primaryBlue,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'No data available',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: textColor,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Unable to find dashboard details for ${widget.hospitalName}.',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 24),
            Wrap(
              alignment: WrapAlignment.center,
              spacing: 12,
              runSpacing: 8,
              children: [
                OutlinedButton.icon(
                  onPressed: _controller.loadDashboard,
                  icon: const Icon(Icons.refresh_rounded, size: 18),
                  label: const Text('Retry'),
                ),
                ElevatedButton.icon(
                  onPressed: _goToDashboard,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _primaryBlue,
                    foregroundColor: Colors.white,
                  ),
                  icon: const Icon(Icons.dashboard_rounded, size: 18),
                  label: const Text('Go to Dashboard'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildErrorState(BuildContext context, String error) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 72,
              height: 72,
              decoration: BoxDecoration(
                color: AppTheme.errorColor.withValues(alpha: 0.12),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.error_outline_rounded,
                size: 36,
                color: AppTheme.errorColor,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              error,
              textAlign: TextAlign.center,
              style: const TextStyle(color: AppTheme.errorColor),
            ),
            const SizedBox(height: 24),
            Wrap(
              alignment: WrapAlignment.center,
              spacing: 12,
              runSpacing: 8,
              children: [
                OutlinedButton.icon(
                  onPressed: _controller.loadDashboard,
                  icon: const Icon(Icons.refresh_rounded, size: 18),
                  label: const Text('Retry'),
                ),
                ElevatedButton.icon(
                  onPressed: _goToDashboard,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _primaryBlue,
                    foregroundColor: Colors.white,
                  ),
                  icon: const Icon(Icons.dashboard_rounded, size: 18),
                  label: const Text('Go to Dashboard'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _LifetimeMiniCard extends StatelessWidget {
  const _LifetimeMiniCard({
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
    required this.cardColor,
    required this.textColor,
    required this.isDark,
  });

  final String label;
  final String value;
  final IconData icon;
  final Color color;
  final Color cardColor;
  final Color textColor;
  final bool isDark;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final pureDark =
        (Get.isRegistered<ThemeController>() &&
            Get.find<ThemeController>().isPureDark) ||
        Theme.of(context).scaffoldBackgroundColor ==
            AppTheme.pureDarkBackgroundColor;
    final borderColor = pureDark
        ? AppTheme.pureDarkBorderColor
        : scheme.outlineVariant;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: borderColor),
        boxShadow: isDark || pureDark
            ? null
            : [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.025),
                  blurRadius: 8,
                  offset: const Offset(0, 3),
                ),
              ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(icon, size: 16, color: color),
          ),
          const SizedBox(height: 8),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontWeight: FontWeight.w800,
              fontSize: 16,
              color: textColor,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 11,
              color: scheme.onSurfaceVariant,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }
}
