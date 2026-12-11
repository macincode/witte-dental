import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/treatment_formatter.dart';
import '../auth/presentation/controllers/auth_controller.dart';
import '../payments/razorpay_payment_helper.dart';
import '../shared/widgets/hospital_ui.dart';
import '../treatments/data/treatment_workflow_service.dart';
import '../treatments/presentation/widgets/clinic_payment_sheet.dart';

/// Shared Payment Summary, Clinic Treatment Dues (`/list_payment_trans`),
/// and Online Payment Receipts view for Patient Portal and Patient Details.
class PatientPaymentsContent extends StatelessWidget {
  const PatientPaymentsContent({
    required this.treatmentPayments,
    required this.onlineReceipts,
    required this.patientId,
    required this.patientName,
    required this.hospitalId,
    required this.onPaymentSuccess,
    this.patientPhone,
    this.patientEmail,
    super.key,
  });

  final List<WebTreatmentPaymentItem> treatmentPayments;
  final List<Map<String, dynamic>> onlineReceipts;
  final int patientId;
  final String patientName;
  final String? patientPhone;
  final String? patientEmail;
  final int hospitalId;
  final VoidCallback onPaymentSuccess;

  String _formatInr(double value) {
    if (value == value.roundToDouble()) {
      return '₹${value.toInt()}';
    }
    return '₹${value.toStringAsFixed(2)}';
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final totalBilled = treatmentPayments.fold<double>(
      0,
      (sum, item) => sum + item.discountedTotal,
    );
    final totalPaid = treatmentPayments.fold<double>(
      0,
      (sum, item) => sum + item.paidAmount,
    );
    final totalDue = treatmentPayments.fold<double>(
      0,
      (sum, item) => sum + item.dueAmount,
    );
    final auth = Get.isRegistered<AuthController>()
        ? Get.find<AuthController>()
        : null;
    final canManageClinicPay =
        auth != null && ClinicalAccessPolicy.canManageClinicalTreatment(auth);
    final canInitiatePayment =
        patientId > 0 && ((auth?.isPatient ?? false) || canManageClinicPay);

    if (treatmentPayments.isEmpty && onlineReceipts.isEmpty) {
      return ListView(
        padding: const EdgeInsets.all(24),
        children: [
          const SizedBox(height: 60),
          const HospitalEmptyState(
            icon: Icons.receipt_long_outlined,
            title: 'No payment or due records found.',
            subtitle:
                'Treatment bills and online payment receipts will appear here.',
          ),
          if (canInitiatePayment) ...[
            const SizedBox(height: 20),
            Center(
              child: FilledButton.icon(
                onPressed: () => _openPaySheet(context),
                icon: const Icon(Icons.credit_card_rounded),
                label: const Text('Pay Online'),
              ),
            ),
          ],
        ],
      );
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 92),
      children: [
        if (treatmentPayments.isNotEmpty) ...[
          Row(
            children: [
              Expanded(
                child: _SummaryMetricTile(
                  label: 'Total Billed',
                  value: _formatInr(totalBilled),
                  color: scheme.primary,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _SummaryMetricTile(
                  label: 'Paid',
                  value: _formatInr(totalPaid),
                  color: AppTheme.successColor,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _SummaryMetricTile(
                  label: 'Due Balance',
                  value: _formatInr(totalDue),
                  color: totalDue > 0.01
                      ? AppTheme.errorColor
                      : AppTheme.successColor,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          const HospitalSectionHeader(
            title: 'Treatment Dues & Billing',
            subtitle: 'Calculated after clinic discounts and recorded payments',
          ),
          const SizedBox(height: 8),
          ...treatmentPayments.map((item) {
            final hasDue = item.dueAmount > 0.01;
            return Card(
              margin: const EdgeInsets.only(bottom: 10),
              child: InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: () => HospitalDetailSheet.show(
                  context,
                  title: item.title,
                  subtitle: '${item.dateDisplay} • ${item.doctorName}',
                  badge: item.statusLabel,
                  icon: Icons.receipt_long_rounded,
                  fields: [
                    HospitalDetailField(
                      label: 'Type / Tooth No.',
                      value: item.typeOrTooth,
                      icon: Icons.medical_services_outlined,
                    ),
                    HospitalDetailField(
                      label: 'Treatment Method',
                      value: item.methodSummary,
                      icon: Icons.healing_outlined,
                    ),
                    HospitalDetailField(
                      label: 'Total Fee',
                      value: _formatInr(item.totalAmount),
                      icon: Icons.payments_outlined,
                    ),
                    if (item.discountAmount > 0)
                      HospitalDetailField(
                        label: 'Discount',
                        value: '-${_formatInr(item.discountAmount)}',
                        icon: Icons.discount_outlined,
                      ),
                    HospitalDetailField(
                      label: 'Paid Amount',
                      value: _formatInr(item.paidAmount),
                      icon: Icons.check_circle_outline_rounded,
                    ),
                    HospitalDetailField(
                      label: 'Due Balance',
                      value: _formatInr(item.dueAmount),
                      icon: Icons.account_balance_wallet_outlined,
                    ),
                  ],
                  actions: [
                    if (hasDue && canInitiatePayment)
                      FilledButton.icon(
                        onPressed: () {
                          Navigator.of(context).pop();
                          _handleItemPayAction(
                            context,
                            item: item,
                            canManageClinicPay: canManageClinicPay,
                          );
                        },
                        icon: const Icon(Icons.credit_card_rounded),
                        label: Text(
                          canManageClinicPay
                              ? 'Collect ${_formatInr(item.dueAmount)}'
                              : 'Pay Due ${_formatInr(item.dueAmount)}',
                        ),
                      ),
                  ],
                ),
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              item.title,
                              style: Theme.of(context).textTheme.titleSmall
                                  ?.copyWith(fontWeight: FontWeight.w700),
                            ),
                          ),
                          const SizedBox(width: 8),
                          HospitalStatusBadge(label: item.statusLabel),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${item.dateDisplay} • ${item.typeOrTooth}'
                        '${item.doctorName != '-' ? ' • ${item.doctorName}' : ''}',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                      if (item.methodSummary != '-') ...[
                        const SizedBox(height: 2),
                        Text(
                          'Method: ${item.methodSummary}',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ],
                      const Divider(height: 18),
                      Row(
                        children: [
                          Expanded(
                            child: _AmountCol(
                              label: 'Total',
                              value: _formatInr(item.discountedTotal),
                            ),
                          ),
                          Expanded(
                            child: _AmountCol(
                              label: 'Paid',
                              value: _formatInr(item.paidAmount),
                              valueColor: AppTheme.successColor,
                            ),
                          ),
                          Expanded(
                            child: _AmountCol(
                              label: 'Due',
                              value: _formatInr(item.dueAmount),
                              valueColor: hasDue
                                  ? AppTheme.errorColor
                                  : AppTheme.successColor,
                            ),
                          ),
                          if (hasDue && canInitiatePayment)
                            FilledButton.tonal(
                              onPressed: () => _handleItemPayAction(
                                context,
                                item: item,
                                canManageClinicPay: canManageClinicPay,
                              ),
                              child: Text(
                                canManageClinicPay ? 'Collect' : 'Pay Due',
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            );
          }),
        ],
        if (onlineReceipts.isNotEmpty) ...[
          const SizedBox(height: 12),
          const HospitalSectionHeader(
            title: 'Online Payment Receipts',
            subtitle: 'Transactions',
          ),
          const SizedBox(height: 8),
          ...onlineReceipts.map((p) {
            final amount = (p['amount'] ?? p['paid_amt'] ?? 0).toString();
            final desc = (p['description'] ?? 'Dental Payment').toString();
            final status = (p['status'] ?? 'paid').toString();
            final date = formatDisplayDate(p['created_at'] ?? p['paid_at']);
            return Card(
              margin: const EdgeInsets.only(bottom: 8),
              child: ListTile(
                leading: const CircleAvatar(child: Icon(Icons.receipt_long)),
                title: Text(
                  desc,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                subtitle: Text(
                  '${p['payment_method'] ?? 'online'}'
                  '${date.isNotEmpty ? ' • $date' : ''}',
                ),
                trailing: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      '₹$amount',
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        color: AppTheme.successColor,
                      ),
                    ),
                    const SizedBox(height: 2),
                    HospitalStatusBadge(label: status),
                  ],
                ),
              ),
            );
          }),
        ],
      ],
    );
  }

  Future<void> _handleItemPayAction(
    BuildContext context, {
    required WebTreatmentPaymentItem item,
    required bool canManageClinicPay,
  }) async {
    if (canManageClinicPay) {
      final paid = await ClinicPaymentSheet.show(
        context,
        patientId: patientId,
        patientName: patientName,
        hospitalId: hospitalId,
        item: item,
        patientPhone: patientPhone,
        patientEmail: patientEmail,
        onSuccess: onPaymentSuccess,
      );
      if (paid == true) {
        onPaymentSuccess();
      }
      return;
    }

    _openPaySheet(
      context,
      amount: item.dueAmount,
      description: '${item.title} Due Payment',
      treatmentId: item.treatmentId,
      appointmentId: item.appointmentId,
    );
  }

  void _openPaySheet(
    BuildContext context, {
    double? amount,
    String? description,
    int? treatmentId,
    int? appointmentId,
  }) {
    RazorpayPaymentSheet.show(
      context,
      patientId: patientId,
      patientName: patientName,
      patientPhone: patientPhone,
      patientEmail: patientEmail,
      hospitalId: hospitalId,
      initialAmount: amount,
      initialDescription: description,
      treatmentId: treatmentId,
      appointmentId: appointmentId,
      onSuccess: onPaymentSuccess,
    );
  }
}

class _SummaryMetricTile extends StatelessWidget {
  const _SummaryMetricTile({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: isDark ? 0.16 : 0.08),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.25)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: Theme.of(context).textTheme.labelSmall),
          const SizedBox(height: 4),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: isDark ? Color.lerp(color, Colors.white, 0.25) : color,
              fontSize: 15,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }
}

class _AmountCol extends StatelessWidget {
  const _AmountCol({required this.label, required this.value, this.valueColor});

  final String label;
  final String value;
  final Color? valueColor;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: Theme.of(context).textTheme.labelSmall),
        const SizedBox(height: 2),
        Text(
          value,
          style: TextStyle(fontWeight: FontWeight.w700, color: valueColor),
        ),
      ],
    );
  }
}
