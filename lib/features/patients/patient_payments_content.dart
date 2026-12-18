import 'dart:async' show unawaited;
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';

import '../../core/constants/api_endpoints.dart';
import '../../core/controllers/theme_controller.dart';
import '../../core/services/dio_service.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/gst_calculator.dart';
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
    final isPureDark =
        (Get.isRegistered<ThemeController>() &&
            Get.find<ThemeController>().isPureDark) ||
        Theme.of(context).scaffoldBackgroundColor ==
            AppTheme.pureDarkBackgroundColor;
    final cardColor = isPureDark
        ? AppTheme.pureDarkSurfaceColor
        : scheme.surface;
    final borderColor = isPureDark
        ? AppTheme.pureDarkBorderColor
        : scheme.outlineVariant;
    final visitReceipts = onlineReceipts.where((receipt) {
      final source = '${receipt['source'] ?? ''}'.toLowerCase();
      if (source == 'clinic' || source == 'pharmacy') {
        return false;
      }
      final description = '${receipt['description'] ?? ''}'.toLowerCase();
      final gatewayResponse = receipt['gateway_response'];
      final context =
          receipt['payment_context'] ??
          (gatewayResponse is Map ? gatewayResponse['payment_context'] : null);
      final isPrescription =
          context is Map && context['type'] == 'prescription';
      return !isPrescription && !description.startsWith('prescription bill');
    }).toList();

    final clinicHistoryReceipts = <Map<String, dynamic>>[];
    final seenHistoryKeys = <String>{};
    for (final item in treatmentPayments) {
      for (final h in item.paymentHistory) {
        final invoice = '${h['invoice'] ?? ''}'.trim();
        final id = '${h['id'] ?? ''}'.trim();
        final key = invoice.isNotEmpty ? invoice : 'tx-$id';
        if (seenHistoryKeys.add(key)) {
          clinicHistoryReceipts.add({
            ...h,
            'description': item.title,
            'amount': h['paid_amt'],
            'paid_at': h['created_at'] ?? h['date'],
            'invoice_no': invoice.isNotEmpty ? invoice : null,
            'payment_method': h['payment_mode'] ?? 'clinic',
            'status': h['status'] ?? 'paid',
          });
        }
      }
    }
    for (final r in visitReceipts) {
      final inv = '${r['invoice_no'] ?? r['invoice_number'] ?? ''}'.trim();
      final id = '${r['id'] ?? ''}'.trim();
      final onlineKey = id.isNotEmpty ? 'ONLINE-VISIT-$id' : '';
      final payKey = id.isNotEmpty ? 'ONLINE-PAY-$id' : '';
      if (seenHistoryKeys.contains(inv) ||
          (onlineKey.isNotEmpty && seenHistoryKeys.contains(onlineKey)) ||
          (payKey.isNotEmpty && seenHistoryKeys.contains(payKey))) {
        continue;
      }
      clinicHistoryReceipts.add(r);
    }

    final visitBilled = treatmentPayments.fold<double>(
      0,
      (sum, item) => sum + item.discountedTotal,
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
          Container(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
            decoration: BoxDecoration(
              color: cardColor,
              border: Border(
                bottom: BorderSide(color: borderColor.withValues(alpha: 0.45)),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Cumulative Payments',
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.2,
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: _SummaryMetricTile(
                        label: 'Billed',
                        value: _formatInr(totalBilled),
                        color: scheme.primary,
                        icon: Icons.receipt_long_rounded,
                        pureDark: isPureDark,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _SummaryMetricTile(
                        label: 'Paid',
                        value: _formatInr(totalPaid),
                        color: AppTheme.successColor,
                        icon: Icons.check_circle_outline_rounded,
                        pureDark: isPureDark,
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
                        icon: Icons.account_balance_wallet_outlined,
                        pureDark: isPureDark,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          DecoratedBox(
            decoration: BoxDecoration(
              color: cardColor,
              border: Border(
                bottom: BorderSide(color: borderColor.withValues(alpha: 0.65)),
              ),
            ),
            child: TabBar(
              labelStyle: const TextStyle(fontWeight: FontWeight.w700),
              unselectedLabelStyle: const TextStyle(
                fontWeight: FontWeight.w500,
              ),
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
                  clinicHistoryReceipts,
                ),
                _buildPrescriptionTab(
                  context,
                  canInitiatePayment,
                  canManageClinicPay,
                ),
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
    List<Map<String, dynamic>> clinicHistoryReceipts,
  ) {
    if (treatmentPayments.isEmpty && clinicHistoryReceipts.isEmpty) {
      return const Center(
        child: HospitalEmptyState(
          icon: Icons.event_note_outlined,
          title: 'No visit payments found.',
          subtitle: 'Appointment and treatment payments will appear here.',
        ),
      );
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 96),
      children: [
        if (treatmentPayments.isNotEmpty) ...[
          const HospitalSectionHeader(
            title: 'Appointment & Visit Billing',
            subtitle: 'Treatment charges, paid amounts, and outstanding dues',
          ),
          const SizedBox(height: 10),
          ...treatmentPayments.map((item) {
            final theme = Theme.of(context);
            final scheme = theme.colorScheme;
            final isDark = theme.brightness == Brightness.dark;
            final pureDark =
                theme.scaffoldBackgroundColor ==
                AppTheme.pureDarkBackgroundColor;
            final cardColor = pureDark
                ? AppTheme.pureDarkSurfaceColor
                : scheme.surface;
            final borderColor = pureDark
                ? AppTheme.pureDarkBorderColor
                : scheme.outlineVariant;
            final innerSurface = pureDark
                ? AppTheme.pureDarkContainerHigh
                : scheme.surfaceContainerHighest.withValues(
                    alpha: isDark ? 0.35 : 0.45,
                  );
            final hasDue = item.dueAmount > 0.01;
            return Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Material(
                color: cardColor,
                borderRadius: BorderRadius.circular(18),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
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
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: borderColor),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 9,
                          ),
                          decoration: BoxDecoration(
                            color: scheme.primary.withValues(
                              alpha: pureDark ? 0.14 : (isDark ? 0.12 : 0.06),
                            ),
                            border: Border(
                              bottom: BorderSide(
                                color: borderColor.withValues(alpha: 0.6),
                              ),
                            ),
                          ),
                          child: Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 3,
                                ),
                                decoration: BoxDecoration(
                                  color: scheme.primary.withValues(
                                    alpha: pureDark ? 0.24 : 0.14,
                                  ),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(
                                  'BILL',
                                  style: TextStyle(
                                    color: scheme.primary,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  item.dateDisplay,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 6),
                              HospitalStatusBadge(label: item.statusLabel),
                            ],
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      item.title,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: theme.textTheme.titleMedium
                                          ?.copyWith(
                                            fontWeight: FontWeight.w800,
                                            fontSize: 15.5,
                                          ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Container(
                                    width: 28,
                                    height: 28,
                                    decoration: BoxDecoration(
                                      color: innerSurface,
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
                              const SizedBox(height: 8),
                              Row(
                                children: [
                                  Icon(
                                    Icons.payments_outlined,
                                    size: 14,
                                    color: scheme.primary,
                                  ),
                                  const SizedBox(width: 5),
                                  Expanded(
                                    child: Text(
                                      hasDue
                                          ? 'Total ${_formatInr(item.discountedTotal)} • Due ${_formatInr(item.dueAmount)}'
                                          : 'Total ${_formatInr(item.discountedTotal)}',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: theme.textTheme.bodySmall
                                          ?.copyWith(
                                            color: scheme.onSurfaceVariant,
                                            fontWeight: FontWeight.w600,
                                          ),
                                    ),
                                  ),
                                  if (hasDue && canInitiatePayment) ...[
                                    const SizedBox(width: 8),
                                    FilledButton.tonal(
                                      style: FilledButton.styleFrom(
                                        visualDensity: VisualDensity.compact,
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 12,
                                          vertical: 6,
                                        ),
                                        shape: RoundedRectangleBorder(
                                          borderRadius: BorderRadius.circular(
                                            10,
                                          ),
                                        ),
                                      ),
                                      onPressed: () => _handleItemPayAction(
                                        context,
                                        item: item,
                                        canManageClinicPay: canManageClinicPay,
                                      ),
                                      child: Text(
                                        canManageClinicPay
                                            ? 'Collect'
                                            : 'Pay Due',
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ],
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
        if (clinicHistoryReceipts.isNotEmpty) ...[
          const SizedBox(height: 12),
          const HospitalSectionHeader(
            title: 'Payment Receipts & History',
            subtitle: 'Clinic & online visit transactions',
          ),
          const SizedBox(height: 8),
          ...clinicHistoryReceipts.map((p) {
            final theme = Theme.of(context);
            final scheme = theme.colorScheme;
            final isDark = theme.brightness == Brightness.dark;
            final pureDark =
                theme.scaffoldBackgroundColor ==
                AppTheme.pureDarkBackgroundColor;
            final cardColor = pureDark
                ? AppTheme.pureDarkSurfaceColor
                : scheme.surface;
            final borderColor = pureDark
                ? AppTheme.pureDarkBorderColor
                : scheme.outlineVariant;
            final innerSurface = pureDark
                ? AppTheme.pureDarkContainerHigh
                : scheme.surfaceContainerHighest.withValues(
                    alpha: isDark ? 0.35 : 0.45,
                  );
            final amount = (p['amount'] ?? p['paid_amt'] ?? 0).toString();
            final desc = (p['description'] ?? 'Dental Payment').toString();
            final status = (p['status'] ?? 'paid').toString();
            final date = formatDisplayDate(p['created_at'] ?? p['paid_at']);
            return Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Material(
                color: cardColor,
                borderRadius: BorderRadius.circular(18),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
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
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: borderColor),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 9,
                          ),
                          decoration: BoxDecoration(
                            color: scheme.primary.withValues(
                              alpha: pureDark ? 0.14 : (isDark ? 0.12 : 0.06),
                            ),
                            border: Border(
                              bottom: BorderSide(
                                color: borderColor.withValues(alpha: 0.6),
                              ),
                            ),
                          ),
                          child: Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 3,
                                ),
                                decoration: BoxDecoration(
                                  color: scheme.primary.withValues(
                                    alpha: pureDark ? 0.24 : 0.14,
                                  ),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(
                                  'RECEIPT',
                                  style: TextStyle(
                                    color: scheme.primary,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  date.isNotEmpty ? date : 'Payment receipt',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 6),
                              HospitalStatusBadge(label: status),
                            ],
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      desc,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: theme.textTheme.titleMedium
                                          ?.copyWith(
                                            fontWeight: FontWeight.w800,
                                            fontSize: 15.5,
                                          ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Container(
                                    width: 28,
                                    height: 28,
                                    decoration: BoxDecoration(
                                      color: innerSurface,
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
                              const SizedBox(height: 6),
                              Row(
                                children: [
                                  Icon(
                                    Icons.payments_outlined,
                                    size: 14,
                                    color: scheme.primary,
                                  ),
                                  const SizedBox(width: 5),
                                  Expanded(
                                    child: Text(
                                      'Amount: ${_currencySymbol()}$amount',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: theme.textTheme.bodySmall
                                          ?.copyWith(
                                            color: scheme.onSurfaceVariant,
                                            fontWeight: FontWeight.w600,
                                          ),
                                    ),
                                  ),
                                ],
                              ),
                            ],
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

  void _showHospitalGstHelpSheet(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final pureDark =
        theme.scaffoldBackgroundColor == AppTheme.pureDarkBackgroundColor;
    final sheetColor = pureDark
        ? AppTheme.pureDarkSurfaceColor
        : scheme.surface;
    final borderColor = pureDark
        ? AppTheme.pureDarkBorderColor
        : scheme.outlineVariant;
    final cardColor = pureDark
        ? AppTheme.pureDarkContainerHigh
        : scheme.surfaceContainerLowest;

    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      backgroundColor: sheetColor,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: scheme.primary.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(11),
                  ),
                  child: Icon(
                    Icons.account_balance_outlined,
                    color: scheme.primary,
                    size: 20,
                  ),
                ),
                const SizedBox(width: 10),
                const Expanded(
                  child: Text(
                    'Indian Govt GST Rules for Hospitals',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: cardColor,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: borderColor),
              ),
              child: const Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '• Exempt (0% GST - SAC 9993): Consultations, surgeries, diagnostics, ICU/NICU care, non-ICU rooms <= ₹5,000/day, ambulance, and inpatient-bundled medicines.',
                    style: TextStyle(fontSize: 13, height: 1.4),
                  ),
                  SizedBox(height: 8),
                  Text(
                    '• Taxable Healthcare / Pharmacy: Non-ICU rooms > ₹5,000/day attract 5% GST (no ITC); cosmetic/elective procedures attract 18% GST; outpatient pharmacy purchases follow HSN slabs (0%/5%/12%/18%).',
                    style: TextStyle(fontSize: 13, height: 1.4),
                  ),
                  SizedBox(height: 8),
                  Text(
                    '• Default Tax Basis: Inclusive GST extracts CGST & SGST from the billed price; Exclusive adds GST on top.',
                    style: TextStyle(fontSize: 13, height: 1.4),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPrescriptionTab(
    BuildContext context,
    bool canInitiatePayment,
    bool canManageClinicPay,
  ) {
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
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 96),
      children: [
        Row(
          children: [
            const Expanded(
              child: HospitalSectionHeader(
                title: 'Prescription Billing',
                subtitle: 'Medication charges and recorded payments',
              ),
            ),
            IconButton(
              tooltip: 'Hospital GST Rules',
              icon: const Icon(Icons.help_outline_rounded, size: 20),
              onPressed: () => _showHospitalGstHelpSheet(context),
            ),
          ],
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
          final authCtrl = Get.isRegistered<AuthController>()
              ? Get.find<AuthController>()
              : null;
          final rxGst = GstCalculator.aggregate(
            items: items
                .map(
                  (e) => <String, dynamic>{
                    'name': e['sub_name'] ?? 'Medicine',
                    'qty': e['quantity'] ?? 1,
                    'total': e['total_amt'],
                    'price': e['price'] ?? 0,
                    'hsn_code': e['hsn_code'],
                    'gst_rate': e['gst_rate'],
                  },
                )
                .toList(),
            isPharmacy: true,
            taxMode: authCtrl?.taxCalculationMode ?? 'inclusive',
            taxLabel: authCtrl?.taxLabel ?? 'GST',
            applyIndianRules: authCtrl?.indianHealthcareGstRules ?? true,
            defaultPharmacyGstRate: authCtrl?.defaultPharmacyGstRate ?? 5.0,
          );

          final theme = Theme.of(context);
          final scheme = theme.colorScheme;
          final isDark = theme.brightness == Brightness.dark;
          final pureDark =
              theme.scaffoldBackgroundColor == AppTheme.pureDarkBackgroundColor;
          final cardColor = pureDark
              ? AppTheme.pureDarkSurfaceColor
              : scheme.surface;
          final borderColor = pureDark
              ? AppTheme.pureDarkBorderColor
              : scheme.outlineVariant;
          final innerSurface = pureDark
              ? AppTheme.pureDarkContainerHigh
              : scheme.surfaceContainerHighest.withValues(
                  alpha: isDark ? 0.35 : 0.45,
                );
          final dateLabel = date.isNotEmpty
              ? formatDisplayDate(date)
              : 'Prescription bill';

          return Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Material(
              color: cardColor,
              borderRadius: BorderRadius.circular(18),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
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
                      label:
                          'Total Amount (${rxGst.taxMode == 'exclusive' ? 'Excl.' : 'Incl.'} ${rxGst.taxLabel})',
                      value: _formatInr(
                        rxGst.grandTotal > 0 ? rxGst.grandTotal : billed,
                      ),
                      icon: Icons.receipt_long_outlined,
                    ),
                    if (rxGst.taxableBaseTotal > 0)
                      HospitalDetailField(
                        label: 'Taxable Base (Excl. ${rxGst.taxLabel})',
                        value: _formatInr(rxGst.taxableBaseTotal),
                        icon: Icons.calculate_outlined,
                      ),
                    if (rxGst.totalTax > 0) ...[
                      HospitalDetailField(
                        label: 'CGST Split',
                        value: _formatInr(rxGst.totalCgst),
                        icon: Icons.account_balance_outlined,
                      ),
                      HospitalDetailField(
                        label: 'SGST Split',
                        value: _formatInr(rxGst.totalSgst),
                        icon: Icons.account_balance_outlined,
                      ),
                    ],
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
                  actions: [
                    if (due > 0.01 &&
                        canInitiatePayment &&
                        prescriptionIds.isNotEmpty &&
                        date.isNotEmpty)
                      FilledButton.icon(
                        onPressed: () {
                          Navigator.of(context).pop();
                          _openPrescriptionPaySheet(
                            context,
                            amount: due,
                            prescriptionIds: prescriptionIds,
                            prescriptionDate: date,
                            billPatientId: billPatientId,
                            canManageClinicPay: canManageClinicPay,
                            description:
                                'Prescription bill ${formatDisplayDate(date)}',
                          );
                        },
                        icon: const Icon(Icons.credit_card_rounded),
                        label: Text(
                          'Pay Prescription Due ${_formatInr(due)}',
                        ),
                      ),
                  ],
                ),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: borderColor),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 9,
                        ),
                        decoration: BoxDecoration(
                          color: scheme.primary.withValues(
                            alpha: pureDark ? 0.14 : (isDark ? 0.12 : 0.06),
                          ),
                          border: Border(
                            bottom: BorderSide(
                              color: borderColor.withValues(alpha: 0.6),
                            ),
                          ),
                        ),
                        child: Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: scheme.primary.withValues(
                                  alpha: pureDark ? 0.24 : 0.14,
                                ),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                'RX BILL',
                                style: TextStyle(
                                  color: scheme.primary,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                dateLabel,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.bodySmall?.copyWith(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            const SizedBox(width: 6),
                            HospitalStatusBadge(label: status),
                          ],
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    'Prescription Bill',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: theme.textTheme.titleMedium
                                        ?.copyWith(
                                          fontWeight: FontWeight.w800,
                                          fontSize: 15.5,
                                        ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Container(
                                  width: 28,
                                  height: 28,
                                  decoration: BoxDecoration(
                                    color: innerSurface,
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
                            const SizedBox(height: 8),
                            Row(
                              children: [
                                Icon(
                                  Icons.medication_outlined,
                                  size: 14,
                                  color: scheme.primary,
                                ),
                                const SizedBox(width: 5),
                                Expanded(
                                  child: Text(
                                    due > 0.01
                                        ? '${items.length} item${items.length == 1 ? '' : 's'} • Total ${_formatInr(billed)} • Due ${_formatInr(due)}'
                                        : '${items.length} item${items.length == 1 ? '' : 's'} • Total ${_formatInr(billed)}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: theme.textTheme.bodySmall?.copyWith(
                                      color: scheme.onSurfaceVariant,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                                if (due > 0.01 &&
                                    canInitiatePayment &&
                                    prescriptionIds.isNotEmpty &&
                                    date.isNotEmpty) ...[
                                  const SizedBox(width: 8),
                                  FilledButton.tonal(
                                    style: FilledButton.styleFrom(
                                      visualDensity: VisualDensity.compact,
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 12,
                                        vertical: 6,
                                      ),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(10),
                                      ),
                                    ),
                                    onPressed: () => _openPrescriptionPaySheet(
                                      context,
                                      amount: due,
                                      prescriptionIds: prescriptionIds,
                                      prescriptionDate: date,
                                      billPatientId: billPatientId,
                                      canManageClinicPay: canManageClinicPay,
                                      description:
                                          'Prescription bill ${formatDisplayDate(date)}',
                                    ),
                                    child: Text(
                                      canManageClinicPay
                                          ? 'Collect'
                                          : 'Pay Due',
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ],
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
    bool canManageClinicPay = false,
  }) {
    if (canManageClinicPay) {
      unawaited(
        _ClinicPrescriptionPaymentSheet.show(
          context,
          patientId: billPatientId ?? patientId,
          patientName: patientName,
          patientPhone: patientPhone,
          patientEmail: patientEmail,
          hospitalId: hospitalId,
          dueAmount: amount,
          prescriptionIds: prescriptionIds,
          prescriptionDate: prescriptionDate,
          description: description,
          onSuccess: onPaymentSuccess,
        ),
      );
      return;
    }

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
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
      decoration: BoxDecoration(
        color: color.withValues(
          alpha: pureDark ? 0.16 : (isDark ? 0.15 : 0.08),
        ),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: color.withValues(alpha: pureDark ? 0.30 : 0.22),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 13, color: color),
              const SizedBox(width: 4),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.labelSmall
                      ?.copyWith(fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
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

class _ClinicPrescriptionPaymentSheet extends StatefulWidget {
  const _ClinicPrescriptionPaymentSheet({
    required this.patientId,
    required this.patientName,
    required this.hospitalId,
    required this.dueAmount,
    required this.prescriptionIds,
    required this.prescriptionDate,
    required this.description,
    required this.onSuccess,
    this.patientPhone,
    this.patientEmail,
  });

  final int patientId;
  final String patientName;
  final String? patientPhone;
  final String? patientEmail;
  final int hospitalId;
  final double dueAmount;
  final List<int> prescriptionIds;
  final String prescriptionDate;
  final String description;
  final VoidCallback onSuccess;

  static Future<void> show(
    BuildContext context, {
    required int patientId,
    required String patientName,
    required int hospitalId,
    required double dueAmount,
    required List<int> prescriptionIds,
    required String prescriptionDate,
    required String description,
    required VoidCallback onSuccess,
    String? patientPhone,
    String? patientEmail,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (_) => _ClinicPrescriptionPaymentSheet(
        patientId: patientId,
        patientName: patientName,
        hospitalId: hospitalId,
        dueAmount: dueAmount,
        prescriptionIds: prescriptionIds,
        prescriptionDate: prescriptionDate,
        description: description,
        onSuccess: onSuccess,
        patientPhone: patientPhone,
        patientEmail: patientEmail,
      ),
    );
  }

  @override
  State<_ClinicPrescriptionPaymentSheet> createState() =>
      _ClinicPrescriptionPaymentSheetState();
}

class _ClinicPrescriptionPaymentSheetState
    extends State<_ClinicPrescriptionPaymentSheet> {
  final ApiServices _api = Get.find<ApiServices>();
  final TextEditingController _amountCtrl = TextEditingController();
  final TextEditingController _walletCtrl = TextEditingController();

  String _mode = 'cash';
  bool _useWallet = false;
  bool _submitting = false;
  double _walletBalance = 0;
  int? _membershipId;

  @override
  void initState() {
    super.initState();
    _amountCtrl.text = widget.dueAmount.toStringAsFixed(
      widget.dueAmount == widget.dueAmount.roundToDouble() ? 0 : 2,
    );
    unawaited(_loadBenefits());
  }

  Future<void> _loadBenefits() async {
    try {
      final res = await _api.get(
        '${ApiEndpoints.checkoutPatientBenefits}/${widget.patientId}',
      );
      if (!mounted) return;
      if (res.data is Map && res.data['data'] is Map) {
        final d = res.data['data'] as Map;
        final w = d['wallet'] is Map ? d['wallet'] as Map : null;
        final m = d['membership'] is Map ? d['membership'] as Map : null;
        setState(() {
          _walletBalance = double.tryParse('${w?['cash_balance'] ?? 0}') ?? 0.0;
          _membershipId = int.tryParse('${m?['id'] ?? ''}');
        });
      }
    } catch (_) {}
  }

  @override
  void dispose() {
    _amountCtrl.dispose();
    _walletCtrl.dispose();
    super.dispose();
  }

  Future<void> _submitClinicRxPayment() async {
    final amt = double.tryParse(_amountCtrl.text.trim()) ?? 0;
    if (amt <= 0 || amt > widget.dueAmount + 0.01) {
      Get.snackbar('Invalid Amount', 'Enter a valid amount up to the due.');
      return;
    }
    final reqWallet = _useWallet
        ? (double.tryParse(_walletCtrl.text.trim()) ?? 0)
              .clamp(0, amt < _walletBalance ? amt : _walletBalance)
              .toDouble()
        : 0.0;

    setState(() => _submitting = true);
    try {
      final res = await _api.post(
        ApiEndpoints.storePrescriptionPay,
        data: {
          'hospital_id': widget.hospitalId,
          'patient_id': widget.patientId,
          'date': widget.prescriptionDate,
          'prescription_id': widget.prescriptionIds,
          'paid_amt': amt,
          'payment_mode': _mode,
          if (reqWallet > 0) 'wallet_credit_used': reqWallet,
          if (_membershipId != null && _membershipId! > 0)
            'apply_membership_id': _membershipId,
        },
      );
      if (res.data is Map && res.data['status'] == true) {
        unawaited(HapticFeedback.mediumImpact());
        if (!mounted) return;
        Navigator.pop(context);
        widget.onSuccess();
        Get.snackbar(
          'Prescription Paid',
          'Recorded ₹${amt.round()} via ${_mode.toUpperCase()}.',
          snackPosition: SnackPosition.BOTTOM,
          backgroundColor: AppTheme.successColor,
          colorText: Colors.white,
        );
      } else {
        Get.snackbar(
          'Payment Error',
          res.data is Map
              ? ApiServices.extractErrorMessage(res.data)
              : 'Unable to record prescription payment.',
          snackPosition: SnackPosition.BOTTOM,
        );
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(
        16,
        4,
        16,
        MediaQuery.of(context).viewInsets.bottom + 16,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Collect Prescription Payment',
              style: Theme.of(context).textTheme.titleMedium
                  ?.copyWith(fontWeight: FontWeight.w700),
            ),
            Text(
              '${widget.description} • Due ₹${widget.dueAmount.toStringAsFixed(2)}',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _amountCtrl,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: const InputDecoration(
                labelText: 'Amount to Collect (₹)',
              ),
            ),
            const SizedBox(height: 10),
            DropdownButtonFormField<String>(
              initialValue: _mode,
              decoration: const InputDecoration(labelText: 'Payment Mode'),
              items: const [
                DropdownMenuItem(value: 'cash', child: Text('Cash')),
                DropdownMenuItem(value: 'upi', child: Text('UPI')),
                DropdownMenuItem(value: 'card', child: Text('Card')),
                DropdownMenuItem(
                  value: 'bank_transfer',
                  child: Text('Bank Transfer'),
                ),
                DropdownMenuItem(value: 'cheque', child: Text('Cheque')),
              ],
              onChanged: (v) {
                if (v != null) setState(() => _mode = v);
              },
            ),
            if (_walletBalance > 0) ...[
              const SizedBox(height: 10),
              CheckboxListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                value: _useWallet,
                title: Text(
                  'Use Wallet Credit (₹${_walletBalance.round()} avail)',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                onChanged: (v) {
                  setState(() {
                    _useWallet = v ?? false;
                    if (_useWallet) {
                      final amt =
                          double.tryParse(_amountCtrl.text.trim()) ??
                          widget.dueAmount;
                      _walletCtrl.text =
                          (_walletBalance < amt ? _walletBalance : amt)
                              .floor()
                              .toString();
                    } else {
                      _walletCtrl.clear();
                    }
                  });
                },
              ),
              if (_useWallet)
                TextField(
                  controller: _walletCtrl,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  decoration: const InputDecoration(
                    labelText: 'Wallet Credit to Deduct (₹)',
                    isDense: true,
                  ),
                ),
            ],
            const SizedBox(height: 14),
            FilledButton(
              onPressed: _submitting ? null : _submitClinicRxPayment,
              child: Text(_submitting ? 'Recording…' : 'Record Clinic Payment'),
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: _submitting
                  ? null
                  : () {
                      Navigator.pop(context);
                      RazorpayPaymentSheet.show(
                        context,
                        patientId: widget.patientId,
                        patientName: widget.patientName,
                        patientPhone: widget.patientPhone,
                        patientEmail: widget.patientEmail,
                        hospitalId: widget.hospitalId,
                        initialAmount: widget.dueAmount,
                        initialDescription: widget.description,
                        prescriptionIds: widget.prescriptionIds,
                        prescriptionDate: widget.prescriptionDate,
                        fixedAmount: true,
                        onSuccess: widget.onSuccess,
                      );
                    },
              icon: const Icon(Icons.credit_card_rounded, size: 18),
              label: const Text('Pay Online (Razorpay)'),
            ),
          ],
        ),
      ),
    );
  }
}
