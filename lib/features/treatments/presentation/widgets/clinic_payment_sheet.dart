import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';

import '../../../../core/constants/api_endpoints.dart';
import '../../../../core/services/dio_service.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/treatment_formatter.dart';
import '../../../payments/razorpay_payment_helper.dart';
import '../../data/treatment_workflow_service.dart';

/// Modal bottom sheet allowing Admin/Doctor/Admin-Staff to record a clinic
/// payment (with % or flat discount) OR initiate online checkout for a due
/// treatment bill (`store_payment_trans` / payment order).
class ClinicPaymentSheet extends StatefulWidget {
  const ClinicPaymentSheet({
    required this.patientId,
    required this.patientName,
    required this.hospitalId,
    required this.item,
    this.patientPhone,
    this.patientEmail,
    this.onSuccess,
    super.key,
  });

  final int patientId;
  final String patientName;
  final String? patientPhone;
  final String? patientEmail;
  final int hospitalId;
  final WebTreatmentPaymentItem item;
  final VoidCallback? onSuccess;

  static Future<bool?> show(
    BuildContext context, {
    required int patientId,
    required String patientName,
    required int hospitalId,
    required WebTreatmentPaymentItem item,
    String? patientPhone,
    String? patientEmail,
    VoidCallback? onSuccess,
  }) {
    final theme = Theme.of(context);
    final pureDark =
        theme.scaffoldBackgroundColor == AppTheme.pureDarkBackgroundColor;
    return showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      backgroundColor: pureDark
          ? AppTheme.pureDarkSurfaceColor
          : theme.colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => ClinicPaymentSheet(
        patientId: patientId,
        patientName: patientName,
        hospitalId: hospitalId,
        item: item,
        patientPhone: patientPhone,
        patientEmail: patientEmail,
        onSuccess: onSuccess,
      ),
    );
  }

  @override
  State<ClinicPaymentSheet> createState() => _ClinicPaymentSheetState();
}

class _ClinicPaymentSheetState extends State<ClinicPaymentSheet> {
  final TreatmentWorkflowService _service = TreatmentWorkflowService();
  final ApiServices _api = Get.find<ApiServices>();
  final TextEditingController _amountCtrl = TextEditingController();
  final TextEditingController _discountCtrl = TextEditingController();
  final TextEditingController _walletCtrl = TextEditingController();

  String _discountType = ''; // '', 'discount', 'flatrate'
  String _paymentMode = 'cash';
  bool _submitting = false;
  Map<String, dynamic>? _membershipBenefit;
  Map<String, dynamic>? _walletBenefit;
  bool _useWalletCredit = false;
  int? _applyMembershipId;
  String _applyBenefitName = '';

  @override
  void initState() {
    super.initState();
    _discountType = widget.item.discountType;
    if (widget.item.discountInput > 0) {
      _discountCtrl.text = widget.item.discountInput.toStringAsFixed(
        widget.item.discountInput == widget.item.discountInput.roundToDouble()
            ? 0
            : 2,
      );
    }
    _amountCtrl.text = widget.item.dueAmount > 0
        ? widget.item.dueAmount.round().toString()
        : '';
    unawaited(_loadCheckoutBenefits());
  }

  Future<void> _loadCheckoutBenefits() async {
    try {
      final res = await _api.get(
        '${ApiEndpoints.checkoutPatientBenefits}/${widget.patientId}',
      );
      if (!mounted) return;
      if (res.data is Map && res.data['data'] is Map) {
        final d = Map<String, dynamic>.from(res.data['data'] as Map);
        setState(() {
          _membershipBenefit = d['membership'] is Map
              ? Map<String, dynamic>.from(d['membership'] as Map)
              : null;
          _walletBenefit = d['wallet'] is Map
              ? Map<String, dynamic>.from(d['wallet'] as Map)
              : null;
          _applyMembershipId = int.tryParse(
            '${_membershipBenefit?['id'] ?? ''}',
          );
        });
      }
    } catch (_) {}
  }

  @override
  void dispose() {
    _amountCtrl.dispose();
    _discountCtrl.dispose();
    _walletCtrl.dispose();
    super.dispose();
  }

  double get _discountInput => double.tryParse(_discountCtrl.text.trim()) ?? 0;

