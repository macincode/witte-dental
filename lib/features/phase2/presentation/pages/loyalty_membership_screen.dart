import 'dart:async' show unawaited;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';

import '../../../../core/constants/api_endpoints.dart';
import '../../../../core/services/dio_service.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/haptic_utils.dart';
import '../../../admin/presentation/pages/details_card.dart';
import '../../../auth/presentation/controllers/auth_controller.dart';
import '../../../payments/razorpay_payment_helper.dart';
import '../../../shared/widgets/hospital_ui.dart';
import '../../../shared/widgets/role_based_drawer.dart';
import '../../../shared/widgets/theme_aware_app_bar.dart';

class LoyaltyMembershipScreen extends StatefulWidget {
  const LoyaltyMembershipScreen({
    super.key,
    this.initialTab = 0,
    this.patientId,
  });

  final int initialTab;
  final dynamic patientId;

  @override
  State<LoyaltyMembershipScreen> createState() =>
      _LoyaltyMembershipScreenState();
}

class _LoyaltyMembershipScreenState extends State<LoyaltyMembershipScreen>
    with SingleTickerProviderStateMixin {
  final ApiServices _api = Get.find<ApiServices>();
  final AuthController _auth = Get.find<AuthController>();
  late TabController _tabController;
  final PageController _planPageController = PageController(
    viewportFraction: 0.90,
  );
  int _activePlanPage = 0;

  bool _loading = true;
  dynamic _selectedAdminPatientId;
  List<Map<String, dynamic>> _plans = [];
  List<Map<String, dynamic>> _memberships = [];
  List<Map<String, dynamic>> _patients = [];

  Map<String, dynamic> _wallet = {};
  List<Map<String, dynamic>> _transactions = [];
  List<Map<String, dynamic>> _allWallets = [];
  List<Map<String, dynamic>> _refills = [];
  List<Map<String, dynamic>> _receipts = [];

  final _redeemCtrl = TextEditingController();
  Worker? _hospitalWorker;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(
      length: 4,
      vsync: this,
      initialIndex: widget.initialTab.clamp(0, 3),
    );
    _hospitalWorker = ever(_auth.hospitalSwitchVersion, (_) {
      if (mounted) {
        _selectedAdminPatientId = null;
        unawaited(_loadAll());
      }
    });
    _loadAll();
  }

  @override
  void dispose() {
    _hospitalWorker?.dispose();
    _tabController.dispose();
    _planPageController.dispose();
    _redeemCtrl.dispose();
    super.dispose();
  }

  bool get _canManagePlans =>
      _auth.isSuperAdmin || _auth.isAdmin || _auth.isStaff;

  dynamic get _effectivePatientId {
    if (widget.patientId != null) return widget.patientId;
    if (_auth.isPatient) {
      return _auth.selectedMember?['id'] ?? _auth.currentUser?.id;
    }
    return _selectedAdminPatientId;
  }

  Future<void> _loadAll() async {
    setState(() => _loading = true);
    try {
      final isClinic = !_auth.isPatient;
      final pid = _effectivePatientId;
      final futures = <Future<dynamic>>[
        _api.get(ApiEndpoints.membershipPlans),
        if (pid != null)
          _api.get('${ApiEndpoints.memberships}/patient/$pid')
        else
          _api.get(ApiEndpoints.membershipsAll),
        _api.get(
          ApiEndpoints.loyaltyWallet,
          queryParameters: {if (pid != null) 'patient_id': pid},
        ),
        _api.get(
          ApiEndpoints.refills,
          queryParameters: {if (pid != null) 'patient_id': pid},
        ),
        _api.get(
          ApiEndpoints.loyaltyReceiptVault,
          queryParameters: {if (pid != null) 'patient_id': pid},
        ),
        if (isClinic && _patients.isEmpty)
          _api.get(ApiEndpoints.getPatientList),
      ];
      final res = await Future.wait(futures);

      if (res[0].data is Map && res[0].data['data'] is List) {
        _plans = (res[0].data['data'] as List)
            .whereType<Map>()
            .map(Map<String, dynamic>.from)
            .toList();
      }
      if (res[1].data is Map && res[1].data['data'] is List) {
        _memberships = (res[1].data['data'] as List)
            .whereType<Map>()
            .map(Map<String, dynamic>.from)
            .toList();
      }
      if (res[2].data is Map && res[2].data['data'] is Map) {
        final wd = res[2].data['data'] as Map;
        _wallet = Map<String, dynamic>.from((wd['wallet'] as Map?) ?? const {});
        _transactions = ((wd['transactions'] as List?) ?? const [])
            .whereType<Map>()
            .map(Map<String, dynamic>.from)
            .toList();
        _allWallets = ((wd['wallets'] as List?) ?? const [])
            .whereType<Map>()
            .map(Map<String, dynamic>.from)
            .toList();
      }
      if (res[3].data is Map && res[3].data['data'] is List) {
        _refills = (res[3].data['data'] as List)
            .whereType<Map>()
            .map(Map<String, dynamic>.from)
            .toList();
      }
      if (res[4].data is Map && res[4].data['data'] is List) {
        _receipts = (res[4].data['data'] as List)
            .whereType<Map>()
            .map(Map<String, dynamic>.from)
            .toList();
      }
      if (res.length > 5 && res[5].data is Map && res[5].data['data'] is List) {
        _patients = (res[5].data['data'] as List)
            .whereType<Map>()
            .map(Map<String, dynamic>.from)
            .toList();
      }
    } catch (_) {
      if (mounted) {
        Get.snackbar(
          'Memberships & Loyalty',
          'Unable to load memberships or loyalty ledger.',
          snackPosition: SnackPosition.BOTTOM,
        );
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _openCreatePlanSheet() async {
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) =>
          _CreatePlanSheet(api: _api, currencySymbol: _auth.currencySymbol),
    );
    if (saved == true && mounted) unawaited(_loadAll());
  }

  Future<void> _openEnrollSheet({int? preselectedPlanId}) async {
    if (_plans.isEmpty) {
      Get.snackbar('No Plans', 'Create a membership plan first.');
      return;
    }
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => _EnrollSheet(
        api: _api,
        currencySymbol: _auth.currencySymbol,
        plans: _plans,
        patients: _patients,
        fixedPatientId: _effectivePatientId,
        initialPlanId: preselectedPlanId,
      ),
    );
    if (saved == true && mounted) unawaited(_loadAll());
  }

  Future<void> _subscribeAndPayForPlan(Map<String, dynamic> plan) async {
    final planId = int.tryParse('${plan['id'] ?? ''}');
    final rawPid = _effectivePatientId;
    final patientId = rawPid is int ? rawPid : int.tryParse('${rawPid ?? ''}');
    if (planId == null || patientId == null || patientId <= 0) {
      Get.snackbar(
        'Unavailable',
        'Unable to resolve patient profile for membership checkout.',
        snackPosition: SnackPosition.BOTTOM,
      );
      return;
    }

    final price = double.tryParse('${plan['price'] ?? 0}') ?? 0;
    final planName = (plan['name'] ?? 'Membership Plan').toString();

    Future<void> completeEnrollment(String mode) async {
      try {
        final res = await _api.post(
          ApiEndpoints.membershipsAssign,
          data: {
            'plan_id': planId,
            'membership_plan_id': planId,
            'patient_id': patientId,
            'payment_mode': mode,
            'payment_status': 'paid',
          },
        );
        if (res.data is Map && res.data['status'] == true) {
          HapticUtils.medium();
          Get.snackbar(
            'Membership Activated',
            'You are now subscribed to $planName!',
            snackPosition: SnackPosition.BOTTOM,
          );
          if (mounted) unawaited(_loadAll());
        } else {
          Get.snackbar(
            'Activation Note',
            '${(res.data is Map ? res.data['message'] : null) ?? 'Payment recorded; please refresh or contact clinic support.'}',
            snackPosition: SnackPosition.BOTTOM,
          );
        }
      } catch (_) {
        Get.snackbar(
          'Activation Note',
          'Payment received; pull to refresh to sync membership.',
          snackPosition: SnackPosition.BOTTOM,
        );
      }
    }

    if (price <= 0) {
      await completeEnrollment('free');
      return;
    }

    final patientName =
        (_auth.selectedMember?['name'] ??
                '${_auth.selectedMember?['first_name'] ?? ''} ${_auth.selectedMember?['surname'] ?? ''}')
            .toString()
            .trim();
    final resolvedName = patientName.isNotEmpty
        ? patientName
        : (_auth.currentUser?.name ?? 'Patient');
    final patientPhone =
        (_auth.selectedMember?['phone'] ?? _auth.currentUser?.phone ?? '')
            .toString();

    await RazorpayPaymentSheet.show(
      context,
      patientId: patientId,
      patientName: resolvedName,
      patientPhone: patientPhone.isNotEmpty ? patientPhone : null,
      hospitalId: _auth.activeHospitalId,
      initialAmount: price,
      initialDescription: 'Membership Plan: $planName',
      fixedAmount: true,
      onSuccess: () => unawaited(completeEnrollment('razorpay')),
    );
  }

  Future<void> _useBenefit(int membershipId, String service) async {
    try {
      final res = await _api.post(
        '${ApiEndpoints.memberships}/$membershipId/use-benefit',
        data: {'benefit_name': service},
      );
      if (res.data is Map && res.data['status'] == true) {
        HapticUtils.medium();
        unawaited(_loadAll());
      } else {
        Get.snackbar(
          'Quota Limit',
          '${(res.data is Map ? res.data['message'] : null) ?? 'Quota reached'}',
        );
      }
    } catch (_) {
      Get.snackbar('Error', 'Unable to update benefit usage.');
    }
  }

  Future<void> _redeemPoints() async {
    final pts = int.tryParse(_redeemCtrl.text.trim()) ?? 0;
    final pid = _effectivePatientId ?? _wallet['patient_id'];
    if (pts <= 0 || pid == null) {
      Get.snackbar('Validation', 'Enter valid points to redeem.');
      return;
    }
    try {
      final res = await _api.post(
        ApiEndpoints.loyaltyAdjust,
        data: {
          'patient_id': pid,
          'type': 'redeem',
          'points': pts,
          'description': 'Redeemed via mobile app',
        },
      );
      if (res.data is Map && res.data['status'] == true) {
        _redeemCtrl.clear();
        HapticUtils.medium();
        Get.snackbar(
          'Redeemed',
          '$pts points converted to ${_auth.currencySymbol}$pts wallet credit.',
        );
        unawaited(_loadAll());
      } else {
        Get.snackbar(
          'Error',
          '${(res.data is Map ? res.data['message'] : null) ?? 'Unable to redeem'}',
        );
      }
    } catch (_) {
      Get.snackbar('Error', 'Unable to redeem points.');
    }
  }

  Future<void> _openRefillSheet() async {
    final theme = Theme.of(context);
    final pureDark =
        theme.scaffoldBackgroundColor == AppTheme.pureDarkBackgroundColor;
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      backgroundColor: pureDark
          ? AppTheme.pureDarkSurfaceColor
          : theme.colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => _RefillRequestSheet(
        api: _api,
        patients: _auth.isPatient ? const [] : _patients,
        fixedPatientId: _effectivePatientId,
      ),
    );
    if (saved == true && mounted) unawaited(_loadAll());
  }

  Future<void> _reviewRefill(int id, String status) async {
    try {
      final res = await _api.put(
        '${ApiEndpoints.refills}/$id/review',
        data: {'status': status},
      );
      if (res.data is Map && res.data['status'] == true) {
        HapticUtils.medium();
        unawaited(_loadAll());
      } else {
        Get.snackbar(
          'Error',
          '${(res.data is Map ? res.data['message'] : null) ?? 'Unable to update refill'}',
        );
      }
    } catch (_) {
      Get.snackbar('Error', 'Unable to update refill status.');
    }
  }

  List<Map<String, dynamic>> _extractBenefitUsage(Map<String, dynamic> m) {
    final raw = m['benefit_usage'];
    if (raw is List) {
      return raw.whereType<Map>().map(Map<String, dynamic>.from).toList();
    }
    if (raw is Map) {
      return raw.entries.map((e) {
        final v = e.value is Map ? e.value as Map : const {};
        return <String, dynamic>{
          'name': e.key,
          'used': v['used'] ?? 0,
          'quota': v['quota'] ?? v['total'] ?? 1,
        };
      }).toList();
    }
    return const [];
  }

  @override
  Widget build(BuildContext context) {
    final isClinic = !_auth.isPatient;
    final sym = _auth.currencySymbol;
    final pts = int.tryParse('${_wallet['points_balance'] ?? 0}') ?? 0;
    final credit = _wallet['cash_balance'] ?? _wallet['credit_balance'] ?? 0;
    final tier = (_wallet['tier'] ?? 'silver').toString().toUpperCase();
    final refCode = (_wallet['referral_code'] ?? '').toString();

    return Scaffold(
      drawer: RoleBasedDrawer.forScreen(context),
      appBar: AppBar(
        surfaceTintColor: Colors.transparent,
        leadingWidth: AppLogoDrawerButton.barLeadingWidth,
        titleSpacing: AppLogoDrawerButton.barTitleSpacing,
        leading: AppLogoDrawerButton.auto(context),
        title: const Text('Memberships, Loyalty & Refills'),
        actions: [
          AppBarActionButton(
            tooltip: 'Refresh',
            icon: Icons.refresh_rounded,
            onPressed: () {
              HapticUtils.light();
              _loadAll();
            },
          ),
          const SizedBox(width: 12),
        ],
        bottom: TabBar(
          controller: _tabController,
          isScrollable: true,
          tabs: const [
            Tab(text: 'Memberships'),
            Tab(text: 'Loyalty Wallet'),
            Tab(text: 'Refills'),
            Tab(text: 'Receipt Vault'),
          ],
        ),
      ),
      floatingActionButton: AnimatedBuilder(
        animation: _tabController,
        builder: (_, __) {
          if (_tabController.index == 0) {
            if (!_canManagePlans) return const SizedBox.shrink();
            return FloatingActionButton.extended(
              onPressed: () {
                if (_plans.isEmpty) {
                  _openCreatePlanSheet();
                } else {
                  _openEnrollSheet();
                }
              },
              icon: const Icon(Icons.add_rounded),
              label: Text(_plans.isEmpty ? 'New Plan' : 'Enroll Patient'),
            );
          }
          return FloatingActionButton.extended(
            onPressed: _openRefillSheet,
            icon: const Icon(Icons.add_rounded),
            label: const Text('Request Refill'),
          );
        },
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                if (isClinic &&
                    widget.patientId == null &&
                    _patients.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 10, 16, 2),
                    child: DropdownButtonFormField<String?>(
                      initialValue: _selectedAdminPatientId?.toString(),
                      isExpanded: true,
                      decoration: const InputDecoration(
                        labelText: 'Filter by Patient (Optional)',
                        isDense: true,
                        prefixIcon: Icon(Icons.person_search_rounded),
                      ),
                      items: [
                        const DropdownMenuItem<String?>(
                          child: Text('All Chain Members & Wallets'),
                        ),
                        ..._patients.map((p) {
                          final name =
                              '${p['first_name'] ?? p['name'] ?? ''} ${p['surname'] ?? ''}'
                                  .trim();
                          return DropdownMenuItem<String?>(
                            value: '${p['id']}',
                            child: Text(name, overflow: TextOverflow.ellipsis),
                          );
                        }),
                      ],
                      onChanged: (v) {
                        setState(() => _selectedAdminPatientId = v);
                        _loadAll();
                      },
                    ),
                  ),
                Expanded(
                  child: TabBarView(
                    controller: _tabController,
                    children: [
                      // Tab 0: Memberships & Plans
                      ListView(
                        padding: const EdgeInsets.fromLTRB(16, 12, 16, 84),
                        children: [
                          if (_canManagePlans)
                            Row(
                              children: [
                                Expanded(
                                  child: OutlinedButton.icon(
                                    onPressed: _openCreatePlanSheet,
                                    icon: const Icon(
                                      Icons.add_card_rounded,
                                      size: 16,
                                    ),
                                    label: const Text('New Plan Tier'),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: FilledButton.tonalIcon(
                                    onPressed: _openEnrollSheet,
                                    icon: const Icon(
                                      Icons.person_add_alt,
                                      size: 16,
                                    ),
                                    label: const Text('Enroll Patient'),
                                  ),
                                ),
                              ],
                            ),
                          const SizedBox(height: 12),
                          if (_plans.isNotEmpty) ...[
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    'Membership Plans (${_plans.length})',
                                    style: Theme.of(context)
                                        .textTheme
                                        .titleSmall
                                        ?.copyWith(fontWeight: FontWeight.w700),
                                  ),
                                ),
                                Text(
                                  'Swipe plans →',
                                  style: Theme.of(context).textTheme.labelSmall
                                      ?.copyWith(
                                        color: Theme.of(context)
                                            .colorScheme
                                            .primary,
                                        fontWeight: FontWeight.w600,
                                      ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            _buildColorfulPlanCarousel(sym),
                            const SizedBox(height: 16),
                          ],
                          Text(
                            'Active Enrollments (${_memberships.length})',
                            style: Theme.of(context).textTheme.titleSmall
                                ?.copyWith(fontWeight: FontWeight.w700),
                          ),
                          const SizedBox(height: 8),
                          if (_memberships.isEmpty)
                            const HospitalEmptyState(
                              icon: Icons.card_membership_outlined,
                              title: 'No active membership enrollments yet',
                              subtitle:
                                  'Explore the care plans above to unlock checkups and member savings.',
                            )
                          else
                            ..._memberships.map((m) {
                              final theme = Theme.of(context);
                              final scheme = theme.colorScheme;
                              final pureDark =
                                  theme.scaffoldBackgroundColor ==
                                  AppTheme.pureDarkBackgroundColor;
                              final cardColor = pureDark
                                  ? AppTheme.pureDarkSurfaceColor
                                  : scheme.surface;
                              final borderColor = pureDark
                                  ? AppTheme.pureDarkBorderColor
                                  : scheme.outlineVariant;
                              final usages = _extractBenefitUsage(m);
                              final planName =
                                  ((m['plan_snapshot'] is Map
                                              ? m['plan_snapshot']['name']
                                              : null) ??
                                          m['plan_name'] ??
                                          'Membership')
                                      .toString();
                              return Container(
                                margin: const EdgeInsets.only(bottom: 10),
                                padding: const EdgeInsets.all(14),
                                decoration: BoxDecoration(
                                  color: cardColor,
                                  borderRadius: BorderRadius.circular(16),
                                  border: Border.all(color: borderColor),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Expanded(
                                          child: Text(
                                            planName,
                                            style: const TextStyle(
                                              fontWeight: FontWeight.w700,
                                              fontSize: 15,
                                            ),
                                          ),
                                        ),
                                        HospitalStatusBadge(
                                          label: (m['status'] ?? 'active')
                                              .toString(),
                                        ),
                                      ],
                                    ),
                                    if ((m['patient_name'] ?? '')
                                        .toString()
                                        .isNotEmpty)
                                      Padding(
                                        padding: const EdgeInsets.only(top: 4),
                                        child: Text(
                                          'Member: ${m['patient_name']} • Expires ${m['end_date'] ?? '-'}',
                                          style: theme.textTheme.bodySmall
                                              ?.copyWith(
                                                color: scheme.onSurfaceVariant,
                                              ),
                                        ),
                                      ),
                                    const SizedBox(height: 10),
                                    ...usages.map((u) {
                                      final name = (u['name'] ?? 'Benefit')
                                          .toString();
                                      final used =
                                          int.tryParse('${u['used'] ?? 0}') ??
                                          0;
                                      final total =
                                          int.tryParse('${u['quota'] ?? 1}') ??
                                          1;
                                      return Padding(
                                        padding: const EdgeInsets.only(
                                          bottom: 8,
                                        ),
                                        child: Row(
                                          children: [
                                            Expanded(
                                              child: Column(
                                                crossAxisAlignment:
                                                    CrossAxisAlignment.start,
                                                children: [
                                                  Text(
                                                    '$name: $used/$total',
                                                    style: const TextStyle(
                                                      fontSize: 12,
                                                      fontWeight:
                                                          FontWeight.w600,
                                                    ),
                                                  ),
                                                  const SizedBox(height: 4),
                                                  ClipRRect(
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                          4,
                                                        ),
                                                    child:
                                                        LinearProgressIndicator(
                                                          minHeight: 6,
                                                          value: total > 0
                                                              ? (used / total)
                                                                    .clamp(
                                                                      0.0,
                                                                      1.0,
                                                                    )
                                                              : 0,
                                                        ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                            if (isClinic && used < total)
                                              TextButton(
                                                onPressed: () => _useBenefit(
                                                  int.parse('${m['id']}'),
                                                  name,
                                                ),
                                                child: const Text('Use 1'),
                                              ),
                                          ],
                                        ),
                                      );
                                    }),
                                  ],
                                ),
                              );
                            }),
                        ],
                      ),

                      // Tab 1: Loyalty Wallet
                      ListView(
                        padding: const EdgeInsets.fromLTRB(16, 12, 16, 84),
                        children: [
                          if (_wallet.isNotEmpty) ...[
                            DashboardCard.buildHeaderCard(
                              context,
                              '$tier Tier • $pts Points',
                              'Wallet Credit: $sym$credit${refCode.isNotEmpty ? ' • Code: $refCode' : ''}',
                              actionButton: refCode.isNotEmpty
                                  ? OutlinedButton.icon(
                                      style: OutlinedButton.styleFrom(
                                        foregroundColor: Colors.white,
                                        side: BorderSide(
                                          color: Colors.white.withValues(
                                            alpha: 0.45,
                                          ),
                                        ),
                                      ),
                                      onPressed: () {
                                        Clipboard.setData(
                                          ClipboardData(text: refCode),
                                        );
                                        Get.snackbar(
                                          'Copied',
                                          'Referral code $refCode copied!',
                                        );
                                      },
                                      icon: const Icon(
                                        Icons.copy_rounded,
                                        size: 16,
                                      ),
                                      label: const Text('Copy Referral'),
                                    )
                                  : null,
                            ),
                            const SizedBox(height: 12),
                            Row(
                              children: [
                                Expanded(
                                  child: TextField(
                                    controller: _redeemCtrl,
                                    keyboardType: TextInputType.number,
                                    decoration: InputDecoration(
                                      labelText:
                                          'Redeem Points (1 pt = ${sym}1)',
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                FilledButton(
                                  style: FilledButton.styleFrom(
                                    minimumSize: const Size(88, 50),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(14),
                                    ),
                                  ),
                                  onPressed: _redeemPoints,
                                  child: const Text('Redeem'),
                                ),
                              ],
                            ),
                            const SizedBox(height: 16),
                            Text(
                              'Recent Transactions (${_transactions.length})',
                              style: Theme.of(context).textTheme.titleSmall
                                  ?.copyWith(fontWeight: FontWeight.w700),
                            ),
                            const SizedBox(height: 8),
                            ..._transactions.map((t) {
                              final theme = Theme.of(context);
                              final scheme = theme.colorScheme;
                              final pureDark =
                                  theme.scaffoldBackgroundColor ==
                                  AppTheme.pureDarkBackgroundColor;
                              final cardColor = pureDark
                                  ? AppTheme.pureDarkSurfaceColor
                                  : scheme.surface;
                              final borderColor = pureDark
                                  ? AppTheme.pureDarkBorderColor
                                  : scheme.outlineVariant;
                              final delta =
                                  int.tryParse('${t['points'] ?? 0}') ?? 0;
                              final accent = delta >= 0
                                  ? AppTheme.successColor
                                  : scheme.primary;
                              return Padding(
                                padding: const EdgeInsets.only(bottom: 8),
                                child: Material(
                                  color: cardColor,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(16),
                                    side: BorderSide(color: borderColor),
                                  ),
                                  clipBehavior: Clip.antiAlias,
                                  child: ListTile(
                                    leading: Container(
                                      width: 40,
                                      height: 40,
                                      decoration: BoxDecoration(
                                        color: accent.withValues(alpha: 0.12),
                                        borderRadius: BorderRadius.circular(11),
                                      ),
                                      child: Icon(
                                        delta >= 0
                                            ? Icons.add_rounded
                                            : Icons.redeem_rounded,
                                        color: accent,
                                        size: 20,
                                      ),
                                    ),
                                    title: Text(
                                      (t['description'] ??
                                              t['type'] ??
                                              'Activity')
                                          .toString(),
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    subtitle: Text('${t['created_at'] ?? ''}'),
                                    trailing: Text(
                                      '${delta >= 0 ? '+' : ''}$delta pts',
                                      style: TextStyle(
                                        fontWeight: FontWeight.w800,
                                        color: accent,
                                      ),
                                    ),
                                  ),
                                ),
                              );
                            }),
                          ] else if (_allWallets.isNotEmpty) ...[
                            Text(
                              'Patient Loyalty Accounts (${_allWallets.length})',
                              style: Theme.of(context).textTheme.titleSmall
                                  ?.copyWith(fontWeight: FontWeight.w700),
                            ),
                            const SizedBox(height: 8),
                            ..._allWallets.map((w) {
                              final theme = Theme.of(context);
                              final scheme = theme.colorScheme;
                              final pureDark =
                                  theme.scaffoldBackgroundColor ==
                                  AppTheme.pureDarkBackgroundColor;
                              final cardColor = pureDark
                                  ? AppTheme.pureDarkSurfaceColor
                                  : scheme.surface;
                              final borderColor = pureDark
                                  ? AppTheme.pureDarkBorderColor
                                  : scheme.outlineVariant;
                              final cash =
                                  w['cash_balance'] ?? w['credit_balance'] ?? 0;
                              return Padding(
                                padding: const EdgeInsets.only(bottom: 8),
                                child: Material(
                                  color: cardColor,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(16),
                                    side: BorderSide(color: borderColor),
                                  ),
                                  clipBehavior: Clip.antiAlias,
                                  child: ListTile(
                                    onTap: () {
                                      setState(() {
                                        _selectedAdminPatientId =
                                            w['patient_member_id'];
                                      });
                                      _loadAll();
                                    },
                                    leading: Container(
                                      width: 40,
                                      height: 40,
                                      decoration: BoxDecoration(
                                        color: scheme.primary.withValues(
                                          alpha: 0.12,
                                        ),
                                        borderRadius: BorderRadius.circular(11),
                                      ),
                                      child: Icon(
                                        Icons.loyalty_rounded,
                                        color: scheme.primary,
                                        size: 20,
                                      ),
                                    ),
                                    title: Text(
                                      (w['patient_name'] ?? 'Patient')
                                          .toString(),
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    subtitle: Text(
                                      '${(w['tier'] ?? 'silver').toString().toUpperCase()} • Code: ${w['referral_code'] ?? '-'}',
                                    ),
                                    trailing: Text(
                                      '${w['points_balance'] ?? 0} pts\n$sym$cash',
                                      textAlign: TextAlign.right,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                ),
                              );
                            }),
                          ] else
                            const HospitalEmptyState(
                              icon: Icons.loyalty_outlined,
                              title: 'No loyalty activity recorded yet',
                            ),
                        ],
                      ),

                      // Tab 2: Prescription Refills
                      if (_refills.isEmpty)
                        const HospitalEmptyState(
                          icon: Icons.medication_outlined,
                          title: 'No prescription refill requests yet',
                        )
                      else
                        ListView.builder(
                          padding: const EdgeInsets.fromLTRB(16, 12, 16, 84),
                          itemCount: _refills.length,
                          itemBuilder: (_, idx) {
                            final rf = _refills[idx];
                            final theme = Theme.of(context);
                            final scheme = theme.colorScheme;
                            final pureDark =
                                theme.scaffoldBackgroundColor ==
                                AppTheme.pureDarkBackgroundColor;
                            final cardColor = pureDark
                                ? AppTheme.pureDarkSurfaceColor
                                : scheme.surface;
                            final borderColor = pureDark
                                ? AppTheme.pureDarkBorderColor
                                : scheme.outlineVariant;
                            final st = (rf['status'] ?? 'requested').toString();
                            return Container(
                              margin: const EdgeInsets.only(bottom: 10),
                              padding: const EdgeInsets.all(14),
                              decoration: BoxDecoration(
                                color: cardColor,
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(color: borderColor),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Container(
                                        width: 38,
                                        height: 38,
                                        decoration: BoxDecoration(
                                          color: scheme.primary.withValues(
                                            alpha: 0.12,
                                          ),
                                          borderRadius: BorderRadius.circular(
                                            11,
                                          ),
                                        ),
                                        child: Icon(
                                          Icons.medication_rounded,
                                          color: scheme.primary,
                                          size: 20,
                                        ),
                                      ),
                                      const SizedBox(width: 10),
                                      Expanded(
                                        child: Text(
                                          '${rf['medicine_name'] ?? 'Medicine'} (x${rf['requested_qty'] ?? 1})',
                                          style: const TextStyle(
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ),
                                      HospitalStatusBadge(label: st),
                                    ],
                                  ),
                                  if ((rf['patient_name'] ?? '')
                                      .toString()
                                      .isNotEmpty)
                                    Padding(
                                      padding: const EdgeInsets.only(top: 6),
                                      child: Text(
                                        'Patient: ${rf['patient_name']}',
                                        style: theme.textTheme.bodySmall
                                            ?.copyWith(
                                              color: scheme.onSurfaceVariant,
                                            ),
                                      ),
                                    ),
                                  if (_canManagePlans &&
                                      (st == 'requested' || st == 'approved'))
                                    Row(
                                      mainAxisAlignment: MainAxisAlignment.end,
                                      children: [
                                        if (st == 'requested')
                                          TextButton(
                                            onPressed: () => _reviewRefill(
                                              int.parse('${rf['id']}'),
                                              'approved',
                                            ),
                                            child: const Text('Approve'),
                                          ),
                                        FilledButton.tonal(
                                          onPressed: () => _reviewRefill(
                                            int.parse('${rf['id']}'),
                                            'dispensed',
                                          ),
                                          child: const Text('Mark Dispensed'),
                                        ),
                                      ],
                                    ),
                                ],
                              ),
                            );
                          },
                        ),

                      // Tab 3: Cross-Branch Receipt Vault (CH-10B)
                      if (_receipts.isEmpty)
                        const HospitalEmptyState(
                          icon: Icons.receipt_long_outlined,
                          title: 'No cross-branch receipts settled yet',
                        )
                      else
                        ListView.builder(
                          padding: const EdgeInsets.fromLTRB(16, 12, 16, 84),
                          itemCount: _receipts.length,
                          itemBuilder: (_, idx) {
                            final theme = Theme.of(context);
                            final scheme = theme.colorScheme;
                            final pureDark =
                                theme.scaffoldBackgroundColor ==
                                AppTheme.pureDarkBackgroundColor;
                            final cardColor = pureDark
                                ? AppTheme.pureDarkSurfaceColor
                                : scheme.surface;
                            final borderColor = pureDark
                                ? AppTheme.pureDarkBorderColor
                                : scheme.outlineVariant;
                            final r = _receipts[idx];
                            final walletUsed =
                                double.tryParse(
                                  '${r['wallet_credit_used'] ?? 0}',
                                ) ??
                                0;
                            final memberDisc =
                                double.tryParse(
                                  '${r['membership_discount_amt'] ?? 0}',
                                ) ??
                                0;
                            final isPharmacy = r['category'] == 'pharmacy';
                            return Padding(
                              padding: const EdgeInsets.only(bottom: 10),
                              child: Material(
                                color: cardColor,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(16),
                                  side: BorderSide(color: borderColor),
                                ),
                                clipBehavior: Clip.antiAlias,
                                child: ListTile(
                                  leading: Container(
                                    width: 40,
                                    height: 40,
                                    decoration: BoxDecoration(
                                      color: scheme.primary.withValues(
                                        alpha: 0.12,
                                      ),
                                      borderRadius: BorderRadius.circular(11),
                                    ),
                                    child: Icon(
                                      isPharmacy
                                          ? Icons.local_pharmacy_rounded
                                          : Icons.medical_services_rounded,
                                      color: scheme.primary,
                                      size: 19,
                                    ),
                                  ),
                                  title: Text(
                                    '${r['invoice_no'] ?? '#${r['id']}'} • ${r['branch_name'] ?? 'Clinic'}',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                      fontSize: 13,
                                    ),
                                  ),
                                  subtitle: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        '${(r['category'] ?? 'clinic').toString().toUpperCase()} • ${(r['payment_mode'] ?? 'cash').toString().toUpperCase()} • ${r['date'] ?? ''}',
                                      ),
                                      if (walletUsed > 0 || memberDisc > 0)
                                        Text(
                                          [
                                            if (walletUsed > 0)
                                              'Wallet -$sym${walletUsed.round()}',
                                            if (memberDisc > 0)
                                              'Member -$sym${memberDisc.round()}',
                                          ].join(' • '),
                                          style: TextStyle(
                                            color: scheme.primary,
                                            fontWeight: FontWeight.w600,
                                            fontSize: 11,
                                          ),
                                        ),
                                    ],
                                  ),
                                  trailing: Text(
                                    '$sym${r['paid_amount'] ?? 0}',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
                    ],
                  ),
                ),
              ],
            ),
    );
  }

  Widget _buildColorfulPlanCarousel(String sym) {
    const gradients = <List<Color>>[
      [Color(0xFF1E3A8A), Color(0xFF2563EB), Color(0xFF06B6D4)],
      [Color(0xFF5B21B6), Color(0xFF7C3AED), Color(0xFFEC4899)],
      [Color(0xFF0F766E), Color(0xFF059669), Color(0xFF10B981)],
      [Color(0xFF9A3412), Color(0xFFEA580C), Color(0xFFF59E0B)],
      [Color(0xFF831843), Color(0xFFBE185D), Color(0xFFF43F5E)],
    ];

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          height: 268,
          child: PageView.builder(
            controller: _planPageController,
            itemCount: _plans.length,
            onPageChanged: (idx) => setState(() => _activePlanPage = idx),
            itemBuilder: (context, index) {
              final plan = _plans[index];
              final colors = gradients[index % gradients.length];
              final name = (plan['name'] ?? 'Dental Care Plan').toString();
              final type = (plan['plan_type'] ?? 'preventive')
                  .toString()
                  .toUpperCase();
              final price = '${plan['price'] ?? 0}';
              final discount = '${plan['discount_pct'] ?? 0}';
              final maxMembers = '${plan['max_members'] ?? 1}';
              final validityMonths = '${plan['validity_months'] ?? 12}';
              final rawServices = plan['included_services'];
              final serviceLabels = <String>[];
              if (rawServices is List) {
                for (final item in rawServices.take(3)) {
                  if (item is Map) {
                    final sName = (item['name'] ?? item['title'] ?? '')
                        .toString()
                        .trim();
                    final quota = item['quota'] ?? item['qty'] ?? 1;
                    if (sName.isNotEmpty) {
                      serviceLabels.add('$sName (${quota}x)');
                    }
                  } else if (item != null &&
                      item.toString().trim().isNotEmpty) {
                    serviceLabels.add(item.toString().trim());
                  }
                }
              }

              final planId = int.tryParse('${plan['id'] ?? ''}');
              final isPatient = _auth.isPatient;

              return Padding(
                padding: const EdgeInsets.only(right: 10),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: colors,
                    ),
                    borderRadius: BorderRadius.circular(22),
                    boxShadow: [
                      BoxShadow(
                        color: colors.first.withValues(alpha: 0.28),
                        blurRadius: 14,
                        offset: const Offset(0, 6),
                      ),
                    ],
                  ),
                  child: Stack(
                    children: [
                      Positioned(
                        right: -24,
                        top: -24,
                        child: Container(
                          width: 110,
                          height: 110,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: Colors.white.withValues(alpha: 0.1),
                          ),
                        ),
                      ),
                      Positioned(
                        left: -18,
                        bottom: -30,
                        child: Container(
                          width: 90,
                          height: 90,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: Colors.white.withValues(alpha: 0.08),
                          ),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.all(16),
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
                                    color: Colors.white.withValues(alpha: 0.22),
                                    borderRadius: BorderRadius.circular(20),
                                  ),
                                  child: Text(
                                    type,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w700,
                                      letterSpacing: 0.5,
                                    ),
                                  ),
                                ),
                                const Spacer(),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 9,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: Colors.black.withValues(alpha: 0.22),
                                    borderRadius: BorderRadius.circular(20),
                                  ),
                                  child: Text(
                                    '$discount% OFF',
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 11,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Expanded(
                                  child: Text(
                                    name,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 18,
                                      fontWeight: FontWeight.w800,
                                      height: 1.15,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.end,
                                  children: [
                                    Text(
                                      '$sym$price',
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 22,
                                        fontWeight: FontWeight.w900,
                                      ),
                                    ),
                                    Text(
                                      '$validityMonths mo • $maxMembers mbrs',
                                      style: TextStyle(
                                        color: Colors.white.withValues(
                                          alpha: 0.85,
                                        ),
                                        fontSize: 10.5,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            if (serviceLabels.isNotEmpty)
                              Wrap(
                                spacing: 6,
                                runSpacing: 5,
                                children: serviceLabels
                                    .map(
                                      (label) => Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 8,
                                          vertical: 4,
                                        ),
                                        decoration: BoxDecoration(
                                          color: Colors.white.withValues(
                                            alpha: 0.18,
                                          ),
                                          borderRadius: BorderRadius.circular(
                                            8,
                                          ),
                                        ),
                                        child: Text(
                                          label,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            color: Colors.white,
                                            fontSize: 11,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ),
                                    )
                                    .toList(),
                              )
                            else
                              Text(
                                'Includes preventive dental care & member savings up to $discount%.',
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: Colors.white.withValues(alpha: 0.9),
                                  fontSize: 12,
                                ),
                              ),
                            const Spacer(),
                            SizedBox(
                              width: double.infinity,
                              child: FilledButton.icon(
                                style: FilledButton.styleFrom(
                                  backgroundColor: Colors.white,
                                  foregroundColor: colors.first,
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 11,
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                ),
                                onPressed: () {
                                  if (isPatient) {
                                    _subscribeAndPayForPlan(plan);
                                  } else {
                                    _openEnrollSheet(preselectedPlanId: planId);
                                  }
                                },
                                icon: Icon(
                                  isPatient
                                      ? Icons.payments_rounded
                                      : Icons.person_add_alt_1_rounded,
                                  size: 17,
                                ),
                                label: Text(
                                  isPatient
                                      ? 'Subscribe & Pay $sym$price'
                                      : 'Enroll Patient • $sym$price',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w800,
                                    fontSize: 13,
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
              );
            },
          ),
        ),
        if (_plans.length > 1) ...[
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: List.generate(_plans.length, (i) {
              final active = i == _activePlanPage;
              return AnimatedContainer(
                duration: const Duration(milliseconds: 220),
                margin: const EdgeInsets.symmetric(horizontal: 3),
                width: active ? 18 : 6,
                height: 6,
                decoration: BoxDecoration(
                  color: active
                      ? Theme.of(context).colorScheme.primary
                      : Theme.of(context).colorScheme.outlineVariant
                            .withValues(alpha: 0.7),
                  borderRadius: BorderRadius.circular(99),
                ),
              );
            }),
          ),
        ],
      ],
    );
  }
}

class _CreatePlanSheet extends StatefulWidget {
  const _CreatePlanSheet({required this.api, required this.currencySymbol});
  final ApiServices api;
  final String currencySymbol;

  @override
  State<_CreatePlanSheet> createState() => _CreatePlanSheetState();
}

class _CreatePlanSheetState extends State<_CreatePlanSheet> {
  final _nameCtrl = TextEditingController();
  final _priceCtrl = TextEditingController(text: '2499');
  final _discountCtrl = TextEditingController(text: '15');
  final _maxMemCtrl = TextEditingController(text: '4');
  final _servicesCtrl = TextEditingController(
    text: 'Annual Checkup:2, Scaling & Polishing:1, IOPA X-Ray:2',
  );
  var _planType = 'family';
  var _saving = false;

  @override
  void dispose() {
    _nameCtrl.dispose();
    _priceCtrl.dispose();
    _discountCtrl.dispose();
    _maxMemCtrl.dispose();
    _servicesCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(
        16,
        16,
        16,
        MediaQuery.of(context).viewInsets.bottom + 16,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'New Preventive / Family / Corporate Plan',
              style: Theme.of(context).textTheme.titleMedium
                  ?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _nameCtrl,
              decoration: const InputDecoration(labelText: 'Plan Name *'),
            ),
            const SizedBox(height: 10),
            DropdownButtonFormField<String>(
              initialValue: _planType,
              decoration: const InputDecoration(labelText: 'Tier Type'),
              items: const [
                DropdownMenuItem(
                  value: 'preventive',
                  child: Text('Preventive Care'),
                ),
                DropdownMenuItem(
                  value: 'family',
                  child: Text('Family Multi-Member'),
                ),
                DropdownMenuItem(
                  value: 'corporate',
                  child: Text('Corporate Wellness'),
                ),
              ],
              onChanged: (v) => setState(() => _planType = v ?? 'family'),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _priceCtrl,
                    keyboardType: TextInputType.number,
                    decoration: InputDecoration(
                      labelText: 'Price (${widget.currencySymbol})',
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: TextField(
                    controller: _discountCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'Discount %'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: TextField(
                    controller: _maxMemCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'Max Members'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _servicesCtrl,
              maxLines: 2,
              decoration: const InputDecoration(
                labelText: 'Included Quota (Service:Qty, ...)',
              ),
            ),
            const SizedBox(height: 14),
            FilledButton(
              onPressed: _saving
                  ? null
                  : () async {
                      if (_nameCtrl.text.trim().isEmpty) return;
                      setState(() => _saving = true);
                      try {
                        final items = _servicesCtrl.text
                            .split(',')
                            .map((s) => s.trim())
                            .where((s) => s.contains(':'))
                            .map((s) {
                              final parts = s.split(':');
                              return {
                                'name': parts[0].trim(),
                                'quota': int.tryParse(parts[1].trim()) ?? 1,
                              };
                            })
                            .toList();
                        final res = await widget.api.post(
                          ApiEndpoints.membershipPlans,
                          data: {
                            'name': _nameCtrl.text.trim(),
                            'plan_type': _planType,
                            'price': double.tryParse(_priceCtrl.text) ?? 0,
                            'discount_pct':
                                double.tryParse(_discountCtrl.text) ?? 0,
                            'max_members': int.tryParse(_maxMemCtrl.text) ?? 1,
                            'validity_months': 12,
                            'included_services': items,
                          },
                        );
                        if (res.data is Map && res.data['status'] == true) {
                          if (context.mounted) Navigator.pop(context, true);
                          HapticUtils.medium();
                        } else {
                          Get.snackbar(
                            'Error',
                            '${(res.data is Map ? res.data['message'] : null) ?? 'Could not create plan'}',
                          );
                        }
                      } catch (_) {
                        Get.snackbar('Error', 'Unable to save plan.');
                      } finally {
                        if (mounted) setState(() => _saving = false);
                      }
                    },
              child: Text(_saving ? 'Creating...' : 'Create Plan'),
            ),
          ],
        ),
      ),
    );
  }
}

