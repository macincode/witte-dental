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
import '../../../shared/widgets/hospital_ui.dart';
import '../../../shared/widgets/role_based_drawer.dart';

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

  Future<void> _openEnrollSheet() async {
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
      ),
    );
    if (saved == true && mounted) unawaited(_loadAll());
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
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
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
      drawer: const RoleBasedDrawer(),
      appBar: AppBar(
        leadingWidth: AppLogoDrawerButton.barLeadingWidth,
        titleSpacing: AppLogoDrawerButton.barTitleSpacing,
        leading: AppLogoDrawerButton.auto(context),
        title: const Text('Memberships, Loyalty & Refills'),
        actions: [
          const HospitalThemeAction(),
          IconButton(
            icon: const Icon(Icons.refresh_rounded),
            onPressed: _loadAll,
          ),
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
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () {
          if (_tabController.index == 0) {
            if (_plans.isEmpty && _canManagePlans) {
              _openCreatePlanSheet();
            } else {
              _openEnrollSheet();
            }
          } else {
            _openRefillSheet();
          }
        },
        icon: const Icon(Icons.add_rounded),
        label: AnimatedBuilder(
          animation: _tabController,
          builder: (_, __) =>
              Text(_tabController.index == 0 ? 'Enroll' : 'Request Refill'),
        ),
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
                          Text(
                            'Active Enrollments (${_memberships.length})',
                            style: Theme.of(context).textTheme.titleSmall
                                ?.copyWith(fontWeight: FontWeight.w700),
                          ),
                          const SizedBox(height: 8),
                          if (_memberships.isEmpty)
                            const Card(
                              child: Padding(
                                padding: EdgeInsets.all(18),
                                child: Text(
                                  'No active membership enrollments yet.',
                                ),
                              ),
                            )
                          else
                            ..._memberships.map((m) {
                              final usages = _extractBenefitUsage(m);
                              final planName =
                                  ((m['plan_snapshot'] is Map
                                              ? m['plan_snapshot']['name']
                                              : null) ??
                                          m['plan_name'] ??
                                          'Membership')
                                      .toString();
                              return Card(
                                margin: const EdgeInsets.only(bottom: 10),
                                child: Padding(
                                  padding: const EdgeInsets.all(14),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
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
                                        Text(
                                          'Member: ${m['patient_name']} • Expires ${m['end_date'] ?? '-'}',
                                          style: Theme.of(context)
                                              .textTheme
                                              .bodySmall,
                                        ),
                                      const SizedBox(height: 8),
                                      ...usages.map((u) {
                                        final name = (u['name'] ?? 'Benefit')
                                            .toString();
                                        final used =
                                            int.tryParse('${u['used'] ?? 0}') ??
                                            0;
                                        final total =
                                            int.tryParse(
                                              '${u['quota'] ?? 1}',
                                            ) ??
                                            1;
                                        return Padding(
                                          padding: const EdgeInsets.only(
                                            bottom: 6,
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
                                                    const SizedBox(height: 3),
                                                    LinearProgressIndicator(
                                                      value: total > 0
                                                          ? (used / total)
                                                                .clamp(0.0, 1.0)
                                                          : 0,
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
                                ),
                              );
                            }),
                          const SizedBox(height: 14),
                          Text(
                            'Available Plan Catalog (${_plans.length})',
                            style: Theme.of(context).textTheme.titleSmall
                                ?.copyWith(fontWeight: FontWeight.w700),
                          ),
                          const SizedBox(height: 8),
                          ..._plans.map(
                            (p) => Card(
                              margin: const EdgeInsets.only(bottom: 8),
                              child: ListTile(
                                leading: const CircleAvatar(
                                  child: Icon(Icons.card_membership_rounded),
                                ),
                                title: Text(
                                  (p['name'] ?? 'Plan').toString(),
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                subtitle: Text(
                                  '${(p['plan_type'] ?? 'preventive').toString().toUpperCase()} • ${p['discount_pct'] ?? 0}% savings • Max ${p['max_members'] ?? 1} members',
                                ),
                                trailing: Text(
                                  '$sym${p['price'] ?? 0}',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                            ),
                          ),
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
                              final delta =
                                  int.tryParse('${t['points'] ?? 0}') ?? 0;
                              return Card(
                                child: ListTile(
                                  leading: CircleAvatar(
                                    child: Icon(
                                      delta >= 0
                                          ? Icons.add_rounded
                                          : Icons.redeem_rounded,
                                    ),
                                  ),
                                  title: Text(
                                    (t['description'] ??
                                            t['type'] ??
                                            'Activity')
                                        .toString(),
                                  ),
                                  subtitle: Text('${t['created_at'] ?? ''}'),
                                  trailing: Text(
                                    '${delta >= 0 ? '+' : ''}$delta pts',
                                    style: TextStyle(
                                      fontWeight: FontWeight.w700,
                                      color: delta >= 0
                                          ? AppTheme.successColor
                                          : Colors.indigo,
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
                              final cash =
                                  w['cash_balance'] ?? w['credit_balance'] ?? 0;
                              return Card(
                                margin: const EdgeInsets.only(bottom: 8),
                                child: ListTile(
                                  onTap: () {
                                    setState(() {
                                      _selectedAdminPatientId =
                                          w['patient_member_id'];
                                    });
                                    _loadAll();
                                  },
                                  leading: const CircleAvatar(
                                    child: Icon(Icons.loyalty_rounded),
                                  ),
                                  title: Text(
                                    (w['patient_name'] ?? 'Patient').toString(),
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
                            final st = (rf['status'] ?? 'requested').toString();
                            return Card(
                              margin: const EdgeInsets.only(bottom: 10),
                              child: Padding(
                                padding: const EdgeInsets.all(14),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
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
                                      Text(
                                        'Patient: ${rf['patient_name']}',
                                        style: Theme.of(context)
                                            .textTheme
                                            .bodySmall,
                                      ),
                                    if (_canManagePlans &&
                                        (st == 'requested' || st == 'approved'))
                                      Row(
                                        mainAxisAlignment:
                                            MainAxisAlignment.end,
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
                            return Card(
                              margin: const EdgeInsets.only(bottom: 10),
                              child: ListTile(
                                leading: CircleAvatar(
                                  child: Icon(
                                    r['category'] == 'pharmacy'
                                        ? Icons.local_pharmacy_rounded
                                        : Icons.medical_services_rounded,
                                    size: 18,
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
                                  crossAxisAlignment: CrossAxisAlignment.start,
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
                                          color: Theme.of(context)
                                              .colorScheme
                                              .primary,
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
  });

  final ApiServices api;
  final String currencySymbol;
  final List<Map<String, dynamic>> plans;
  final List<Map<String, dynamic>> patients;
  final dynamic fixedPatientId;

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
    _selectedPlanId = int.tryParse('${widget.plans.first['id']}');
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
                          'patient_id': _selectedPatient,
                          'payment_mode': _paymentMode,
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
            'Request Prescription Refill',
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
          TextField(
            controller: _medCtrl,
            decoration: const InputDecoration(
              labelText: 'Medicine Name & Strength *',
            ),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _qtyCtrl,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(labelText: 'Quantity *'),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _notesCtrl,
            decoration: const InputDecoration(
              labelText: 'Delivery / Pickup Notes',
            ),
          ),
          const SizedBox(height: 14),
          FilledButton(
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
