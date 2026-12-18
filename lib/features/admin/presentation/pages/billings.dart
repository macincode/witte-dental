import 'dart:convert';

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:witte_dental_pms/core/constants/api_endpoints.dart';
import 'package:witte_dental_pms/core/constants/app_constants.dart';
import 'package:witte_dental_pms/core/controllers/theme_controller.dart';
import 'package:witte_dental_pms/core/services/dio_service.dart';
import 'package:witte_dental_pms/core/theme/app_theme.dart';
import 'package:witte_dental_pms/core/utils/haptic_utils.dart';
import 'package:witte_dental_pms/features/admin/presentation/pages/admin_patient_detail_screen.dart';
import 'package:witte_dental_pms/features/auth/presentation/controllers/auth_controller.dart';
import 'package:witte_dental_pms/features/payments/razorpay_payment_helper.dart';
import 'package:witte_dental_pms/features/shared/widgets/admin_bottom_nav.dart';
import 'package:witte_dental_pms/features/shared/widgets/hospital_ui.dart';
import 'package:witte_dental_pms/features/shared/widgets/role_based_drawer.dart';
import 'package:witte_dental_pms/features/shared/widgets/theme_aware_app_bar.dart';

String _paymentModeLabel(Map<String, dynamic> payment) {
  final mode = (payment['payment_mode'] ?? payment['payment_type'] ?? '')
      .toString();
  if (mode.isEmpty || mode == 'not_recorded') return 'Mode not recorded';
  final channel = (payment['payment_channel'] ?? '').toString();
  dynamic details = payment['payment_details'];
  if (details is String) {
    try {
      details = jsonDecode(details);
    } catch (_) {
      details = null;
    }
  }
  final detailMap = details is Map ? details : const <String, dynamic>{};
  if (channel == 'online' || mode == 'online') {
    final method = (detailMap['method'] ?? '').toString();
    return method.isEmpty ? 'Online' : 'Online · ${method.toUpperCase()}';
  }
  return 'Offline · ${mode.replaceAll('_', ' ')}';
}

class BillingScreen extends StatefulWidget {
  const BillingScreen({super.key});

  @override
  State<BillingScreen> createState() => _BillingScreenState();
}

class _BillingScreenState extends State<BillingScreen> {
  final ApiServices _api = Get.find<ApiServices>();
  final TextEditingController _searchController = TextEditingController();
  final FocusNode _searchFocusNode = FocusNode();
  int _selectedIndex = 0;
  String _patientPaymentFilter = 'All'; // All | Paid | Unpaid
  String _rangePreset = 'month'; // day | week | month | all
  bool _loading = true;
  String _search = '';

  List<dynamic> _accountsSummary = [];
  List<dynamic> _payments = [];
  List<Map<String, dynamic>> _patients = [];
  Map<String, dynamic> _paymentStats = {};
  Map<String, dynamic> _rangeSummary = {};

  final List<String> _options = const ['Accounts Summary', 'Patient Payments'];

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  @override
  void dispose() {
    _searchFocusNode.dispose();
    _searchController.dispose();
    super.dispose();
  }

  String get _currencySymbol {
    if (Get.isRegistered<AuthController>()) {
      return Get.find<AuthController>().currencySymbol;
    }
    return '₹';
  }

  String _formatMoney(num value) {
    final sym = _currencySymbol;
    final spacer = sym.length > 2 && !sym.endsWith(' ') ? ' ' : '';
    final abs = value.abs();
    final sign = value < 0 ? '-' : '';
    return '$sign$sym$spacer${abs.toStringAsFixed(0)}';
  }

  String _formatMoneyCompact(double amount) {
    final sym = _currencySymbol;
    final spacer = sym.length > 2 && !sym.endsWith(' ') ? ' ' : '';
    final abs = amount.abs();
    final sign = amount < 0 ? '-' : '';
    if (sym == '₹') {
      if (abs >= 100000) {
        return '$sign$sym${(abs / 100000).toStringAsFixed(1)}L';
      }
      if (abs >= 1000) {
        return '$sign$sym${(abs / 1000).toStringAsFixed(1)}k';
      }
      return '$sign$sym${abs.round()}';
    }
    if (abs >= 1000000) {
      return '$sign$sym$spacer${(abs / 1000000).toStringAsFixed(1)}M';
    }
    if (abs >= 1000) {
      return '$sign$sym$spacer${(abs / 1000).toStringAsFixed(1)}k';
    }
    return '$sign$sym$spacer${abs.round()}';
  }

  bool _isPureDark(BuildContext context) {
    if (Get.isRegistered<ThemeController>() &&
        Get.find<ThemeController>().isPureDark) {
      return true;
    }
    return Theme.of(context).scaffoldBackgroundColor ==
        AppTheme.pureDarkBackgroundColor;
  }

  Future<dynamic> _safeGet(String path) async {
    try {
      final res = await _api.get(path);
      return res.data;
    } catch (_) {
      return null;
    }
  }