class _EnrollSheet extends StatefulWidget {
  const _EnrollSheet({
    required this.api,
    required this.currencySymbol,
    required this.plans,
    required this.patients,
    this.fixedPatientId,
    this.initialPlanId,
  });

  final ApiServices api;
  final String currencySymbol;
  final List<Map<String, dynamic>> plans;
  final List<Map<String, dynamic>> patients;
  final dynamic fixedPatientId;
  final int? initialPlanId;

  @override
  State<_EnrollSheet> createState() => _EnrollSheetState();
}

class _EnrollSheetState extends State<_EnrollSheet> {
  final _corpCtrl = TextEditingController();
  String _paymentMode = 'cash';
  int? _selectedPlanId;
  dynamic _selectedPatient;
  var _saving = false;

  @override
  void initState() {
    super.initState();
    _selectedPlanId =
        widget.initialPlanId ?? int.tryParse('${widget.plans.first['id']}');
    _selectedPatient =
        widget.fixedPatientId ??
        (widget.patients.isNotEmpty ? widget.patients.first['id'] : null);
  }

  @override
  void dispose() {
    _corpCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(
        16,
        16,
        16,
        MediaQuery.of(context).viewInsets.bottom + 16,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Enroll in Membership Plan',
            style: Theme.of(context).textTheme.titleMedium
                ?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 12),
          if (widget.fixedPatientId == null && widget.patients.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: DropdownButtonFormField<String>(
                initialValue: _selectedPatient?.toString(),
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Patient *'),
                items: widget.patients.map((p) {
                  final name =
                      '${p['first_name'] ?? p['name'] ?? ''} ${p['surname'] ?? ''}'
                          .trim();
                  return DropdownMenuItem<String>(
                    value: '${p['id']}',
                    child: Text(name, overflow: TextOverflow.ellipsis),
                  );
                }).toList(),
                onChanged: (v) => setState(() => _selectedPatient = v),
              ),
            ),
          DropdownButtonFormField<int>(
            initialValue: _selectedPlanId,
            isExpanded: true,
            decoration: const InputDecoration(labelText: 'Plan *'),
            items: widget.plans
                .map(
                  (p) => DropdownMenuItem<int>(
                    value: int.tryParse('${p['id']}'),
                    child: Text(
                      '${p['name']} (${widget.currencySymbol}${p['price']})',
                    ),
                  ),
                )
                .toList(),
            onChanged: (v) => setState(() => _selectedPlanId = v),
          ),
          const SizedBox(height: 10),
          DropdownButtonFormField<String>(
            initialValue: _paymentMode,
            decoration: const InputDecoration(labelText: 'Payment Mode'),
            items: const [
              DropdownMenuItem(value: 'cash', child: Text('Cash')),
              DropdownMenuItem(value: 'upi', child: Text('UPI')),
              DropdownMenuItem(value: 'card', child: Text('Card')),
              DropdownMenuItem(
                value: 'bank_transfer',
                child: Text('Bank Transfer'),
              ),
            ],
            onChanged: (v) {
              if (v != null) setState(() => _paymentMode = v);
            },
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _corpCtrl,
            decoration: const InputDecoration(
              labelText: 'Corporate Code (Optional)',
            ),
          ),
          const SizedBox(height: 14),
          FilledButton(
            onPressed: _saving
                ? null
                : () async {
                    if (_selectedPlanId == null || _selectedPatient == null) {
                      Get.snackbar('Validation', 'Select a patient and plan.');
                      return;
                    }
                    setState(() => _saving = true);
                    try {
                      final res = await widget.api.post(
                        ApiEndpoints.membershipsAssign,
                        data: {
                          'plan_id': _selectedPlanId,
                          'membership_plan_id': _selectedPlanId,
                          'patient_id': _selectedPatient,
                          'payment_mode': _paymentMode,
                          'payment_status': 'paid',
                          if (_corpCtrl.text.trim().isNotEmpty)
                            'corporate_code': _corpCtrl.text.trim(),
                        },
                      );
                      if (res.data is Map && res.data['status'] == true) {
                        if (context.mounted) Navigator.pop(context, true);
                        HapticUtils.medium();
                      } else {
                        Get.snackbar(
                          'Error',
                          '${(res.data is Map ? res.data['message'] : null) ?? 'Could not enroll patient'}',
                        );
                      }
                    } catch (_) {
                      Get.snackbar('Error', 'Unable to enroll.');
                    } finally {
                      if (mounted) setState(() => _saving = false);
                    }
                  },
            child: Text(_saving ? 'Enrolling...' : 'Confirm Enrollment'),
          ),
        ],
      ),
    );
  }
}