  double get _effectiveDiscountAmt {
    if (widget.item.discountAmount > 0 && _discountType.isEmpty) {
      return widget.item.discountAmount;
    }
    final total = widget.item.totalAmount;
    if (_discountType == 'discount') {
      final maxAllowed = (total - widget.item.paidAmount)
          .clamp(0, total)
          .toDouble();
      final requested = (total * _discountInput.clamp(0, 100) / 100)
          .roundToDouble();
      return requested > maxAllowed ? maxAllowed : requested;
    }
    if (_discountType == 'flatrate') {
      final maxAllowed = (total - widget.item.paidAmount)
          .clamp(0, total)
          .toDouble();
      final requested = (_discountInput > total ? total : _discountInput)
          .roundToDouble();
      return requested > maxAllowed ? maxAllowed : requested;
    }
    return 0;
  }

  double get _payableAfterDiscount =>
      (widget.item.totalAmount - _effectiveDiscountAmt)
          .clamp(0, double.infinity)
          .toDouble();

  double get _currentDue => (_payableAfterDiscount - widget.item.paidAmount)
      .clamp(0, double.infinity)
      .toDouble();

  bool get _isSettled => widget.item.dueAmount <= 0.01;

  String _backendDateString() {
    // Web uses YYYY-MM-DD (or raw row date); convert DD-MM-YYYY back if needed.
    final raw = widget.item.dateDisplay;
    final dmy = RegExp(r'^(\d{2})-(\d{2})-(\d{4})$').firstMatch(raw);
    if (dmy != null) {
      return '${dmy.group(3)}-${dmy.group(2)}-${dmy.group(1)}';
    }
    if (RegExp(r'^\d{4}-\d{2}-\d{2}').hasMatch(raw)) return raw;
    return DateFormat('yyyy-MM-dd').format(DateTime.now());
  }

