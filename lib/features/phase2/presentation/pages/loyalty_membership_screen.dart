import 'dart:async' show unawaited;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';

import '../../../../core/constants/api_endpoints.dart';
import '../../../../core/controllers/theme_controller.dart';
import '../../../../core/services/dio_service.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/haptic_utils.dart';
import '../../../../core/utils/treatment_formatter.dart';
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
  List<Map<String, dynamic>> _patients = [];

  Map<String, dynamic> _wallet = {};
  List<Map<String, dynamic>> _transactions = [];
  List<Map<String, dynamic>> _allWallets = [];
  List<Map<String, dynamic>> _refills = [];
  List<Map<String, dynamic>> _receipts = [];
  String _refillFilter = 'All';

  final _redeemCtrl = TextEditingController();
  Worker? _hospitalWorker;

  @override
  void initState() {
    super.initState();
    var startTab = widget.initialTab;
    if (Get.arguments is Map && Get.arguments['tabIndex'] is int) {
      startTab = Get.arguments['tabIndex'] as int;
    }
    _tabController = TabController(
      length: 3,
      vsync: this,
      initialIndex: startTab.clamp(0, 2),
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

      if (res[0].data is Map && res[0].data['data'] is Map) {
        final wd = res[0].data['data'] as Map;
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
      if (res[1].data is Map && res[1].data['data'] is List) {
        _refills = (res[1].data['data'] as List)
            .whereType<Map>()
            .map(Map<String, dynamic>.from)
            .toList();
      }
      if (res[2].data is Map && res[2].data['data'] is List) {
        _receipts = (res[2].data['data'] as List)
            .whereType<Map>()
            .map(Map<String, dynamic>.from)
            .toList();
      }
      if (res.length > 3 && res[3].data is Map && res[3].data['data'] is List) {
        _patients = (res[3].data['data'] as List)
            .whereType<Map>()
            .map(Map<String, dynamic>.from)
            .toList();
      }
    } catch (_) {
      if (mounted) {
        Get.snackbar(
          'Loyalty & Refills',
          'Unable to load loyalty wallet or refill records.',
          snackPosition: SnackPosition.BOTTOM,
        );
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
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
    if (parsed == null) {
      for (final pattern in const [
        'dd MMM yyyy',
        'd MMM yyyy',
        'dd-MM-yyyy',
        'dd/MM/yyyy',
      ]) {
        try {
          parsed = DateFormat(pattern).parseStrict(clean);
          break;
        } catch (_) {}
      }
    }
    if (parsed == null) return null;
    return (
      day: DateFormat('dd').format(parsed),
      month: DateFormat('MMM').format(parsed).toUpperCase(),
    );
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
    final mutedSurface = pureDark
        ? AppTheme.pureDarkContainerHigh
        : scheme.surfaceContainerHighest.withValues(
            alpha: isDark ? 0.45 : 0.55,
          );

    final isClinic = !_auth.isPatient;
    final sym = _auth.currencySymbol;
    final pts = int.tryParse('${_wallet['points_balance'] ?? 0}') ?? 0;
    final credit = _wallet['cash_balance'] ?? _wallet['credit_balance'] ?? 0;
    final tier = (_wallet['tier'] ?? 'silver').toString().toUpperCase();
    final refCode = (_wallet['referral_code'] ?? '').toString();

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      drawer: RoleBasedDrawer.forScreen(context),
      appBar: AppBar(
        surfaceTintColor: Colors.transparent,
        backgroundColor: cardColor,
        leadingWidth: AppLogoDrawerButton.barLeadingWidth,
        titleSpacing: AppLogoDrawerButton.barTitleSpacing,
        leading: AppLogoDrawerButton.auto(context),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Loyalty & Refills',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.titleMedium?.copyWith(
                color: scheme.onSurface,
                fontSize: 17,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.3,
              ),
            ),
            Text(
              'Points wallet, prescription refills & receipts',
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
        //     tooltip: 'Refresh',
        //     icon: Icons.refresh_rounded,
        //     onPressed: () {
        //       HapticUtils.light();
        //       _loadAll();
        //     },
        //   ),
        //   const SizedBox(width: 12),
        // ],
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
              TabBar(
                controller: _tabController,
                isScrollable: true,
                tabAlignment: TabAlignment.start,
                indicatorSize: TabBarIndicatorSize.label,
                labelStyle: const TextStyle(fontWeight: FontWeight.w700),
                unselectedLabelStyle: const TextStyle(
                  fontWeight: FontWeight.w500,
                ),
                tabs: const [
                  Tab(text: 'Loyalty Wallet'),
                  Tab(text: 'Refills'),
                  Tab(text: 'Receipt Vault'),
                ],
              ),
            ],
          ),
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        onPressed: _openRefillSheet,
        icon: const Icon(Icons.add_rounded),
        label: const Text(
          'Request Refill',
          style: TextStyle(fontWeight: FontWeight.w700),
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
                          child: Text('All Patient Wallets'),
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
                      _buildLoyaltyTab(
                        context,
                        sym,
                        pts,
                        credit,
                        tier,
                        refCode,
                        pureDark,
                        cardColor,
                        borderColor,
                        mutedSurface,
                      ),
                      _buildRefillsTab(
                        context,
                        pureDark,
                        cardColor,
                        borderColor,
                        mutedSurface,
                      ),
                      _buildReceiptVaultTab(
                        context,
                        sym,
                        pureDark,
                        cardColor,
                        borderColor,
                        mutedSurface,
                      ),
                    ],
                  ),
                ),
              ],
            ),
    );
  }

  Widget _buildLoyaltyTab(
    BuildContext context,
    String sym,
    int pts,
    dynamic credit,
    String tier,
    String refCode,
    bool pureDark,
    Color cardColor,
    Color borderColor,
    Color mutedSurface,
  ) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return RefreshIndicator(
      color: scheme.primary,
      onRefresh: _loadAll,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 92),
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
                        Clipboard.setData(ClipboardData(text: refCode));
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
            const SizedBox(height: 14),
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
                  Text(
                    'Redeem Points',
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Convert reward points into instant wallet credit (1 pt = ${sym}1)',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _redeemCtrl,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                            labelText: 'Points to Redeem',
                            isDense: true,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      FilledButton.tonal(
                        style: FilledButton.styleFrom(
                          minimumSize: const Size(92, 48),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        onPressed: _redeemPoints,
                        child: const Text('Redeem'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            HospitalSectionHeader(
              title: 'Recent Transactions (${_transactions.length})',
              subtitle: 'Points earned, bonuses, and redemptions',
            ),
            const SizedBox(height: 10),
            if (_transactions.isEmpty)
              const HospitalEmptyState(
                icon: Icons.loyalty_outlined,
                title: 'No loyalty activity recorded yet',
              )
            else
              ..._transactions.map((t) {
                final delta = int.tryParse('${t['points'] ?? 0}') ?? 0;
                final rawDate = '${t['created_at'] ?? ''}';
                final formattedDate = formatDisplayDate(rawDate);
                final title = (t['description'] ?? t['type'] ?? 'Activity')
                    .toString();

                return _Phase2RecordCard(
                  dateParts: _parseDayMonth(rawDate),
                  fallbackIcon: delta >= 0
                      ? Icons.add_circle_outline_rounded
                      : Icons.redeem_rounded,
                  status: delta >= 0 ? 'Earned' : 'Redeemed',
                  tag: '${delta >= 0 ? '+' : ''}$delta pts',
                  title: title,
                  subtitle: formattedDate.isNotEmpty && formattedDate != '-'
                      ? formattedDate
                      : 'Wallet activity',
                  cardColor: cardColor,
                  borderColor: borderColor,
                  pureDark: pureDark,
                  trailingWidget: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: scheme.primary.withValues(
                        alpha: pureDark ? 0.16 : 0.08,
                      ),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      '${delta >= 0 ? '+' : ''}$delta pts',
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 12.5,
                        color: scheme.primary,
                      ),
                    ),
                  ),
                  showChevron: false,
                );
              }),
          ] else if (_allWallets.isNotEmpty) ...[
            HospitalSectionHeader(
              title: 'Patient Loyalty Accounts (${_allWallets.length})',
              subtitle: 'Tap an account to inspect wallet transactions',
            ),
            const SizedBox(height: 10),
            ..._allWallets.map((w) {
              final cash = w['cash_balance'] ?? w['credit_balance'] ?? 0;
              final wTier = (w['tier'] ?? 'silver').toString().toUpperCase();
              return _Phase2RecordCard(
                dateParts: null,
                fallbackIcon: Icons.loyalty_rounded,
                status: wTier,
                tag: '${w['points_balance'] ?? 0} pts',
                title: (w['patient_name'] ?? 'Patient').toString(),
                subtitle:
                    'Credit $sym$cash • Code: ${w['referral_code'] ?? '-'}',
                cardColor: cardColor,
                borderColor: borderColor,
                pureDark: pureDark,
                onTap: () {
                  setState(() {
                    _selectedAdminPatientId = w['patient_member_id'];
                  });
                  _loadAll();
                },
              );
            }),
          ] else
            const HospitalEmptyState(
              icon: Icons.loyalty_outlined,
              title: 'No loyalty activity recorded yet',
            ),
        ],
      ),
    );
  }

  Widget _buildRefillsTab(
    BuildContext context,
    bool pureDark,
    Color cardColor,
    Color borderColor,
    Color mutedSurface,
  ) {
    final scheme = Theme.of(context).colorScheme;
    if (_refills.isEmpty) {
      return RefreshIndicator(
        color: scheme.primary,
        onRefresh: _loadAll,
        child: ListView(
          padding: const EdgeInsets.all(32),
          children: const [
            SizedBox(height: 72),
            HospitalEmptyState(
              icon: Icons.medication_outlined,
              title: 'No prescription refill requests yet',
              subtitle:
                  'Tap Request Refill below to send a medicine refill order.',
            ),
          ],
        ),
      );
    }

    final filtered = _refills.where((rf) {
      if (_refillFilter == 'All') return true;
      final st = (rf['status'] ?? 'requested').toString().toLowerCase();
      return st == _refillFilter.toLowerCase();
    }).toList();

    return RefreshIndicator(
      color: scheme.primary,
      onRefresh: _loadAll,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 92),
        children: [
          SizedBox(
            height: 36,
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: const ['All', 'Requested', 'Approved', 'Dispensed'].map(
                (filter) {
                  final selected = _refillFilter == filter;
                  return Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: FilterChip(
                      label: Text(filter),
                      selected: selected,
                      showCheckmark: false,
                      visualDensity: VisualDensity.compact,
                      backgroundColor: cardColor,
                      selectedColor: scheme.primary.withValues(
                        alpha: pureDark ? 0.22 : 0.14,
                      ),
                      labelStyle: TextStyle(
                        color: selected ? scheme.primary : scheme.onSurface,
                        fontWeight: selected
                            ? FontWeight.w700
                            : FontWeight.w500,
                        fontSize: 12.5,
                      ),
                      side: BorderSide(
                        color: selected ? scheme.primary : borderColor,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      onSelected: (_) {
                        HapticUtils.selection();
                        setState(() => _refillFilter = filter);
                      },
                    ),
                  );
                },
              ).toList(),
            ),
          ),
          const SizedBox(height: 14),
          HospitalSectionHeader(
            title: 'Prescription Refills (${filtered.length})',
            subtitle: 'Tap a refill to review delivery & status details',
          ),
          const SizedBox(height: 10),
          if (filtered.isEmpty)
            HospitalEmptyState(
              icon: Icons.medication_outlined,
              title: 'No $_refillFilter refill requests',
              subtitle: 'Switch filter above to view all refill requests.',
            )
          else
            ...filtered.map((rf) {
              final st = (rf['status'] ?? 'requested').toString();
              final qty = '${rf['requested_qty'] ?? 1}';
              final med = (rf['medicine_name'] ?? 'Medicine').toString();
              final patient = (rf['patient_name'] ?? '').toString().trim();
              final notes = (rf['patient_notes'] ?? '').toString().trim();
              final rawDate = (rf['created_at'] ?? '').toString();

              return _Phase2RecordCard(
                dateParts: _parseDayMonth(rawDate),
                fallbackIcon: Icons.medication_rounded,
                status: st,
                tag: 'Refill',
                title: '$med (x$qty)',
                subtitle: patient.isNotEmpty
                    ? 'Patient: $patient'
                    : (notes.isNotEmpty ? notes : 'Tap to inspect status'),
                cardColor: cardColor,
                borderColor: borderColor,
                pureDark: pureDark,
                footerActions:
                    (_canManagePlans && (st == 'requested' || st == 'approved'))
                    ? [
                        if (st == 'requested')
                          OutlinedButton(
                            style: OutlinedButton.styleFrom(
                              visualDensity: VisualDensity.compact,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10),
                              ),
                            ),
                            onPressed: () => _reviewRefill(
                              int.parse('${rf['id']}'),
                              'approved',
                            ),
                            child: const Text('Approve'),
                          ),
                        FilledButton.tonal(
                          style: FilledButton.styleFrom(
                            visualDensity: VisualDensity.compact,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                          onPressed: () => _reviewRefill(
                            int.parse('${rf['id']}'),
                            'dispensed',
                          ),
                          child: const Text('Mark Dispensed'),
                        ),
                      ]
                    : const [],
                onTap: () => HospitalDetailSheet.show(
                  context,
                  title: med,
                  subtitle: 'Quantity: $qty',
                  badge: st,
                  icon: Icons.medication_rounded,
                  fields: [
                    HospitalDetailField(
                      label: 'Requested Qty',
                      value: qty,
                      icon: Icons.numbers_rounded,
                    ),
                    if (patient.isNotEmpty)
                      HospitalDetailField(
                        label: 'Patient',
                        value: patient,
                        icon: Icons.person_outline_rounded,
                      ),
                    if (notes.isNotEmpty)
                      HospitalDetailField(
                        label: 'Delivery / Pickup Notes',
                        value: notes,
                        icon: Icons.notes_rounded,
                      ),
                  ],
                ),
              );
            }),
        ],
      ),
    );
  }

  Widget _buildReceiptVaultTab(
    BuildContext context,
    String sym,
    bool pureDark,
    Color cardColor,
    Color borderColor,
    Color mutedSurface,
  ) {
    final scheme = Theme.of(context).colorScheme;
    if (_receipts.isEmpty) {
      return RefreshIndicator(
        color: scheme.primary,
        onRefresh: _loadAll,
        child: ListView(
          padding: const EdgeInsets.all(32),
          children: const [
            SizedBox(height: 72),
            HospitalEmptyState(
              icon: Icons.receipt_long_outlined,
              title: 'No cross-branch receipts settled yet',
            ),
          ],
        ),
      );
    }

    return RefreshIndicator(
      color: scheme.primary,
      onRefresh: _loadAll,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 92),
        children: [
          HospitalSectionHeader(
            title: 'Receipt Vault (${_receipts.length})',
            subtitle: 'Tap any receipt for branch & discount breakdown',
          ),
          const SizedBox(height: 10),
          ..._receipts.map((r) {
            final walletUsed =
                double.tryParse('${r['wallet_credit_used'] ?? 0}') ?? 0;
            final memberDisc =
                double.tryParse('${r['membership_discount_amt'] ?? 0}') ?? 0;
            final isPharmacy = r['category'] == 'pharmacy';
            final rawDate = (r['date'] ?? '').toString();
            final mode = (r['payment_mode'] ?? 'cash').toString().toUpperCase();
            final cat = (r['category'] ?? 'clinic').toString().toUpperCase();
            final title =
                '${r['invoice_no'] ?? '#${r['id']}'} • ${r['branch_name'] ?? 'Clinic'}';
            final paidStr = '$sym${r['paid_amount'] ?? 0}';
            final discountNotes = <String>[
              if (walletUsed > 0) 'Wallet -$sym${walletUsed.round()}',
              if (memberDisc > 0) 'Member -$sym${memberDisc.round()}',
            ];

            return _Phase2RecordCard(
              dateParts: _parseDayMonth(rawDate),
              fallbackIcon: isPharmacy
                  ? Icons.local_pharmacy_rounded
                  : Icons.receipt_long_rounded,
              status: mode,
              tag: cat,
              title: title,
              subtitle: ['Paid $paidStr', ...discountNotes].join(' • '),
              cardColor: cardColor,
              borderColor: borderColor,
              pureDark: pureDark,
              onTap: () => HospitalDetailSheet.show(
                context,
                title: title,
                subtitle: rawDate.isNotEmpty ? rawDate : 'Cross-branch receipt',
                badge: mode,
                icon: isPharmacy
                    ? Icons.local_pharmacy_rounded
                    : Icons.receipt_long_rounded,
                fields: [
                  HospitalDetailField(
                    label: 'Category',
                    value: cat,
                    icon: Icons.category_outlined,
                  ),
                  HospitalDetailField(
                    label: 'Paid Amount',
                    value: paidStr,
                    icon: Icons.payments_outlined,
                  ),
                  if (walletUsed > 0)
                    HospitalDetailField(
                      label: 'Wallet Credit Used',
                      value: '-$sym${walletUsed.round()}',
                      icon: Icons.loyalty_outlined,
                    ),
                  if (memberDisc > 0)
                    HospitalDetailField(
                      label: 'Membership Discount',
                      value: '-$sym${memberDisc.round()}',
                      icon: Icons.card_membership_outlined,
                    ),
                ],
              ),
            );
          }),
        ],
      ),
    );
  }
}

