import 'dart:async' show unawaited;

import 'package:dio/dio.dart' show Options;
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';

import '../../../../core/constants/api_endpoints.dart';
import '../../../../core/controllers/theme_controller.dart';
import '../../../../core/services/dio_service.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/haptic_utils.dart';
import '../../../auth/presentation/controllers/auth_controller.dart';
import '../../../shared/widgets/hospital_ui.dart';
import '../../../shared/widgets/role_based_drawer.dart';
import '../../../shared/widgets/theme_aware_app_bar.dart';

class HqCommandScreen extends StatefulWidget {
  const HqCommandScreen({super.key});

  @override
  State<HqCommandScreen> createState() => _HqCommandScreenState();
}

enum _DatePreset {
  today('Today'),
  last7Days('7 Days'),
  thisMonth('This Month'),
  lastMonth('Last Month'),
  last90Days('90 Days'),
  custom('Custom');

  const _DatePreset(this.label);
  final String label;
}

class _HqCommandScreenState extends State<HqCommandScreen> {
  final ApiServices _api = Get.find<ApiServices>();
  final AuthController _auth = Get.find<AuthController>();

  late DateTime _fromDate;
  late DateTime _toDate;
  _DatePreset _activePreset = _DatePreset.thisMonth;
  bool _loading = true;
  String? _error;
  Map<String, dynamic> _totals = {};
  List<Map<String, dynamic>> _branches = [];
  Worker? _hospitalWorker;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _fromDate = DateTime(now.year, now.month);
    _toDate = DateTime(now.year, now.month, now.day);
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

  bool _isPureDark(BuildContext context) {
    if (Get.isRegistered<ThemeController>() &&
        Get.find<ThemeController>().isPureDark) {
      return true;
    }
    return Theme.of(context).scaffoldBackgroundColor ==
        AppTheme.pureDarkBackgroundColor;
  }