  Future<void> _submitClinicPayment() async {
    final amt = double.tryParse(_amountCtrl.text.trim()) ?? 0;
    if (amt < 0 || (_discountType.isEmpty && amt <= 0)) {
      Get.snackbar('Invalid Amount', 'Enter a valid payment amount.');
      return;
    }
    if (amt > _currentDue + 0.01) {
      Get.snackbar(
        'Amount Too High',
        'Payment cannot exceed due amount of ₹${_currentDue.round()}.',
      );
      return;
    }
    if (_payableAfterDiscount < widget.item.paidAmount - 0.01) {
      Get.snackbar(
        'Discount Too High',
        'The discounted bill cannot be less than the amount already paid.',
      );
      return;
    }
    if (_isSettled && _discountInput != widget.item.discountInput) {
      Get.snackbar(
        'Bill Settled',
        'Discounts can only be changed before the bill is settled.',
      );
      return;
    }
    if (widget.item.appointmentId == null) {
      Get.snackbar(
        'Missing Appointment Reference',
        'This treatment bill does not have an associated appointment ID.',
      );
      return;
    }

    setState(() => _submitting = true);
    try {
      final balance = (_currentDue - amt).clamp(0, double.infinity).toDouble();
      final walletAvail =
          double.tryParse('${_walletBenefit?['cash_balance'] ?? 0}') ?? 0;
      final reqWallet = _useWalletCredit
          ? (double.tryParse(_walletCtrl.text.trim()) ?? 0)
                .clamp(0, amt < walletAvail ? amt : walletAvail)
                .toDouble()
          : 0.0;
      await _service.recordClinicPayment(
        patientId: widget.patientId,
        date: _backendDateString(),
        appointmentId: widget.item.appointmentId!,
        paidAmt: amt,
        paymentMode: amt > 0 ? _paymentMode : null,
        balance: balance,
        alreadyPaid: widget.item.paidAmount,
        treatmentId: widget.item.treatmentId?.toString(),
        serviceId: widget.item.serviceId,
        discountType: _discountType.isNotEmpty ? _discountType : null,
        discount: _discountCtrl.text.trim().isNotEmpty
            ? _discountCtrl.text.trim()
            : null,
        discountAmt: _effectiveDiscountAmt > 0 ? _effectiveDiscountAmt : null,
        walletCreditUsed: reqWallet > 0 ? reqWallet : null,
        applyMembershipId: _applyMembershipId,
        applyBenefitName: _applyBenefitName.isNotEmpty
            ? _applyBenefitName
            : null,
        status: balance <= 0.01 ? 'Completed' : 'Inprogress',
      );
      unawaited(HapticFeedback.mediumImpact());
      if (!mounted) return;
      Navigator.of(context).pop(true);
      Get.snackbar(
        'Payment Recorded',
        '₹${amt.round()} recorded for ${widget.item.title}.',
        snackPosition: SnackPosition.BOTTOM,
        backgroundColor: AppTheme.successColor,
        colorText: Colors.white,
      );
    } catch (e) {
      if (mounted) {
        Get.snackbar(
          'Payment Failed',
          '$e',
          snackPosition: SnackPosition.BOTTOM,
          backgroundColor: Colors.red.withValues(alpha: 0.9),
          colorText: Colors.white,
        );
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  Future<void> _saveDiscountOnly() async {
    if (_isSettled || _discountType.isEmpty) return;
    if (_payableAfterDiscount < widget.item.paidAmount - 0.01) {
      Get.snackbar(
        'Discount Too High',
        'The discounted bill cannot be less than the amount already paid.',
      );
      return;
    }
    if (widget.item.appointmentId == null) {
      Get.snackbar(
        'Missing Appointment Reference',
        'This treatment bill does not have an associated appointment ID.',
      );
      return;
    }

    setState(() => _submitting = true);
    try {
      await _service.recordClinicPayment(
        patientId: widget.patientId,
        date: _backendDateString(),
        appointmentId: widget.item.appointmentId!,
        paidAmt: 0,
        balance: _currentDue,
        alreadyPaid: widget.item.paidAmount,
        treatmentId: widget.item.treatmentId?.toString(),
        serviceId: widget.item.serviceId,
        discountType: _discountType,
        discount: _discountCtrl.text.trim(),
        discountAmt: _effectiveDiscountAmt,
        status: _currentDue <= 0.01 ? 'Completed' : 'Inprogress',
      );
      if (!mounted) return;
      Navigator.of(context).pop(true);
      Get.snackbar(
        'Discount Saved',
        'The bill discount has been saved. No payment was collected.',
        snackPosition: SnackPosition.BOTTOM,
        backgroundColor: AppTheme.successColor,
        colorText: Colors.white,
      );
    } catch (e) {
      if (mounted) {
        Get.snackbar(
          'Discount Not Saved',
          '$e',
          snackPosition: SnackPosition.BOTTOM,
          backgroundColor: Colors.red.withValues(alpha: 0.9),
          colorText: Colors.white,
        );
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  Future<void> _payOnline() async {
    final amt = double.tryParse(_amountCtrl.text.trim()) ?? _currentDue;
    Navigator.of(context).pop(false);
    await RazorpayPaymentSheet.show(
      context,
      patientId: widget.patientId,
      patientName: widget.patientName,
      patientPhone: widget.patientPhone,
      patientEmail: widget.patientEmail,
      hospitalId: widget.hospitalId,
      initialAmount: amt > 0 ? amt : widget.item.dueAmount,
      initialDescription: '${widget.item.title} (${widget.item.typeOrTooth})',
      treatmentId: widget.item.treatmentId,
      appointmentId: widget.item.appointmentId,
      serviceId: widget.item.serviceId,
      onSuccess: widget.onSuccess,
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final pureDark =
        theme.scaffoldBackgroundColor == AppTheme.pureDarkBackgroundColor;
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return Padding(
      padding: EdgeInsets.fromLTRB(16, 4, 16, 18 + bottomInset),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: scheme.primary.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    Icons.point_of_sale_rounded,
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
                        'Payment details',
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      Text(
                        '${widget.item.title} • ${widget.item.typeOrTooth}',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: pureDark
                    ? AppTheme.pureDarkContainerHigh
                    : scheme.primary.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: pureDark
                      ? AppTheme.pureDarkBorderColor
                      : scheme.primary.withValues(alpha: 0.2),
                ),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  _MiniStat('Total', '₹${widget.item.totalAmount.round()}'),
                  _MiniStat('Paid', '₹${widget.item.paidAmount.round()}'),
                  _MiniStat('Net Payable', '₹${_payableAfterDiscount.round()}'),
                  _MiniStat(
                    'Due',
                    '₹${_currentDue.round()}',
                    highlight: AppTheme.errorColor,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            if (!_isSettled) ...[
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Discount',
                    style: Theme.of(context).textTheme.titleSmall
                        ?.copyWith(fontWeight: FontWeight.w700),
                  ),
                  if (widget.item.paidAmount > 0)
                    Text(
                      'May be adjusted before settlement',
                      style: Theme.of(context).textTheme.labelSmall
                          ?.copyWith(color: scheme.onSurfaceVariant),
                    ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      initialValue: _discountType,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        labelText: 'Discount Type',
                        isDense: true,
                      ),
                      items: const [
                        DropdownMenuItem(value: '', child: Text('No Discount')),
                        DropdownMenuItem(
                          value: 'discount',
                          child: Text('Percentage (%)'),
                        ),
                        DropdownMenuItem(
                          value: 'flatrate',
                          child: Text('Flat (₹)'),
                        ),
                      ],
                      onChanged: (v) {
                        setState(() {
                          _discountType = v ?? '';
                          if (_discountType.isEmpty) _discountCtrl.clear();
                          _amountCtrl.text = _currentDue.round().toString();
                        });
                      },
                    ),
                  ),
                  if (_discountType.isNotEmpty) ...[
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextFormField(
                        controller: _discountCtrl,
                        keyboardType: TextInputType.number,
                        decoration: InputDecoration(
                          labelText: _discountType == 'discount'
                              ? 'Discount %'
                              : 'Flat Amount (₹)',
                          isDense: true,
                        ),
                        onChanged: (_) => setState(() {
                          _amountCtrl.text = _currentDue.round().toString();
                        }),
                      ),
                    ),
                  ],
                ],
              ),
              if (_discountType.isNotEmpty) ...[
                const SizedBox(height: 8),
                Align(
                  alignment: Alignment.centerRight,
                  child: OutlinedButton.icon(
                    onPressed: _submitting ? null : _saveDiscountOnly,
                    icon: const Icon(Icons.discount_outlined),
                    label: const Text('Save discount only'),
                  ),
                ),
              ],
              const SizedBox(height: 12),
            ],
            if (_isSettled)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Text(
                  'This bill is settled. No payment or discount changes are available.',
                  style: Theme.of(context).textTheme.bodySmall
                      ?.copyWith(color: scheme.onSurfaceVariant),
                ),
              )
            else ...[
              const SizedBox(height: 12),
              TextFormField(
                controller: _amountCtrl,
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                decoration: InputDecoration(
                  labelText: 'Amount to collect (₹)',
                  prefixIcon: const Icon(Icons.currency_rupee_rounded),
                  helperText: 'Current due: ₹${_currentDue.round()}',
                ),
                onChanged: (_) => setState(() {}),
              ),
              const SizedBox(height: 10),
              DropdownButtonFormField<String>(
                initialValue: _paymentMode,
                isExpanded: true,
                decoration: const InputDecoration(
                  labelText: 'Payment mode',
                  prefixIcon: Icon(Icons.payments_outlined),
                ),
                items: const [
                  DropdownMenuItem(value: 'cash', child: Text('Cash')),
                  DropdownMenuItem(value: 'upi', child: Text('UPI')),
                  DropdownMenuItem(value: 'card', child: Text('Card')),
                  DropdownMenuItem(
                    value: 'bank_transfer',
                    child: Text('Bank transfer'),
                  ),
                  DropdownMenuItem(value: 'cheque', child: Text('Cheque')),
                  DropdownMenuItem(value: 'other', child: Text('Other')),
                ],
                onChanged: (value) {
                  if (value != null) setState(() => _paymentMode = value);
                },
              ),
              const SizedBox(height: 8),
              if (_membershipBenefit != null && !_isSettled)
                Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: scheme.primary.withValues(alpha: 0.06),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: scheme.primary.withValues(alpha: 0.25),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              '${_membershipBenefit!['plan_name'] ?? 'Membership'} (${_membershipBenefit!['discount_pct'] ?? 0}% Off)',
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 12,
                              ),
                            ),
                          ),
                          if ((double.tryParse(
                                    '${_membershipBenefit!['discount_pct'] ?? 0}',
                                  ) ??
                                  0) >
                              0)
                            TextButton(
                              onPressed: () {
                                setState(() {
                                  _discountType = 'discount';
                                  _discountCtrl.text =
                                      '${_membershipBenefit!['discount_pct']}';
                                  _amountCtrl.text = _currentDue
                                      .round()
                                      .toString();
                                });
                              },
                              child: const Text('Apply Discount'),
                            ),
                        ],
                      ),
                      if (_membershipBenefit!['quotas'] is List &&
                          (_membershipBenefit!['quotas'] as List).isNotEmpty)
                        DropdownButtonFormField<String>(
                          initialValue: _applyBenefitName,
                          isExpanded: true,
                          decoration: const InputDecoration(
                            labelText: 'Redeem Benefit Quota (Optional)',
                            isDense: true,
                          ),
                          items: [
                            const DropdownMenuItem(
                              value: '',
                              child: Text('Do not consume quota'),
                            ),
                            ...(_membershipBenefit!['quotas'] as List)
                                .whereType<Map>()
                                .map((q) {
                                  final rem =
                                      int.tryParse('${q['remaining'] ?? 0}') ??
                                      0;
                                  final name = '${q['name'] ?? ''}';
                                  return DropdownMenuItem(
                                    value: name,
                                    enabled: rem > 0,
                                    child: Text(
                                      '$name ($rem/${q['quota'] ?? 0} left)',
                                    ),
                                  );
                                }),
                          ],
                          onChanged: (v) =>
                              setState(() => _applyBenefitName = v ?? ''),
                        ),
                    ],
                  ),
                ),
              if ((double.tryParse('${_walletBenefit?['cash_balance'] ?? 0}') ??
                      0) >
                  0)
                Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: Colors.teal.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Column(
                    children: [
                      CheckboxListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        value: _useWalletCredit,
                        title: Text(
                          'Use Loyalty Wallet Credit (₹${_walletBenefit!['cash_balance']} avail)',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        onChanged: (v) {
                          setState(() {
                            _useWalletCredit = v ?? false;
                            if (_useWalletCredit) {
                              final avail =
                                  double.tryParse(
                                    '${_walletBenefit?['cash_balance'] ?? 0}',
                                  ) ??
                                  0;
                              final amt =
                                  double.tryParse(_amountCtrl.text.trim()) ??
                                  _currentDue;
                              _walletCtrl.text = (avail < amt ? avail : amt)
                                  .floor()
                                  .toString();
                            } else {
                              _walletCtrl.clear();
                            }
                          });
                        },
                      ),
                      if (_useWalletCredit)
                        TextFormField(
                          controller: _walletCtrl,
                          keyboardType: TextInputType.number,
                          inputFormatters: [
                            FilteringTextInputFormatter.digitsOnly,
                          ],
                          decoration: const InputDecoration(
                            labelText: 'Wallet credit amount to deduct (₹)',
                            isDense: true,
                          ),
                        ),
                    ],
                  ),
                ),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  ActionChip(
                    label: const Text('25%'),
                    onPressed: _currentDue <= 0
                        ? null
                        : () => setState(
                            () => _amountCtrl.text = (_currentDue / 4)
                                .round()
                                .clamp(1, _currentDue.round())
                                .toString(),
                          ),
                  ),
                  ActionChip(
                    label: const Text('50%'),
                    onPressed: _currentDue <= 0
                        ? null
                        : () => setState(
                            () => _amountCtrl.text = (_currentDue / 2)
                                .round()
                                .clamp(1, _currentDue.round())
                                .toString(),
                          ),
                  ),
                  ActionChip(
                    label: Text('Full due · ₹${_currentDue.round()}'),
                    onPressed: _currentDue <= 0
                        ? null
                        : () => setState(
                            () => _amountCtrl.text = _currentDue
                                .round()
                                .toString(),
                          ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                _amountCtrl.text.isEmpty
                    ? 'Record a partial amount now or collect the full due.'
                    : 'After this payment, ₹${(_currentDue - (double.tryParse(_amountCtrl.text) ?? 0)).clamp(0, double.infinity).round()} will remain due.',
                style: Theme.of(context).textTheme.bodySmall
                    ?.copyWith(color: scheme.onSurfaceVariant),
              ),
              const SizedBox(height: 12),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: scheme.primaryContainer.withValues(alpha: 0.35),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  'Each collection is recorded separately. A partial payment lowers the due; paying the full due settles the bill. Discounts must be saved before settlement and cannot reduce the bill below the amount already paid.',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ),
            ],
            const SizedBox(height: 16),
            Row(
              children: [
                if (!_isSettled) ...[
                  Expanded(
                    child: FilledButton.icon(
                      onPressed:
                          _submitting ||
                              (_amountCtrl.text.trim().isEmpty &&
                                  _discountType.isEmpty)
                          ? null
                          : _submitClinicPayment,
                      icon: _submitting
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Icon(Icons.payments_outlined),
                      label: const Text('Record payment'),
                    ),
                  ),
                  if (_currentDue > 0.01) const SizedBox(width: 10),
                  if (_currentDue > 0.01)
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: _submitting ? null : _payOnline,
                        icon: const Icon(Icons.credit_card_rounded),
                        label: const Text('Pay Online'),
                      ),
                    ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _MiniStat extends StatelessWidget {
  const _MiniStat(this.label, this.value, {this.highlight});
  final String label;
  final String value;
  final Color? highlight;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: Theme.of(context).textTheme.labelSmall),
        Text(
          value,
          style: Theme.of(context).textTheme.titleSmall
              ?.copyWith(fontWeight: FontWeight.w700, color: highlight),
        ),
      ],
    );
  }
}
