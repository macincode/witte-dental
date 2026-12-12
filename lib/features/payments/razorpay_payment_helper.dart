import 'package:dio/dio.dart' show DioException, Options;
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:razorpay_flutter/razorpay_flutter.dart';

import '../../core/constants/api_endpoints.dart';
import '../../core/services/dio_service.dart';
import '../../core/theme/app_theme.dart';
import '../auth/presentation/controllers/auth_controller.dart';
import '../shared/widgets/hospital_ui.dart';

class RazorpayGatewayConfig {
  const RazorpayGatewayConfig({
    required this.provider,
    required this.keyId,
    required this.isLive,
    required this.isConfigured,
    required this.source,
  });

  final String provider;
  final String keyId;
  final bool isLive;
  final bool isConfigured;
  final String source;

  static Future<RazorpayGatewayConfig> fetchForHospital(
    ApiServices api,
    int hospitalId,
  ) async {
    // Primary: backend public config endpoint (resolves hospital override or server .env)
    try {
      final res = await api.get(
        ApiEndpoints.patientPaymentConfig,
        queryParameters: {'hospital_id': hospitalId},
      );
      final body = res.data;
      if (body is Map && body['data'] is Map) {
        final data = Map<String, dynamic>.from(body['data'] as Map);
        final keyId = (data['key_id'] ?? '').toString().trim();
        if (keyId.isNotEmpty) {
          return RazorpayGatewayConfig(
            provider: data['checkout_supported'] == true
                ? 'razorpay'
                : (data['provider'] ?? 'unsupported').toString(),
            keyId: keyId,
            isLive: data['is_live'] == true || data['is_live'] == 1,
            isConfigured: true,
            source: (data['source'] ?? 'backend_env').toString(),
          );
        }
      }
    } catch (_) {}

    // Fallback: consolidated /hospital/settings endpoint
    try {
      final res = await api.get(
        ApiEndpoints.getHospitalSettings,
        queryParameters: {'hospital_id': hospitalId},
      );
      final body = res.data;
      if (body is Map && body['data'] is Map) {
        final data = Map<String, dynamic>.from(body['data'] as Map);
        final ps = data['payment_settings'];
        if (ps is Map) {
          final keyId = (ps['key_id'] ?? '').toString().trim();
          if (keyId.isNotEmpty) {
            return RazorpayGatewayConfig(
              provider: (ps['provider'] ?? 'razorpay').toString(),
              keyId: keyId,
              isLive: ps['is_live'] == true || ps['is_live'] == 1,
              isConfigured: true,
              source: (ps['source'] ?? 'backend_env').toString(),
            );
          }
        }
      }
    } catch (_) {}

    return const RazorpayGatewayConfig(
      provider: 'razorpay',
      keyId: '',
      isLive: false,
      isConfigured: false,
      source: 'none',
    );
  }
}

class RazorpayPaymentSheet {
  static Future<void> show(
    BuildContext context, {
    required int patientId,
    required String patientName,
    String? patientPhone,
    String? patientEmail,
    int? hospitalId,
    double? initialAmount,
    String? initialDescription,
    int? treatmentId,
    int? appointmentId,
    int? serviceId,
    int? paymentTransactionId,
    List<int>? prescriptionIds,
    String? prescriptionDate,
    bool fixedAmount = false,
    VoidCallback? onSuccess,
  }) async {
    final auth = Get.find<AuthController>();
    final activeHospId = hospitalId ?? auth.activeHospitalId ?? 1;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
        child: _RazorpayPaymentModal(
          patientId: patientId,
          patientName: patientName,
          patientPhone: patientPhone,
          patientEmail: patientEmail,
          hospitalId: activeHospId,
          initialAmount: initialAmount,
          initialDescription: initialDescription,
          treatmentId: treatmentId,
          appointmentId: appointmentId,
          serviceId: serviceId,
          paymentTransactionId: paymentTransactionId,
          prescriptionIds: prescriptionIds,
          prescriptionDate: prescriptionDate,
          fixedAmount: fixedAmount,
          onSuccess: onSuccess,
        ),
      ),
    );
  }
}

