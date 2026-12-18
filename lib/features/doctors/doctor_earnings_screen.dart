import 'package:dio/dio.dart' show Options;
// import 'package:flutter/foundation.dart' show debugPrint;
import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../core/constants/api_endpoints.dart';
import '../../core/constants/app_constants.dart';
import '../../core/services/dio_service.dart';
import '../auth/presentation/controllers/auth_controller.dart';
import '../shared/widgets/hospital_ui.dart';
import '../shared/widgets/role_based_drawer.dart';
import '../shared/widgets/theme_aware_app_bar.dart';

class DoctorEarningsScreen extends StatefulWidget {
  const DoctorEarningsScreen({
    super.key,
    this.embedded = false,
    this.onOpenDrawer,
  });

  final bool embedded;
  final VoidCallback? onOpenDrawer;

  @override
  State<DoctorEarningsScreen> createState() => _DoctorEarningsScreenState();
}

class _DoctorEarningsScreenState extends State<DoctorEarningsScreen> {
  final ApiServices _api = Get.find<ApiServices>();
  final AuthController _auth = Get.find<AuthController>();

  bool _isLoading = true;
  num _totalEarning = 0;
  List<Map<String, dynamic>> _entries = [];
  String? _message;

  @override
  void initState() {
    super.initState();
    _loadEarnings();
  }

  Future<void> _loadEarnings() async {
    setState(() {
      _isLoading = true;
      _message = null;
    });
    try {
      final user = _auth.currentUser;
      final response = await _api.post(
        ApiEndpoints.doctorEarning,
        data: {'id': user?.id},
        options: Options(extra: const {'suppressErrorPage': true}),
      );
      final body = response.data;
      if (body is Map && body['status'] == true && body['data'] is Map) {
        final data = body['data'] as Map;
        final totalRaw = data['total_earning'] ?? 0;
        final listRaw = data['doctor_earning'] ?? [];
        if (mounted) {
          setState(() {
            _totalEarning = num.tryParse(totalRaw.toString()) ?? 0;
            _entries = listRaw is List
                ? listRaw
                      .whereType<Map>()
                      .map(Map<String, dynamic>.from)
                      .toList()
                : [];
          });
        }
      } else {
        if (mounted) {
          setState(() {
            _entries = [];
            _totalEarning = 0;
            _message = body is Map && body['message'] != null
                ? body['message'].toString()
                : 'No earning records found.';
          });
        }
      }
    } catch (e) {
      debugPrint('Failed to fetch doctor earnings: $e');
      if (mounted) {
        setState(
          () => _message =
              'Earnings couldn’t be loaded. Pull down or tap to try again.',
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      drawer: widget.embedded ? null : const RoleBasedDrawer(),
      appBar: AppBar(
        leadingWidth: AppLogoDrawerButton.barLeadingWidth,
        titleSpacing: AppLogoDrawerButton.barTitleSpacing,
        leading: widget.embedded
            ? AppLogoDrawerButton(onPressed: widget.onOpenDrawer)
            : AppLogoDrawerButton.auto(context),
        title: const Text('My Earnings'),
        actions: [
          IconButton(
            tooltip: 'View Payslip PDF',
            icon: const Icon(Icons.receipt_long_rounded),
            onPressed: () => Get.toNamed(AppConstants.payslipRoute),
          ),
          if (widget.embedded) ...[
            const AppBarNotificationButton(),
            const SizedBox(width: 12),
          ],
          // Preserved Refresh action for reuse:
          // IconButton(icon: const Icon(Icons.refresh), onPressed: _loadEarnings),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _loadEarnings,
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  Card(
                    color: scheme.primaryContainer,
                    child: Padding(
                      padding: const EdgeInsets.all(18),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Total Doctor Earnings',
                            style: TextStyle(color: scheme.onPrimaryContainer),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            '₹$_totalEarning',
                            style: Theme.of(context).textTheme.headlineMedium
                                ?.copyWith(
                                  fontWeight: FontWeight.bold,
                                  color: scheme.onPrimaryContainer,
                                ),
                          ),
                          const SizedBox(height: 12),
                          FilledButton.tonalIcon(
                            onPressed: () =>
                                Get.toNamed(AppConstants.payslipRoute),
                            icon: const Icon(
                              Icons.picture_as_pdf_rounded,
                              size: 18,
                            ),
                            label: const Text('View & Download Payslip'),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  if (_entries.isEmpty)
                    Center(
                      child: Padding(
                        padding: const EdgeInsets.only(top: 40),
                        child: Column(
                          children: [
                            Text(
                              _message ?? 'No earning entries yet.',
                              textAlign: TextAlign.center,
                            ),
                            if (_message != null) ...[
                              const SizedBox(height: 8),
                              TextButton.icon(
                                onPressed: _loadEarnings,
                                icon: const Icon(Icons.refresh_rounded),
                                label: const Text('Try again'),
                              ),
                            ],
                          ],
                        ),
                      ),
                    )
                  else
                    ..._entries.map((item) {
                      final treatment =
                          (item['treatment_method'] ??
                                  item['treatment_procedure'] ??
                                  item['treatment_name'] ??
                                  'Treatment')
                              .toString();
                      final patient = (item['patient_name'] ?? 'Patient')
                          .toString();
                      final date = (item['appointment_date'] ?? '').toString();
                      final doctorPrice = (item['doctor_price'] ?? 0)
                          .toString();

                      return Card(
                        child: ListTile(
                          onTap: () => HospitalDetailSheet.show(
                            context,
                            title: treatment,
                            subtitle: 'Patient: $patient',
                            badge: '₹$doctorPrice',
                            icon: Icons.monetization_on_rounded,
                            fields: [
                              HospitalDetailField(
                                label: 'Procedure / Method',
                                value:
                                    '${item['treatment_procedure'] ?? ''} • ${item['treatment_method'] ?? ''}',
                                icon: Icons.medical_services_outlined,
                              ),
                              HospitalDetailField(
                                label: 'Method Price / Doctor Share',
                                value:
                                    'Method: ₹${item['method_price'] ?? 0} • Share: ₹$doctorPrice',
                                icon: Icons.payments_outlined,
                              ),
                              HospitalDetailField(
                                label: 'Appointment Date & Time',
                                value:
                                    '$date ${item['appointment_time'] ?? ''}',
                                icon: Icons.schedule_rounded,
                              ),
                            ],
                          ),
                          leading: const CircleAvatar(
                            child: Icon(Icons.medical_services_outlined),
                          ),
                          title: Text(
                            treatment,
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                          subtitle: Text('$patient • $date'),
                          trailing: Text(
                            '₹$doctorPrice',
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 15,
                            ),
                          ),
                        ),
                      );
                    }),
                ],
              ),
            ),
    );
  }
}
