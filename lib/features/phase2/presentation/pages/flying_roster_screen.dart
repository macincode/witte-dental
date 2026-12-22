import 'dart:async' show unawaited;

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

class FlyingRosterScreen extends StatefulWidget {
  const FlyingRosterScreen({super.key});

  @override
  State<FlyingRosterScreen> createState() => _FlyingRosterScreenState();
}

class _FlyingRosterScreenState extends State<FlyingRosterScreen>
    with SingleTickerProviderStateMixin {
  final ApiServices _api = Get.find<ApiServices>();
  final AuthController _auth = Get.find<AuthController>();
  late TabController _tabController;

  bool _loading = true;
  bool _clocking = false;
  String _rosterSearch = '';
  List<Map<String, dynamic>> _rosters = [];
  List<Map<String, dynamic>> _attendances = [];
  List<Map<String, dynamic>> _doctors = [];
  List<Map<String, dynamic>> _branches = [];
  Worker? _hospitalWorker;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _hospitalWorker = ever(_auth.hospitalSwitchVersion, (_) {
      if (mounted) unawaited(_loadData());
    });
    _loadData();
  }

  @override
  void dispose() {
    _hospitalWorker?.dispose();
    _tabController.dispose();
    super.dispose();
  }

  bool _isPureDark(BuildContext context) {
    return (Get.isRegistered<ThemeController>() &&
            Get.find<ThemeController>().isPureDark) ||
        Theme.of(context).scaffoldBackgroundColor ==
            AppTheme.pureDarkBackgroundColor;
  }

  ({String day, String month})? _parseDayMonth(String raw) {
    final clean = raw.trim();
    if (clean.isEmpty || clean == '-') return null;
    var parsed = DateTime.tryParse(clean);
    if (parsed == null && clean.contains(' ')) {
      parsed = DateTime.tryParse(clean.split(' ').first);
    }
    if (parsed == null) return null;
    return (
      day: DateFormat('dd').format(parsed),
      month: DateFormat('MMM').format(parsed).toUpperCase(),
    );
  }

  Future<void> _loadData() async {
    setState(() => _loading = true);
    try {
      final res = await _api.get('${ApiEndpoints.flyingRoster}/overview');
      if (res.data is Map && res.data['data'] is Map) {
        final d = res.data['data'] as Map;
        _rosters = ((d['rosters'] as List?) ?? const [])
            .whereType<Map>()
            .map(Map<String, dynamic>.from)
            .toList();
        _attendances = ((d['attendances'] as List?) ?? const [])
            .whereType<Map>()
            .map(Map<String, dynamic>.from)
            .toList();
        _doctors = ((d['doctors'] as List?) ?? const [])
            .whereType<Map>()
            .map(Map<String, dynamic>.from)
            .toList();
        _branches = ((d['branches'] as List?) ?? const [])
            .whereType<Map>()
            .map(Map<String, dynamic>.from)
            .toList();
      }
    } catch (_) {
      if (mounted) {
        Get.snackbar(
          'Flying Roster',
          'Could not load specialist roster or attendance logs.',
          snackPosition: SnackPosition.BOTTOM,
        );
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _clock(String action) async {
    setState(() => _clocking = true);
    try {
      final res = await _api.post(
        '${ApiEndpoints.flyingRoster}/attendance',
        data: {'action': action, 'method': 'gps_mobile'},
      );
      if (res.data is Map && res.data['status'] == true) {
        HapticUtils.medium();
        Get.snackbar(
          'Attendance',
          '${res.data['message'] ?? 'Updated'}',
          snackPosition: SnackPosition.BOTTOM,
        );
        unawaited(_loadData());
      } else {
        Get.snackbar(
          'Attendance',
          '${res.data is Map ? res.data['message'] : 'Action failed'}',
          snackPosition: SnackPosition.BOTTOM,
        );
      }
    } catch (_) {
      Get.snackbar(
        'Attendance',
        'Network error updating shift clock.',
        snackPosition: SnackPosition.BOTTOM,
      );
    } finally {
      if (mounted) setState(() => _clocking = false);
    }
  }

  Future<void> _openAssignSheet() async {
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (_) =>
          _AssignShiftSheet(api: _api, doctors: _doctors, branches: _branches),
    );
    if (saved == true && mounted) unawaited(_loadData());
  }

  List<Map<String, dynamic>> get _filteredRosters {
    final q = _rosterSearch.trim().toLowerCase();
    if (q.isEmpty) return _rosters;
    return _rosters.where((r) {
      final hay =
          '${r['doctor_name'] ?? ''} ${r['branch_name'] ?? ''} ${r['shift_date'] ?? ''} ${r['role_notes'] ?? ''}'
              .toLowerCase();
      return hay.contains(q);
    }).toList();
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
    final chevronBg = pureDark
        ? AppTheme.pureDarkContainerHigh
        : scheme.surfaceContainerHighest.withValues(
            alpha: isDark ? 0.45 : 0.55,
          );
    final canAssign = _auth.isSuperAdmin || _auth.isAdmin || _auth.isStaff;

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
              'Flying Roster & Attendance',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
            Text(
              'Cross-branch shifts & attendance',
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
        // Preserved Refresh action for reuse (with theme_aware_app_bar import):
        // actions: [
        //   AppBarActionButton(
        //     icon: Icons.refresh_rounded,
        //     tooltip: 'Refresh',
        //     onPressed: () {
        //       HapticUtils.light();
        //       _loadData();
        //     },
        //   ),
        //   const SizedBox(width: 12),
        // ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(kTextTabBarHeight + 1),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TabBar(
                controller: _tabController,
                indicatorSize: TabBarIndicatorSize.label,
                labelStyle: const TextStyle(fontWeight: FontWeight.w700),
                unselectedLabelStyle: const TextStyle(
                  fontWeight: FontWeight.w500,
                ),
                tabs: const [
                  Tab(text: 'Specialist Roster'),
                  Tab(text: 'Clock-In / Hours'),
                ],
              ),
              Divider(
                height: 1,
                thickness: 0.8,
                color: borderColor.withValues(alpha: 0.65),
              ),
            ],
          ),
        ),
      ),
      floatingActionButton: canAssign
          ? FloatingActionButton.extended(
              onPressed: () {
                HapticUtils.medium();
                _openAssignSheet();
              },
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              icon: const Icon(Icons.add_rounded),
              label: const Text(
                'Assign Shift',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
            )
          : null,
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : TabBarView(
              controller: _tabController,
              children: [
                _buildRosterTab(
                  context,
                  pureDark: pureDark,
                  cardColor: cardColor,
                  borderColor: borderColor,
                  chevronBg: chevronBg,
                ),
                _buildAttendanceTab(
                  context,
                  pureDark: pureDark,
                  cardColor: cardColor,
                  borderColor: borderColor,
                  chevronBg: chevronBg,
                ),
              ],
            ),
    );
  }

  Widget _buildRosterTab(
    BuildContext context, {
    required bool pureDark,
    required Color cardColor,
    required Color borderColor,
    required Color chevronBg,
  }) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final visible = _filteredRosters;
    final branchSet = _rosters
        .map((r) => (r['branch_name'] ?? '').toString().trim())
        .where((s) => s.isNotEmpty)
        .toSet();
    final specialistSet = _rosters
        .map((r) => (r['doctor_name'] ?? '').toString().trim())
        .where((s) => s.isNotEmpty)
        .toSet();

    return RefreshIndicator(
      color: scheme.primary,
      onRefresh: _loadData,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(
          parent: BouncingScrollPhysics(),
        ),
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 96),
        children: [
          _RosterKpiRow(
            items: [
              ('Total Shifts', '${_rosters.length}', scheme.primary),
              ('Branches', '${branchSet.length}', AppTheme.tealAccent),
              ('Specialists', '${specialistSet.length}', AppTheme.successColor),
            ],
            cardColor: cardColor,
            borderColor: borderColor,
          ),
          const SizedBox(height: 12),
          HospitalSearchField(
            hintText: 'Search specialist, branch, date, or role notes...',
            onChanged: (v) => setState(() => _rosterSearch = v),
          ),
          const SizedBox(height: 14),
          if (visible.isEmpty)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 30),
              decoration: BoxDecoration(
                color: cardColor,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: borderColor),
              ),
              child: HospitalEmptyState(
                icon: Icons.swap_calls_rounded,
                title: _rosters.isEmpty
                    ? 'No flying consultant shifts scheduled yet'
                    : 'No matching shifts found',
                subtitle: _rosters.isEmpty
                    ? 'Visiting consultant schedules across clinic branches appear here.'
                    : 'Try clearing or refining your search query.',
              ),
            )
          else ...[
            HospitalSectionHeader(
              title: 'Specialist Schedule (${visible.length})',
              subtitle: 'Tap any shift for branch & visiting duty details',
            ),
            const SizedBox(height: 10),
            for (final r in visible)
              _buildRosterCard(
                context,
                r: r,
                pureDark: pureDark,
                cardColor: cardColor,
                borderColor: borderColor,
                chevronBg: chevronBg,
              ),
          ],
        ],
      ),
    );
  }

  Widget _buildRosterCard(
    BuildContext context, {
    required Map<String, dynamic> r,
    required bool pureDark,
    required Color cardColor,
    required Color borderColor,
    required Color chevronBg,
  }) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final dateParts = _parseDayMonth('${r['shift_date'] ?? ''}');
    final doctorName = (r['doctor_name'] ?? 'Specialist').toString();
    final branchName = (r['branch_name'] ?? 'Branch').toString();
    final timeRange = '${r['start_time'] ?? ''}-${r['end_time'] ?? ''}';
    final notes = (r['role_notes'] ?? '').toString().trim();

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: cardColor,
        borderRadius: BorderRadius.circular(18),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () {
            HapticUtils.selection();
            HospitalDetailSheet.show(
              context,
              title: 'Dr. $doctorName',
              subtitle: branchName,
              badge: timeRange,
              icon: Icons.medical_services_rounded,
              fields: [
                HospitalDetailField(
                  label: 'Branch Location',
                  value: branchName,
                  icon: Icons.location_on_outlined,
                ),
                HospitalDetailField(
                  label: 'Shift Date',
                  value: '${r['shift_date'] ?? '-'}',
                  icon: Icons.calendar_today_outlined,
                ),
                HospitalDetailField(
                  label: 'Duty Window',
                  value: timeRange,
                  icon: Icons.schedule_rounded,
                ),
                if (notes.isNotEmpty)
                  HospitalDetailField(
                    label: 'Role & Clinical Notes',
                    value: notes,
                    icon: Icons.notes_rounded,
                  ),
              ],
            );
          },
          child: Container(
            padding: const EdgeInsets.all(13),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: borderColor),
            ),
            child: Row(
              children: [
                Container(
                  width: 50,
                  height: 54,
                  decoration: BoxDecoration(
                    color: scheme.primary.withValues(
                      alpha: pureDark ? 0.16 : 0.08,
                    ),
                    borderRadius: BorderRadius.circular(13),
                    border: Border.all(
                      color: scheme.primary.withValues(alpha: 0.2),
                    ),
                  ),
                  child: dateParts != null
                      ? Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              dateParts.day,
                              style: TextStyle(
                                color: scheme.primary,
                                fontSize: 17,
                                fontWeight: FontWeight.w800,
                                height: 1.05,
                              ),
                            ),
                            const SizedBox(height: 1),
                            Text(
                              dateParts.month,
                              style: TextStyle(
                                color: scheme.primary,
                                fontSize: 10.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        )
                      : Icon(
                          Icons.medical_services_rounded,
                          color: scheme.primary,
                          size: 20,
                        ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: AppTheme.tealAccent.withValues(
                                alpha: 0.14,
                              ),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              branchName,
                              style: const TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w700,
                                color: AppTheme.tealAccent,
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          Flexible(
                            child: Text(
                              timeRange,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: scheme.onSurfaceVariant,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 5),
                      Text(
                        'Dr. $doctorName',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      if (notes.isNotEmpty) ...[
                        const SizedBox(height: 2),
                        Text(
                          notes,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  width: 28,
                  height: 28,
                  decoration: BoxDecoration(
                    color: chevronBg,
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
          ),
        ),
      ),
    );
  }

  Widget _buildAttendanceTab(
    BuildContext context, {
    required bool pureDark,
    required Color cardColor,
    required Color borderColor,
    required Color chevronBg,
  }) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final completedLogs = _attendances
        .where((a) => a['check_out_at'] != null)
        .length;
    final totalHours = _attendances.fold<double>(
      0,
      (sum, a) => sum + (double.tryParse('${a['hours_worked'] ?? 0}') ?? 0),
    );

    return RefreshIndicator(
      color: scheme.primary,
      onRefresh: _loadData,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(
          parent: BouncingScrollPhysics(),
        ),
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 96),
        children: [
          Container(
            padding: const EdgeInsets.all(14),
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
                    Icon(
                      Icons.fingerprint_rounded,
                      size: 18,
                      color: scheme.primary,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      'GPS Shift Clock',
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: FilledButton.icon(
                        style: FilledButton.styleFrom(
                          minimumSize: const Size.fromHeight(46),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        onPressed: _clocking ? null : () => _clock('check_in'),
                        icon: const Icon(Icons.login_rounded, size: 18),
                        label: const Text('Clock In'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size.fromHeight(46),
                          side: BorderSide(color: borderColor),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        onPressed: _clocking ? null : () => _clock('check_out'),
                        icon: const Icon(Icons.logout_rounded, size: 18),
                        label: const Text('Clock Out'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          _RosterKpiRow(
            items: [
              ('Logs', '${_attendances.length}', scheme.primary),
              ('Checked Out', '$completedLogs', AppTheme.successColor),
              (
                'Total Hours',
                '${totalHours.toStringAsFixed(1)}h',
                AppTheme.tealAccent,
              ),
            ],
            cardColor: cardColor,
            borderColor: borderColor,
          ),
          const SizedBox(height: 14),
          if (_attendances.isEmpty)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 30),
              decoration: BoxDecoration(
                color: cardColor,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: borderColor),
              ),
              child: const HospitalEmptyState(
                icon: Icons.fingerprint_rounded,
                title: 'No shift attendance recorded yet',
                subtitle: 'Clock in above when starting your clinical session.',
              ),
            )
          else ...[
            HospitalSectionHeader(
              title: 'Attendance Logs (${_attendances.length})',
              subtitle: 'Tap any session log for check-in/out timestamps',
            ),
            const SizedBox(height: 10),
            for (final a in _attendances)
              _buildAttendanceCard(
                context,
                a: a,
                pureDark: pureDark,
                cardColor: cardColor,
                borderColor: borderColor,
                chevronBg: chevronBg,
              ),
          ],
        ],
      ),
    );
  }

  Widget _buildAttendanceCard(
    BuildContext context, {
    required Map<String, dynamic> a,
    required bool pureDark,
    required Color cardColor,
    required Color borderColor,
    required Color chevronBg,
  }) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final dateParts = _parseDayMonth('${a['work_date'] ?? ''}');
    final userName = (a['user_name'] ?? 'Staff').toString();
    final hoursLabel = '${a['hours_worked'] ?? 0}h';
    final inAt = (a['check_in_at'] ?? '').toString();
    final outAt = a['check_out_at']?.toString();

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: cardColor,
        borderRadius: BorderRadius.circular(18),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () {
            HapticUtils.selection();
            HospitalDetailSheet.show(
              context,
              title: userName,
              subtitle: 'Session on ${a['work_date'] ?? '-'}',
              badge: hoursLabel,
              icon: Icons.access_time_filled_rounded,
              fields: [
                HospitalDetailField(
                  label: 'Work Date',
                  value: '${a['work_date'] ?? '-'}',
                  icon: Icons.calendar_today_outlined,
                ),
                HospitalDetailField(
                  label: 'Clock In',
                  value: inAt.isEmpty ? '-' : inAt,
                  icon: Icons.login_rounded,
                ),
                HospitalDetailField(
                  label: 'Clock Out',
                  value: outAt == null || outAt.isEmpty
                      ? 'Active shift'
                      : outAt,
                  icon: Icons.logout_rounded,
                ),
                HospitalDetailField(
                  label: 'Hours Worked',
                  value: hoursLabel,
                  icon: Icons.timelapse_rounded,
                ),
              ],
            );
          },
          child: Container(
            padding: const EdgeInsets.all(13),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: borderColor),
            ),
            child: Row(
              children: [
                Container(
                  width: 46,
                  height: 48,
                  decoration: BoxDecoration(
                    color: scheme.primary.withValues(
                      alpha: pureDark ? 0.16 : 0.08,
                    ),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: scheme.primary.withValues(alpha: 0.2),
                    ),
                  ),
                  child: dateParts != null
                      ? Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              dateParts.day,
                              style: TextStyle(
                                color: scheme.primary,
                                fontSize: 16,
                                fontWeight: FontWeight.w800,
                                height: 1.05,
                              ),
                            ),
                            Text(
                              dateParts.month,
                              style: TextStyle(
                                color: scheme.primary,
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        )
                      : Icon(
                          Icons.fingerprint_rounded,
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
                        userName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        '${a['work_date'] ?? ''} • In: $inAt${outAt != null ? ' • Out: $outAt' : ''}',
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
                HospitalStatusBadge(label: hoursLabel, color: scheme.primary),
                const SizedBox(width: 8),
                Container(
                  width: 28,
                  height: 28,
                  decoration: BoxDecoration(
                    color: chevronBg,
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
          ),
        ),
      ),
    );
  }
}

class _RosterKpiRow extends StatelessWidget {
  const _RosterKpiRow({
    required this.items,
    required this.cardColor,
    required this.borderColor,
  });

  final List<(String, String, Color)> items;
  final Color cardColor;
  final Color borderColor;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Row(
      children: [
        for (var i = 0; i < items.length; i++) ...[
          if (i > 0) const SizedBox(width: 8),
          Expanded(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
              decoration: BoxDecoration(
                color: cardColor,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: borderColor),
              ),
              child: Column(
                children: [
                  Text(
                    items[i].$2,
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                      color: items[i].$3,
                    ),
                  ),
                  const SizedBox(height: 1),
                  Text(
                    items[i].$1,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                      fontWeight: FontWeight.w600,
                      fontSize: 11,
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
}

class _AssignShiftSheet extends StatefulWidget {
  const _AssignShiftSheet({
    required this.api,
    required this.doctors,
    required this.branches,
  });
  final ApiServices api;
  final List<Map<String, dynamic>> doctors;
  final List<Map<String, dynamic>> branches;

  @override
  State<_AssignShiftSheet> createState() => _AssignShiftSheetState();
}

class _AssignShiftSheetState extends State<_AssignShiftSheet> {
  final _notesCtrl = TextEditingController(text: 'Visiting Specialist Session');
  String? _doctorId;
  String? _branchId;
  String _start = '09:00';
  String _end = '13:00';
  bool _saving = false;

  @override
  void dispose() {
    _notesCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_doctorId == null || _branchId == null) {
      Get.snackbar(
        'Missing Fields',
        'Please choose both target branch and doctor.',
        snackPosition: SnackPosition.BOTTOM,
      );
      return;
    }
    setState(() => _saving = true);
    try {
      final res = await widget.api.post(
        '${ApiEndpoints.flyingRoster}/shifts',
        data: {
          'hospital_id': int.parse(_branchId!),
          'doctor_id': int.parse(_doctorId!),
          'shift_date': DateTime.now().toIso8601String().split('T').first,
          'start_time': _start,
          'end_time': _end,
          'role_notes': _notesCtrl.text.trim(),
        },
      );
      if (res.data is Map && res.data['status'] == true) {
        HapticUtils.medium();
        if (mounted) Navigator.pop(context, true);
      } else {
        Get.snackbar(
          'Roster Conflict',
          '${res.data is Map ? res.data['message'] : 'Conflict'}',
          snackPosition: SnackPosition.BOTTOM,
        );
      }
    } catch (_) {
      Get.snackbar(
        'Flying Roster',
        'Network error while assigning shift.',
        snackPosition: SnackPosition.BOTTOM,
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final pureDark =
        (Get.isRegistered<ThemeController>() &&
            Get.find<ThemeController>().isPureDark) ||
        theme.scaffoldBackgroundColor == AppTheme.pureDarkBackgroundColor;
    final sheetBg = pureDark ? AppTheme.pureDarkSurfaceColor : scheme.surface;
    final borderColor = pureDark
        ? AppTheme.pureDarkBorderColor
        : scheme.outlineVariant;

    return DecoratedBox(
      decoration: BoxDecoration(
        color: sheetBg,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        border: Border(top: BorderSide(color: borderColor)),
      ),
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          20,
          12,
          20,
          MediaQuery.of(context).viewInsets.bottom + 20,
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 38,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: 12),
                  decoration: BoxDecoration(
                    color: scheme.outlineVariant,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: scheme.primary.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(
                      Icons.swap_calls_rounded,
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
                          'Assign Cross-Branch Specialist Shift',
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        Text(
                          'Schedule visiting doctor coverage',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'Close',
                    onPressed: _saving ? null : () => Navigator.pop(context),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              DropdownButtonFormField<String>(
                initialValue: _branchId,
                decoration: const InputDecoration(labelText: 'Target Branch *'),
                items: widget.branches
                    .map(
                      (b) => DropdownMenuItem(
                        value: '${b['id']}',
                        child: Text('${b['name'] ?? ''}'),
                      ),
                    )
                    .toList(),
                onChanged: (v) => setState(() => _branchId = v),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                initialValue: _doctorId,
                decoration: const InputDecoration(labelText: 'Doctor *'),
                items: widget.doctors
                    .map(
                      (d) => DropdownMenuItem(
                        value: '${d['id']}',
                        child: Text('Dr. ${d['name'] ?? ''}'),
                      ),
                    )
                    .toList(),
                onChanged: (v) => setState(() => _doctorId = v),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      initialValue: _start,
                      decoration: const InputDecoration(labelText: 'Start'),
                      items: const [
                        DropdownMenuItem(value: '09:00', child: Text('09:00')),
                        DropdownMenuItem(value: '13:00', child: Text('13:00')),
                        DropdownMenuItem(value: '16:00', child: Text('16:00')),
                      ],
                      onChanged: (v) {
                        if (v != null) setState(() => _start = v);
                      },
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      initialValue: _end,
                      decoration: const InputDecoration(labelText: 'End'),
                      items: const [
                        DropdownMenuItem(value: '13:00', child: Text('13:00')),
                        DropdownMenuItem(value: '17:00', child: Text('17:00')),
                        DropdownMenuItem(value: '20:00', child: Text('20:00')),
                      ],
                      onChanged: (v) {
                        if (v != null) setState(() => _end = v);
                      },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _notesCtrl,
                maxLines: 2,
                decoration: const InputDecoration(labelText: 'Notes'),
              ),
              const SizedBox(height: 16),
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(48),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                onPressed: _saving ? null : _save,
                icon: const Icon(Icons.event_available_rounded),
                label: Text(_saving ? 'Assigning…' : 'Assign Shift'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
