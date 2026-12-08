import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:witte_dental_pms/core/constants/api_endpoints.dart';
import 'package:witte_dental_pms/core/constants/app_constants.dart';
import 'package:witte_dental_pms/core/services/dio_service.dart';
import 'package:witte_dental_pms/core/theme/app_theme.dart';
import 'package:witte_dental_pms/features/payments/razorpay_payment_helper.dart';
import 'package:witte_dental_pms/features/shared/widgets/admin_bottom_nav.dart';
import 'package:witte_dental_pms/features/shared/widgets/hospital_ui.dart';
import 'package:witte_dental_pms/features/shared/widgets/role_based_drawer.dart';

class BillingScreen extends StatefulWidget {
  const BillingScreen({super.key});

  @override
  State<BillingScreen> createState() => _BillingScreenState();
}

class _BillingScreenState extends State<BillingScreen> {
  final ApiServices _api = Get.find<ApiServices>();
  int _selectedIndex = 0;
  bool _loading = true;
  String _search = '';

  List<dynamic> _accountsSummary = [];
  List<dynamic> _payments = [];

  final List<String> _options = const ['Accounts Summary', 'Patient Payments'];

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    setState(() => _loading = true);
    try {
      final now = DateTime.now();
      final fromDate = DateTime(
        now.year,
        now.month - 5,
        1,
      ).toIso8601String().split('T').first;
      final toDate = now.toIso8601String().split('T').first;

      final results = await Future.wait([
        _api.post(
          ApiEndpoints.getAccountsList,
          data: {'from_date': fromDate, 'to_date': toDate},
        ),
        _api.get(ApiEndpoints.paymentList),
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
      _num(item['patient_clinic_income']) + _num(item['pharmacy_income']);

  double _rowExpense(Map<String, dynamic> item) =>
      _num(item['pharmacy_account']) +
      _num(item['inventory_accounts']) +
      _num(item['lab_accounts']) +
      _num(item['stationery_accounts']) +
      _num(item['staff_salary']) +
      _num(item['doctor_salary']) +
      _num(item['consultant_payment']);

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
          label: 'Clinic Income / Pharmacy Income',
          value:
              'Clinic: ₹${item['patient_clinic_income'] ?? 0}  •  Pharmacy: ₹${item['pharmacy_income'] ?? 0}',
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
          value: (p['payment_mode'] ?? p['payment_type'] ?? 'N/A').toString(),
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
    for (final raw in _accountsSummary) {
      if (raw is Map) {
        final m = Map<String, dynamic>.from(raw);
        totalIncome += _rowIncome(m);
        totalExpense += _rowExpense(m);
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
          if (!_loading)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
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

    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
      itemCount: items.length,
      itemBuilder: (context, idx) {
        final item = Map<String, dynamic>.from(items[idx] as Map);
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
                    'Clinic: ₹${item['patient_clinic_income'] ?? 0} • Pharmacy: ₹${item['pharmacy_income'] ?? 0} • Lab: ₹${item['lab_accounts'] ?? 0}',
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
    final items = _payments.where((p) {
      final text = p.toString().toLowerCase();
      return _search.isEmpty || text.contains(_search.toLowerCase());
    }).toList();

    if (items.isEmpty) {
      return const HospitalEmptyState(
        icon: Icons.receipt_long_outlined,
        title: 'No payment records found',
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
      itemCount: items.length,
      itemBuilder: (context, idx) {
        final p = Map<String, dynamic>.from(items[idx] as Map);
        final patientName =
            (p['patient_name'] ??
                    p['first_name'] ??
                    'Patient #${p['patient_id'] ?? ''}')
                .toString();
        return Card(
          margin: const EdgeInsets.only(bottom: 10),
          child: ListTile(
            onTap: () => _openPaymentDetail(p),
            leading: CircleAvatar(
              backgroundColor: Theme.of(context).colorScheme.primary
                  .withValues(alpha: 0.12),
              child: Icon(
                Icons.receipt_long_rounded,
                color: Theme.of(context).colorScheme.primary,
              ),
            ),
            title: Text(
              patientName,
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
            subtitle: Text(
              'Method: ${p['payment_mode'] ?? p['payment_type'] ?? 'N/A'} • ${p['created_at'] ?? ''}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            trailing: Text(
              '₹${p['paid_amt'] ?? p['amount'] ?? p['total_amt'] ?? 0}',
              style: const TextStyle(
                fontWeight: FontWeight.bold,
                color: AppTheme.successColor,
              ),
            ),
          ),
        );
      },
    );
  }

  Future<void> _openCollectRazorpayPicker() async {
    List<Map<String, dynamic>> patients = [];
    try {
      final res = await _api.get(ApiEndpoints.getPatientList);
      final body = res.data;
      final raw = body is Map && body['data'] is List
          ? body['data'] as List
          : (body is List ? body : const []);
      patients = raw
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList();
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