class _RazorpayPaymentModal extends StatefulWidget {
  const _RazorpayPaymentModal({
    required this.patientId,
    required this.patientName,
    required this.hospitalId,
    this.patientPhone,
    this.patientEmail,
    this.initialAmount,
    this.initialDescription,
    this.treatmentId,
    this.appointmentId,
    this.serviceId,
    this.paymentTransactionId,
    this.prescriptionIds,
    this.prescriptionDate,
    this.fixedAmount = false,
    this.onSuccess,
  });

  final int patientId;
  final String patientName;
  final int hospitalId;
  final String? patientPhone;
  final String? patientEmail;
  final double? initialAmount;
  final String? initialDescription;
  final int? treatmentId;
  final int? appointmentId;
  final int? serviceId;
  final int? paymentTransactionId;
  final List<int>? prescriptionIds;
  final String? prescriptionDate;
  final bool fixedAmount;
  final VoidCallback? onSuccess;

  @override
  State<_RazorpayPaymentModal> createState() => _RazorpayPaymentModalState();
}

class _RazorpayPaymentModalState extends State<_RazorpayPaymentModal> {
  final ApiServices _api = Get.find<ApiServices>();
  final Razorpay _razorpay = Razorpay();

  late final TextEditingController _amountCtrl;
  late final TextEditingController _descCtrl;

  bool _loadingConfig = true;
  bool _processing = false;
  RazorpayGatewayConfig? _config;
  int? _pendingPaymentId;

  @override
  void initState() {
    super.initState();
    _amountCtrl = TextEditingController(
      text: widget.initialAmount != null && widget.initialAmount! > 0
          ? widget.initialAmount == widget.initialAmount!.roundToDouble()
                ? widget.initialAmount!.toStringAsFixed(0)
                : widget.initialAmount!.toStringAsFixed(2)
          : '',
    );
    _descCtrl = TextEditingController(
      text: (widget.initialDescription ?? '').isNotEmpty
          ? widget.initialDescription!
          : 'Dental Treatment Payment',
    );

    _razorpay.on(Razorpay.EVENT_PAYMENT_SUCCESS, _handlePaymentSuccess);
    _razorpay.on(Razorpay.EVENT_PAYMENT_ERROR, _handlePaymentError);
    _razorpay.on(Razorpay.EVENT_EXTERNAL_WALLET, _handleExternalWallet);
    _loadGatewayConfig();
  }

