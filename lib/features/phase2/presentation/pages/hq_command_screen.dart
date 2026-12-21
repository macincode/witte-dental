import 'dart:async' show unawaited;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';

import '../../../../core/constants/api_endpoints.dart';
import '../../../../core/controllers/theme_controller.dart';
import '../../../../core/services/dio_service.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/haptic_utils.dart';
import '../../../admin/presentation/pages/details_card.dart';
import '../../../auth/presentation/controllers/auth_controller.dart';
import '../../../shared/widgets/hospital_ui.dart';
import '../../../shared/widgets/role_based_drawer.dart';
import '../../../shared/widgets/theme_aware_app_bar.dart';

class HqCommandScreen extends StatefulWidget {
  const HqCommandScreen({super.key});

  @override
  State<HqCommandScreen> createState() => _HqCommandScreenState();
}

class _HqCommandScreenState extends State<HqCommandScreen> {
  final ApiServices _api = Get.find<ApiServices>();
  final AuthController _auth = Get.find<AuthController>();

  late DateTime _fromDate;
  late DateTime _toDate;
  bool _loading = true;
  Map<String, dynamic> _totals = {};
  List<Map<String, dynamic>> _branches = [];
  Worker? _hospitalWorker;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _fromDate = DateTime(now.year, now.month);
    _toDate = now;
    _hospitalWorker = ever(_auth.hospitalSwitchVersion, (_) {
      if (mounted) unawaited(_loadOverview());
    });
    _loadOverview();
  }

  @override
  void dispose() {
    _hospitalWorker?.dispose();
    super.dispose();
  }

  Future<void> _loadOverview() async {
    setState(() => _loading = true);
    try {
      final res = await _api.get(
        ApiEndpoints.hqCommandOverview,
        queryParameters: {
          'from': DateFormat('yyyy-MM-dd').format(_fromDate),
          'to': DateFormat('yyyy-MM-dd').format(_toDate),
        },
      );
      final body = res.data;
      if (body is Map && body['status'] == true && body['data'] is Map) {
        final data = body['data'] as Map;
        if (mounted) {
          setState(() {
            _totals = Map<String, dynamic>.from(
              (data['totals'] as Map?) ?? const {},
            );
            _branches = ((data['branches'] as List?) ?? const [])
                .whereType<Map>()
                .map(Map<String, dynamic>.from)
                .toList();
          });
        }
      } else if (body is Map && mounted) {
        Get.snackbar(
          'HQ Command',
          '${body['message'] ?? 'Unable to load multi-branch analytics.'}',
          snackPosition: SnackPosition.BOTTOM,
        );
      }
    } catch (_) {
      if (mounted) {
        Get.snackbar(
          'HQ Command',
          'Unable to load multi-branch analytics.',
          snackPosition: SnackPosition.BOTTOM,
        );
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _pickDateRange() async {
    final range = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2023),
      lastDate: DateTime.now().add(const Duration(days: 1)),
      initialDateRange: DateTimeRange(start: _fromDate, end: _toDate),
    );
    if (range != null && mounted) {
      setState(() {
        _fromDate = range.start;
        _toDate = range.end;
      });
      unawaited(_loadOverview());
    }
  }

  String _fmtMoney(dynamic val) {
    final n = double.tryParse('$val') ?? 0;
    final sym = _auth.currencySymbol;
    if (n >= 100000) return '$sym${(n / 100000).toStringAsFixed(1)}L';
    if (n >= 1000) return '$sym${(n / 1000).toStringAsFixed(1)}k';
    return '$sym${n.toStringAsFixed(0)}';
  }

  @override
  Widget build(BuildContext context) {
    final sym = _auth.currencySymbol;
    final credAlerts =
        int.tryParse('${_totals['doctor_credential_alerts'] ?? 0}') ?? 0;
    final batchAlerts =
        int.tryParse('${_totals['expiring_batches_30d'] ?? 0}') ?? 0;
    final totalAlerts = credAlerts + batchAlerts;

    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final pureDark =
        (Get.isRegistered<ThemeController>() &&
            Get.find<ThemeController>().isPureDark) ||
        theme.scaffoldBackgroundColor == AppTheme.pureDarkBackgroundColor;
    final cardColor = pureDark ? AppTheme.pureDarkSurfaceColor : scheme.surface;
    final borderColor = pureDark
        ? AppTheme.pureDarkBorderColor
        : scheme.outlineVariant;

    return Scaffold(
      drawer: RoleBasedDrawer.forScreen(context),
      appBar: AppBar(
        backgroundColor: cardColor,
        surfaceTintColor: Colors.transparent,
        leadingWidth: AppLogoDrawerButton.barLeadingWidth,
        titleSpacing: AppLogoDrawerButton.barTitleSpacing,
        leading: AppLogoDrawerButton.auto(context),
        title: const Text('HQ Command Center'),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Divider(
            height: 1,
            thickness: 0.8,
            color: borderColor.withValues(alpha: 0.65),
          ),
        ),
        actions: [
          AppBarActionButton(
            icon: Icons.date_range_rounded,
            tooltip: 'Filter Date Range',
            onPressed: () {
              HapticUtils.selection();
              _pickDateRange();
            },
          ),
          // Preserved Refresh action for reuse:
          // const SizedBox(width: 8),
          // AppBarActionButton(
          //   icon: Icons.refresh_rounded,
          //   tooltip: 'Refresh',
          //   onPressed: () {
          //     HapticUtils.light();
          //     _loadOverview();
          //   },
          // ),
          const SizedBox(width: 12),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _loadOverview,
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 260),
          child: _loading
              ? const Center(child: CircularProgressIndicator())
              : ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    DashboardCard.buildHeaderCard(
                      context,
                      'Executive Chain Scorecard',
                      '${DateFormat('dd MMM').format(_fromDate)} – ${DateFormat('dd MMM yyyy').format(_toDate)} • ${_branches.length} branches',
                      actionButton: FilledButton.icon(
                        style: FilledButton.styleFrom(
                          backgroundColor: Colors.white,
                          foregroundColor: scheme.primary,
                        ),
                        onPressed: _pickDateRange,
                        icon: const Icon(Icons.tune_rounded, size: 16),
                        label: const Text('Date Range'),
                      ),
                    ),
                    const SizedBox(height: 14),
                    GridView.count(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      crossAxisCount: 2,
                      crossAxisSpacing: 12,
                      mainAxisSpacing: 12,
                      childAspectRatio: 1.38,
                      children: [
                        _KpiTile(
                          index: 0,
                          label: 'Chain Revenue',
                          value: _fmtMoney(_totals['total_revenue'] ?? 0),
                          sub: 'Due: $sym${_totals['total_due'] ?? 0}',
                          color: AppTheme.successColor,
                          icon: Icons.trending_up_rounded,
                        ),
                        _KpiTile(
                          index: 1,
                          label: 'Collection Rate',
                          value: '${_totals['collection_rate'] ?? 100}%',
                          sub:
                              '${_totals['branches_count'] ?? _branches.length} active hospitals',
                          color: scheme.primary,
                          icon: Icons.verified_rounded,
                        ),
                        _KpiTile(
                          index: 2,
                          label: 'Visits Completed',
                          value:
                              '${_totals['completed_appointments'] ?? 0}/${_totals['total_appointments'] ?? 0}',
                          sub:
                              '${_totals['active_referrals'] ?? 0} active referrals',
                          color: Colors.indigo,
                          icon: Icons.event_available_rounded,
                        ),
                        _KpiTile(
                          index: 3,
                          label: 'Governance Alerts',
                          value: '$totalAlerts',
                          sub: '$credAlerts cred · $batchAlerts FEFO',
                          color: totalAlerts > 0
                              ? AppTheme.errorColor
                              : AppTheme.successColor,
                          icon: Icons.shield_outlined,
                        ),
                      ],
                    ),
                    if (_branches.isNotEmpty) ...[
                      const SizedBox(height: 16),
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: cardColor,
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(color: borderColor),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Branch Revenue Comparison',
                              style: theme.textTheme.titleSmall?.copyWith(
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                              const SizedBox(height: 14),
                              SizedBox(
                                height: 200,
                                child: BarChart(
                                  BarChartData(
                                    gridData: const FlGridData(
                                      drawVerticalLine: false,
                                    ),
                                    borderData: FlBorderData(show: false),
                                    titlesData: FlTitlesData(
                                      topTitles: const AxisTitles(),
                                      rightTitles: const AxisTitles(),
                                      leftTitles: AxisTitles(
                                        sideTitles: SideTitles(
                                          showTitles: true,
                                          reservedSize: 44,
                                          getTitlesWidget: (v, _) => Text(
                                            _fmtMoney(v),
                                            style: const TextStyle(
                                              fontSize: 10,
                                            ),
                                          ),
                                        ),
                                      ),
                                      bottomTitles: AxisTitles(
                                        sideTitles: SideTitles(
                                          showTitles: true,
                                          getTitlesWidget: (val, _) {
                                            final i = val.toInt();
                                            if (i < 0 ||
                                                i >= _branches.length) {
                                              return const SizedBox.shrink();
                                            }
                                            final name =
                                                (_branches[i]['name'] ??
                                                        'B${i + 1}')
                                                    .toString();
                                            return Padding(
                                              padding: const EdgeInsets.only(
                                                top: 6,
                                              ),
                                              child: Text(
                                                name.length > 9
                                                    ? '${name.substring(0, 8)}…'
                                                    : name,
                                                style: const TextStyle(
                                                  fontSize: 10,
                                                ),
                                              ),
                                            );
                                          },
                                        ),
                                      ),
                                    ),
                                    barGroups: _branches.asMap().entries.map((
                                      e,
                                    ) {
                                      final rev =
                                          double.tryParse(
                                            '${e.value['revenue_collected'] ?? 0}',
                                          ) ??
                                          0;
                                      return BarChartGroupData(
                                        x: e.key,
                                        barRods: [
                                          BarChartRodData(
                                            toY: rev,
                                            width: 18,
                                            color: scheme.primary,
                                            borderRadius:
                                                const BorderRadius.vertical(
                                                  top: Radius.circular(6),
                                                ),
                                          ),
                                        ],
                                      );
                                    }).toList(),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    const SizedBox(height: 16),
                    Text(
                      'Branch Operational Scorecard',
                      style: Theme.of(context).textTheme.titleMedium
                          ?.copyWith(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 8),
                    ..._branches.asMap().entries.map((entry) {
                      final idx = entry.key;
                      final b = entry.value;
                      final sterRate = b['sterilization_compliance_pct'] ?? 100;
                      final credIssues =
                          int.tryParse(
                            '${b['doctor_credential_alerts'] ?? 0}',
                          ) ??
                          0;
                      final expiring =
                          int.tryParse('${b['expiring_batches_30d'] ?? 0}') ??
                          0;
                      final completed = b['appointments_completed'] ?? 0;
                      final totalAppts = b['appointments_total'] ?? 0;
                      final labTurnaround = b['lab_turnaround_pct'] ?? 100;

                      return TweenAnimationBuilder<double>(
                        tween: Tween(begin: 0, end: 1),
                        duration: Duration(milliseconds: 220 + idx * 50),
                        curve: Curves.easeOutCubic,
                        builder: (_, t, child) => Opacity(
                          opacity: t,
                          child: Transform.translate(
                            offset: Offset(0, (1 - t) * 10),
                            child: child,
                          ),
                        ),
                        child: Container(
                        margin: const EdgeInsets.only(bottom: 10),
                        decoration: BoxDecoration(
                          color: cardColor,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: borderColor),
                        ),
                        child: Material(
                          color: Colors.transparent,
                          borderRadius: BorderRadius.circular(16),
                          clipBehavior: Clip.antiAlias,
                          child: InkWell(
                            borderRadius: BorderRadius.circular(16),
                            onTap: () {
                              HapticUtils.light();
                              HospitalDetailSheet.show(
                                context,
                                title: (b['name'] ?? 'Branch').toString(),
                                subtitle: (b['code'] ?? 'Branch').toString(),
                                badge:
                                    '${b['collection_rate'] ?? 100}% collected',
                                icon: Icons.apartment_rounded,
                                fields: [
                                  HospitalDetailField(
                                    label: 'Collected Revenue',
                                    value: _fmtMoney(b['revenue_collected']),
                                    icon: Icons.payments_outlined,
                                  ),
                                  HospitalDetailField(
                                    label: 'Pending Dues',
                                    value: _fmtMoney(b['revenue_due']),
                                    icon: Icons.pending_actions_outlined,
                                  ),
                                  HospitalDetailField(
                                    label: 'Appointments Completed',
                                    value: '$completed / $totalAppts',
                                    icon: Icons.event_available_outlined,
                                  ),
                                  HospitalDetailField(
                                    label: 'Sterilization Pass Rate',
                                    value: '$sterRate%',
                                    icon: Icons.cleaning_services_outlined,
                                  ),
                                  HospitalDetailField(
                                    label: 'Credentialing Alerts',
                                    value: '$credIssues',
                                    icon: Icons.verified_user_outlined,
                                  ),
                                  HospitalDetailField(
                                    label: 'FEFO Expiring Batches (30d)',
                                    value: '$expiring',
                                    icon: Icons.inventory_2_outlined,
                                  ),
                                  HospitalDetailField(
                                    label: 'Lab SLA Ready',
                                    value: '$labTurnaround%',
                                    icon: Icons.biotech_outlined,
                                  ),
                                ],
                              );
                            },
                            child: Padding(
                              padding: const EdgeInsets.all(14),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          (b['name'] ?? 'Branch').toString(),
                                          style: const TextStyle(
                                            fontWeight: FontWeight.w700,
                                            fontSize: 15,
                                          ),
                                        ),
                                      ),
                                      HospitalStatusBadge(
                                        label: _fmtMoney(
                                          b['revenue_collected'],
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 6),
                                  Wrap(
                                    spacing: 10,
                                    runSpacing: 6,
                                    children: [
                                      _MiniMetric(
                                        icon: Icons.calendar_today_outlined,
                                        text: '$completed/$totalAppts visits',
                                      ),
                                      _MiniMetric(
                                        icon: Icons.cleaning_services_outlined,
                                        text: 'Sterilization $sterRate%',
                                      ),
                                      _MiniMetric(
                                        icon: Icons.biotech_outlined,
                                        text: 'Lab SLA $labTurnaround%',
                                      ),
                                      if (credIssues > 0)
                                        _MiniMetric(
                                          icon: Icons.warning_amber_rounded,
                                          text: '$credIssues cred alert(s)',
                                          color: AppTheme.errorColor,
                                        ),
                                      if (expiring > 0)
                                        _MiniMetric(
                                          icon: Icons.schedule_rounded,
                                          text: '$expiring expiring FEFO',
                                          color: Colors.amber.shade700,
                                        ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                      );
                    }),
                  ],
                ),
        ),
      ),
    );
  }
}

class _KpiTile extends StatelessWidget {
  const _KpiTile({
    required this.index,
    required this.label,
    required this.value,
    required this.sub,
    required this.color,
    required this.icon,
  });

  final int index;
  final String label;
  final String value;
  final String sub;
  final Color color;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final pureDark =
        (Get.isRegistered<ThemeController>() &&
            Get.find<ThemeController>().isPureDark) ||
        theme.scaffoldBackgroundColor == AppTheme.pureDarkBackgroundColor;
    final cardColor = pureDark
        ? AppTheme.pureDarkSurfaceColor
        : theme.colorScheme.surface;
    final borderColor = pureDark
        ? AppTheme.pureDarkBorderColor
        : theme.colorScheme.outlineVariant;

    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: Duration(milliseconds: 220 + index * 60),
      curve: Curves.easeOutCubic,
      builder: (_, t, child) => Opacity(
        opacity: t,
        child: Transform.scale(scale: 0.96 + 0.04 * t, child: child),
      ),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: cardColor,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: borderColor),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall,
                  ),
                ),
                Icon(icon, size: 18, color: color),
              ],
            ),
            Text(
              value,
              style: theme.textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w800,
                color: color,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
            Text(
              sub,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.labelSmall,
            ),
          ],
        ),
      ),
    );
  }
}

class _MiniMetric extends StatelessWidget {
  const _MiniMetric({required this.icon, required this.text, this.color});
  final IconData icon;
  final String text;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final c = color ?? Theme.of(context).colorScheme.onSurfaceVariant;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 13, color: c),
        const SizedBox(width: 4),
        Text(
          text,
          style: TextStyle(fontSize: 12, color: c, fontWeight: FontWeight.w600),
        ),
      ],
    );
  }
}
