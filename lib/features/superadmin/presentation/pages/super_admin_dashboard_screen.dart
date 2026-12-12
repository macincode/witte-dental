import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../../core/constants/api_endpoints.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../../core/services/dio_service.dart';
import '../../../shared/widgets/hospital_ui.dart';
import '../../../shared/widgets/role_based_drawer.dart';

class SuperAdminDashboardScreen extends StatefulWidget {
  const SuperAdminDashboardScreen({super.key});

  @override
  State<SuperAdminDashboardScreen> createState() =>
      _SuperAdminDashboardScreenState();
}

class _SuperAdminDashboardScreenState extends State<SuperAdminDashboardScreen>
    with SingleTickerProviderStateMixin {
  final ApiServices _api = Get.find<ApiServices>();
  late final TabController _tabController;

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
    _loadData();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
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
    final colorScheme = Theme.of(context).colorScheme;

    return Scaffold(
      drawer: const RoleBasedDrawer(),
      appBar: AppBar(
        leadingWidth: AppLogoDrawerButton.barLeadingWidth,
        titleSpacing: AppLogoDrawerButton.barTitleSpacing,
        leading: AppLogoDrawerButton.auto(context),
        title: const Text('SaaS Platform Control'),
        actions: [
          const HospitalThemeAction(),
          IconButton(
            tooltip: 'Audit Logs',
            icon: const Icon(Icons.fact_check_outlined),
            onPressed: () => Get.toNamed(AppConstants.auditLogsRoute),
          ),
          Stack(
            children: [
              IconButton(
                tooltip: 'Notifications',
                icon: const Icon(Icons.notifications_outlined),
                onPressed: () async {
                  await Get.toNamed(AppConstants.superAdminNotifications);
                  await _loadData();
                },
              ),
              if (_unreadCount > 0)
                Positioned(
                  right: 8,
                  top: 8,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 5,
                      vertical: 1,
                    ),
                    decoration: BoxDecoration(
                      color: colorScheme.error,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      _unreadCount > 99 ? '99+' : '$_unreadCount',
                      style: TextStyle(
                        color: colorScheme.onError,
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ],
        bottom: TabBar(
          controller: _tabController,
          tabs: const [
            Tab(text: 'Businesses'),
            Tab(text: 'Subscription Plans'),
          ],
        ),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(_error!, textAlign: TextAlign.center),
                    const SizedBox(height: 12),
                    FilledButton(
                      onPressed: _loadData,
                      child: const Text('Retry'),
                    ),
                  ],
                ),
              ),
            )
          : RefreshIndicator(
              onRefresh: _loadData,
              child: Column(
                children: [
                  _buildOverviewCards(context),
                  Expanded(
                    child: TabBarView(
                      controller: _tabController,
                      children: [
                        _buildBusinessesTab(context),
                        _buildPlansTab(context),
                      ],
                    ),
                  ),
                ],
              ),
            ),
    );
  }

  Widget _buildOverviewCards(BuildContext context) {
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
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 4),
      child: Column(
        children: [
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: _StatTile(
                    label: 'Total Businesses',
                    value: totalBiz,
                    icon: Icons.apartment_rounded,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _StatTile(
                    label: 'Active Tenants',
                    value: activeBiz,
                    icon: Icons.verified_rounded,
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
                  child: _StatTile(
                    label: 'Hospital Branches',
                    value: totalHospitals,
                    icon: Icons.local_hospital_rounded,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _StatTile(
                    label: 'Platform Users',
                    value: totalUsers,
                    icon: Icons.people_outline_rounded,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBusinessesTab(BuildContext context) {
    final items = _filteredBusinesses;

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
          child: Row(
            children: [
              Expanded(
                child: HospitalSearchField(
                  hintText: 'Search business or email...',
                  onChanged: (v) => setState(() => _searchQuery = v),
                ),
              ),
              const SizedBox(width: 8),
              DropdownButton<String>(
                value: _statusFilter,
                items: const [
                  DropdownMenuItem(value: 'all', child: Text('All')),
                  DropdownMenuItem(value: 'active', child: Text('Active')),
                  DropdownMenuItem(
                    value: 'suspended',
                    child: Text('Suspended'),
                  ),
                ],
                onChanged: (val) {
                  if (val != null) setState(() => _statusFilter = val);
                },
              ),
            ],
          ),
        ),
        Expanded(
          child: items.isEmpty
              ? const HospitalEmptyState(
                  icon: Icons.apartment_outlined,
                  title: 'No businesses match your filter',
                )
              : ListView.separated(
                  padding: const EdgeInsets.all(12),
                  itemCount: items.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 8),
                  itemBuilder: (context, index) {
                    final biz = items[index];
                    final status = (biz['status'] ?? 'active')
                        .toString()
                        .toLowerCase();
                    final isSuspended = status == 'suspended';
                    final planName =
                        (biz['plan_name'] ??
                                (biz['plan'] is Map
                                    ? (biz['plan'] as Map)['name']
                                    : biz['subscription_plan']) ??
                                'Standard')
                            .toString();

                    return Card(
                      child: ListTile(
                        onTap: () => _openBusinessDetail(biz),
                        leading: CircleAvatar(
                          backgroundColor:
                              (isSuspended ? Colors.red : Colors.green)
                                  .withValues(alpha: 0.14),
                          child: Icon(
                            isSuspended ? Icons.block : Icons.business,
                            color: isSuspended ? Colors.red : Colors.green,
                          ),
                        ),
                        title: Text(
                          (biz['name'] ?? 'Unnamed Business').toString(),
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                        subtitle: Text(
                          '${biz['email'] ?? 'No email'} • Plan: $planName'
                          '${biz['hospitals_count'] != null ? ' • ${biz['hospitals_count']} branches' : ''}',
                        ),
                        trailing: HospitalStatusBadge(
                          label: isSuspended ? 'Suspended' : 'Active',
                        ),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }

  Widget _buildPlansTab(BuildContext context) {
    if (_plans.isEmpty) {
      return const HospitalEmptyState(
        icon: Icons.workspace_premium_outlined,
        title: 'No SaaS plans available',
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.all(12),
      itemCount: _plans.length,
      separatorBuilder: (_, __) => const SizedBox(height: 8),
      itemBuilder: (context, index) {
        final plan = _plans[index];
        final name = (plan['name'] ?? 'Plan').toString();
        final price = (plan['price'] ?? plan['monthly_price'] ?? 0).toString();
        final maxHospitals = (plan['max_hospitals'] ?? '-').toString();
        final maxUsers = (plan['max_users'] ?? '-').toString();

        return Card(
          child: ListTile(
            onTap: () => HospitalDetailSheet.show(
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
            ),
            leading: const CircleAvatar(
              child: Icon(Icons.workspace_premium_outlined),
            ),
            title: Text(
              name,
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
            subtitle: Text(
              'Max Branches: $maxHospitals • Max Users: $maxUsers',
            ),
            trailing: Text(
              '₹$price/mo',
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
        );
      },
    );
  }
}

class _StatTile extends StatelessWidget {
  const _StatTile({
    required this.label,
    required this.value,
    required this.icon,
  });

  final String label;
  final String value;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        child: Row(
          children: [
            CircleAvatar(
              radius: 18,
              backgroundColor: scheme.primaryContainer,
              child: Icon(icon, size: 18, color: scheme.onPrimaryContainer),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    value,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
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
          ],
        ),
      ),
    );
  }
}
