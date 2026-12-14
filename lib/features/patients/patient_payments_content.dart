import 'dart:convert';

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
    this.prescriptionPaymentGroups = const [],
    this.patientPhone,
    this.patientEmail,
    super.key,
  });

  final List<WebTreatmentPaymentItem> treatmentPayments;
  final List<Map<String, dynamic>> onlineReceipts;
  final List<Map<String, dynamic>> prescriptionPaymentGroups;
  final int patientId;
  final String patientName;
  final String? patientPhone;
  final String? patientEmail;
  final int hospitalId;
  final VoidCallback onPaymentSuccess;

  String _currencySymbol() => Get.isRegistered<AuthController>()
      ? Get.find<AuthController>().currencySymbol
      : '₹';

  String _formatInr(double value) {
    final sym = _currencySymbol();
    final spacer = sym.length > 2 && !sym.endsWith(' ') ? ' ' : '';
    if (value == value.roundToDouble()) {
      return '$sym$spacer${value.toInt()}';
    }
    return '$sym$spacer${value.toStringAsFixed(2)}';
  }

  List<String> _receiptMethodDetails(Map<String, dynamic> payment) {
    dynamic details =
        payment['payment_display_details'] ?? payment['payment_details'];
    if (details is String) {
      try {
        details = jsonDecode(details);
      } catch (_) {
        details = null;
      }
    }
    final data = details is Map
        ? Map<String, dynamic>.from(details)
        : <String, dynamic>{};
    final mode =
        (data['mode'] ??
                payment['payment_mode'] ??
                payment['payment_method'] ??
                'not_recorded')
            .toString();
    final prettyMode = mode == 'online'
        ? 'Online'
        : mode == 'not_recorded'
        ? 'Mode not recorded'
        : mode
              .replaceAll('_', ' ')
              .split(' ')
              .map(
                (part) => part.isEmpty
                    ? part
                    : '${part[0].toUpperCase()}${part.substring(1)}',
              )
              .join(' ');
    final result = <String>[prettyMode];
    final method = (data['method'] ?? '').toString().trim();
    if (method.isNotEmpty && method.toLowerCase() != mode.toLowerCase()) {
      result.add(method.toUpperCase());
    }
    final card = [data['card_network'], data['card_type']]
        .where((value) => value != null && value.toString().trim().isNotEmpty)
        .join(' ');
    final lastFour = (data['card_last_four'] ?? '').toString().trim();
    if (card.isNotEmpty || lastFour.isNotEmpty) {
      result.add(
        [
          card,
          if (lastFour.isNotEmpty) '•••• $lastFour',
        ].where((value) => value.isNotEmpty).join(' '),
      );
    }
    for (final key in ['upi_vpa', 'bank', 'wallet']) {
      final value = (data[key] ?? '').toString().trim();
      if (value.isNotEmpty) result.add(value);
    }
    return result;
  }

  Map<String, dynamic> _prescriptionSummary(Map<String, dynamic> group) {
    final rawItems = group['prescription'];
    final items = rawItems is List
        ? rawItems.whereType<Map>().map(Map<String, dynamic>.from).toList()
        : <Map<String, dynamic>>[];
    final paymentById = <String, Map<String, dynamic>>{};
    for (final item in items) {
      final paymentId = item['prescription_payment_id']?.toString();
      if (paymentId != null && paymentId.isNotEmpty) {
        paymentById[paymentId] = item;
      }
    }
    final payments = paymentById.values.toList();
    final firstPayment = payments.isNotEmpty ? payments.first : null;
    final billedFromGroup = double.tryParse('${group['sum'] ?? 0}') ?? 0;
    final billedFromItems = items.fold<double>(0, (sum, item) {
      final lineTotal = double.tryParse('${item['total_amt'] ?? ''}') ?? 0;
      if (lineTotal > 0) return sum + lineTotal;
      final unitPrice = double.tryParse('${item['price'] ?? ''}') ?? 0;
      final quantity = double.tryParse('${item['quantity'] ?? ''}') ?? 0;
      return sum + unitPrice * quantity;
    });
    // Keep an item-level fallback so an unpaid prescription still contributes
    // to the cumulative bill when the API group sum is missing or stale.
    final billed = billedFromGroup > billedFromItems
        ? billedFromGroup
        : billedFromItems;
    final paidFromRecords = payments.fold<double>(
      0,
      (sum, payment) =>
          sum + (double.tryParse('${payment['paid_amt'] ?? 0}') ?? 0),
    );
    final alreadyPaid = double.tryParse(
      '${firstPayment?['already_paid'] ?? ''}',
    );
    final paid = alreadyPaid != null && alreadyPaid > paidFromRecords
        ? alreadyPaid
        : paidFromRecords;
    final due = (billed - paid).clamp(0, double.infinity).toDouble();
    final fallbackStatus = paid <= 0.01
        ? 'Unpaid'
        : (due <= 0.01 ? 'Paid' : 'Partially paid');

    return {
      'items': items,
      'payment': firstPayment,
      'billed': billed,
      'paid': paid,
      'due': due,
      'status': fallbackStatus,
    };
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final visitReceipts = onlineReceipts.where((receipt) {
      final description = '${receipt['description'] ?? ''}'.toLowerCase();
      final gatewayResponse = receipt['gateway_response'];
      final context =
          receipt['payment_context'] ??
          (gatewayResponse is Map ? gatewayResponse['payment_context'] : null);
      final isPrescription =
          context is Map && context['type'] == 'prescription';
      return !isPrescription && !description.startsWith('prescription bill');
    }).toList();
    final visitBilled = treatmentPayments.isNotEmpty
        ? treatmentPayments.fold<double>(
            0,
            (sum, item) => sum + item.discountedTotal,
          )
        : visitReceipts.fold<double>(
            0,
            (sum, item) =>
                sum +
                (double.tryParse(
                      '${item['amount'] ?? item['paid_amt'] ?? 0}',
                    ) ??
                    0),
          );
    final visitPaid = treatmentPayments.isNotEmpty
        ? treatmentPayments.fold<double>(
            0,
            (sum, item) => sum + item.paidAmount,
          )
        : visitReceipts.fold<double>(
            0,
            (sum, item) =>
                sum +
                (double.tryParse(
                      '${item['amount'] ?? item['paid_amt'] ?? 0}',
                    ) ??
                    0),
          );
    final prescriptionBilled = prescriptionPaymentGroups.fold<double>(
      0,
      (sum, group) => sum + (_prescriptionSummary(group)['billed'] as double),
    );
    final prescriptionPaid = prescriptionPaymentGroups.fold<double>(
      0,
      (sum, group) => sum + (_prescriptionSummary(group)['paid'] as double),
    );
    final totalBilled = visitBilled + prescriptionBilled;
    final totalPaid = visitPaid + prescriptionPaid;
    // Reconcile the cumulative balance against the same billed and paid totals
    // shown above. Per-row balance values can be stale or refer to charges
    // outside the rows contributing to the cumulative billed amount.
    final totalDue = (totalBilled - totalPaid)
        .clamp(0, double.infinity)
        .toDouble();
    final auth = Get.isRegistered<AuthController>()
        ? Get.find<AuthController>()
        : null;
    final canManageClinicPay =
        auth != null && ClinicalAccessPolicy.canManageClinicPayments(auth);
    final canInitiatePayment =
        patientId > 0 && ((auth?.isPatient ?? false) || canManageClinicPay);
    return DefaultTabController(
      length: 2,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Cumulative Payments',
                  style: Theme.of(context).textTheme.titleSmall
                      ?.copyWith(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: _SummaryMetricTile(
                        label: 'Billed',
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
                        label: 'Due',
                        value: _formatInr(totalDue),
                        color: totalDue > 0.01
                            ? AppTheme.errorColor
                            : AppTheme.successColor,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          Material(
            color: Theme.of(context).colorScheme.surface,
            child: TabBar(
              tabs: [
                Tab(
                  text:
                      'Visits (${treatmentPayments.length + visitReceipts.length})',
                ),
                Tab(
                  text: 'Prescriptions (${prescriptionPaymentGroups.length})',
                ),
              ],
            ),
          ),
          Expanded(
            child: TabBarView(
              children: [
                _buildVisitsTab(
                  context,
                  canInitiatePayment,
                  canManageClinicPay,
                  visitReceipts,
                ),
                _buildPrescriptionTab(context, canInitiatePayment),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildVisitsTab(
    BuildContext context,
    bool canInitiatePayment,
    bool canManageClinicPay,
    List<Map<String, dynamic>> visitReceipts,
  ) {
    if (treatmentPayments.isEmpty && visitReceipts.isEmpty) {
      return const Center(
        child: HospitalEmptyState(
          icon: Icons.event_note_outlined,
          title: 'No visit payments found.',
          subtitle: 'Appointment and treatment payments will appear here.',
        ),
      );
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 24),
      children: [
        if (treatmentPayments.isNotEmpty) ...[
          const HospitalSectionHeader(
            title: 'Appointment & Visit Billing',
            subtitle: 'Treatment charges, paid amounts, and outstanding dues',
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
        if (visitReceipts.isNotEmpty) ...[
          const SizedBox(height: 12),
          const HospitalSectionHeader(
            title: 'Payment Receipts',
            subtitle: 'Appointment and visit transactions',
          ),
          const SizedBox(height: 8),
          ...visitReceipts.map((p) {
            final amount = (p['amount'] ?? p['paid_amt'] ?? 0).toString();
            final desc = (p['description'] ?? 'Dental Payment').toString();
            final status = (p['status'] ?? 'paid').toString();
            final date = formatDisplayDate(p['created_at'] ?? p['paid_at']);
            return Card(
              margin: const EdgeInsets.only(bottom: 8),
              child: ListTile(
                onTap: () => HospitalDetailSheet.show(
                  context,
                  title: desc,
                  subtitle: date.isNotEmpty ? date : 'Payment receipt',
                  badge: status,
                  icon: Icons.receipt_long_rounded,
                  fields: [
                    HospitalDetailField(
                      label: 'Amount',
                      value: '${_currencySymbol()}$amount',
                      icon: Icons.payments_outlined,
                    ),
                    HospitalDetailField(
                      label: 'Payment mode and details',
                      value: _receiptMethodDetails(p).join(' · '),
                      icon: Icons.credit_card_outlined,
                    ),
                    if ((p['invoice_no'] ?? p['invoice_number']) != null)
                      HospitalDetailField(
                        label: 'Receipt reference',
                        value: '${p['invoice_no'] ?? p['invoice_number']}',
                        icon: Icons.tag_rounded,
                      ),
                  ],
                ),
                leading: const CircleAvatar(child: Icon(Icons.receipt_long)),
                title: Text(
                  desc,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                subtitle: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${_receiptMethodDetails(p).join(' • ')}${date.isNotEmpty ? ' • $date' : ''}',
                    ),
                  ],
                ),
                trailing: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      '${_currencySymbol()}$amount',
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

  Widget _buildPrescriptionTab(BuildContext context, bool canInitiatePayment) {
    if (prescriptionPaymentGroups.isEmpty) {
      return const Center(
        child: HospitalEmptyState(
          icon: Icons.medication_outlined,
          title: 'No prescription payments found.',
          subtitle: 'Prescription bills and payment records will appear here.',
        ),
      );
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 24),
      children: [
        const HospitalSectionHeader(
          title: 'Prescription Billing',
          subtitle: 'Medication charges and recorded payments',
        ),
        const SizedBox(height: 8),
        ...prescriptionPaymentGroups.map((group) {
          final summary = _prescriptionSummary(group);
          final items = summary['items'] as List<Map<String, dynamic>>;
          final payment = summary['payment'] as Map<String, dynamic>?;
          final billed = summary['billed'] as double;
          final paid = summary['paid'] as double;
          final due = summary['due'] as double;
          final status = summary['status'] as String;
          final date = (group['date'] ?? '').toString();
          final billPatientId = items.isNotEmpty
              ? int.tryParse('${items.first['patient_id'] ?? ''}')
              : null;
          final medicines = items
              .map(
                (item) =>
                    '${item['sub_name'] ?? 'Medicine'} × ${item['quantity'] ?? '-'}',
              )
              .join(', ');
          final prescriptionIds = items
              .map((item) => int.tryParse('${item['id'] ?? ''}'))
              .whereType<int>()
              .toSet()
              .toList();

          return Card(
            margin: const EdgeInsets.only(bottom: 8),
            child: Column(
              children: [
                ListTile(
                  leading: const CircleAvatar(
                    child: Icon(Icons.medication_liquid_rounded),
                  ),
                  title: Text(
                    'Prescription${date.isNotEmpty ? ' • ${formatDisplayDate(date)}' : ''}',
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  subtitle: Text(
                    '${items.length} item${items.length == 1 ? '' : 's'}'
                    ' • Paid ${_formatInr(paid)} • Due ${_formatInr(due)}',
                    maxLines: 2,
                  ),
                  trailing: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        _formatInr(billed),
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 2),
                      HospitalStatusBadge(label: status),
                    ],
                  ),
                  onTap: () => HospitalDetailSheet.show(
                    context,
                    title: 'Prescription Payment',
                    subtitle: date.isNotEmpty
                        ? formatDisplayDate(date)
                        : 'Prescription bill',
                    badge: status,
                    icon: Icons.medication_liquid_rounded,
                    fields: [
                      HospitalDetailField(
                        label: 'Prescriptions',
                        value: medicines.isNotEmpty ? medicines : 'Medicine',
                        icon: Icons.medication_outlined,
                      ),
                      HospitalDetailField(
                        label: 'Total Amount',
                        value: _formatInr(billed),
                        icon: Icons.receipt_long_outlined,
                      ),
                      HospitalDetailField(
                        label: 'Paid Amount',
                        value: _formatInr(paid),
                        icon: Icons.check_circle_outline_rounded,
                      ),
                      HospitalDetailField(
                        label: 'Balance Due',
                        value: _formatInr(due),
                        icon: Icons.account_balance_wallet_outlined,
                      ),
                      HospitalDetailField(
                        label: 'Payment Status',
                        value: status,
                        icon: Icons.info_outline_rounded,
                      ),
                      if (payment != null)
                        HospitalDetailField(
                          label: 'Payment mode and method',
                          value: _receiptMethodDetails(payment).join(' · '),
                          icon: Icons.payments_outlined,
                        ),
                      if (payment?['prescription_payment_id'] != null)
                        HospitalDetailField(
                          label: 'Payment Reference',
                          value: payment!['prescription_payment_id'].toString(),
                          icon: Icons.tag_rounded,
                        ),
                    ],
                  ),
                ),
                if (due > 0.01 &&
                    canInitiatePayment &&
                    prescriptionIds.isNotEmpty &&
                    date.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                    child: SizedBox(
                      width: double.infinity,
                      child: FilledButton.icon(
                        onPressed: () => _openPrescriptionPaySheet(
                          context,
                          amount: due,
                          prescriptionIds: prescriptionIds,
                          prescriptionDate: date,
                          billPatientId: billPatientId,
                          description:
                              'Prescription bill ${formatDisplayDate(date)}',
                        ),
                        icon: const Icon(Icons.credit_card_rounded),
                        label: Text('Pay Prescription Due ${_formatInr(due)}'),
                      ),
                    ),
                  ),
              ],
            ),
          );
        }),
      ],
    );
  }

  Future<void> _handleItemPayAction(
    BuildContext context, {
    required WebTreatmentPaymentItem item,
    required bool canManageClinicPay,
  }) async {
    if (canManageClinicPay && item.appointmentId != null) {
      final paid = await ClinicPaymentSheet.show(
        context,
        patientId: item.patientId ?? patientId,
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
      treatmentId: item.paymentTransactionId == null ? item.treatmentId : null,
      appointmentId: item.paymentTransactionId == null
          ? item.appointmentId
          : null,
      serviceId: item.paymentTransactionId == null ? item.serviceId : null,
      paymentTransactionId: item.paymentTransactionId,
      billPatientId: item.patientId,
    );
  }

  void _openPaySheet(
    BuildContext context, {
    double? amount,
    String? description,
    int? treatmentId,
    int? appointmentId,
    int? serviceId,
    int? paymentTransactionId,
    int? billPatientId,
  }) {
    RazorpayPaymentSheet.show(
      context,
      patientId: billPatientId ?? patientId,
      patientName: patientName,
      patientPhone: patientPhone,
      patientEmail: patientEmail,
      hospitalId: hospitalId,
      initialAmount: amount,
      initialDescription: description,
      treatmentId: treatmentId,
      appointmentId: appointmentId,
      serviceId: serviceId,
      paymentTransactionId: paymentTransactionId,
      fixedAmount: amount != null,
      onSuccess: onPaymentSuccess,
    );
  }

  void _openPrescriptionPaySheet(
    BuildContext context, {
    required double amount,
    required List<int> prescriptionIds,
    required String prescriptionDate,
    required String description,
    int? billPatientId,
  }) {
    RazorpayPaymentSheet.show(
      context,
      patientId: billPatientId ?? patientId,
      patientName: patientName,
      patientPhone: patientPhone,
      patientEmail: patientEmail,
      hospitalId: hospitalId,
      initialAmount: amount,
      initialDescription: description,
      prescriptionIds: prescriptionIds,
      prescriptionDate: prescriptionDate,
      fixedAmount: true,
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