class _Phase2RecordCard extends StatelessWidget {
  const _Phase2RecordCard({
    required this.dateParts,
    required this.fallbackIcon,
    required this.status,
    required this.tag,
    required this.title,
    required this.subtitle,
    required this.cardColor,
    required this.borderColor,
    required this.pureDark,
    this.onTap,
    this.trailingWidget,
    this.footerActions = const [],
    this.showChevron = true,
  });

  final ({String day, String month})? dateParts;
  final IconData fallbackIcon;
  final String status;
  final String tag;
  final String title;
  final String subtitle;
  final Color cardColor;
  final Color borderColor;
  final bool pureDark;
  final VoidCallback? onTap;
  final Widget? trailingWidget;
  final List<Widget> footerActions;
  final bool showChevron;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final dateBoxSurface = scheme.primary.withValues(
      alpha: pureDark ? 0.16 : 0.08,
    );
    final chevronBg = pureDark
        ? AppTheme.pureDarkContainerHigh
        : scheme.surfaceContainerHighest.withValues(
            alpha: isDark ? 0.45 : 0.55,
          );

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: cardColor,
        borderRadius: BorderRadius.circular(18),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.all(13),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: borderColor),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 50,
                      height: 54,
                      decoration: BoxDecoration(
                        color: dateBoxSurface,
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
                                  dateParts!.day,
                                  style: TextStyle(
                                    color: scheme.primary,
                                    fontSize: 17,
                                    fontWeight: FontWeight.w800,
                                    height: 1.05,
                                  ),
                                ),
                                const SizedBox(height: 1),
                                Text(
                                  dateParts!.month,
                                  style: TextStyle(
                                    color: scheme.primary,
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w700,
                                    letterSpacing: 0.4,
                                  ),
                                ),
                              ],
                            )
                          : Icon(fallbackIcon, size: 20, color: scheme.primary),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              HospitalStatusBadge(label: status),
                              const SizedBox(width: 6),
                              Flexible(
                                child: Text(
                                  tag,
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
                          const SizedBox(height: 6),
                          Text(
                            title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w800,
                              fontSize: 15,
                            ),
                          ),
                          if (subtitle.isNotEmpty) ...[
                            const SizedBox(height: 3),
                            Text(
                              subtitle,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: scheme.onSurfaceVariant,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    if (trailingWidget != null) ...[
                      const SizedBox(width: 8),
                      trailingWidget!,
                    ],
                    if (showChevron) ...[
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
                  ],
                ),
                if (footerActions.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    alignment: WrapAlignment.end,
                    children: footerActions,
                  ),
                ],
              ],
            ),
          ),
        ),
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
