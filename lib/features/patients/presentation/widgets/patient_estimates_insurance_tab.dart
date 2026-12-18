import 'package:dio/dio.dart' show Options;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';

import '../../../../core/constants/api_endpoints.dart';
import '../../../../core/controllers/theme_controller.dart';
import '../../../../core/services/dio_service.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../shared/widgets/hospital_ui.dart';

class PatientEstimatesInsuranceTab extends StatefulWidget {
  const PatientEstimatesInsuranceTab({
    super.key,
    required this.patientId,
    required this.patientName,
    this.canManageBilling = false,
    this.canApproveEstimate = true,
  });

  final dynamic patientId;
  final String patientName;
  final bool canManageBilling;
  final bool canApproveEstimate;

  @override
  State<PatientEstimatesInsuranceTab> createState() =>
      _PatientEstimatesInsuranceTabState();
}

class _PatientEstimatesInsuranceTabState
    extends State<PatientEstimatesInsuranceTab> {
  final ApiServices _api = Get.find<ApiServices>();
  bool _loading = true;
  List<Map<String, dynamic>> _estimates = [];
  List<Map<String, dynamic>> _policies = [];
  List<Map<String, dynamic>> _claims = [];
  List<Map<String, dynamic>> _emiPlans = [];

  @override
  void initState() {
    super.initState();
    _loadAll();
  }

  Future<void> _loadAll() async {
    setState(() => _loading = true);
    final pid = widget.patientId?.toString() ?? '';
    try {
      final results = await Future.wait<dynamic>([
        _api.get(
          ApiEndpoints.treatmentEstimates,
          queryParameters: {'patient_id': pid},
          options: Options(extra: const {'suppressErrorPage': true}),
        ),
        _api.get(
          ApiEndpoints.insuranceEmiOverview,
          queryParameters: {'patient_id': pid},
          options: Options(extra: const {'suppressErrorPage': true}),
        ),
      ]);

      if (!mounted) return;
      final estBody = results[0].data;
      final insBody = results[1].data;

      setState(() {
        _estimates = (estBody is Map && estBody['data'] is List)
            ? (estBody['data'] as List)
                  .whereType<Map>()
                  .map(Map<String, dynamic>.from)
                  .toList()
            : [];
        if (insBody is Map && insBody['data'] is Map) {
          final d = insBody['data'] as Map;
          _policies = ((d['policies'] as List?) ?? [])
              .whereType<Map>()
              .map(Map<String, dynamic>.from)
              .toList();
          _claims = ((d['claims'] as List?) ?? [])
              .whereType<Map>()
              .map(Map<String, dynamic>.from)
              .toList();
          _emiPlans = ((d['emi_plans'] as List?) ?? [])
              .whereType<Map>()
              .map(Map<String, dynamic>.from)
              .toList();
        }
      });
    } catch (_) {}
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _approveEstimate(Map<String, dynamic> est) async {
    final token = (est['share_token'] ?? '').toString();
    if (token.isEmpty) return;

    final res = await _api.post(
      '${ApiEndpoints.publicEstimate}/$token/approve',
      data: {'decision': 'approved', 'approved_by_name': widget.patientName},
    );
    if (res.statusCode != null && res.statusCode! < 300) {
      await _loadAll();
      Get.snackbar(
        'Approved',
        'Treatment estimate approved.',
        snackPosition: SnackPosition.BOTTOM,
      );
    }
  }

  Future<void> _payInstallment(int installmentId) async {
    final res = await _api.post(
      ApiEndpoints.payEmiInstallment,
      data: {'installment_id': installmentId, 'payment_mode': 'cash'},
    );
    if (res.statusCode != null && res.statusCode! < 300) {
      await _loadAll();
      Get.snackbar(
        'EMI Paid',
        'Installment marked as paid.',
        snackPosition: SnackPosition.BOTTOM,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Center(child: CircularProgressIndicator());

    final scheme = Theme.of(context).colorScheme;
    final pureDark =
        (Get.isRegistered<ThemeController>() &&
            Get.find<ThemeController>().isPureDark) ||
        Theme.of(context).scaffoldBackgroundColor ==
            AppTheme.pureDarkBackgroundColor;
    final cardColor = pureDark ? AppTheme.pureDarkSurfaceColor : scheme.surface;
    final borderColor = pureDark
        ? AppTheme.pureDarkBorderColor
        : scheme.outlineVariant;

    return RefreshIndicator(
      color: scheme.primary,
      onRefresh: _loadAll,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
        children: [
          const HospitalSectionHeader(
            title: 'Treatment Cost Estimates',
            subtitle: 'Transparent care quotes & online approval',
          ),
          const SizedBox(height: 10),
          if (_estimates.isEmpty)
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: cardColor,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: borderColor),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.request_quote_outlined,
                    color: scheme.onSurfaceVariant,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'No treatment cost estimates created yet.',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ),
                ],
              ),
            )
          else
            ..._estimates.map((est) {
              final status = '${est['status'] ?? 'sent'}';
              final token = '${est['share_token'] ?? ''}';
              return Container(
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.all(15),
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
                            '${est['title'] ?? 'Estimate'}',
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 15,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        HospitalStatusBadge(label: status.toUpperCase()),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(() {
                      final base =
                          '${est['estimate_number']} • Total: ${est['currency_code']} ${est['total_amount']}';
                      final taxAmt =
                          double.tryParse('${est['tax_amount'] ?? 0}') ?? 0;
                      final taxMode = (est['tax_mode'] ?? 'inclusive')
                          .toString();
                      final modeLabel = taxMode == 'exclusive'
                          ? 'Excl. GST'
                          : 'Incl. GST';
                      if (taxAmt <= 0) {
                        return '$base • 0% Exempt (SAC 9993) · $modeLabel';
                      }
                      final cgst =
                          double.tryParse(
                            '${est['cgst_amount'] ?? taxAmt / 2}',
                          ) ??
                          (taxAmt / 2);
                      final sgst =
                          double.tryParse(
                            '${est['sgst_amount'] ?? taxAmt - cgst}',
                          ) ??
                          (taxAmt - cgst);
                      return '$base ($modeLabel • CGST ${cgst.toStringAsFixed(2)} + SGST ${sgst.toStringAsFixed(2)})';
                    }(), style: Theme.of(context).textTheme.bodySmall),
                    if (token.isNotEmpty ||
                        (widget.canApproveEstimate &&
                            status != 'approved')) ...[
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          if (token.isNotEmpty)
                            OutlinedButton.icon(
                              onPressed: () {
                                Clipboard.setData(
                                  ClipboardData(
                                    text:
                                        'https://witte.macincode.com/estimate/$token',
                                  ),
                                );
                                Get.snackbar(
                                  'Copied',
                                  'Approval link copied to clipboard.',
                                  snackPosition: SnackPosition.BOTTOM,
                                );
                              },
                              icon: const Icon(Icons.copy, size: 15),
                              label: const Text('Copy Link'),
                            ),
                          if (widget.canApproveEstimate && status != 'approved')
                            FilledButton.icon(
                              onPressed: () => _approveEstimate(est),
                              icon: const Icon(
                                Icons.check_circle_outline,
                                size: 15,
                              ),
                              label: const Text('Approve Plan'),
                            ),
                        ],
                      ),
                    ],
                  ],
                ),
              );
            }),
          const SizedBox(height: 18),
          const HospitalSectionHeader(
            title: 'Insurance Policies & Claims',
            subtitle: 'Linked coverage and claim statuses',
          ),
          const SizedBox(height: 10),
          if (_policies.isEmpty && _claims.isEmpty)
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: cardColor,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: borderColor),
              ),
              child: Row(
                children: [
                  Icon(Icons.shield_outlined, color: scheme.onSurfaceVariant),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'No insurance policies or claims linked.',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ),
                ],
              ),
            )
          else ...[
            ..._policies.map(
              (pol) => Container(
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: cardColor,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: borderColor),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        color: scheme.primary.withValues(
                          alpha: pureDark ? 0.22 : 0.12,
                        ),
                        borderRadius: BorderRadius.circular(11),
                      ),
                      child: Icon(
                        Icons.shield_outlined,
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
                            '${pol['payer_name'] ?? 'Insurance Payer'}',
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Policy #${pol['policy_number']} • Co-pay ${pol['copay_pct']}%',
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            ..._claims.map(
              (c) => Container(
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: cardColor,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: borderColor),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        color: AppTheme.tealAccent.withValues(
                          alpha: pureDark ? 0.22 : 0.12,
                        ),
                        borderRadius: BorderRadius.circular(11),
                      ),
                      child: const Icon(
                        Icons.assignment_turned_in_outlined,
                        color: AppTheme.tealAccent,
                        size: 20,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${c['claim_number']} • ${c['payer_name'] ?? ''}',
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Billed: ${c['total_billed']} (Insurer: ${c['insurer_share']} / Co-pay: ${c['patient_share']})',
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    HospitalStatusBadge(
                      label: '${c['status']}'.toUpperCase(),
                    ),
                  ],
                ),
              ),
            ),
          ],
          const SizedBox(height: 18),
          const HospitalSectionHeader(
            title: 'EMI Installment Plans',
            subtitle: 'Scheduled care payment installments',
          ),
          const SizedBox(height: 10),
          if (_emiPlans.isEmpty)
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: cardColor,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: borderColor),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.calendar_view_month_rounded,
                    color: scheme.onSurfaceVariant,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'No EMI installment plans active.',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ),
                ],
              ),
            )
          else
            ..._emiPlans.map((plan) {
              final installments = (plan['installments'] as List?) ?? [];
              return Container(
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.all(15),
                decoration: BoxDecoration(
                  color: cardColor,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: borderColor),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${plan['plan_title']}',
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 15,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Total: ${plan['total_amount']} • ${plan['installment_count']} installments (${plan['frequency']})',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    Divider(
                      height: 18,
                      color: borderColor.withValues(alpha: 0.7),
                    ),
                    ...installments.whereType<Map>().map((inst) {
                      final paid = inst['status'] == 'paid';
                      final instId = int.tryParse('${inst['id']}') ?? 0;
                      return ListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        title: Text(
                          'Installment #${inst['installment_no']} • ${inst['due_date']}',
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                        subtitle: Text('Amount: ${inst['amount']}'),
                        trailing: paid
                            ? const HospitalStatusBadge(
                                label: 'PAID',
                                color: AppTheme.successColor,
                              )
                            : (widget.canManageBilling && instId > 0
                                  ? FilledButton(
                                      onPressed: () => _payInstallment(instId),
                                      child: const Text('Pay'),
                                    )
                                  : const HospitalStatusBadge(
                                      label: 'PENDING',
                                      color: AppTheme.warningColor,
                                    )),
                      );
                    }),
                  ],
                ),
              );
            }),
        ],
      ),
    );
  }
}
