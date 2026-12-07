import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:witte_dental_pms/core/constants/api_endpoints.dart';
import 'package:witte_dental_pms/core/services/dio_service.dart';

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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Accounts & Billings'),
        actions: [
          IconButton(icon: const Icon(Icons.refresh), onPressed: _loadData),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 10),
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
            padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 6),
            child: TextField(
              onChanged: (v) => setState(() => _search = v),
              decoration: InputDecoration(
                hintText: 'Search by month, patient, or status...',
                prefixIcon: const Icon(Icons.search),
                filled: true,
                fillColor: Theme.of(context).colorScheme.surface,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide.none,
                ),
              ),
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
      return const Center(child: Text('No accounting summary records found'));
    }

    return ListView.builder(
      padding: const EdgeInsets.all(15),
      itemCount: items.length,
      itemBuilder: (context, idx) {
        final item = Map<String, dynamic>.from(items[idx] as Map);
        final income =
            (_num(item['patient_clinic_income']) +
            _num(item['pharmacy_income']));
        final expense =
            _num(item['pharmacy_account']) +
            _num(item['inventory_accounts']) +
            _num(item['lab_accounts']) +
            _num(item['stationery_accounts']) +
            _num(item['staff_salary']) +
            _num(item['doctor_salary']) +
            _num(item['consultant_payment']);

        return Card(
          margin: const EdgeInsets.only(bottom: 10),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Month: ${item['date'] ?? 'N/A'}',
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Income: ₹${income.toStringAsFixed(0)}',
                      style: const TextStyle(
                        color: Colors.green,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Text(
                      'Expense: ₹${expense.toStringAsFixed(0)}',
                      style: const TextStyle(
                        color: Colors.red,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  'Clinic: ₹${item['patient_clinic_income'] ?? 0} • Pharmacy: ₹${item['pharmacy_income'] ?? 0} • Lab: ₹${item['lab_accounts'] ?? 0}',
                  style: TextStyle(fontSize: 12, color: Colors.grey[600]),
                ),
              ],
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
      return const Center(child: Text('No payment records found'));
    }

    return ListView.builder(
      padding: const EdgeInsets.all(15),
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
            leading: const CircleAvatar(child: Icon(Icons.receipt_long)),
            title: Text(patientName),
            subtitle: Text(
              'Method: ${p['payment_mode'] ?? p['payment_type'] ?? 'N/A'} • ${p['created_at'] ?? ''}',
            ),
            trailing: Text(
              '₹${p['paid_amt'] ?? p['amount'] ?? p['total_amt'] ?? 0}',
              style: const TextStyle(
                fontWeight: FontWeight.bold,
                color: Colors.green,
              ),
            ),
          ),
        );
      },
    );
  }

  double _num(dynamic v) => double.tryParse(v?.toString() ?? '0') ?? 0;
}