  Map<String, dynamic> _rangeRequestPayload() {
    final now = DateTime.now();
    String iso(DateTime d) => d.toIso8601String().split('T').first;
    if (_rangePreset == 'day') {
      final t = iso(now);
      return {'start_date': t, 'end_date': t};
    }
    if (_rangePreset == 'week') {
      final monday = now.subtract(Duration(days: now.weekday - 1));
      return {'start_date': iso(monday), 'end_date': iso(now)};
    }
    if (_rangePreset == 'month') {
      final first = DateTime(now.year, now.month);
      return {'start_date': iso(first), 'end_date': iso(now)};
    }
    return <String, dynamic>{};
  }

  Future<void> _loadRangeSummaryOnly() async {
    try {
      final res = await _api.post(
        ApiEndpoints.accountsSummaryByRange,
        data: _rangeRequestPayload(),
      );
      if (mounted && res.data is Map && res.data['data'] is Map) {
        setState(() {
          _rangeSummary = Map<String, dynamic>.from(res.data['data'] as Map);
        });
      }
    } catch (_) {}
  }

  Future<void> _loadData() async {
    setState(() => _loading = true);
    try {
      final now = DateTime.now();
      final fromDate = DateTime(
        now.year,
        now.month - 5,
      ).toIso8601String().split('T').first;
      final toDate = now.toIso8601String().split('T').first;

      final results = await Future.wait<dynamic>([
        _api.post(
          ApiEndpoints.getAccountsList,
          data: {'from_date': fromDate, 'to_date': toDate},
        ),
        _api.get(ApiEndpoints.paymentList),
        _safeGet(ApiEndpoints.getPatientList),
        _safeGet(ApiEndpoints.dashboardHome),
        _api.post(
          ApiEndpoints.accountsSummaryByRange,
          data: _rangeRequestPayload(),
        ),
      ]);

      if (mounted) {
        setState(() {
          final accData = results[0].data;
          _accountsSummary = (accData is Map && accData['data'] is List)
              ? accData['data']
              : [];
          final payData = results[1].data;
          _payments = (payData is Map && payData['data'] is List)
              ? payData['data']
              : [];
          final patData = results[2];
          final rawPatients = patData is Map && patData['data'] is List
              ? patData['data'] as List
              : (patData is List ? patData : const []);
          _patients = rawPatients
              .whereType<Map>()
              .map(Map<String, dynamic>.from)
              .toList();
          final dashData = results[3];
          if (dashData is Map &&
              dashData['data'] is Map &&
              (dashData['data'] as Map)['payment_stats'] is Map) {
            _paymentStats = Map<String, dynamic>.from(
              (dashData['data'] as Map)['payment_stats'] as Map,
            );
          } else {
            _paymentStats = {};
          }
          final rangeRes = results[4].data;
          if (rangeRes is Map && rangeRes['data'] is Map) {
            _rangeSummary = Map<String, dynamic>.from(rangeRes['data'] as Map);
          } else {
            _rangeSummary = {};
          }
        });
      }
    } catch (e) {
      Get.snackbar('Error', e.toString(), snackPosition: SnackPosition.BOTTOM);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  double _num(dynamic v) => double.tryParse(v?.toString() ?? '0') ?? 0;

  double _rowIncome(Map<String, dynamic> item) =>
      _num(item['patient_clinic_income']) +
      _num(item['pharmacy_income']) +
      _num(item['membership_income']) +
      _num(item['emi_income']);

  double _rowExpense(Map<String, dynamic> item) =>
      _num(item['pharmacy_account']) +
      _num(item['inventory_accounts']) +
      _num(item['lab_accounts']) +
      _num(item['stationery_accounts']) +
      _num(item['staff_salary']) +
      _num(item['doctor_salary']) +
      _num(item['consultant_payment']) +
      _num(item['credit_note_refunds']);

  void _openAccountDetail(Map<String, dynamic> item) {
    HapticUtils.light();
    final income = _rowIncome(item);
    final expense = _rowExpense(item);
    final net = income - expense;

    HospitalDetailSheet.show(
      context,
      title: 'Monthly Statement (${item['date'] ?? 'N/A'})',
      subtitle: 'Net Balance: ${_formatMoney(net)}',
      badge: net >= 0 ? 'Active' : 'Pending',
      icon: Icons.account_balance_wallet_rounded,
      fields: [
        HospitalDetailField(
          label: 'Total Revenue',
          value: _formatMoney(income),
          icon: Icons.trending_up_rounded,
        ),
        HospitalDetailField(
          label: 'Clinic / Pharmacy / Memberships',
          value:
              'Clinic: ${_formatMoney(_num(item['patient_clinic_income']))}  •  Pharmacy: ${_formatMoney(_num(item['pharmacy_income']))}  •  Memberships: ${_formatMoney(_num(item['membership_income']))}',
          icon: Icons.local_hospital_outlined,
        ),
        HospitalDetailField(
          label: 'Total Operating Expenses',
          value: _formatMoney(expense),
          icon: Icons.trending_down_rounded,
        ),
        HospitalDetailField(
          label: 'Procurement (Pharmacy / Inventory / Lab / Stationery)',
          value:
              'Pharmacy ${_formatMoney(_num(item['pharmacy_account']))} • Inv ${_formatMoney(_num(item['inventory_accounts']))} • Lab ${_formatMoney(_num(item['lab_accounts']))} • Stat ${_formatMoney(_num(item['stationery_accounts']))}',
          icon: Icons.receipt_outlined,
        ),
        HospitalDetailField(
          label: 'Payroll (Doctors / Staff / Consultants)',
          value:
              'Doctors ${_formatMoney(_num(item['doctor_salary']))} • Staff ${_formatMoney(_num(item['staff_salary']))} • Consultants ${_formatMoney(_num(item['consultant_payment']))}',
          icon: Icons.groups_outlined,
        ),
      ],
    );
  }

  void _openPaymentDetail(Map<String, dynamic> p) {
    HapticUtils.light();
    final patientName =
        (p['patient_name'] ??
                p['first_name'] ??
                'Patient #${p['patient_id'] ?? ''}')
            .toString();
    final amt = _num(p['paid_amt'] ?? p['amount'] ?? p['total_amt'] ?? 0);
    final total = _num(p['total_amt'] ?? p['total_pay_amt'] ?? amt);
    final balance = _num(p['balance'] ?? 0);
    final status = (p['status'] ?? 'completed').toString();

    HospitalDetailSheet.show(
      context,
      title: patientName,
      subtitle: 'Payment Receipt',
      badge: status,
      icon: Icons.receipt_long_rounded,
      fields: [
        HospitalDetailField(
          label: 'Amount Paid',
          value: _formatMoney(amt),
          icon: Icons.payments_outlined,
        ),
        HospitalDetailField(
          label: 'Payment Mode',
          value: _paymentModeLabel(p),
          icon: Icons.credit_card_outlined,
        ),
        HospitalDetailField(
          label: 'Total / Balance',
          value:
              'Total: ${_formatMoney(total)} • Balance: ${_formatMoney(balance)}',
          icon: Icons.account_balance_outlined,
        ),
        HospitalDetailField(
          label: 'Date',
          value: (p['created_at'] ?? '').toString(),
          icon: Icons.schedule_rounded,
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final pureDark = _isPureDark(context);

    double totalIncome = 0;
    double totalExpense = 0;
    if (_rangeSummary.isNotEmpty) {
      totalIncome = _num(_rangeSummary['total_income']);
      totalExpense = _num(_rangeSummary['total_expense']);
    } else {
      for (final raw in _accountsSummary) {
        if (raw is Map) {
          final m = Map<String, dynamic>.from(raw);
          totalIncome += _rowIncome(m);
          totalExpense += _rowExpense(m);
        }
      }
    }

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      drawer: const RoleBasedDrawer(),
      bottomNavigationBar: AdminBottomNavBar.forCurrentUser(),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () {
          HapticUtils.light();
          _openCollectRazorpayPicker();
        },
        icon: const Icon(Icons.credit_card_rounded),
        label: const Text(
          'Payments',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
      appBar: AppBar(
        backgroundColor: pureDark
            ? AppTheme.pureDarkSurfaceColor
            : scheme.surface,
        leadingWidth: AppLogoDrawerButton.barLeadingWidth,
        titleSpacing: AppLogoDrawerButton.barTitleSpacing,
        leading: AppLogoDrawerButton.auto(context),
        title: const Text('Accounts & Billings'),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Divider(
            height: 1,
            thickness: 0.8,
            color:
                (pureDark
                        ? AppTheme.pureDarkBorderColor
                        : scheme.outlineVariant)
                    .withValues(alpha: 0.65),
          ),
        ),
        actions: [
          AppBarActionButton(
            tooltip: 'Payroll & Payslips',
            icon: Icons.receipt_long_rounded,
            isAccent: true,
            onPressed: () {
              HapticUtils.light();
              Get.toNamed(AppConstants.payslipRoute);
            },
          ),
          const SizedBox(width: 8),
          const AppBarNotificationButton(),
          // Preserved Refresh action for reuse:
          // AppBarActionButton(
          //   tooltip: 'Refresh',
          //   icon: Icons.refresh_rounded,
          //   onPressed: () {
          //     HapticUtils.light();
          //     _loadData();
          //   },
          // ),
          const SizedBox(width: 12),
        ],
      ),
      body: Column(
        children: [
          Container(
            color: pureDark ? AppTheme.pureDarkSurfaceColor : scheme.surface,
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
            child: _buildTabSwitcher(
              context,
              isDark: isDark,
              pureDark: pureDark,
            ),
          ),
          Divider(
            height: 1,
            thickness: 1,
            color: pureDark
                ? AppTheme.pureDarkBorderColor
                : scheme.outlineVariant,
          ),
          Expanded(
            child: _loading
                ? Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        CircularProgressIndicator(color: scheme.primary),
                        const SizedBox(height: 12),
                        Text(
                          'Loading financial statements...',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  )
                : HospitalAnimatedTabStack(
                    index: _selectedIndex,
                    children: [
                      RefreshIndicator(
                        onRefresh: _loadData,
                        color: scheme.primary,
                        child: _buildAccountsList(
                          context,
                          totalIncome: totalIncome,
                          totalExpense: totalExpense,
                          isDark: isDark,
                          pureDark: pureDark,
                        ),
                      ),
                      RefreshIndicator(
                        onRefresh: _loadData,
                        color: scheme.primary,
                        child: _buildPaymentsList(
                          context,
                          isDark: isDark,
                          pureDark: pureDark,
                        ),
                      ),
                    ],
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildSearchField(
    BuildContext context, {
    required String hintText,
    required bool isDark,
    required bool pureDark,
  }) {
    final scheme = Theme.of(context).colorScheme;
    return TextField(
      key: ValueKey('billing-search-$_selectedIndex'),
      controller: _searchController,
      focusNode: _searchFocusNode,
      onChanged: (v) => setState(() => _search = v),
      decoration: InputDecoration(
        hintText: hintText,
        prefixIcon: const Icon(Icons.search_rounded),
        isDense: true,
        fillColor: pureDark
            ? AppTheme.pureDarkContainerHigh
            : (isDark ? scheme.surfaceContainerHighest : scheme.surface),
        suffixIcon: _search.isNotEmpty
            ? IconButton(
                tooltip: 'Clear search',
                icon: const Icon(Icons.close_rounded, size: 18),
                onPressed: () {
                  _searchController.clear();
                  setState(() => _search = '');
                },
              )
            : null,
      ),
    );
  }

  Widget _buildTabSwitcher(
    BuildContext context, {
    required bool isDark,
    required bool pureDark,
  }) {
    final scheme = Theme.of(context).colorScheme;
    final trackColor = pureDark
        ? AppTheme.pureDarkBackgroundColor
        : (isDark
              ? scheme.surfaceContainerHighest
              : AppTheme.lightThemeContainerHigh.withValues(alpha: 0.75));
    final borderColor = pureDark
        ? AppTheme.pureDarkBorderColor
        : scheme.outlineVariant;

    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: trackColor,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: borderColor),
      ),
      child: Row(
        children: List.generate(_options.length, (index) {
          final isSelected = _selectedIndex == index;
          final icon = index == 0
              ? Icons.bar_chart_rounded
              : Icons.payments_rounded;
          return Expanded(
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                borderRadius: BorderRadius.circular(10),
                onTap: () {
                  if (_selectedIndex == index) return;
                  HapticUtils.selection();
                  setState(() => _selectedIndex = index);
                },
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 220),
                  curve: Curves.easeOutCubic,
                  padding: const EdgeInsets.symmetric(
                    vertical: 9.5,
                    horizontal: 8,
                  ),
                  decoration: BoxDecoration(
                    color: isSelected ? scheme.primary : Colors.transparent,
                    borderRadius: BorderRadius.circular(10),
                    boxShadow: isSelected && !isDark
                        ? [
                            BoxShadow(
                              color: scheme.primary.withValues(alpha: 0.22),
                              blurRadius: 8,
                              offset: const Offset(0, 2),
                            ),
                          ]
                        : null,
                  ),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          icon,
                          size: 16,
                          color: isSelected
                              ? Colors.white
                              : scheme.onSurfaceVariant,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          _options[index],
                          maxLines: 1,
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: isSelected
                                ? FontWeight.w700
                                : FontWeight.w600,
                            color: isSelected
                                ? Colors.white
                                : scheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          );
        }),
      ),
    );
  }

  Widget _buildAccountsList(
    BuildContext context, {
    required double totalIncome,
    required double totalExpense,
    required bool isDark,
    required bool pureDark,
  }) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final items = _accountsSummary.where((row) {
      final date = (row['date'] ?? '').toString().toLowerCase();
      return _search.isEmpty || date.contains(_search.toLowerCase());
    }).toList();

    final chartRows = items.take(6).toList().reversed.toList();
    double maxVal = 100;
    for (final r in chartRows) {
      final m = Map<String, dynamic>.from(r as Map);
      final inc = _rowIncome(m);
      final exp = _rowExpense(m);
      if (inc > maxVal) maxVal = inc;
      if (exp > maxVal) maxVal = exp;
    }

    final netBalance = totalIncome - totalExpense;
    final cardSurface = pureDark
        ? AppTheme.pureDarkContainerHigh
        : scheme.surface;
    final cardBorder = pureDark
        ? AppTheme.pureDarkBorderColor
        : scheme.outlineVariant;

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(
        parent: BouncingScrollPhysics(),
      ),
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 96),
      children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          physics: const BouncingScrollPhysics(),
          child: Row(
            children:
                const [
                  ('day', 'Today'),
                  ('week', 'Week'),
                  ('month', 'Month'),
                  ('all', 'All Time'),
                ].map((opt) {
                  final selected = _rangePreset == opt.$1;
                  return Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(opt.$2),
                      selected: selected,
                      visualDensity: VisualDensity.compact,
                      onSelected: (_) {
                        HapticUtils.selection();
                        setState(() => _rangePreset = opt.$1);
                        _loadRangeSummaryOnly();
                      },
                    ),
                  );
                }).toList(),
          ),
        ),
        const SizedBox(height: 12),
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: _FinanceTile(
                  label: 'Total Income',
                  value: _formatMoney(totalIncome),
                  color: AppTheme.successColor,
                  icon: Icons.trending_up_rounded,
                  pureDark: pureDark,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _FinanceTile(
                  label: 'Total Expense',
                  value: _formatMoney(totalExpense),
                  color: AppTheme.errorColor,
                  icon: Icons.trending_down_rounded,
                  pureDark: pureDark,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _FinanceTile(
                  label: 'Net Balance',
                  value: _formatMoney(netBalance),
                  color: netBalance >= 0 ? scheme.primary : AppTheme.errorColor,
                  icon: Icons.account_balance_wallet_outlined,
                  pureDark: pureDark,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        _buildSearchField(
          context,
          hintText: 'Search statement by month (e.g. 2026-12)...',
          isDark: isDark,
          pureDark: pureDark,
        ),
        const SizedBox(height: 14),
        if (items.isEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 32),
            child: HospitalEmptyState(
              icon: Icons.account_balance_wallet_outlined,
              title: 'No accounting summary records found',
              subtitle: _search.isNotEmpty
                  ? 'Try clearing your month search filter.'
                  : 'Statements will appear here once transactions are recorded.',
            ),
          )
        else ...[
          if (chartRows.isNotEmpty)
            Container(
              margin: const EdgeInsets.only(bottom: 14),
              padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
              decoration: BoxDecoration(
                color: cardSurface,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: cardBorder),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Monthly Income vs Expense',
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      const _ChartLegendPill(
                        label: 'Income',
                        color: AppTheme.successColor,
                      ),
                      const SizedBox(width: 10),
                      const _ChartLegendPill(
                        label: 'Expense',
                        color: AppTheme.errorColor,
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  SizedBox(
                    height: 155,
                    child: BarChart(
                      BarChartData(
                        maxY: maxVal * 1.18,
                        barTouchData: BarTouchData(
                          touchTooltipData: BarTouchTooltipData(
                            getTooltipColor: (_) => isDark
                                ? AppTheme.darkThemeContainerHigh
                                : const Color(0xFF0F172A),
                            getTooltipItem: (group, groupIndex, rod, rodIndex) {
                              final label = rodIndex == 0
                                  ? 'Income'
                                  : 'Expense';
                              return BarTooltipItem(
                                '$label\n${_formatMoney(rod.toY)}',
                                const TextStyle(
                                  color: Colors.white,
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                ),
                              );
                            },
                          ),
                        ),
                        gridData: FlGridData(
                          drawVerticalLine: false,
                          getDrawingHorizontalLine: (_) => FlLine(
                            color: cardBorder.withValues(alpha: 0.7),
                            strokeWidth: 1,
                            dashArray: const [4, 4],
                          ),
                        ),
                        borderData: FlBorderData(show: false),
                        titlesData: FlTitlesData(
                          topTitles: const AxisTitles(),
                          rightTitles: const AxisTitles(),
                          leftTitles: const AxisTitles(),
                          bottomTitles: AxisTitles(
                            sideTitles: SideTitles(
                              showTitles: true,
                              getTitlesWidget: (val, _) {
                                final i = val.toInt();
                                if (i < 0 || i >= chartRows.length) {
                                  return const SizedBox.shrink();
                                }
                                final rawD = (chartRows[i]['date'] ?? '')
                                    .toString();
                                return Padding(
                                  padding: const EdgeInsets.only(top: 6),
                                  child: Text(
                                    rawD.length >= 7 ? rawD.substring(2) : rawD,
                                    style: theme.textTheme.labelSmall?.copyWith(
                                      color: scheme.onSurfaceVariant,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                );
                              },
                            ),
                          ),
                        ),
                        barGroups: List.generate(chartRows.length, (i) {
                          final row = Map<String, dynamic>.from(
                            chartRows[i] as Map,
                          );
                          return BarChartGroupData(
                            x: i,
                            barsSpace: 4,
                            barRods: [
                              BarChartRodData(
                                toY: _rowIncome(row),
                                color: AppTheme.successColor,
                                width: 11,
                                borderRadius: const BorderRadius.vertical(
                                  top: Radius.circular(4),
                                ),
                              ),
                              BarChartRodData(
                                toY: _rowExpense(row),
                                color: AppTheme.errorColor,
                                width: 11,
                                borderRadius: const BorderRadius.vertical(
                                  top: Radius.circular(4),
                                ),
                              ),
                            ],
                          );
                        }),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          HospitalSectionHeader(
            title: 'Monthly Statements',
            subtitle:
                '${items.length} ${items.length == 1 ? 'statement' : 'statements'}',
          ),
          const SizedBox(height: 10),
          ...items.map((raw) {
            final item = Map<String, dynamic>.from(raw as Map);
            final income = _rowIncome(item);
            final expense = _rowExpense(item);
            final net = income - expense;

            return Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Material(
                color: cardSurface,
                borderRadius: BorderRadius.circular(16),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: () => _openAccountDetail(item),
                  child: Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: cardBorder),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              width: 36,
                              height: 36,
                              decoration: BoxDecoration(
                                color: scheme.primary.withValues(
                                  alpha: isDark ? 0.18 : 0.1,
                                ),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Icon(
                                Icons.calendar_month_rounded,
                                size: 18,
                                color: scheme.primary,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Month: ${item['date'] ?? 'N/A'}',
                                    style: theme.textTheme.titleSmall?.copyWith(
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  Text(
                                    'Net: ${net >= 0 ? '+' : ''}${_formatMoney(net)}',
                                    style: theme.textTheme.labelSmall?.copyWith(
                                      color: net >= 0
                                          ? AppTheme.successColor
                                          : AppTheme.errorColor,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Icon(
                              Icons.chevron_right_rounded,
                              color: scheme.onSurfaceVariant,
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Expanded(
                              child: _StatementPill(
                                label: 'Income',
                                value: _formatMoney(income),
                                color: AppTheme.successColor,
                                isDark: isDark,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: _StatementPill(
                                label: 'Expense',
                                value: _formatMoney(expense),
                                color: AppTheme.errorColor,
                                isDark: isDark,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 7,
                          ),
                          decoration: BoxDecoration(
                            color: pureDark
                                ? AppTheme.pureDarkBackgroundColor
                                : scheme.surfaceContainerHighest.withValues(
                                    alpha: isDark ? 0.5 : 0.45,
                                  ),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            'Clinic: ${_formatMoneyCompact(_num(item['patient_clinic_income']))} • Pharmacy: ${_formatMoneyCompact(_num(item['pharmacy_income']))} • Mem: ${_formatMoneyCompact(_num(item['membership_income']))} • Lab: ${_formatMoneyCompact(_num(item['lab_accounts']))}',
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: scheme.onSurfaceVariant,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          }),
        ],
      ],
    );
  }

  Widget _buildPaymentsList(
    BuildContext context, {
    required bool isDark,
    required bool pureDark,
  }) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final cardSurface = pureDark
        ? AppTheme.pureDarkContainerHigh
        : scheme.surface;
    final cardBorder = pureDark
        ? AppTheme.pureDarkBorderColor
        : scheme.outlineVariant;

    // Aggregate payment status per patient across _payments and _patients so
    // Paid vs Unpaid patient statistics are always accurate and actionable.
    final paidByPatientId = <int, double>{};
    final dueByPatientId = <int, double>{};
    final patientById = <int, Map<String, dynamic>>{};

    for (final pt in _patients) {
      final pid = int.tryParse('${pt['id'] ?? ''}') ?? 0;
      if (pid > 0) patientById[pid] = pt;
    }

    for (final raw in _payments) {
      if (raw is! Map) continue;
      final p = Map<String, dynamic>.from(raw);
      final pid = int.tryParse('${p['patient_id'] ?? ''}') ?? 0;
      final paid = _num(p['paid_amt'] ?? p['amount'] ?? p['already_paid']);
      final bal = _num(p['balance'] ?? p['balance_amount'] ?? p['due_amount']);
      if (pid > 0) {
        paidByPatientId[pid] = (paidByPatientId[pid] ?? 0) + paid;
        if (bal > 0) {
          dueByPatientId[pid] = (dueByPatientId[pid] ?? 0) + bal;
        }
      }
    }

    final paidPatientIds = <int>{};
    final unpaidPatientIds = <int>{};
    for (final pid in {
      ...patientById.keys,
      ...paidByPatientId.keys,
      ...dueByPatientId.keys,
    }) {
      final paid = paidByPatientId[pid] ?? 0;
      final due = dueByPatientId[pid] ?? 0;
      if (due > 0.01 || paid <= 0.01) {
        unpaidPatientIds.add(pid);
      } else {
        paidPatientIds.add(pid);
      }
    }

    final collectedTotal = _payments.fold<double>(
      0,
      (sum, raw) => sum + _num((raw as Map)['paid_amt'] ?? raw['amount']),
    );
    final pendingStatsVal = _num(_paymentStats['pending_payments']);
    final dueTotal = dueByPatientId.values.fold<double>(0, (s, d) => s + d);
    final displayCollected = collectedTotal > 0
        ? collectedTotal
        : _num(_paymentStats['collected_this_month']);
    final displayPending = dueTotal > 0 ? dueTotal : pendingStatsVal;

    // Build unified rows: payment records when viewing All / matching filter, plus unpaid patients
    final rows = <_PatientPaymentRow>[];
    for (final raw in _payments) {
      if (raw is! Map) continue;
      final p = Map<String, dynamic>.from(raw);
      final pid = int.tryParse('${p['patient_id'] ?? ''}') ?? 0;
      final paid = _num(p['paid_amt'] ?? p['amount'] ?? p['total_amt']);
      final due = _num(p['balance'] ?? p['balance_amount'] ?? p['due_amount']);
      final statusStr = (p['status'] ?? '').toString().toLowerCase();
      final isUnpaid =
          due > 0.01 ||
          paid <= 0.01 ||
          statusStr.contains('unpaid') ||
          statusStr.contains('pending') ||
          statusStr.contains('due');
      final name =
          (p['patient_name'] ??
                  p['first_name'] ??
                  'Patient #${p['patient_id'] ?? ''}')
              .toString();
      rows.add(
        _PatientPaymentRow(
          patientId: pid,
          patientName: name,
          amountPaid: paid,
          amountDue: due,
          isPaid: !isUnpaid,
          subtitle:
              'Method: ${_paymentModeLabel(p)}${(p['created_at'] ?? '').toString().isNotEmpty ? ' • ${p['created_at']}' : ''}',
          rawPayment: p,
          rawPatient: patientById[pid],
        ),
      );
    }

    // Add registered patients who have no settled payments yet under Unpaid view
    for (final pt in _patients) {
      final pid = int.tryParse('${pt['id'] ?? ''}') ?? 0;
      if (pid <= 0 ||
          paidByPatientId.containsKey(pid) ||
          dueByPatientId.containsKey(pid)) {
        continue;
      }
      final name =
          '${pt['first_name'] ?? ''} ${pt['surname'] ?? pt['sur_name'] ?? ''}'
              .trim();
      rows.add(
        _PatientPaymentRow(
          patientId: pid,
          patientName: name.isNotEmpty ? name : 'Patient #$pid',
          amountPaid: 0,
          amountDue: 0,
          isPaid: false,
          subtitle: '${pt['phone'] ?? 'No phone'} • No payments recorded yet',
          rawPatient: pt,
        ),
      );
    }

    final filtered = rows.where((r) {
      if (_patientPaymentFilter == 'Paid' && !r.isPaid) return false;
      if (_patientPaymentFilter == 'Unpaid' && r.isPaid) return false;
      if (_search.isEmpty) return true;
      return r.patientName.toLowerCase().contains(_search.toLowerCase()) ||
          r.subtitle.toLowerCase().contains(_search.toLowerCase());
    }).toList();

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(
        parent: BouncingScrollPhysics(),
      ),
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 96),
      children: [
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: _FinanceTile(
                  label: 'Paid Patients (${paidPatientIds.length})',
                  value: _formatMoney(displayCollected),
                  color: AppTheme.successColor,
                  icon: Icons.check_circle_outline_rounded,
                  pureDark: pureDark,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _FinanceTile(
                  label: 'Unpaid (${unpaidPatientIds.length})',
                  value: _formatMoney(displayPending),
                  color: AppTheme.warningColor,
                  icon: Icons.pending_actions_rounded,
                  pureDark: pureDark,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        _buildSearchField(
          context,
          hintText: 'Search patient, payment mode, or status...',
          isDark: isDark,
          pureDark: pureDark,
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                physics: const BouncingScrollPhysics(),
                child: Row(
                  children: ['All', 'Paid', 'Unpaid'].map((filter) {
                    return Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: FilterChip(
                        label: Text(
                          filter,
                          style: const TextStyle(fontSize: 12),
                        ),
                        selected: _patientPaymentFilter == filter,
                        visualDensity: VisualDensity.compact,
                        onSelected: (_) {
                          HapticUtils.selection();
                          setState(() => _patientPaymentFilter = filter);
                        },
                      ),
                    );
                  }).toList(),
                ),
              ),
            ),
            const SizedBox(width: 8),
            Text(
              '${filtered.length} ${filtered.length == 1 ? 'record' : 'records'}',
              style: theme.textTheme.labelSmall?.copyWith(
                color: scheme.onSurfaceVariant,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        if (filtered.isEmpty)
          const Padding(
            padding: EdgeInsets.only(top: 32),
            child: HospitalEmptyState(
              icon: Icons.receipt_long_outlined,
              title: 'No matching patient payment records found',
              subtitle: 'Try adjusting your filter or search query.',
            ),
          )
        else
          ...filtered.map((row) {
            final statusColor = row.isPaid
                ? AppTheme.successColor
                : AppTheme.warningColor;
            return Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Material(
                color: cardSurface,
                borderRadius: BorderRadius.circular(16),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: () {
                    if (row.rawPayment != null) {
                      _openPaymentDetail(row.rawPayment!);
                    } else if (row.rawPatient != null) {
                      HapticUtils.light();
                      Get.to(
                        () =>
                            AdminPatientDetailScreen(patient: row.rawPatient!),
                      );
                    }
                  },
                  child: Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: cardBorder),
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            color: statusColor.withValues(
                              alpha: isDark ? 0.18 : 0.12,
                            ),
                            borderRadius: BorderRadius.circular(11),
                          ),
                          child: Icon(
                            row.isPaid
                                ? Icons.check_circle_outline_rounded
                                : Icons.pending_actions_rounded,
                            size: 20,
                            color: statusColor,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                row.patientName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.titleSmall?.copyWith(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                row.subtitle,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: scheme.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 10),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text(
                              row.amountDue > 0.01
                                  ? 'Due ${_formatMoney(row.amountDue)}'
                                  : _formatMoney(row.amountPaid),
                              style: TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 13.5,
                                color: statusColor,
                              ),
                            ),
                            const SizedBox(height: 4),
                            HospitalStatusBadge(
                              label: row.isPaid ? 'Paid' : 'Unpaid',
                            ),
                          ],
                        ),
                        const SizedBox(width: 6),
                        Icon(
                          Icons.chevron_right_rounded,
                          size: 20,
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
    );
  }

  Future<void> _openCollectRazorpayPicker() async {
    var patients = <Map<String, dynamic>>[];
    try {
      final res = await _api.get(ApiEndpoints.getPatientList);
      final body = res.data;
      final raw = body is Map && body['data'] is List
          ? body['data'] as List
          : (body is List ? body : const []);
      patients = raw.whereType<Map>().map(Map<String, dynamic>.from).toList();
    } catch (_) {}

    if (!mounted) return;
    if (patients.isEmpty) {
      Get.snackbar(
        'No Patients Found',
        'Register or select a patient first to collect an online payment.',
        snackPosition: SnackPosition.BOTTOM,
      );
      return;
    }

    var searchQuery = '';
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) {
          final sheetScheme = Theme.of(ctx).colorScheme;
          final filtered = patients.where((pt) {
            final text = pt.values.join(' ').toLowerCase();
            return searchQuery.isEmpty ||
                text.contains(searchQuery.toLowerCase());
          }).toList();
          return SafeArea(
            child: SizedBox(
              height: MediaQuery.of(ctx).size.height * 0.68,
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Select Patient for Payments',
                          style: Theme.of(ctx).textTheme.titleMedium
                              ?.copyWith(fontWeight: FontWeight.w800),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Choose a patient to collect an online Razorpay payment.',
                          style: Theme.of(ctx).textTheme.bodySmall
                              ?.copyWith(color: sheetScheme.onSurfaceVariant),
                        ),
                        const SizedBox(height: 12),
                        TextField(
                          decoration: const InputDecoration(
                            hintText: 'Search patient by name or phone...',
                            prefixIcon: Icon(Icons.search_rounded),
                            isDense: true,
                          ),
                          onChanged: (v) =>
                              setModalState(() => searchQuery = v),
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: ListView.separated(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                      itemCount: filtered.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 8),
                      itemBuilder: (_, idx) {
                        final pt = filtered[idx];
                        final pid = int.tryParse('${pt['id'] ?? 0}') ?? 0;
                        final name =
                            '${pt['first_name'] ?? ''} ${pt['surname'] ?? pt['sur_name'] ?? ''}'
                                .trim();
                        final phone = (pt['phone'] ?? '').toString();
                        final email = (pt['email'] ?? '').toString();
                        return Material(
                          color: sheetScheme.surfaceContainerHighest.withValues(
                            alpha: 0.38,
                          ),
                          borderRadius: BorderRadius.circular(14),
                          clipBehavior: Clip.antiAlias,
                          child: ListTile(
                            leading: CircleAvatar(
                              backgroundColor: sheetScheme.primary.withValues(
                                alpha: 0.14,
                              ),
                              child: Icon(
                                Icons.person_outline_rounded,
                                color: sheetScheme.primary,
                              ),
                            ),
                            title: Text(
                              name.isNotEmpty ? name : 'Patient #$pid',
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            subtitle: Text(
                              phone.isNotEmpty ? phone : 'ID: $pid',
                            ),
                            trailing: const Icon(Icons.chevron_right_rounded),
                            onTap: () {
                              Navigator.of(ctx).pop();
                              RazorpayPaymentSheet.show(
                                context,
                                patientId: pid,
                                patientName: name.isNotEmpty
                                    ? name
                                    : 'Patient #$pid',
                                patientPhone: phone,
                                patientEmail: email,
                                onSuccess: _loadData,
                              );
                            },
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class _PatientPaymentRow {
  const _PatientPaymentRow({
    required this.patientId,
    required this.patientName,
    required this.amountPaid,
    required this.amountDue,
    required this.isPaid,
    required this.subtitle,
    this.rawPayment,
    this.rawPatient,
  });

  final int patientId;
  final String patientName;
  final double amountPaid;
  final double amountDue;
  final bool isPaid;
  final String subtitle;
  final Map<String, dynamic>? rawPayment;
  final Map<String, dynamic>? rawPatient;
}

class _FinanceTile extends StatelessWidget {
  const _FinanceTile({
    required this.label,
    required this.value,
    required this.color,
    required this.icon,
    required this.pureDark,
  });

  final String label;
  final String value;
  final Color color;
  final IconData icon;
  final bool pureDark;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;

    return Container(
      padding: const EdgeInsets.fromLTRB(11, 10, 11, 11),
      decoration: BoxDecoration(
        color: pureDark ? AppTheme.pureDarkContainerHigh : scheme.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: pureDark
              ? AppTheme.pureDarkBorderColor
              : scheme.outlineVariant,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Row(
            children: [
              Container(
                width: 20,
                height: 3,
                decoration: BoxDecoration(
                  color: color,
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
              const Spacer(),
              Icon(icon, size: 15, color: color),
            ],
          ),
          const SizedBox(height: 8),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              maxLines: 1,
              style: TextStyle(
                color: isDark ? Color.lerp(color, Colors.white, 0.2) : color,
                fontSize: 16,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.labelSmall?.copyWith(
              fontWeight: FontWeight.w600,
              color: scheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

class _ChartLegendPill extends StatelessWidget {
  const _ChartLegendPill({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        DecoratedBox(
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          child: const SizedBox(width: 8, height: 8),
        ),
        const SizedBox(width: 5),
        Text(
          label,
          style: Theme.of(context).textTheme.labelSmall?.copyWith(
            fontWeight: FontWeight.w600,
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}

class _StatementPill extends StatelessWidget {
  const _StatementPill({
    required this.label,
    required this.value,
    required this.color,
    required this.isDark,
  });

  final String label;
  final String value;
  final Color color;
  final bool isDark;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: color.withValues(alpha: isDark ? 0.14 : 0.08),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: color.withValues(alpha: isDark ? 0.28 : 0.18),
        ),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(width: 6),
          Flexible(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                value,
                style: TextStyle(
                  color: isDark ? Color.lerp(color, Colors.white, 0.2) : color,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
