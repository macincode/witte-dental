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
  List<Map<String, dynamic>> _plans = [];
  List<Map<String, dynamic>> _memberships = [];
  List<Map<String, dynamic>> _patients = [];

  Map<String, dynamic> _wallet = {};
  List<Map<String, dynamic>> _transactions = [];
  List<Map<String, dynamic>> _allWallets = [];
  List<Map<String, dynamic>> _refills = [];

  final _redeemCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _tabController = TabController(
      length: 3,
      vsync: this,
      initialIndex: widget.initialTab.clamp(0, 2),
    );
    _loadAll();
  }

  @override
  void dispose() {
    _tabController.dispose();
    _redeemCtrl.dispose();
    super.dispose();
  }

  dynamic get _effectivePatientId {
    if (widget.patientId != null) return widget.patientId;
    if (_auth.isPatient) {
      return _auth.selectedMember?['id'] ?? _auth.currentUser?.id;
    }
    return null;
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
      if (res.length > 4 && res[4].data is Map && res[4].data['data'] is List) {
        _patients = (res[4].data['data'] as List)
            .whereType<Map>()
            .map(Map<String, dynamic>.from)
            .toList();
      }
    } catch (_) {
      // keep existing UI usable
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _openCreatePlanSheet() async {
    final nameCtrl = TextEditingController();
    final priceCtrl = TextEditingController(text: '2499');
    final discountCtrl = TextEditingController(text: '15');
    final maxMemCtrl = TextEditingController(text: '4');
    final servicesCtrl = TextEditingController(
      text: 'Annual Checkup:2, Scaling & Polishing:1, IOPA X-Ray:2',
    );
    var planType = 'family';
    var saving = false;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => Padding(
          padding: EdgeInsets.fromLTRB(
            16,
            16,
            16,
            MediaQuery.of(ctx).viewInsets.bottom + 16,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'New Preventive / Family / Corporate Plan',
                  style: Theme.of(ctx).textTheme.titleMedium
                      ?.copyWith(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: nameCtrl,
                  decoration: const InputDecoration(labelText: 'Plan Name *'),
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  initialValue: planType,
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
                  onChanged: (v) =>
                      setModalState(() => planType = v ?? 'family'),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: priceCtrl,
                        keyboardType: TextInputType.number,
                        decoration: InputDecoration(
                          labelText: 'Price (${_auth.currencySymbol})',
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: discountCtrl,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                          labelText: 'Discount %',
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: maxMemCtrl,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                          labelText: 'Max Members',
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: servicesCtrl,
                  maxLines: 2,
                  decoration: const InputDecoration(
                    labelText: 'Included Quota (Service:Qty, ...)',
                  ),
                ),
                const SizedBox(height: 14),
                FilledButton(
                  onPressed: saving
                      ? null
                      : () async {
                          if (nameCtrl.text.trim().isEmpty) return;
                          setModalState(() => saving = true);
                          try {
                            final items = servicesCtrl.text
                                .split(',')
                                .map((s) => s.trim())
                                .where((s) => s.contains(':'))
                                .map((s) {
                                  final parts = s.split(':');
                                  return {
                                    'name': parts[0].trim(),
                                    'qty': int.tryParse(parts[1].trim()) ?? 1,
                                  };
                                })
                                .toList();
                            final res = await _api.post(
                              ApiEndpoints.membershipPlans,
                              data: {
                                'name': nameCtrl.text.trim(),
                                'plan_type': planType,
                                'price': double.tryParse(priceCtrl.text) ?? 0,
                                'discount_pct':
                                    double.tryParse(discountCtrl.text) ?? 0,
                                'max_members':
                                    int.tryParse(maxMemCtrl.text) ?? 1,
                                'validity_months': 12,
                                'included_services': items,
                              },
                            );
                            if (res.data is Map && res.data['status'] == true) {
                              if (ctx.mounted) Navigator.pop(ctx);
                              HapticUtils.medium();
                              unawaited(_loadAll());
                            }
                          } finally {
                            if (ctx.mounted)
                              setModalState(() => saving = false);
                          }
                        },
                  child: Text(saving ? 'Creating...' : 'Create Plan'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _openEnrollSheet() async {
    if (_plans.isEmpty) {
      Get.snackbar('No Plans', 'Create a membership plan first.');
      return;
    }
    var selectedPlanId = int.tryParse('${_plans.first['id']}');
    var selectedPatient =
        _effectivePatientId ??
        (_patients.isNotEmpty ? _patients.first['id'] : null);
    final corpCtrl = TextEditingController();
    var saving = false;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => Padding(
          padding: EdgeInsets.fromLTRB(
            16,
            16,
            16,
            MediaQuery.of(ctx).viewInsets.bottom + 16,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Enroll in Membership Plan',
                style: Theme.of(ctx).textTheme.titleMedium
                    ?.copyWith(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 12),
              if (_effectivePatientId == null && _patients.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: DropdownButtonFormField<String>(
                    initialValue: selectedPatient?.toString(),
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: 'Patient *'),
                    items: _patients.map((p) {
                      final name =
                          '${p['first_name'] ?? p['name'] ?? ''} ${p['surname'] ?? ''}'
                              .trim();
                      return DropdownMenuItem<String>(
                        value: '${p['id']}',
                        child: Text(name, overflow: TextOverflow.ellipsis),
                      );
                    }).toList(),
                    onChanged: (v) => setModalState(() => selectedPatient = v),
                  ),
                ),
              DropdownButtonFormField<int>(
                initialValue: selectedPlanId,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Plan *'),
                items: _plans
                    .map(
                      (p) => DropdownMenuItem<int>(
                        value: int.tryParse('${p['id']}'),
                        child: Text(
                          '${p['name']} (${_auth.currencySymbol}${p['price']})',
                        ),
                      ),
                    )
                    .toList(),
                onChanged: (v) => setModalState(() => selectedPlanId = v),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: corpCtrl,
                decoration: const InputDecoration(
                  labelText: 'Corporate Code (Optional)',
                ),
              ),
              const SizedBox(height: 14),
              FilledButton(
                onPressed: saving
                    ? null
                    : () async {
                        if (selectedPlanId == null || selectedPatient == null) {
                          return;
                        }
                        setModalState(() => saving = true);
                        try {
                          final res = await _api.post(
                            ApiEndpoints.membershipsAssign,
                            data: {
                              'plan_id': selectedPlanId,
                              'patient_id': selectedPatient,
                              if (corpCtrl.text.trim().isNotEmpty)
                                'corporate_code': corpCtrl.text.trim(),
                            },
                          );
                          if (res.data is Map && res.data['status'] == true) {
                            if (ctx.mounted) Navigator.pop(ctx);
                            HapticUtils.medium();
                            unawaited(_loadAll());
                          }
                        } finally {
                          if (ctx.mounted) setModalState(() => saving = false);
                        }
                      },
                child: Text(saving ? 'Enrolling...' : 'Confirm Enrollment'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _useBenefit(int membershipId, String service) async {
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
  }

  Future<void> _redeemPoints() async {
    final pts = int.tryParse(_redeemCtrl.text.trim()) ?? 0;
    final pid = _effectivePatientId ?? _wallet['patient_id'];
    if (pts <= 0 || pid == null) return;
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
      Get.snackbar('Redeemed', '$pts points converted to rupee wallet credit.');
      unawaited(_loadAll());
    } else {
      Get.snackbar(
        'Error',
        '${(res.data is Map ? res.data['message'] : null) ?? 'Unable to redeem'}',
      );
    }
  }

  Future<void> _openRefillSheet() async {
    final medCtrl = TextEditingController();
    final qtyCtrl = TextEditingController(text: '10');
    final notesCtrl = TextEditingController();
    var saving = false;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => Padding(
          padding: EdgeInsets.fromLTRB(
            16,
            16,
            16,
            MediaQuery.of(ctx).viewInsets.bottom + 16,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Request Prescription Refill',
                style: Theme.of(ctx).textTheme.titleMedium
                    ?.copyWith(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: medCtrl,
                decoration: const InputDecoration(
                  labelText: 'Medicine Name & Strength *',
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: qtyCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Quantity *'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: notesCtrl,
                decoration: const InputDecoration(
                  labelText: 'Delivery / Pickup Notes',
                ),
              ),
              const SizedBox(height: 14),
              FilledButton(
                onPressed: saving
                    ? null
                    : () async {
                        if (medCtrl.text.trim().isEmpty) return;
                        setModalState(() => saving = true);
                        try {
                          final res = await _api.post(
                            ApiEndpoints.refills,
                            data: {
                              if (_effectivePatientId != null)
                                'patient_id': _effectivePatientId,
                              'medicine_name': medCtrl.text.trim(),
                              'requested_qty': int.tryParse(qtyCtrl.text) ?? 1,
                              'patient_notes': notesCtrl.text.trim(),
                            },
                          );
                          if (res.data is Map && res.data['status'] == true) {
                            if (ctx.mounted) Navigator.pop(ctx);
                            HapticUtils.medium();
                            unawaited(_loadAll());
                          }
                        } finally {
                          if (ctx.mounted) setModalState(() => saving = false);
                        }
                      },
                child: Text(saving ? 'Submitting...' : 'Submit Refill Request'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _reviewRefill(int id, String status) async {
    final res = await _api.put(
      '${ApiEndpoints.refills}/$id/review',
      data: {'status': status},
    );
    if (res.data is Map && res.data['status'] == true) {
      HapticUtils.medium();
      unawaited(_loadAll());
    }
  }

  @override
  Widget build(BuildContext context) {
    final isClinic = !_auth.isPatient;
    final sym = _auth.currencySymbol;
    final pts = int.tryParse('${_wallet['points_balance'] ?? 0}') ?? 0;
    final credit = _wallet['credit_balance'] ?? 0;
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
          tabs: const [
            Tab(text: 'Memberships'),
            Tab(text: 'Loyalty Wallet'),
            Tab(text: 'Refills'),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () {
          if (_tabController.index == 0) {
            isClinic && _memberships.isEmpty
                ? _openCreatePlanSheet()
                : _openEnrollSheet();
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
          : TabBarView(
              controller: _tabController,
              children: [
                // Tab 0: Memberships & Plans
                ListView(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 84),
                  children: [
                    if (isClinic)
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
                              icon: const Icon(Icons.person_add_alt, size: 16),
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
                          child: Text('No active membership enrollments yet.'),
                        ),
                      )
                    else
                      ..._memberships.map((m) {
                        final usage = (m['benefit_usage'] is Map)
                            ? Map<String, dynamic>.from(
                                m['benefit_usage'] as Map,
                              )
                            : <String, dynamic>{};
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
                                  Text(
                                    'Member: ${m['patient_name']} • Expires ${m['end_date'] ?? '-'}',
                                    style: Theme.of(context)
                                        .textTheme
                                        .bodySmall,
                                  ),
                                const SizedBox(height: 8),
                                ...usage.entries.map((entry) {
                                  final v = entry.value is Map
                                      ? entry.value as Map
                                      : const {};
                                  final used =
                                      int.tryParse('${v['used'] ?? 0}') ?? 0;
                                  final total =
                                      int.tryParse('${v['total'] ?? 1}') ?? 1;
                                  return Padding(
                                    padding: const EdgeInsets.only(bottom: 6),
                                    child: Row(
                                      children: [
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                '${entry.key}: $used/$total',
                                                style: const TextStyle(
                                                  fontSize: 12,
                                                  fontWeight: FontWeight.w600,
                                                ),
                                              ),
                                              const SizedBox(height: 3),
                                              LinearProgressIndicator(
                                                value: (used / total).clamp(
                                                  0.0,
                                                  1.0,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                        if (isClinic && used < total)
                                          TextButton(
                                            onPressed: () => _useBenefit(
                                              int.parse('${m['id']}'),
                                              entry.key,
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
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                          subtitle: Text(
                            '${(p['plan_type'] ?? 'preventive').toString().toUpperCase()} • ${p['discount_pct'] ?? 0}% treatment savings • Max ${p['max_members'] ?? 1} members',
                          ),
                          trailing: Text(
                            '$sym${p['price'] ?? 0}',
                            style: const TextStyle(fontWeight: FontWeight.w800),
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
                                    color: Colors.white.withValues(alpha: 0.45),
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
                                icon: const Icon(Icons.copy_rounded, size: 16),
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
                              decoration: const InputDecoration(
                                labelText: 'Redeem Points (2 pts = ₹1)',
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
                      ..._transactions.map(
                        (t) => Card(
                          child: ListTile(
                            leading: CircleAvatar(
                              child: Icon(
                                (int.tryParse('${t['points_delta'] ?? 0}') ??
                                            0) >=
                                        0
                                    ? Icons.add_rounded
                                    : Icons.redeem_rounded,
                              ),
                            ),
                            title: Text(
                              (t['description'] ?? t['type'] ?? 'Activity')
                                  .toString(),
                            ),
                            subtitle: Text('${t['created_at'] ?? ''}'),
                            trailing: Text(
                              '${(int.tryParse('${t['points_delta'] ?? 0}') ?? 0) >= 0 ? '+' : ''}${t['points_delta'] ?? 0} pts',
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                color:
                                    (int.tryParse(
                                              '${t['points_delta'] ?? 0}',
                                            ) ??
                                            0) >=
                                        0
                                    ? AppTheme.successColor
                                    : Colors.indigo,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ] else if (_allWallets.isNotEmpty) ...[
                      Text(
                        'Patient Loyalty Accounts (${_allWallets.length})',
                        style: Theme.of(context).textTheme.titleSmall
                            ?.copyWith(fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 8),
                      ..._allWallets.map(
                        (w) => Card(
                          margin: const EdgeInsets.only(bottom: 8),
                          child: ListTile(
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
                              '${w['points_balance'] ?? 0} pts\n$sym${w['credit_balance'] ?? 0}',
                              textAlign: TextAlign.right,
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                      ),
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
                                  style: Theme.of(context).textTheme.bodySmall,
                                ),
                              if (isClinic &&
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
                        ),
                      );
                    },
                  ),
              ],
            ),
    );
  }
}