  @override
  void dispose() {
    _razorpay.clear();
    _amountCtrl.dispose();
    _descCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadGatewayConfig() async {
    setState(() => _loadingConfig = true);
    final cfg = await RazorpayGatewayConfig.fetchForHospital(
      _api,
      widget.hospitalId,
    );
    if (mounted) {
      setState(() {
        _config = cfg;
        _loadingConfig = false;
      });
    }
  }

  Future<void> _startRazorpayCheckout() async {
    if (_loadingConfig || _config == null || !_config!.isConfigured) {
      Get.snackbar(
        'Online payment unavailable',
        'Online payment is not available right now. Please contact the clinic.',
        snackPosition: SnackPosition.BOTTOM,
      );
      return;
    }
    if (_config!.provider.toLowerCase() != 'razorpay') {
      Get.snackbar(
        'Online payment unavailable',
        'Online payment is not supported in this app for the clinic’s current setup. Please contact the clinic.',
        snackPosition: SnackPosition.BOTTOM,
      );
      return;
    }
    final amount = double.tryParse(_amountCtrl.text.trim());
    final description = _descCtrl.text.trim();
    if (amount == null || amount <= 0) {
      Get.snackbar(
        'Invalid Amount',
        'Please enter a valid payment amount greater than 0.',
        snackPosition: SnackPosition.BOTTOM,
      );
      return;
    }
    if (description.isEmpty) {
      Get.snackbar(
        'Missing Description',
        'Please enter a short payment description.',
        snackPosition: SnackPosition.BOTTOM,
      );
      return;
    }

    setState(() => _processing = true);
    try {
      final orderRes = await _api.post(
        ApiEndpoints.createPatientPaymentOrder,
        data: {
          'hospital_id': widget.hospitalId,
          'patient_id': widget.patientId,
          'amount': amount,
          'description': description,
          if (widget.treatmentId != null) 'treatment_id': widget.treatmentId,
          if (widget.appointmentId != null)
            'appointment_id': widget.appointmentId,
          if (widget.serviceId != null) 'service_id': widget.serviceId,
          if (widget.paymentTransactionId != null)
            'payment_transaction_id': widget.paymentTransactionId,
          if (widget.prescriptionIds?.isNotEmpty == true)
            'prescription_ids': widget.prescriptionIds,
          if (widget.prescriptionDate != null)
            'prescription_date': widget.prescriptionDate,
        },
        options: Options(
          validateStatus: (status) => status != null && status <= 500,
          extra: const {'suppressErrorPage': true},
        ),
      );

      final body = orderRes.data;
      if (body is! Map || body['success'] != true || body['data'] is! Map) {
        throw Exception(
          ApiServices.extractErrorMessage(
            body,
            fallback: 'Unable to start online payment.',
          ),
        );
      }

      final data = Map<String, dynamic>.from(body['data'] as Map);
      final order = data['order'] is Map
          ? Map<String, dynamic>.from(data['order'] as Map)
          : <String, dynamic>{};
      final patientMap = data['patient'] is Map
          ? Map<String, dynamic>.from(data['patient'] as Map)
          : <String, dynamic>{};
      final hospitalMap = data['hospital'] is Map
          ? Map<String, dynamic>.from(data['hospital'] as Map)
          : <String, dynamic>{};

      final resolvedKey = (data['razorpay_key'] ?? _config?.keyId ?? '')
          .toString()
          .trim();
      if (resolvedKey.isEmpty) {
        throw Exception('Online payment is unavailable.');
      }

      _pendingPaymentId = int.tryParse('${data['payment_id'] ?? ''}');
      final gatewayOrderId = (order['id'] ?? '').toString();
      if (gatewayOrderId.isEmpty) {
        throw Exception('Unable to start online payment.');
      }

      final options = <String, dynamic>{
        'key': resolvedKey,
        'amount': order['amount'] ?? (amount * 100).round(),
        'currency': order['currency'] ?? 'INR',
        'name': (hospitalMap['name'] ?? 'Witte Dental Hospital').toString(),
        'description': description,
        'order_id': gatewayOrderId,
        'prefill': {
          'name': widget.patientName,
          'contact':
              widget.patientPhone ?? (patientMap['phone'] ?? '').toString(),
          'email':
              widget.patientEmail ??
              (patientMap['email'] ?? 'patient@wittedental.com').toString(),
        },
        'notes': {
          'payment_id': '${_pendingPaymentId ?? ''}',
          'patient_id': '${widget.patientId}',
          'hospital_id': '${widget.hospitalId}',
        },
        'theme': {'color': '#145BD9'},
      };

      _razorpay.open(options);
    } on DioException {
      if (mounted) setState(() => _processing = false);
      Get.snackbar(
        'Checkout Failed',
        'Unable to start online payment. Please try again.',
        snackPosition: SnackPosition.BOTTOM,
        backgroundColor: Colors.red.withValues(alpha: 0.9),
        colorText: Colors.white,
      );
    } catch (_) {
      if (mounted) setState(() => _processing = false);
      Get.snackbar(
        'Checkout Failed',
        'Please try again or contact the clinic.',
        snackPosition: SnackPosition.BOTTOM,
        backgroundColor: Colors.red.withValues(alpha: 0.9),
        colorText: Colors.white,
      );
    }
  }

  Future<void> _handlePaymentSuccess(PaymentSuccessResponse response) async {
    try {
      final res = await _api.post(
        ApiEndpoints.verifyPatientPayment,
        data: {
          'payment_id': _pendingPaymentId,
          'gateway_payment_id': response.paymentId ?? '',
          'gateway_order_id': response.orderId ?? '',
          if ((response.signature ?? '').isNotEmpty)
            'signature': response.signature,
        },
        options: Options(
          validateStatus: (status) => status != null && status <= 500,
          extra: const {'suppressErrorPage': true},
        ),
      );
      final body = res.data;
      final verified = body is Map && body['success'] == true;
      if (!verified) {
        throw Exception(ApiServices.extractErrorMessage(body));
      }

      if (mounted) {
        Navigator.of(context).pop();
      }
      widget.onSuccess?.call();
      Get.snackbar(
        'Payment Successful',
        'Payment (${response.paymentId ?? 'Verified'}) recorded.',
        snackPosition: SnackPosition.BOTTOM,
        backgroundColor: AppTheme.successColor,
        colorText: Colors.white,
      );
    } catch (_) {
      Get.snackbar(
        'Verification Error',
        'Payment was received, but confirmation is pending. Please refresh before trying again.',
        snackPosition: SnackPosition.BOTTOM,
        backgroundColor: Colors.orange,
        colorText: Colors.white,
      );
    } finally {
      if (mounted) setState(() => _processing = false);
    }
  }

  void _handlePaymentError(PaymentFailureResponse _) {
    if (mounted) setState(() => _processing = false);
    Get.snackbar(
      'Payment Cancelled',
      'The transaction was cancelled or could not be completed.',
      snackPosition: SnackPosition.BOTTOM,
      backgroundColor: Colors.red.withValues(alpha: 0.9),
      colorText: Colors.white,
    );
  }

  void _handleExternalWallet(ExternalWalletResponse _) {
    Get.snackbar(
      'Payment Method',
      'Continue with the selected payment method.',
      snackPosition: SnackPosition.BOTTOM,
    );
  }

  String _maskedKey(String key) {
    if (key.length <= 10) return key;
    return '${key.substring(0, 8)}...${key.substring(key.length - 4)}';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cfg = _config;
    final auth = Get.find<AuthController>();
    final canViewGatewayDetails = auth.isAdmin || auth.isSuperAdmin;

    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(
                  backgroundColor: AppTheme.primaryColor.withValues(
                    alpha: 0.14,
                  ),
                  child: const Icon(
                    Icons.credit_card_rounded,
                    color: AppTheme.primaryColor,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Online Payment',
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        'Patient: ${widget.patientName}',
                        style: theme.textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
                if (canViewGatewayDetails && cfg != null && cfg.isConfigured)
                  HospitalStatusBadge(label: cfg.isLive ? 'LIVE' : 'TEST'),
              ],
            ),
            const SizedBox(height: 16),
            if (_loadingConfig)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 28),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (cfg == null || !cfg.isConfigured)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppTheme.warningColor.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: AppTheme.warningColor.withValues(alpha: 0.4),
                  ),
                ),
                child: Text(
                  'Something went wrong.',
                  style: theme.textTheme.bodySmall,
                ),
              )
            else ...[
              if (canViewGatewayDetails)
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.surfaceContainerHighest.withValues(
                      alpha: 0.45,
                    ),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.verified_user_outlined,
                        size: 18,
                        color: AppTheme.successColor,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Server Key: ${_maskedKey(cfg.keyId)}',
                          style: theme.textTheme.bodySmall?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      Text(
                        cfg.provider.toUpperCase(),
                        style: theme.textTheme.labelSmall?.copyWith(
                          fontWeight: FontWeight.w800,
                          color: AppTheme.primaryColor,
                        ),
                      ),
                    ],
                  ),
                )
              else
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.surfaceContainerHighest.withValues(
                      alpha: 0.45,
                    ),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Text('Secure online payment is ready.'),
                ),
              const SizedBox(height: 14),
              TextField(
                controller: _amountCtrl,
                readOnly: widget.fixedAmount,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: const InputDecoration(
                  labelText: 'Amount (INR ₹)',
                  prefixText: '₹ ',
                  hintText: 'e.g. 1500',
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _descCtrl,
                decoration: const InputDecoration(
                  labelText: 'Payment Description',
                  hintText: 'Consultation, Root Canal, X-Ray...',
                ),
              ),
              const SizedBox(height: 18),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: _processing ? null : _startRazorpayCheckout,
                  icon: _processing
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Icon(Icons.lock_open_rounded),
                  label: Text(
                    _processing ? 'Starting payment...' : 'Continue to Payment',
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