  DateTimeRange _rangeForPreset(_DatePreset preset) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    switch (preset) {
      case _DatePreset.today:
        return DateTimeRange(start: today, end: today);
      case _DatePreset.last7Days:
        return DateTimeRange(
          start: today.subtract(const Duration(days: 6)),
          end: today,
        );
      case _DatePreset.thisMonth:
        return DateTimeRange(
          start: DateTime(today.year, today.month),
          end: today,
        );
      case _DatePreset.lastMonth:
        final firstOfThisMonth = DateTime(today.year, today.month);
        final lastOfPrevMonth = firstOfThisMonth.subtract(
          const Duration(days: 1),
        );
        return DateTimeRange(
          start: DateTime(lastOfPrevMonth.year, lastOfPrevMonth.month),
          end: lastOfPrevMonth,
        );
      case _DatePreset.last90Days:
        return DateTimeRange(
          start: today.subtract(const Duration(days: 89)),
          end: today,
        );
      case _DatePreset.custom:
        return DateTimeRange(start: _fromDate, end: _toDate);
    }
  }

  _DatePreset _detectPreset(DateTime start, DateTime end) {
    final s = DateTime(start.year, start.month, start.day);
    final e = DateTime(end.year, end.month, end.day);
    for (final preset in _DatePreset.values) {
      if (preset == _DatePreset.custom) continue;
      final r = _rangeForPreset(preset);
      if (r.start == s && r.end == e) return preset;
    }
    return _DatePreset.custom;
  }

  void _applyRange(DateTime start, DateTime end, {_DatePreset? preset}) {
    final s = DateTime(start.year, start.month, start.day);
    final e = DateTime(end.year, end.month, end.day);
    final normalizedStart = s.isAfter(e) ? e : s;
    final normalizedEnd = s.isAfter(e) ? s : e;
    setState(() {
      _fromDate = normalizedStart;
      _toDate = normalizedEnd;
      _activePreset = preset ?? _detectPreset(normalizedStart, normalizedEnd);
    });
    unawaited(_loadOverview());
  }

  Future<void> _loadOverview() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final res = await _api.get(
        ApiEndpoints.hqCommandOverview,
        queryParameters: {
          'from': DateFormat('yyyy-MM-dd').format(_fromDate),
          'to': DateFormat('yyyy-MM-dd').format(_toDate),
        },
        options: Options(
          validateStatus: (s) => s != null && s < 500,
          extra: const {'suppressErrorPage': true, 'skipOfflineQueue': true},
        ),
      );
      if ((res.statusCode ?? 500) >= 400) {
        if (mounted) {
          setState(
            () => _error =
                'Unable to load multi-branch analytics (HTTP ${res.statusCode}).',
          );
        }
        return;
      }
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
        setState(() {
          _error = '${body['message'] ?? 'Unable to load multi-branch analytics.'}';
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'Unable to load multi-branch analytics.');
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _pickDateRange() async {
    HapticUtils.selection();
    final result = await showModalBottomSheet<DateTimeRange>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => _ExecutiveDateRangeSheet(
        initialRange: DateTimeRange(start: _fromDate, end: _toDate),
        initialPreset: _activePreset,
        rangeForPreset: _rangeForPreset,
        detectPreset: _detectPreset,
        pureDark: _isPureDark(ctx),
      ),
    );
    if (result != null && mounted) {
      _applyRange(result.start, result.end);
    }
  }

  String _fmtMoney(dynamic val) {
    final n = double.tryParse('$val') ?? 0;
    final sym = _auth.currencySymbol;
    if (n >= 100000) return '$sym${(n / 100000).toStringAsFixed(1)}L';
    if (n >= 1000) return '$sym${(n / 1000).toStringAsFixed(1)}k';
    return '$sym${n.toStringAsFixed(0)}';
  }

  int _intVal(dynamic val, [int fallback = 0]) =>
      int.tryParse('${val ?? ''}') ?? fallback;

  double _doubleVal(dynamic val, [double fallback = 0]) =>
      double.tryParse('${val ?? ''}') ?? fallback;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final pureDark = _isPureDark(context);
    final cardColor = pureDark ? AppTheme.pureDarkSurfaceColor : scheme.surface;
    final tileBg = pureDark
        ? AppTheme.pureDarkContainerHigh
        : scheme.surfaceContainerHighest.withValues(alpha: isDark ? 0.38 : 0.55);
    final borderColor = pureDark
        ? AppTheme.pureDarkBorderColor
        : scheme.outlineVariant;

    final totalRevenue =
        _totals['total_revenue'] ?? _totals['revenue_collected'] ?? 0;
    final totalDue = _totals['total_due'] ?? _totals['revenue_due'] ?? 0;
    final collectionRate = _doubleVal(
      _totals['collection_rate'],
      100,
    ).clamp(0, 100);
    final completedVisits = _intVal(
      _totals['completed_appointments'] ?? _totals['appointments_completed'],
    );
    final totalVisits = _intVal(
      _totals['total_appointments'] ?? _totals['appointments_total'],
    );
    final activeReferrals = _intVal(
      _totals['active_referrals'] ?? _totals['referrals_pending'],
    );
    final credAlerts = _intVal(_totals['doctor_credential_alerts']);
    final batchAlerts = _intVal(_totals['expiring_batches_30d']);
    final totalAlerts = credAlerts + batchAlerts;
    final branchesCount = _intVal(_totals['branches_count'], _branches.length);

    final daySpan = _toDate.difference(_fromDate).inDays + 1;
    final rangeLabel =
        '${DateFormat('dd MMM').format(_fromDate)} – ${DateFormat('dd MMM yyyy').format(_toDate)}';

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      drawer: RoleBasedDrawer.forScreen(context),
      appBar: AppBar(
        backgroundColor: cardColor,
        surfaceTintColor: Colors.transparent,
        leadingWidth: AppLogoDrawerButton.barLeadingWidth,
        titleSpacing: AppLogoDrawerButton.barTitleSpacing,
        leading: AppLogoDrawerButton.auto(context),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'HQ Command Center',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
            Text(
              '$rangeLabel · $branchesCount ${branchesCount == 1 ? 'branch' : 'branches'}',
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
            isAccent: true,
            onPressed: _pickDateRange,
          ),
          const SizedBox(width: 12),
        ],
      ),
      body: RefreshIndicator(
        color: scheme.primary,
        onRefresh: _loadOverview,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(
            parent: BouncingScrollPhysics(),
          ),
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
          children: [
            _buildExecutiveHeroCard(
              context,
              cardColor: cardColor,
              tileBg: tileBg,
              borderColor: borderColor,
              pureDark: pureDark,
              rangeLabel: rangeLabel,
              daySpan: daySpan,
              branchesCount: branchesCount,
              totalRevenue: totalRevenue,
              collectionRate: collectionRate.toDouble(),
            ),
            const SizedBox(height: 12),
            _buildQuickPresetStrip(
              context,
              cardColor: cardColor,
              borderColor: borderColor,
              pureDark: pureDark,
            ),
            const SizedBox(height: 14),
            if (_loading)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 56),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (_error != null)
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: cardColor,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                    color: AppTheme.errorColor.withValues(alpha: 0.4),
                  ),
                ),
                child: Column(
                  children: [
                    const Icon(
                      Icons.error_outline_rounded,
                      color: AppTheme.errorColor,
                      size: 32,
                    ),
                    const SizedBox(height: 10),
                    Text(
                      _error!,
                      style: theme.textTheme.bodySmall,
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 14),
                    FilledButton.icon(
                      onPressed: _loadOverview,
                      icon: const Icon(Icons.refresh_rounded, size: 17),
                      label: const Text('Try Again'),
                    ),
                  ],
                ),
              )
            else ...[
              GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: 4,
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 2,
                  crossAxisSpacing: 12,
                  mainAxisSpacing: 12,
                  mainAxisExtent: 126,
                ),
                itemBuilder: (context, idx) {
                  switch (idx) {
                    case 0:
                      return _KpiTile(
                        index: 0,
                        label: 'Chain Revenue',
                        value: _fmtMoney(totalRevenue),
                        sub: 'Due: ${_fmtMoney(totalDue)}',
                        color: AppTheme.successColor,
                        icon: Icons.trending_up_rounded,
                      );
                    case 1:
                      return _KpiTile(
                        index: 1,
                        label: 'Collection Rate',
                        value: '${collectionRate.toStringAsFixed(0)}%',
                        sub: '$branchesCount active hospitals',
                        color: scheme.primary,
                        icon: Icons.verified_rounded,
                      );
                    case 2:
                      return _KpiTile(
                        index: 2,
                        label: 'Visits Completed',
                        value: '$completedVisits/$totalVisits',
                        sub: '$activeReferrals active referrals',
                        color: scheme.tertiary,
                        icon: Icons.event_available_rounded,
                      );
                    default:
                      return _KpiTile(
                        index: 3,
                        label: 'Governance Alerts',
                        value: '$totalAlerts',
                        sub: '$credAlerts cred · $batchAlerts FEFO',
                        color: totalAlerts > 0
                            ? AppTheme.errorColor
                            : AppTheme.successColor,
                        icon: Icons.shield_outlined,
                      );
                  }
                },
              ),
              if (_branches.isNotEmpty) ...[
                const SizedBox(height: 16),
                _buildRevenueComparisonCard(
                  context,
                  cardColor: cardColor,
                  tileBg: tileBg,
                  borderColor: borderColor,
                  pureDark: pureDark,
                ),
                const SizedBox(height: 16),
                const HospitalSectionHeader(
                  title: 'Branch Operational Scorecard',
                  subtitle: 'Tap any branch card for full SLA & due breakdown',
                ),
                const SizedBox(height: 10),
                ..._branches.asMap().entries.map(
                  (entry) => _buildBranchScoreCard(
                    context,
                    index: entry.key,
                    branch: entry.value,
                    cardColor: cardColor,
                    tileBg: tileBg,
                    borderColor: borderColor,
                    pureDark: pureDark,
                  ),
                ),
              ] else ...[
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 28,
                  ),
                  decoration: BoxDecoration(
                    color: cardColor,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: borderColor),
                  ),
                  child: HospitalEmptyState(
                    icon: Icons.apartment_rounded,
                    title: 'No branch data for this window',
                    subtitle:
                        'Try selecting a wider reporting range above to inspect branch performance.',
                    action: FilledButton.tonalIcon(
                      onPressed: _pickDateRange,
                      icon: const Icon(Icons.date_range_rounded, size: 17),
                      label: const Text('Change Date Range'),
                    ),
                  ),
                ),
              ],
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildExecutiveHeroCard(
    BuildContext context, {
    required Color cardColor,
    required Color tileBg,
    required Color borderColor,
    required bool pureDark,
    required String rangeLabel,
    required int daySpan,
    required int branchesCount,
    required dynamic totalRevenue,
    required double collectionRate,
  }) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final heroBg = Color.alphaBlend(
      scheme.primary.withValues(alpha: pureDark ? 0.14 : 0.06),
      cardColor,
    );

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: heroBg,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: scheme.primary.withValues(alpha: pureDark ? 0.35 : 0.24),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: scheme.primary.withValues(
                    alpha: pureDark ? 0.24 : 0.14,
                  ),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(Icons.hub_rounded, color: scheme.primary, size: 20),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Executive Chain Scorecard',
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '$branchesCount active ${branchesCount == 1 ? 'branch' : 'branches'} · $daySpan-${daySpan == 1 ? 'day' : 'days'} window',
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              Material(
                color: cardColor,
                borderRadius: BorderRadius.circular(12),
                child: InkWell(
                  borderRadius: BorderRadius.circular(12),
                  onTap: _pickDateRange,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 7,
                    ),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: scheme.primary.withValues(alpha: 0.35),
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.date_range_rounded,
                          size: 15,
                          color: scheme.primary,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          'Date Range',
                          style: TextStyle(
                            color: scheme.primary,
                            fontWeight: FontWeight.w700,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: cardColor.withValues(alpha: pureDark ? 0.85 : 0.9),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: borderColor.withValues(alpha: 0.8)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      Icons.calendar_month_rounded,
                      size: 15,
                      color: scheme.primary,
                    ),
                    const SizedBox(width: 7),
                    Expanded(
                      child: Text(
                        rangeLabel,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    Text(
                      '${_fmtMoney(totalRevenue)} net',
                      style: theme.textTheme.labelMedium?.copyWith(
                        color: AppTheme.successColor,
                        fontWeight: FontWeight.w800,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                ClipRRect(
                  borderRadius: BorderRadius.circular(99),
                  child: LinearProgressIndicator(
                    value: (collectionRate / 100).clamp(0.0, 1.0),
                    minHeight: 6,
                    backgroundColor: tileBg,
                    valueColor: AlwaysStoppedAnimation<Color>(scheme.primary),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildQuickPresetStrip(
    BuildContext context, {
    required Color cardColor,
    required Color borderColor,
    required bool pureDark,
  }) {
    final scheme = Theme.of(context).colorScheme;

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (final preset in _DatePreset.values)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: ChoiceChip(
                selected: _activePreset == preset,
                showCheckmark: false,
                backgroundColor: cardColor,
                selectedColor: scheme.primary.withValues(
                  alpha: pureDark ? 0.22 : 0.14,
                ),
                side: BorderSide(
                  color: _activePreset == preset
                      ? scheme.primary.withValues(alpha: 0.72)
                      : borderColor,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(11),
                ),
                avatar: preset == _DatePreset.custom
                    ? Icon(
                        Icons.tune_rounded,
                        size: 15,
                        color: _activePreset == preset
                            ? scheme.primary
                            : scheme.onSurfaceVariant,
                      )
                    : null,
                label: Text(preset.label),
                labelStyle: TextStyle(
                  fontSize: 12.2,
                  fontWeight: _activePreset == preset
                      ? FontWeight.w700
                      : FontWeight.w600,
                  color: _activePreset == preset
                      ? scheme.primary
                      : scheme.onSurface,
                ),
                onSelected: (_) {
                  HapticUtils.selection();
                  if (preset == _DatePreset.custom) {
                    _pickDateRange();
                  } else {
                    final range = _rangeForPreset(preset);
                    _applyRange(range.start, range.end, preset: preset);
                  }
                },
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildRevenueComparisonCard(
    BuildContext context, {
    required Color cardColor,
    required Color tileBg,
    required Color borderColor,
    required bool pureDark,
  }) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final maxRevenue = _branches.fold<double>(0, (prev, b) {
      final r = _doubleVal(b['revenue_collected']);
      return r > prev ? r : prev;
    });
    final chartCeiling = maxRevenue > 0 ? maxRevenue * 1.18 : 100.0;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Branch Revenue Comparison',
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Collected revenue across ${_branches.length} branches · tap bar to inspect',
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                decoration: BoxDecoration(
                  color: scheme.primary.withValues(
                    alpha: pureDark ? 0.20 : 0.10,
                  ),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  '${_branches.length} Clinics',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: scheme.primary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          SizedBox(
            height: 204,
            child: BarChart(
              BarChartData(
                maxY: chartCeiling,
                barTouchData: BarTouchData(
                  touchTooltipData: BarTouchTooltipData(
                    getTooltipColor: (_) => pureDark
                        ? AppTheme.pureDarkContainerHigh
                        : scheme.inverseSurface,
                    getTooltipItem: (group, groupIndex, rod, rodIndex) {
                      final idx = group.x;
                      final branchName = idx >= 0 && idx < _branches.length
                          ? (_branches[idx]['name'] ?? 'Branch').toString()
                          : 'Branch';
                      return BarTooltipItem(
                        '$branchName\n${_fmtMoney(rod.toY)}',
                        TextStyle(
                          color: pureDark
                              ? scheme.onSurface
                              : scheme.onInverseSurface,
                          fontWeight: FontWeight.w700,
                          fontSize: 12,
                        ),
                      );
                    },
                  ),
                ),
                gridData: FlGridData(
                  drawVerticalLine: false,
                  getDrawingHorizontalLine: (_) => FlLine(
                    color: borderColor.withValues(alpha: 0.45),
                    strokeWidth: 0.8,
                    dashArray: const [4, 4],
                  ),
                ),
                borderData: FlBorderData(show: false),
                titlesData: FlTitlesData(
                  topTitles: const AxisTitles(),
                  rightTitles: const AxisTitles(),
                  leftTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      reservedSize: 48,
                      getTitlesWidget: (v, _) => Text(
                        _fmtMoney(v),
                        style: TextStyle(
                          fontSize: 10,
                          color: scheme.onSurfaceVariant,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ),
                  ),
                  bottomTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      getTitlesWidget: (val, _) {
                        final i = val.toInt();
                        if (i < 0 || i >= _branches.length) {
                          return const SizedBox.shrink();
                        }
                        final name = (_branches[i]['name'] ?? 'B${i + 1}')
                            .toString();
                        return Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: Text(
                            name.length > 10
                                ? '${name.substring(0, 9)}…'
                                : name,
                            style: TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w600,
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ),
                barGroups: _branches.asMap().entries.map((e) {
                  final rev = _doubleVal(e.value['revenue_collected']);
                  return BarChartGroupData(
                    x: e.key,
                    barRods: [
                      BarChartRodData(
                        toY: rev,
                        width: 22,
                        color: scheme.primary,
                        borderRadius: const BorderRadius.vertical(
                          top: Radius.circular(7),
                        ),
                        backDrawRodData: BackgroundBarChartRodData(
                          show: true,
                          toY: chartCeiling,
                          color: tileBg.withValues(alpha: 0.65),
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
    );
  }

  Widget _buildBranchScoreCard(
    BuildContext context, {
    required int index,
    required Map<String, dynamic> branch,
    required Color cardColor,
    required Color tileBg,
    required Color borderColor,
    required bool pureDark,
  }) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final name = (branch['name'] ?? 'Branch').toString();
    final code = (branch['code'] ?? '').toString().trim();
    final rate = _doubleVal(branch['collection_rate'], 100).clamp(0, 100);
    final sterRate = branch['sterilization_compliance_pct'] ?? 100;
    final credIssues = _intVal(branch['doctor_credential_alerts']);
    final expiring = _intVal(branch['expiring_batches_30d']);
    final completed = branch['appointments_completed'] ?? 0;
    final totalAppts = branch['appointments_total'] ?? 0;
    final labTurnaround = branch['lab_turnaround_pct'] ?? 100;
    final hasIssues = credIssues > 0 || expiring > 0;

    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: Duration(milliseconds: 220 + index * 45),
      curve: Curves.easeOutCubic,
      builder: (_, t, child) => Opacity(
        opacity: t,
        child: Transform.translate(
          offset: Offset(0, (1 - t) * 10),
          child: child,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Material(
          color: cardColor,
          borderRadius: BorderRadius.circular(18),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () {
              HapticUtils.light();
              HospitalDetailSheet.show(
                context,
                title: name,
                subtitle: code.isNotEmpty ? code : 'Clinic Branch',
                badge: '${rate.toStringAsFixed(0)}% collected',
                icon: Icons.apartment_rounded,
                fields: [
                  HospitalDetailField(
                    label: 'Collected Revenue',
                    value: _fmtMoney(branch['revenue_collected']),
                    icon: Icons.payments_outlined,
                  ),
                  HospitalDetailField(
                    label: 'Pending Dues',
                    value: _fmtMoney(branch['revenue_due']),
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
            child: Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(18),
                border: Border.all(
                  color: hasIssues
                      ? AppTheme.warningColor.withValues(alpha: 0.45)
                      : borderColor,
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: scheme.primary.withValues(
                            alpha: pureDark ? 0.22 : 0.12,
                          ),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Icon(
                          Icons.apartment_rounded,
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
                              name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.titleSmall?.copyWith(
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            if (code.isNotEmpty) ...[
                              const SizedBox(height: 2),
                              Text(
                                '$code · ${rate.toStringAsFixed(0)}% collection',
                                style: theme.textTheme.labelSmall?.copyWith(
                                  color: scheme.onSurfaceVariant,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      HospitalStatusBadge(
                        label: _fmtMoney(branch['revenue_collected']),
                        color: AppTheme.successColor,
                      ),
                      const SizedBox(width: 6),
                      Container(
                        width: 28,
                        height: 28,
                        decoration: BoxDecoration(
                          color: tileBg,
                          borderRadius: BorderRadius.circular(9),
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
                  ClipRRect(
                    borderRadius: BorderRadius.circular(99),
                    child: LinearProgressIndicator(
                      value: (rate / 100).clamp(0.0, 1.0),
                      minHeight: 5,
                      backgroundColor: tileBg,
                      valueColor: AlwaysStoppedAnimation<Color>(
                        rate >= 85 ? AppTheme.successColor : scheme.primary,
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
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
                          color: AppTheme.warningColor,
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
  }
}

class _ExecutiveDateRangeSheet extends StatefulWidget {
  const _ExecutiveDateRangeSheet({
    required this.initialRange,
    required this.initialPreset,
    required this.rangeForPreset,
    required this.detectPreset,
    required this.pureDark,
  });

  final DateTimeRange initialRange;
  final _DatePreset initialPreset;
  final DateTimeRange Function(_DatePreset) rangeForPreset;
  final _DatePreset Function(DateTime, DateTime) detectPreset;
  final bool pureDark;

  @override
  State<_ExecutiveDateRangeSheet> createState() =>
      _ExecutiveDateRangeSheetState();
}

class _ExecutiveDateRangeSheetState extends State<_ExecutiveDateRangeSheet> {
  late DateTime _start;
  late DateTime _end;
  late _DatePreset _preset;

  @override
  void initState() {
    super.initState();
    _start = DateTime(
      widget.initialRange.start.year,
      widget.initialRange.start.month,
      widget.initialRange.start.day,
    );
    _end = DateTime(
      widget.initialRange.end.year,
      widget.initialRange.end.month,
      widget.initialRange.end.day,
    );
    _preset = widget.initialPreset;
  }

  ThemeData _calendarDialogTheme(BuildContext context) {
    final base = Theme.of(context);
    final scheme = base.colorScheme;
    final surfaceBg = widget.pureDark
        ? AppTheme.pureDarkSurfaceColor
        : scheme.surface;
    return base.copyWith(
      colorScheme: scheme.copyWith(surface: surfaceBg),
      datePickerTheme: DatePickerThemeData(
        backgroundColor: surfaceBg,
        surfaceTintColor: Colors.transparent,
        headerBackgroundColor: widget.pureDark
            ? AppTheme.pureDarkContainerHigh
            : scheme.primary.withValues(alpha: 0.08),
        headerForegroundColor: scheme.onSurface,
        rangeSelectionBackgroundColor: scheme.primary.withValues(alpha: 0.18),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(22),
          side: BorderSide(
            color: widget.pureDark
                ? AppTheme.pureDarkBorderColor
                : scheme.outlineVariant.withValues(alpha: 0.7),
          ),
        ),
      ),
    );
  }

  Future<void> _pickSingleDate({required bool isStart}) async {
    HapticUtils.selection();
    final now = DateTime.now();
    final lastDate = DateTime(now.year, now.month, now.day).add(
      const Duration(days: 1),
    );
    final picked = await showDatePicker(
      context: context,
      initialDate: isStart ? _start : _end,
      firstDate: DateTime(2023),
      lastDate: lastDate,
      builder: (ctx, child) =>
          Theme(data: _calendarDialogTheme(ctx), child: child!),
    );
    if (picked == null || !mounted) return;
    setState(() {
      if (isStart) {
        _start = picked;
        if (_start.isAfter(_end)) _end = _start;
      } else {
        _end = picked;
        if (_end.isBefore(_start)) _start = _end;
      }
      _preset = widget.detectPreset(_start, _end);
    });
  }

  Future<void> _openFullRangeCalendar() async {
    HapticUtils.selection();
    final now = DateTime.now();
    final lastDate = DateTime(now.year, now.month, now.day).add(
      const Duration(days: 1),
    );
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2023),
      lastDate: lastDate,
      initialDateRange: DateTimeRange(start: _start, end: _end),
      builder: (ctx, child) =>
          Theme(data: _calendarDialogTheme(ctx), child: child!),
    );
    if (picked == null || !mounted) return;
    setState(() {
      _start = DateTime(
        picked.start.year,
        picked.start.month,
        picked.start.day,
      );
      _end = DateTime(picked.end.year, picked.end.month, picked.end.day);
      _preset = widget.detectPreset(_start, _end);
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final cardBg = widget.pureDark
        ? AppTheme.pureDarkSurfaceColor
        : scheme.surface;
    final tileBg = widget.pureDark
        ? AppTheme.pureDarkContainerHigh
        : scheme.surfaceContainerHighest.withValues(alpha: 0.45);
    final borderColor = widget.pureDark
        ? AppTheme.pureDarkBorderColor
        : scheme.outlineVariant;
    final dayCount = _end.difference(_start).inDays + 1;

    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: scheme.primary.withValues(
                      alpha: widget.pureDark ? 0.22 : 0.12,
                    ),
                    borderRadius: BorderRadius.circular(13),
                  ),
                  child: Icon(
                    Icons.date_range_rounded,
                    color: scheme.primary,
                    size: 21,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Select Reporting Range',
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Filter revenue, visits & branch SLAs',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                HospitalStatusBadge(
                  label: '$dayCount ${dayCount == 1 ? 'day' : 'days'}',
                  color: scheme.primary,
                ),
              ],
            ),
            const SizedBox(height: 18),
            Text(
              'QUICK PRESETS',
              style: theme.textTheme.labelSmall?.copyWith(
                color: scheme.onSurfaceVariant,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.7,
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final p in _DatePreset.values)
                  if (p != _DatePreset.custom)
                    ChoiceChip(
                      selected: _preset == p,
                      showCheckmark: false,
                      backgroundColor: cardBg,
                      selectedColor: scheme.primary.withValues(
                        alpha: widget.pureDark ? 0.22 : 0.14,
                      ),
                      side: BorderSide(
                        color: _preset == p ? scheme.primary : borderColor,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(11),
                      ),
                      label: Text(p.label),
                      labelStyle: TextStyle(
                        fontSize: 12.5,
                        fontWeight: _preset == p
                            ? FontWeight.w700
                            : FontWeight.w600,
                        color: _preset == p
                            ? scheme.primary
                            : scheme.onSurface,
                      ),
                      onSelected: (_) {
                        HapticUtils.selection();
                        final r = widget.rangeForPreset(p);
                        setState(() {
                          _start = r.start;
                          _end = r.end;
                          _preset = p;
                        });
                      },
                    ),
              ],
            ),
            const SizedBox(height: 18),
            Row(
              children: [
                Expanded(
                  child: Text(
                    'CUSTOM DATES',
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.7,
                    ),
                  ),
                ),
                TextButton.icon(
                  onPressed: _openFullRangeCalendar,
                  style: TextButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                  ),
                  icon: const Icon(Icons.calendar_view_month_rounded, size: 16),
                  label: const Text(
                    'Full Calendar',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                Expanded(
                  child: _DateEndpointTile(
                    label: 'From Date',
                    date: _start,
                    tileBg: tileBg,
                    borderColor: borderColor,
                    onTap: () => _pickSingleDate(isStart: true),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: Icon(
                    Icons.arrow_forward_rounded,
                    size: 18,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
                Expanded(
                  child: _DateEndpointTile(
                    label: 'To Date',
                    date: _end,
                    tileBg: tileBg,
                    borderColor: borderColor,
                    onTap: () => _pickSingleDate(isStart: false),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () {
                      HapticUtils.selection();
                      final r = widget.rangeForPreset(_DatePreset.thisMonth);
                      setState(() {
                        _start = r.start;
                        _end = r.end;
                        _preset = _DatePreset.thisMonth;
                      });
                    },
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 13),
                      side: BorderSide(color: borderColor),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(13),
                      ),
                    ),
                    child: const Text('Reset Month'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  flex: 2,
                  child: FilledButton.icon(
                    onPressed: () {
                      HapticUtils.light();
                      Navigator.of(
                        context,
                      ).pop(DateTimeRange(start: _start, end: _end));
                    },
                    style: FilledButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 13),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(13),
                      ),
                    ),
                    icon: const Icon(Icons.check_rounded, size: 18),
                    label: const Text(
                      'Apply Range',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _DateEndpointTile extends StatelessWidget {
  const _DateEndpointTile({
    required this.label,
    required this.date,
    required this.tileBg,
    required this.borderColor,
    required this.onTap,
  });

  final String label;
  final DateTime date;
  final Color tileBg;
  final Color borderColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Material(
      color: tileBg,
      borderRadius: BorderRadius.circular(14),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: borderColor),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      label,
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  Icon(
                    Icons.edit_calendar_rounded,
                    size: 14,
                    color: scheme.primary,
                  ),
                ],
              ),
              const SizedBox(height: 5),
              Text(
                DateFormat('dd MMM yyyy').format(date),
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w800,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
              const SizedBox(height: 1),
              Text(
                DateFormat('EEEE').format(date),
                style: theme.textTheme.labelSmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                  fontSize: 11,
                ),
              ),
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
    final scheme = theme.colorScheme;
    final pureDark =
        (Get.isRegistered<ThemeController>() &&
            Get.find<ThemeController>().isPureDark) ||
        theme.scaffoldBackgroundColor == AppTheme.pureDarkBackgroundColor;
    final cardColor = pureDark ? AppTheme.pureDarkSurfaceColor : scheme.surface;
    final borderColor = pureDark
        ? AppTheme.pureDarkBorderColor
        : scheme.outlineVariant;

    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: Duration(milliseconds: 220 + index * 55),
      curve: Curves.easeOutCubic,
      builder: (_, t, child) => Opacity(
        opacity: t,
        child: Transform.scale(scale: 0.96 + 0.04 * t, child: child),
      ),
      child: Container(
        padding: const EdgeInsets.all(13),
        decoration: BoxDecoration(
          color: cardColor,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: borderColor),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                Container(
                  width: 30,
                  height: 30,
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: pureDark ? 0.22 : 0.12),
                    borderRadius: BorderRadius.circular(9),
                  ),
                  child: Icon(icon, size: 16, color: color),
                ),
              ],
            ),
            Text(
              value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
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
              style: theme.textTheme.labelSmall?.copyWith(
                color: scheme.onSurfaceVariant,
                fontWeight: FontWeight.w600,
              ),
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