class _RefillRequestSheet extends StatefulWidget {
  const _RefillRequestSheet({
    required this.api,
    required this.patients,
    this.fixedPatientId,
  });

  final ApiServices api;
  final List<Map<String, dynamic>> patients;
  final dynamic fixedPatientId;

  @override
  State<_RefillRequestSheet> createState() => _RefillRequestSheetState();
}

class _RefillRequestSheetState extends State<_RefillRequestSheet> {
  final _medCtrl = TextEditingController();
  final _qtyCtrl = TextEditingController(text: '10');
  final _notesCtrl = TextEditingController();
  dynamic _selectedPatient;
  var _saving = false;

  @override
  void initState() {
    super.initState();
    _selectedPatient =
        widget.fixedPatientId ??
        (widget.patients.isNotEmpty ? widget.patients.first['id'] : null);
  }

  @override
  void dispose() {
    _medCtrl.dispose();
    _qtyCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        16,
        4,
        16,
        MediaQuery.of(context).viewInsets.bottom + 20,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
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
                  Icons.medication_rounded,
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
                      'Request Prescription Refill',
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      'Send a pharmacy refill request to your dental clinic.',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          if (widget.fixedPatientId == null && widget.patients.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: DropdownButtonFormField<String>(
                initialValue: _selectedPatient?.toString(),
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Patient *'),
                items: widget.patients.map((p) {
                  final name =
                      '${p['first_name'] ?? p['name'] ?? ''} ${p['surname'] ?? ''}'
                          .trim();
                  return DropdownMenuItem<String>(
                    value: '${p['id']}',
                    child: Text(name, overflow: TextOverflow.ellipsis),
                  );
                }).toList(),
                onChanged: (v) => setState(() => _selectedPatient = v),
              ),
            ),
          TextField(
            controller: _medCtrl,
            decoration: const InputDecoration(
              labelText: 'Medicine Name & Strength *',
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _qtyCtrl,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(labelText: 'Quantity *'),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _notesCtrl,
            decoration: const InputDecoration(
              labelText: 'Delivery / Pickup Notes',
            ),
          ),
          const SizedBox(height: 16),
          FilledButton(
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(48),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            onPressed: _saving
                ? null
                : () async {
                    if (_medCtrl.text.trim().isEmpty) {
                      Get.snackbar('Validation', 'Medicine name is required.');
                      return;
                    }
                    setState(() => _saving = true);
                    try {
                      final res = await widget.api.post(
                        ApiEndpoints.refills,
                        data: {
                          if (_selectedPatient != null)
                            'patient_id': _selectedPatient,
                          'medicine_name': _medCtrl.text.trim(),
                          'requested_qty': int.tryParse(_qtyCtrl.text) ?? 1,
                          'patient_notes': _notesCtrl.text.trim(),
                        },
                      );
                      if (res.data is Map && res.data['status'] == true) {
                        if (context.mounted) Navigator.pop(context, true);
                        HapticUtils.medium();
                      } else {
                        Get.snackbar(
                          'Error',
                          '${(res.data is Map ? res.data['message'] : null) ?? 'Could not request refill'}',
                        );
                      }
                    } catch (_) {
                      Get.snackbar('Error', 'Unable to submit refill.');
                    } finally {
                      if (mounted) setState(() => _saving = false);
                    }
                  },
            child: Text(_saving ? 'Submitting...' : 'Submit Refill Request'),
          ),
        ],
      ),
    );
  }
}
