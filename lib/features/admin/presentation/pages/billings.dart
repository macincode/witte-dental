import 'dart:convert';

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:witte_dental_pms/core/constants/api_endpoints.dart';
import 'package:witte_dental_pms/core/constants/app_constants.dart';
import 'package:witte_dental_pms/core/services/dio_service.dart';
import 'package:witte_dental_pms/core/theme/app_theme.dart';
import 'package:witte_dental_pms/features/admin/presentation/pages/admin_patient_detail_screen.dart';
import 'package:witte_dental_pms/features/payments/razorpay_payment_helper.dart';
import 'package:witte_dental_pms/features/shared/widgets/admin_bottom_nav.dart';
import 'package:witte_dental_pms/features/shared/widgets/hospital_ui.dart';
import 'package:witte_dental_pms/features/shared/widgets/role_based_drawer.dart';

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
    final income = _rowIncome(item);
    final expense = _rowExpense(item);
    final net = income - expense;

    HospitalDetailSheet.show(
      context,
      title: 'Monthly Statement (${item['date'] ?? 'N/A'})',
      subtitle: 'Net Balance: ₹${net.toStringAsFixed(0)}',
      badge: net >= 0 ? 'Active' : 'Pending',
      icon: Icons.account_balance_wallet_rounded,
      fields: [
        HospitalDetailField(
          label: 'Total Revenue',
          value: '₹${income.toStringAsFixed(0)}',
          icon: Icons.trending_up_rounded,
        ),
        HospitalDetailField(
          label: 'Clinic / Pharmacy / Memberships',
          value:
              'Clinic: ₹${item['patient_clinic_income'] ?? 0}  •  Pharmacy: ₹${item['pharmacy_income'] ?? 0}  •  Memberships: ₹${item['membership_income'] ?? 0}',
          icon: Icons.local_hospital_outlined,
        ),
        HospitalDetailField(
          label: 'Total Operating Expenses',
          value: '₹${expense.toStringAsFixed(0)}',
          icon: Icons.trending_down_rounded,
        ),
        HospitalDetailField(
          label: 'Procurement (Pharmacy / Inventory / Lab / Stationery)',
          value:
              'Pharmacy ₹${item['pharmacy_account'] ?? 0} • Inv ₹${item['inventory_accounts'] ?? 0} • Lab ₹${item['lab_accounts'] ?? 0} • Stat ₹${item['stationery_accounts'] ?? 0}',
          icon: Icons.receipt_outlined,
        ),
        HospitalDetailField(
          label: 'Payroll (Doctors / Staff / Consultants)',
          value:
              'Doctors ₹${item['doctor_salary'] ?? 0} • Staff ₹${item['staff_salary'] ?? 0} • Consultants ₹${item['consultant_payment'] ?? 0}',
          icon: Icons.groups_outlined,
        ),
      ],
    );
  }

  void _openPaymentDetail(Map<String, dynamic> p) {
    final patientName =
        (p['patient_name'] ??
                p['first_name'] ??
                'Patient #${p['patient_id'] ?? ''}')
            .toString();
    final amt = (p['paid_amt'] ?? p['amount'] ?? p['total_amt'] ?? 0)
        .toString();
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
          value: '₹$amt',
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
              'Total: ₹${p['total_amt'] ?? p['total_pay_amt'] ?? amt} • Balance: ₹${p['balance'] ?? 0}',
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
      drawer: const RoleBasedDrawer(),
      bottomNavigationBar: AdminBottomNavBar.forCurrentUser(),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _openCollectRazorpayPicker,
        icon: const Icon(Icons.credit_card_rounded),
        label: const Text('Payments'),
      ),
      appBar: AppBar(
        leadingWidth: AppLogoDrawerButton.barLeadingWidth,
        titleSpacing: AppLogoDrawerButton.barTitleSpacing,
        leading: AppLogoDrawerButton.auto(context),
        title: const Text('Accounts & Billings'),
        actions: [
          IconButton(
            tooltip: 'Payroll & Payslips',
            icon: const Icon(Icons.receipt_long_rounded),
            onPressed: () => Get.toNamed(AppConstants.payslipRoute),
          ),
          const HospitalThemeAction(),
          IconButton(
            icon: const Icon(Icons.refresh_rounded),
            onPressed: _loadData,
          ),
        ],
      ),
      body: Column(
        children: [
          if (!_loading) ...[
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 2),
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
                          onSelected: (_) {
                            setState(() => _rangePreset = opt.$1);
                            _loadRangeSummaryOnly();
                          },
                        ),
                      );
                    }).toList(),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 6, 16, 4),
              child: Row(
                children: [
                  Expanded(
                    child: _FinanceTile(
                      label: 'Total Income',
                      value: '₹${totalIncome.toStringAsFixed(0)}',
                      color: AppTheme.successColor,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _FinanceTile(
                      label: 'Total Expense',
                      value: '₹${totalExpense.toStringAsFixed(0)}',
                      color: AppTheme.errorColor,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _FinanceTile(
                      label: 'Net Balance',
                      value:
                          '₹${(totalIncome - totalExpense).toStringAsFixed(0)}',
                      color: Theme.of(context).colorScheme.primary,
                    ),
                  ),
                ],
              ),
            ),
          ],
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Row(
              children: List.generate(_options.length, (index) {
                return Padding(
                  padding: const EdgeInsets.only(right: 10),
                  child: ChoiceChip(
                    label: Text(_options[index]),
                    selected: _selectedIndex == index,
                    onSelected: (_) => setState(() => _selectedIndex = index),
                  ),
                );
              }),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: HospitalSearchField(
              hintText: 'Search by month, patient, or status...',
              onChanged: (v) => setState(() => _search = v),
            ),
          ),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : RefreshIndicator(
                    onRefresh: _loadData,
                    child: _selectedIndex == 0
                        ? _buildAccountsList()
                        : _buildPaymentsList(),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildAccountsList() {
    final items = _accountsSummary.where((row) {
      final date = (row['date'] ?? '').toString().toLowerCase();
      return _search.isEmpty || date.contains(_search.toLowerCase());
    }).toList();

    if (items.isEmpty) {
      return const HospitalEmptyState(
        icon: Icons.account_balance_wallet_outlined,
        title: 'No accounting summary records found',
      );
    }

    final chartRows = items.take(6).toList().reversed.toList();
    double maxVal = 100;
    for (final r in chartRows) {
      final m = Map<String, dynamic>.from(r as Map);
      final inc = _rowIncome(m);
      final exp = _rowExpense(m);
      if (inc > maxVal) maxVal = inc;
      if (exp > maxVal) maxVal = exp;
    }

    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
      itemCount: items.length + (chartRows.isNotEmpty ? 1 : 0),
      itemBuilder: (context, idx) {
        if (chartRows.isNotEmpty && idx == 0) {
          return Card(
            margin: const EdgeInsets.only(bottom: 12),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 14, 14, 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Monthly Income vs Expense',
                        style: Theme.of(context).textTheme.titleSmall
                            ?.copyWith(fontWeight: FontWeight.w700),
                      ),
                      const Text(
                        'Green: Income • Red: Expense',
                        style: TextStyle(fontSize: 10, color: Colors.grey),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    height: 145,
                    child: BarChart(
                      BarChartData(
                        maxY: maxVal * 1.15,
                        gridData: const FlGridData(show: false),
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
                                    style: const TextStyle(fontSize: 10),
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
                                width: 10,
                                borderRadius: BorderRadius.circular(3),
                              ),
                              BarChartRodData(
                                toY: _rowExpense(row),
                                color: AppTheme.errorColor,
                                width: 10,
                                borderRadius: BorderRadius.circular(3),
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
          );
        }

        final item = Map<String, dynamic>.from(
          items[idx - (chartRows.isNotEmpty ? 1 : 0)] as Map,
        );
        final income = _rowIncome(item);
        final expense = _rowExpense(item);

        return Card(
          margin: const EdgeInsets.only(bottom: 10),
          child: InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: () => _openAccountDetail(item),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Month: ${item['date'] ?? 'N/A'}',
                          style: Theme.of(context).textTheme.titleSmall,
                        ),
                      ),
                      const Icon(Icons.chevron_right_rounded),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Income: ₹${income.toStringAsFixed(0)}',
                        style: const TextStyle(
                          color: AppTheme.successColor,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      Text(
                        'Expense: ₹${expense.toStringAsFixed(0)}',
                        style: const TextStyle(
                          color: AppTheme.errorColor,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Clinic: ₹${item['patient_clinic_income'] ?? 0} • Pharmacy: ₹${item['pharmacy_income'] ?? 0} • Mem: ₹${item['membership_income'] ?? 0} • Lab: ₹${item['lab_accounts'] ?? 0}',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildPaymentsList() {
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
              'Method: ${_paymentModeLabel(p)} • ${p['created_at'] ?? ''}',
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
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 90),
      children: [
        // Paid vs Unpaid Patient Statistics strip
        Row(
          children: [
            Expanded(
              child: _FinanceTile(
                label: 'Paid Patients (${paidPatientIds.length})',
                value: '₹${displayCollected.toStringAsFixed(0)}',
                color: AppTheme.successColor,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _FinanceTile(
                label: 'Unpaid (${unpaidPatientIds.length})',
                value: '₹${displayPending.toStringAsFixed(0)}',
                color: AppTheme.warningColor,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          children: ['All', 'Paid', 'Unpaid'].map((filter) {
            return Padding(
              padding: const EdgeInsets.only(right: 8),
              child: FilterChip(
                label: Text(filter, style: const TextStyle(fontSize: 12)),
                selected: _patientPaymentFilter == filter,
                onSelected: (_) =>
                    setState(() => _patientPaymentFilter = filter),
              ),
            );
          }).toList(),
        ),
        const SizedBox(height: 6),
        if (filtered.isEmpty)
          const Padding(
            padding: EdgeInsets.only(top: 32),
            child: HospitalEmptyState(
              icon: Icons.receipt_long_outlined,
              title: 'No matching patient payment records found',
            ),
          )
        else
          ...filtered.map((row) {
            return Card(
              margin: const EdgeInsets.only(bottom: 10),
              child: ListTile(
                onTap: () {
                  if (row.rawPayment != null) {
                    _openPaymentDetail(row.rawPayment!);
                  } else if (row.rawPatient != null) {
                    Get.to(
                      () => AdminPatientDetailScreen(patient: row.rawPatient!),
                    );
                  }
                },
                leading: CircleAvatar(
                  backgroundColor:
                      (row.isPaid
                              ? AppTheme.successColor
                              : AppTheme.warningColor)
                          .withValues(alpha: 0.14),
                  child: Icon(
                    row.isPaid
                        ? Icons.check_circle_outline_rounded
                        : Icons.pending_actions_rounded,
                    color: row.isPaid
                        ? AppTheme.successColor
                        : AppTheme.warningColor,
                  ),
                ),
                title: Text(
                  row.patientName,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                subtitle: Text(
                  row.subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                trailing: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      row.amountDue > 0.01
                          ? 'Due ₹${row.amountDue.round()}'
                          : '₹${row.amountPaid.round()}',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: row.isPaid
                            ? AppTheme.successColor
                            : AppTheme.warningColor,
                      ),
                    ),
                    const SizedBox(height: 2),
                    HospitalStatusBadge(label: row.isPaid ? 'Paid' : 'Unpaid'),
                  ],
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
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Select Patient for Payments',
                          style: Theme.of(ctx).textTheme.titleMedium
                              ?.copyWith(fontWeight: FontWeight.w700),
                        ),
                        const SizedBox(height: 10),
                        TextField(
                          decoration: const InputDecoration(
                            hintText: 'Search patient by name or phone...',
                            prefixIcon: Icon(Icons.search_rounded),
                          ),
                          onChanged: (v) =>
                              setModalState(() => searchQuery = v),
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: ListView.builder(
                      itemCount: filtered.length,
                      itemBuilder: (_, idx) {
                        final pt = filtered[idx];
                        final pid = int.tryParse('${pt['id'] ?? 0}') ?? 0;
                        final name =
                            '${pt['first_name'] ?? ''} ${pt['surname'] ?? pt['sur_name'] ?? ''}'
                                .trim();
                        final phone = (pt['phone'] ?? '').toString();
                        final email = (pt['email'] ?? '').toString();
                        return ListTile(
                          leading: const CircleAvatar(
                            child: Icon(Icons.person_outline_rounded),
                          ),
                          title: Text(name.isNotEmpty ? name : 'Patient #$pid'),
                          subtitle: Text(phone.isNotEmpty ? phone : 'ID: $pid'),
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
  });

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: color,
                fontSize: 15,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.labelSmall,
            ),
          ],
        ),
      ),
    );
  }
}
