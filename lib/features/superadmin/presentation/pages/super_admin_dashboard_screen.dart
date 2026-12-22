import 'dart:async' show unawaited;

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../../core/constants/api_endpoints.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../../core/controllers/theme_controller.dart';
import '../../../../core/services/dio_service.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/haptic_utils.dart';
import '../../../auth/presentation/controllers/auth_controller.dart';
import '../../../shared/widgets/hospital_ui.dart';
import '../../../shared/widgets/role_based_drawer.dart';
import '../../../shared/widgets/theme_aware_app_bar.dart';
import '../../../tour/data/role_tour_definitions.dart';
import '../../../tour/services/app_tour_service.dart';
import '../../../tour/widgets/app_tour_overlay.dart';

class SuperAdminDashboardScreen extends StatefulWidget {
  const SuperAdminDashboardScreen({super.key});

  @override
  State<SuperAdminDashboardScreen> createState() =>
      _SuperAdminDashboardScreenState();
}

class _SuperAdminDashboardScreenState extends State<SuperAdminDashboardScreen>
    with SingleTickerProviderStateMixin {
  final ApiServices _api = Get.find<ApiServices>();
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  late final TabController _tabController;
  final GlobalKey _tourDrawerKey = GlobalKey();
  final GlobalKey _tourDrawerHeaderKey = GlobalKey();
  final GlobalKey _tourDrawerMenuKey = GlobalKey();
  final GlobalKey _tourTopActionsKey = GlobalKey();
  final GlobalKey _tourTabBarKey = GlobalKey();
  Worker? _tourReplayWorker;
  bool _autoTourChecked = false;

  bool _isLoading = true;
  String? _error;
  Map<String, dynamic> _overview = {};
  List<Map<String, dynamic>> _businesses = [];
  List<Map<String, dynamic>> _plans = [];
  int _unreadCount = 0;
  String _searchQuery = '';
  String _statusFilter = 'all';

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _tourReplayWorker = ever(AppTourService.replayNonce, (_) {
      if (mounted) unawaited(_startTour(markCompleted: true));
    });
    _loadData();
  }

  @override
  void dispose() {
    _tourReplayWorker?.dispose();
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _maybeStartTour() async {
    if (!mounted || _isLoading || _error != null) return;
    if (!Get.isRegistered<AuthController>()) return;
    final auth = Get.find<AuthController>();
    final pendingReplay = AppTourService.consumePendingReplay(auth);
    if (!pendingReplay) {
      if (_autoTourChecked) return;
      _autoTourChecked = true;
      if (!AppTourService.shouldAutoStart(auth)) return;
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
    final tourKey = Get.isRegistered<AuthController>()
        ? AppTourService.tourKeyFor(Get.find<AuthController>())
        : '${AppTourService.keyPrefix}1';
    final steps = RoleTourDefinitions.superAdminSteps(
      drawerButtonKey: _tourDrawerKey,
      drawerHeaderKey: _tourDrawerHeaderKey,
      drawerMenuKey: _tourDrawerMenuKey,
      tabBarKey: _tourTabBarKey,
      topActionsKey: _tourTopActionsKey,
      openDrawer: _openDrawerForTour,
      closeDrawer: _closeDrawerForTour,
      switchTab: (tabIdx) async {
        if (mounted && _tabController.index != tabIdx) {
          _tabController.animateTo(tabIdx);
          await Future<void>.delayed(const Duration(milliseconds: 220));
        }
      },
    );
    await AppTourOverlay.show(
      context,
      tourKey: tourKey,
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

  List<Map<String, dynamic>> _asMapList(dynamic raw) {
    if (raw is List) {
      return raw.whereType<Map>().map(Map<String, dynamic>.from).toList();
    }
    if (raw is Map && raw['data'] is List) {
      return (raw['data'] as List)
          .whereType<Map>()
          .map(Map<String, dynamic>.from)
          .toList();
    }
    return [];
  }

  Future<void> _loadData() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final results = await Future.wait([
        _api.get(ApiEndpoints.saasOverview),
        _api.get(ApiEndpoints.saasBusinesses),
        _api.get(ApiEndpoints.getSaasPlans),
        _api.get(ApiEndpoints.adminNotificationsUnread),
      ]);

      final overviewBody = results[0].data;
      final businessesBody = results[1].data;
      final plansBody = results[2].data;
      final unreadBody = results[3].data;

      var parsedOverview = <String, dynamic>{};
      if (overviewBody is Map) {
        final inner = overviewBody['data'] ?? overviewBody;
        if (inner is Map) {
          parsedOverview = Map<String, dynamic>.from(inner);
        }
      }

      var parsedBusinesses = <Map<String, dynamic>>[];
      if (businessesBody is Map) {
        parsedBusinesses = _asMapList(
          businessesBody['businesses'] ?? businessesBody['data'],
        );
      } else {
        parsedBusinesses = _asMapList(businessesBody);
      }

      var parsedPlans = <Map<String, dynamic>>[];
      if (plansBody is Map) {
        parsedPlans = _asMapList(plansBody['plans'] ?? plansBody['data']);
      } else {
        parsedPlans = _asMapList(plansBody);
      }

      var unread = 0;
      if (unreadBody is Map) {
        final rawCount =
            unreadBody['count'] ??
            unreadBody['unread_count'] ??
            (unreadBody['data'] is Map
                ? (unreadBody['data'] as Map)['count']
                : null);
        if (rawCount != null) {
          unread = int.tryParse(rawCount.toString()) ?? 0;
        } else if (unreadBody['data'] is List) {
          unread = (unreadBody['data'] as List).length;
        }
      }

      if (mounted) {
        setState(() {
          _overview = parsedOverview;
          _businesses = parsedBusinesses;
          _plans = parsedPlans;
          _unreadCount = unread;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _error = 'Failed to load SaaS data: $e');
      }
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
        unawaited(_maybeStartTour());
      }
    }
  }

  void _openBusinessDetail(Map<String, dynamic> biz) {
    final status = (biz['status'] ?? 'active').toString();
    final isSuspended = status.toLowerCase() == 'suspended';
    final planName =
        (biz['plan_name'] ??
                (biz['plan'] is Map
                    ? (biz['plan'] as Map)['name']
                    : biz['subscription_plan']) ??
                'Standard')
            .toString();

    HospitalDetailSheet.show(
      context,
      title: (biz['name'] ?? 'Business').toString(),
      subtitle: (biz['email'] ?? '').toString(),
      badge: isSuspended ? 'Suspended' : 'Active',
      icon: Icons.apartment_rounded,
      fields: [
        HospitalDetailField(
          label: 'Subscription Plan',
          value: planName,
          icon: Icons.workspace_premium_outlined,
        ),
        HospitalDetailField(
          label: 'Hospital Branches',
          value: '${biz['hospitals_count'] ?? 1}',
          icon: Icons.local_hospital_outlined,
        ),
        HospitalDetailField(
          label: 'Owner Phone',
          value: (biz['phone'] ?? '').toString(),
          icon: Icons.phone_rounded,
        ),
        HospitalDetailField(
          label: 'Created At',
          value: (biz['created_at'] ?? '').toString(),
          icon: Icons.calendar_today_outlined,
        ),
      ],
      actions: [
        FilledButton.icon(
          onPressed: () {
            Navigator.of(context).pop();
            _toggleBusinessStatus(biz);
          },
          icon: Icon(
            isSuspended ? Icons.check_circle_outline : Icons.block_rounded,
            size: 18,
          ),
          label: Text(isSuspended ? 'Activate Tenant' : 'Suspend Tenant'),
        ),
      ],
    );
  }

  Future<void> _toggleBusinessStatus(Map<String, dynamic> business) async {
    final id = business['id'];
    if (id == null) return;
    final name = (business['name'] ?? 'Business').toString();
    final isSuspended =
        (business['status']?.toString().toLowerCase() ?? '') == 'suspended';
    final nextAction = isSuspended ? 'Activate' : 'Suspend';

    final confirmed = await Get.dialog<bool>(
      AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text('$nextAction $name?'),
        content: Text(
          isSuspended
              ? 'This will re-enable tenant access for all branches under $name.'
              : 'Suspending $name will block API access across all its hospital branches.',
        ),
        actions: [
          TextButton(
            onPressed: () => Get.back(result: false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Get.back(result: true),
            child: Text(nextAction),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    try {
      final endpoint = ApiEndpoints.toggleBusinessStatus.replaceAll(
        '{id}',
        id.toString(),
      );
      final response = await _api.post(endpoint, data: {});
      final body = response.data;
      final ok =
          response.statusCode != null &&
          response.statusCode! < 300 &&
          !(body is Map && body['status'] == false);

      Get.snackbar(
        ok ? 'Success' : 'Error',
        ok
            ? (body is Map && body['message'] != null
                  ? body['message'].toString()
                  : 'Business status updated')
            : ApiServices.extractErrorMessage(body),
        snackPosition: SnackPosition.BOTTOM,
      );
      if (ok) {
        await _loadData();
      }
    } catch (e) {
      Get.snackbar(
        'Error',
        'Failed to toggle business status: $e',
        snackPosition: SnackPosition.BOTTOM,
      );
    }
  }

  List<Map<String, dynamic>> get _filteredBusinesses {
    return _businesses.where((b) {
      final status = (b['status'] ?? 'active').toString().toLowerCase();
      if (_statusFilter != 'all' && status != _statusFilter) {
        return false;
      }
      if (_searchQuery.trim().isEmpty) return true;
      final q = _searchQuery.trim().toLowerCase();
      final name = (b['name'] ?? '').toString().toLowerCase();
      final email = (b['email'] ?? '').toString().toLowerCase();
      return name.contains(q) || email.contains(q);
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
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

    return Scaffold(
      key: _scaffoldKey,
      backgroundColor: theme.scaffoldBackgroundColor,
      drawer: RoleBasedDrawer.forScreen(
        context,
        tourHeaderKey: _tourDrawerHeaderKey,
        tourMenuKey: _tourDrawerMenuKey,
      ),
      appBar: AppBar(
        backgroundColor: cardColor,
        surfaceTintColor: Colors.transparent,
        leadingWidth: AppLogoDrawerButton.barLeadingWidth,
        titleSpacing: AppLogoDrawerButton.barTitleSpacing,
        leading: KeyedSubtree(
          key: _tourDrawerKey,
          child: AppLogoDrawerButton.auto(context),
        ),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'SaaS Platform Control',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
            Text(
              'Multi-tenant clinics & subscription tiers',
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
        actions: [
          KeyedSubtree(
            key: _tourTopActionsKey,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                AppBarActionButton(
                  tooltip: 'Audit Logs',
                  icon: Icons.fact_check_outlined,
                  onPressed: () {
                    HapticUtils.selection();
                    Get.toNamed(AppConstants.auditLogsRoute);
                  },
                ),
                const SizedBox(width: 8),
                Stack(
                  clipBehavior: Clip.none,
                  children: [
                    AppBarActionButton(
                      tooltip: 'Notifications',
                      icon: Icons.notifications_outlined,
                      onPressed: () async {
                        HapticUtils.selection();
                        await Get.toNamed(AppConstants.superAdminNotifications);
                        await _loadData();
                      },
                    ),
                    if (_unreadCount > 0)
                      Positioned(
                        right: -2,
                        top: -2,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 5,
                            vertical: 1.5,
                          ),
                          decoration: BoxDecoration(
                            color: scheme.error,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: cardColor, width: 1.5),
                          ),
                          child: Text(
                            _unreadCount > 99 ? '99+' : '$_unreadCount',
                            style: TextStyle(
                              color: scheme.onError,
                              fontSize: 9.5,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(kTextTabBarHeight + 1),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Divider(
                height: 1,
                thickness: 0.8,
                color: borderColor.withValues(alpha: 0.65),
              ),
              KeyedSubtree(
                key: _tourTabBarKey,
                child: TabBar(
                  controller: _tabController,
                  indicatorSize: TabBarIndicatorSize.label,
                  labelStyle: const TextStyle(fontWeight: FontWeight.w700),
                  unselectedLabelStyle: const TextStyle(
                    fontWeight: FontWeight.w500,
                  ),
                  tabs: [
                    Tab(text: 'Businesses (${_businesses.length})'),
                    Tab(text: 'Subscription Plans (${_plans.length})'),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: cardColor,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(
                      color: scheme.error.withValues(alpha: 0.4),
                    ),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.error_outline_rounded,
                        color: scheme.error,
                        size: 32,
                      ),
                      const SizedBox(height: 10),
                      Text(_error!, textAlign: TextAlign.center),
                      const SizedBox(height: 14),
                      FilledButton.icon(
                        onPressed: _loadData,
                        icon: const Icon(Icons.refresh_rounded, size: 17),
                        label: const Text('Retry'),
                      ),
                    ],
                  ),
                ),
              ),
            )
          : Column(
              children: [
                _buildOverviewCards(
                  context,
                  cardColor: cardColor,
                  borderColor: borderColor,
                  pureDark: pureDark,
                ),
                Expanded(
                  child: TabBarView(
                    controller: _tabController,
                    children: [
                      _buildBusinessesTab(
                        context,
                        cardColor: cardColor,
                        tileBg: tileBg,
                        borderColor: borderColor,
                        pureDark: pureDark,
                      ),
                      _buildPlansTab(
                        context,
                        cardColor: cardColor,
                        tileBg: tileBg,
                        borderColor: borderColor,
                        pureDark: pureDark,
                      ),
                    ],
                  ),
                ),
              ],
            ),
    );
  }

  Widget _buildOverviewCards(
    BuildContext context, {
    required Color cardColor,
    required Color borderColor,
    required bool pureDark,
  }) {
    final scheme = Theme.of(context).colorScheme;
    final totalBiz = (_overview['total_businesses'] ?? _businesses.length)
        .toString();
    final activeBiz =
        (_overview['active_businesses'] ??
                _businesses
                    .where(
                      (b) =>
                          (b['status']?.toString().toLowerCase() ?? 'active') ==
                          'active',
                    )
                    .length)
            .toString();
    final totalHospitals = (_overview['total_hospitals'] ?? '-').toString();
    final totalUsers = (_overview['total_users'] ?? '-').toString();

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: _StatTile(
                  label: 'Total Businesses',
                  value: totalBiz,
                  icon: Icons.apartment_rounded,
                  accent: scheme.primary,
                  cardColor: cardColor,
                  borderColor: borderColor,
                  pureDark: pureDark,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _StatTile(
                  label: 'Active Tenants',
                  value: activeBiz,
                  icon: Icons.verified_rounded,
                  accent: AppTheme.successColor,
                  cardColor: cardColor,
                  borderColor: borderColor,
                  pureDark: pureDark,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: _StatTile(
                  label: 'Hospital Branches',
                  value: totalHospitals,
                  icon: Icons.local_hospital_rounded,
                  accent: AppTheme.tealAccent,
                  cardColor: cardColor,
                  borderColor: borderColor,
                  pureDark: pureDark,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _StatTile(
                  label: 'Platform Users',
                  value: totalUsers,
                  icon: Icons.people_outline_rounded,
                  accent: AppTheme.tertiaryColor,
                  cardColor: cardColor,
                  borderColor: borderColor,
                  pureDark: pureDark,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildBusinessesTab(
    BuildContext context, {
    required Color cardColor,
    required Color tileBg,
    required Color borderColor,
    required bool pureDark,
  }) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final items = _filteredBusinesses;
    final activeCount = _businesses
        .where(
          (b) => (b['status'] ?? 'active').toString().toLowerCase() == 'active',
        )
        .length;
    final suspendedCount = _businesses
        .where(
          (b) => (b['status'] ?? '').toString().toLowerCase() == 'suspended',
        )
        .length;

    return RefreshIndicator(
      color: scheme.primary,
      onRefresh: _loadData,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(
          parent: BouncingScrollPhysics(),
        ),
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          HospitalSearchField(
            hintText: 'Search business name or email...',
            onChanged: (v) => setState(() => _searchQuery = v),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final f in [
                ('all', 'All (${_businesses.length})'),
                ('active', 'Active ($activeCount)'),
                ('suspended', 'Suspended ($suspendedCount)'),
              ])
                ChoiceChip(
                  label: Text(f.$2),
                  selected: _statusFilter == f.$1,
                  showCheckmark: false,
                  visualDensity: VisualDensity.compact,
                  labelPadding: const EdgeInsets.symmetric(horizontal: 6),
                  backgroundColor: cardColor,
                  selectedColor: scheme.primary.withValues(alpha: 0.16),
                  side: BorderSide(
                    color: _statusFilter == f.$1 ? scheme.primary : borderColor,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(11),
                  ),
                  labelStyle: TextStyle(
                    fontSize: 12.5,
                    fontWeight: _statusFilter == f.$1
                        ? FontWeight.w700
                        : FontWeight.w600,
                    color: _statusFilter == f.$1
                        ? scheme.primary
                        : scheme.onSurface,
                  ),
                  onSelected: (_) {
                    HapticUtils.selection();
                    setState(() => _statusFilter = f.$1);
                  },
                ),
            ],
          ),
          const SizedBox(height: 14),
          if (items.isEmpty)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 30),
              decoration: BoxDecoration(
                color: cardColor,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: borderColor),
              ),
              child: Column(
                children: [
                  const HospitalEmptyState(
                    icon: Icons.apartment_outlined,
                    title: 'No businesses match your filter',
                    subtitle: 'Try adjusting your status chip or search term.',
                  ),
                  if (_statusFilter != 'all' ||
                      _searchQuery.trim().isNotEmpty) ...[
                    const SizedBox(height: 12),
                    OutlinedButton.icon(
                      onPressed: () {
                        HapticUtils.selection();
                        setState(() {
                          _statusFilter = 'all';
                          _searchQuery = '';
                        });
                      },
                      icon: const Icon(Icons.filter_alt_off_rounded, size: 16),
                      label: const Text('Reset Filters'),
                    ),
                  ],
                ],
              ),
            )
          else ...[
            HospitalSectionHeader(
              title: 'Tenant Organizations (${items.length})',
              subtitle: 'Tap any tenant to inspect branches or toggle status',
            ),
            const SizedBox(height: 10),
            for (final biz in items)
              _buildBusinessCard(
                context,
                biz: biz,
                cardColor: cardColor,
                tileBg: tileBg,
                borderColor: borderColor,
                pureDark: pureDark,
              ),
          ],
        ],
      ),
    );
  }

  Widget _buildBusinessCard(
    BuildContext context, {
    required Map<String, dynamic> biz,
    required Color cardColor,
    required Color tileBg,
    required Color borderColor,
    required bool pureDark,
  }) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final status = (biz['status'] ?? 'active').toString().toLowerCase();
    final isSuspended = status == 'suspended';
    final statusColor = isSuspended
        ? AppTheme.errorColor
        : AppTheme.successColor;
    final planName =
        (biz['plan_name'] ??
                (biz['plan'] is Map
                    ? (biz['plan'] as Map)['name']
                    : biz['subscription_plan']) ??
                'Standard')
            .toString();

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: cardColor,
        borderRadius: BorderRadius.circular(18),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () {
            HapticUtils.selection();
            _openBusinessDetail(biz);
          },
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: isSuspended
                    ? AppTheme.errorColor.withValues(alpha: 0.45)
                    : borderColor,
              ),
            ),
            child: Row(
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: statusColor.withValues(
                      alpha: pureDark ? 0.22 : 0.12,
                    ),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    isSuspended ? Icons.block_rounded : Icons.apartment_rounded,
                    color: statusColor,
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
                          HospitalStatusBadge(
                            label: isSuspended ? 'Suspended' : 'Active',
                          ),
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: tileBg,
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              planName,
                              style: TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w700,
                                color: scheme.onSurfaceVariant,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 5),
                      Text(
                        (biz['name'] ?? 'Unnamed Business').toString(),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${biz['email'] ?? 'No email'}${biz['hospitals_count'] != null ? ' • ${biz['hospitals_count']} branches' : ''}',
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
          ),
        ),
      ),
    );
  }

  Widget _buildPlansTab(
    BuildContext context, {
    required Color cardColor,
    required Color tileBg,
    required Color borderColor,
    required bool pureDark,
  }) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return RefreshIndicator(
      color: scheme.primary,
      onRefresh: _loadData,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(
          parent: BouncingScrollPhysics(),
        ),
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
        children: [
          if (_plans.isEmpty)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 30),
              decoration: BoxDecoration(
                color: cardColor,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: borderColor),
              ),
              child: const HospitalEmptyState(
                icon: Icons.workspace_premium_outlined,
                title: 'No SaaS plans available',
                subtitle: 'Active subscription tiers will appear here.',
              ),
            )
          else ...[
            HospitalSectionHeader(
              title: 'Subscription Tiers (${_plans.length})',
              subtitle: 'Tap a plan to inspect branch and user seat limits',
            ),
            const SizedBox(height: 10),
            for (final plan in _plans)
              _buildPlanCard(
                context,
                plan: plan,
                cardColor: cardColor,
                tileBg: tileBg,
                borderColor: borderColor,
                pureDark: pureDark,
              ),
          ],
        ],
      ),
    );
  }

  Widget _buildPlanCard(
    BuildContext context, {
    required Map<String, dynamic> plan,
    required Color cardColor,
    required Color tileBg,
    required Color borderColor,
    required bool pureDark,
  }) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final name = (plan['name'] ?? 'Plan').toString();
    final price = (plan['price'] ?? plan['monthly_price'] ?? 0).toString();
    final maxHospitals = (plan['max_hospitals'] ?? '-').toString();
    final maxUsers = (plan['max_users'] ?? '-').toString();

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
              title: name,
              subtitle: 'SaaS Subscription Plan',
              badge: 'Active',
              icon: Icons.workspace_premium_outlined,
              fields: [
                HospitalDetailField(
                  label: 'Monthly Price',
                  value: '₹$price / month',
                  icon: Icons.payments_outlined,
                ),
                HospitalDetailField(
                  label: 'Max Hospital Branches',
                  value: maxHospitals,
                  icon: Icons.local_hospital_outlined,
                ),
                HospitalDetailField(
                  label: 'Max Platform Users',
                  value: maxUsers,
                  icon: Icons.people_outline_rounded,
                ),
              ],
            );
          },
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: borderColor),
            ),
            child: Row(
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: scheme.primary.withValues(
                      alpha: pureDark ? 0.22 : 0.12,
                    ),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    Icons.workspace_premium_outlined,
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
                      const SizedBox(height: 3),
                      Text(
                        'Max Branches: $maxHospitals • Max Users: $maxUsers',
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
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: AppTheme.tealAccent.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(9),
                  ),
                  child: Text(
                    '₹$price/mo',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      color: AppTheme.tealAccent,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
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
          ),
        ),
      ),
    );
  }
}

class _StatTile extends StatelessWidget {
  const _StatTile({
    required this.label,
    required this.value,
    required this.icon,
    required this.accent,
    required this.cardColor,
    required this.borderColor,
    required this.pureDark,
  });

  final String label;
  final String value;
  final IconData icon;
  final Color accent;
  final Color cardColor;
  final Color borderColor;
  final bool pureDark;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: borderColor),
      ),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: accent.withValues(alpha: pureDark ? 0.22 : 0.12),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, size: 18, color: accent),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                    fontWeight: FontWeight.w600,
                    fontSize: 10.5,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
