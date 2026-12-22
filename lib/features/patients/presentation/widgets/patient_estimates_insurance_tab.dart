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

    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final pureDark =
        (Get.isRegistered<ThemeController>() &&
            Get.find<ThemeController>().isPureDark) ||
        theme.scaffoldBackgroundColor == AppTheme.pureDarkBackgroundColor;
    final cardColor = pureDark ? AppTheme.pureDarkSurfaceColor : scheme.surface;
    final borderColor = pureDark
        ? AppTheme.pureDarkBorderColor
        : scheme.outlineVariant;
    final chevronBg = pureDark
        ? AppTheme.pureDarkContainerHigh
        : scheme.surfaceContainerHighest.withValues(
            alpha: isDark ? 0.45 : 0.55,
          );

    return RefreshIndicator(
      color: scheme.primary,
      onRefresh: _loadAll,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
        children: [
          HospitalSectionHeader(
            title: 'Treatment Cost Estimates (${_estimates.length})',
            subtitle: 'Transparent care quotes & online approval',
          ),
          const SizedBox(height: 10),
          if (_estimates.isEmpty)
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: cardColor,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: borderColor),
              ),
              child: Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: scheme.primary.withValues(
                        alpha: pureDark ? 0.16 : 0.08,
                      ),
                      borderRadius: BorderRadius.circular(11),
                    ),
                    child: Icon(
                      Icons.request_quote_outlined,
                      color: scheme.primary,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'No treatment cost estimates created yet.',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                ],
              ),
            )
          else
            ..._estimates.map((est) {
              final status = '${est['status'] ?? 'sent'}';
              final token = '${est['share_token'] ?? ''}';
              final estNo = '${est['estimate_number'] ?? 'Estimate'}';
              final title = '${est['title'] ?? 'Treatment Estimate'}';
              final totalDisplay =
                  '${est['currency_code'] ?? ''} ${est['total_amount'] ?? 0}'
                      .trim();
              final taxAmt = double.tryParse('${est['tax_amount'] ?? 0}') ?? 0;
              final taxMode = (est['tax_mode'] ?? 'inclusive').toString();
              final modeLabel = taxMode == 'exclusive'
                  ? 'Excl. GST'
                  : 'Incl. GST';
              final cgst =
                  double.tryParse('${est['cgst_amount'] ?? taxAmt / 2}') ??
                  (taxAmt / 2);
              final sgst =
                  double.tryParse('${est['sgst_amount'] ?? taxAmt - cgst}') ??
                  (taxAmt - cgst);
              final gstBreakdown = taxAmt <= 0
                  ? '0% Exempt (SAC 9993) • $modeLabel'
                  : '$modeLabel • CGST ${cgst.toStringAsFixed(2)} + SGST ${sgst.toStringAsFixed(2)}';

              return Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Material(
                  color: cardColor,
                  borderRadius: BorderRadius.circular(18),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: () => HospitalDetailSheet.show(
                      context,
                      title: title,
                      subtitle: estNo,
                      badge: status.toUpperCase(),
                      icon: Icons.request_quote_outlined,
                      fields: [
                        HospitalDetailField(
                          label: 'Estimate Number',
                          value: estNo,
                          icon: Icons.tag_rounded,
                        ),
                        HospitalDetailField(
                          label: 'Total Estimate',
                          value: totalDisplay,
                          icon: Icons.payments_outlined,
                        ),
                        HospitalDetailField(
                          label: 'Tax / GST Details',
                          value: gstBreakdown,
                          icon: Icons.calculate_outlined,
                        ),
                        HospitalDetailField(
                          label: 'Approval Status',
                          value: status.toUpperCase(),
                          icon: Icons.info_outline_rounded,
                        ),
                      ],
                      actions: [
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
                            icon: const Icon(Icons.copy, size: 16),
                            label: const Text('Copy Link'),
                          ),
                        if (widget.canApproveEstimate && status != 'approved')
                          FilledButton.icon(
                            onPressed: () {
                              Navigator.of(context).pop();
                              _approveEstimate(est);
                            },
                            icon: const Icon(
                              Icons.check_circle_outline,
                              size: 16,
                            ),
                            label: const Text('Approve Plan'),
                          ),
                      ],
                    ),
                    child: Container(
                      padding: const EdgeInsets.all(14),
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
                                width: 44,
                                height: 48,
                                decoration: BoxDecoration(
                                  color: scheme.primary.withValues(
                                    alpha: pureDark ? 0.16 : 0.08,
                                  ),
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(
                                    color: scheme.primary.withValues(
                                      alpha: 0.2,
                                    ),
                                  ),
                                ),
                                child: Icon(
                                  Icons.request_quote_outlined,
                                  color: scheme.primary,
                                  size: 20,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        HospitalStatusBadge(
                                          label: status.toUpperCase(),
                                        ),
                                        const SizedBox(width: 6),
                                        Flexible(
                                          child: Text(
                                            estNo,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: theme.textTheme.labelSmall
                                                ?.copyWith(
                                                  color:
                                                      scheme.onSurfaceVariant,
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
                                      style: theme.textTheme.titleSmall
                                          ?.copyWith(
                                            fontWeight: FontWeight.w800,
                                            fontSize: 15,
                                          ),
                                    ),
                                    const SizedBox(height: 3),
                                    Text(
                                      'Total $totalDisplay • $modeLabel',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: theme.textTheme.bodySmall
                                          ?.copyWith(
                                            color: scheme.onSurfaceVariant,
                                            fontWeight: FontWeight.w500,
                                          ),
                                    ),
                                  ],
                                ),
                              ),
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
                          ),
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
                                    style: OutlinedButton.styleFrom(
                                      visualDensity: VisualDensity.compact,
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(10),
                                      ),
                                    ),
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
                                if (widget.canApproveEstimate &&
                                    status != 'approved')
                                  FilledButton.tonalIcon(
                                    style: FilledButton.styleFrom(
                                      visualDensity: VisualDensity.compact,
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(10),
                                      ),
                                    ),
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
                    ),
                  ),
                ),
              );
            }),
          const SizedBox(height: 16),
          HospitalSectionHeader(
            title:
                'Insurance Policies & Claims (${_policies.length + _claims.length})',
            subtitle: 'Linked coverage and claim statuses',
          ),
          const SizedBox(height: 10),
          if (_policies.isEmpty && _claims.isEmpty)
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: cardColor,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: borderColor),
              ),
              child: Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: scheme.primary.withValues(
                        alpha: pureDark ? 0.16 : 0.08,
                      ),
                      borderRadius: BorderRadius.circular(11),
                    ),
                    child: Icon(Icons.shield_outlined, color: scheme.primary),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'No insurance policies or claims linked.',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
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
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: borderColor),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: scheme.primary.withValues(
                          alpha: pureDark ? 0.16 : 0.08,
                        ),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: scheme.primary.withValues(alpha: 0.2),
                        ),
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
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            'Policy #${pol['policy_number']} • Co-pay ${pol['copay_pct']}%',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            ..._claims.map((c) {
              final claimStatus = '${c['status'] ?? 'pending'}'.toUpperCase();
              final claimNo = '${c['claim_number'] ?? 'Claim'}';
              final payer = '${c['payer_name'] ?? 'Insurance Claim'}';
              return Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Material(
                  color: cardColor,
                  borderRadius: BorderRadius.circular(18),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: () => HospitalDetailSheet.show(
                      context,
                      title: payer,
                      subtitle: 'Claim #$claimNo',
                      badge: claimStatus,
                      icon: Icons.assignment_turned_in_outlined,
                      fields: [
                        HospitalDetailField(
                          label: 'Total Billed',
                          value: '${c['total_billed'] ?? 0}',
                          icon: Icons.receipt_long_outlined,
                        ),
                        HospitalDetailField(
                          label: 'Insurer Share',
                          value: '${c['insurer_share'] ?? 0}',
                          icon: Icons.shield_outlined,
                        ),
                        HospitalDetailField(
                          label: 'Patient Co-pay',
                          value: '${c['patient_share'] ?? 0}',
                          icon: Icons.account_balance_wallet_outlined,
                        ),
                      ],
                    ),
                    child: Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(color: borderColor),
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 44,
                            height: 48,
                            decoration: BoxDecoration(
                              color: scheme.primary.withValues(
                                alpha: pureDark ? 0.16 : 0.08,
                              ),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: scheme.primary.withValues(alpha: 0.2),
                              ),
                            ),
                            child: Icon(
                              Icons.assignment_turned_in_outlined,
                              color: scheme.primary,
                              size: 20,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    HospitalStatusBadge(label: claimStatus),
                                    const SizedBox(width: 6),
                                    Flexible(
                                      child: Text(
                                        claimNo,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: theme.textTheme.labelSmall
                                            ?.copyWith(
                                              color: scheme.onSurfaceVariant,
                                              fontWeight: FontWeight.w600,
                                            ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  payer,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: theme.textTheme.titleSmall?.copyWith(
                                    fontWeight: FontWeight.w800,
                                    fontSize: 15,
                                  ),
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  'Billed ${c['total_billed']} • Co-pay ${c['patient_share']}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: scheme.onSurfaceVariant,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ],
                            ),
                          ),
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
                      ),
                    ),
                  ),
                ),
              );
            }),
          ],
          const SizedBox(height: 16),
          HospitalSectionHeader(
            title: 'EMI Installment Plans (${_emiPlans.length})',
            subtitle: 'Scheduled care payment installments',
          ),
          const SizedBox(height: 10),
          if (_emiPlans.isEmpty)
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: cardColor,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: borderColor),
              ),
              child: Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: scheme.primary.withValues(
                        alpha: pureDark ? 0.16 : 0.08,
                      ),
                      borderRadius: BorderRadius.circular(11),
                    ),
                    child: Icon(
                      Icons.calendar_view_month_rounded,
                      color: scheme.primary,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'No EMI installment plans active.',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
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
                  borderRadius: BorderRadius.circular(18),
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
                              alpha: pureDark ? 0.16 : 0.08,
                            ),
                            borderRadius: BorderRadius.circular(11),
                          ),
                          child: Icon(
                            Icons.calendar_view_month_rounded,
                            color: scheme.primary,
                            size: 19,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${plan['plan_title']}',
                                style: theme.textTheme.titleSmall?.copyWith(
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              Text(
                                'Total: ${plan['total_amount']} • ${plan['installment_count']} (${plan['frequency']})',
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: scheme.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    Divider(
                      height: 20,
                      color: borderColor.withValues(alpha: 0.7),
                    ),
                    ...installments.whereType<Map>().map((inst) {
                      final paid = inst['status'] == 'paid';
                      final instId = int.tryParse('${inst['id']}') ?? 0;
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Installment #${inst['installment_no']} • ${inst['due_date']}',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w600,
                                      fontSize: 13.5,
                                    ),
                                  ),
                                  Text(
                                    'Amount: ${inst['amount']}',
                                    style: theme.textTheme.bodySmall?.copyWith(
                                      color: scheme.onSurfaceVariant,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            if (paid)
                              const HospitalStatusBadge(label: 'PAID')
                            else if (widget.canManageBilling && instId > 0)
                              FilledButton.tonal(
                                style: FilledButton.styleFrom(
                                  visualDensity: VisualDensity.compact,
                                ),
                                onPressed: () => _payInstallment(instId),
                                child: const Text('Pay'),
                              )
                            else
                              const HospitalStatusBadge(label: 'PENDING'),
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
    );
  }
}
