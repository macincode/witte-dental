import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:razorpay_flutter/razorpay_flutter.dart';

import '../../core/constants/api_endpoints.dart';
import '../../core/constants/app_constants.dart';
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
  });

  final String provider;
  final String keyId;
  final bool isLive;
  final bool isConfigured;

  static Future<RazorpayGatewayConfig> fetchForHospital(
    ApiServices api,
    int hospitalId,
  ) async {
    Map<String, dynamic>? paymentSettings;
    var isLive = false;

    try {
      final path = ApiEndpoints.getPaymentSettingsByHospital.replaceAll(
        '{id}',
        '$hospitalId',
      );
      final res = await api.get(path);
      final body = res.data;
      if (body is Map && body['data'] is Map) {
        final data = Map<String, dynamic>.from(body['data'] as Map);
        isLive = data['is_live'] == true || data['is_live'] == 1;
        final nested = data['settings'];
        if (nested is Map) {
          paymentSettings = {
            ...Map<String, dynamic>.from(nested),
            'provider': data['provider'] ?? 'razorpay',
            'is_live': isLive,
          };
        } else {
          paymentSettings = data;
        }
      }
    } catch (_) {
      // Fallback to consolidated /hospital/settings endpoint
    }

    if (paymentSettings == null) {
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
            paymentSettings = Map<String, dynamic>.from(ps);
            isLive =
                paymentSettings['is_live'] == true ||
                paymentSettings['is_live'] == 1;
          }
        }
      } catch (_) {}
    }

    final keyId = (paymentSettings?['key_id'] ?? '').toString().trim();
    final provider = (paymentSettings?['provider'] ?? 'razorpay').toString();
    return RazorpayGatewayConfig(
      provider: provider,
      keyId: keyId,
      isLive: isLive,
      isConfigured: keyId.isNotEmpty,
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
  final VoidCallback? onSuccess;

  @override
  State<_RazorpayPaymentModal> createState() => _RazorpayPaymentModalState();
}

class _RazorpayPaymentModalState extends State<_RazorpayPaymentModal> {
  final ApiServices _api = Get.find<ApiServices>();
  final AuthController _auth = Get.find<AuthController>();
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
          ? widget.initialAmount!.toStringAsFixed(0)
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

    final cfg = _config;
    if (cfg == null || !cfg.isConfigured) {
      Get.snackbar(
        'Razorpay Not Configured',
        'Please configure Razorpay Key ID & Secret in Admin Settings first.',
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
        },
      );

      final body = orderRes.data;
      if (body is! Map || body['success'] != true || body['data'] is! Map) {
        throw Exception(ApiServices.extractErrorMessage(body));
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

      _pendingPaymentId = int.tryParse('${data['payment_id'] ?? ''}');
      final gatewayOrderId = (order['id'] ?? '').toString();
      if (gatewayOrderId.isEmpty) {
        throw Exception('Razorpay order ID was not returned by the server.');
      }

      final options = <String, dynamic>{
        'key': cfg.keyId,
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
    } catch (e) {
      if (mounted) setState(() => _processing = false);
      Get.snackbar(
        'Checkout Failed',
        e.toString(),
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
        'Razorpay payment (${response.paymentId ?? 'Verified'}) recorded.',
        snackPosition: SnackPosition.BOTTOM,
        backgroundColor: AppTheme.successColor,
        colorText: Colors.white,
      );
    } catch (e) {
      Get.snackbar(
        'Verification Error',
        'Payment received by Razorpay (${response.paymentId}), but verification failed: $e',
        snackPosition: SnackPosition.BOTTOM,
        backgroundColor: Colors.orange,
        colorText: Colors.white,
      );
    } finally {
      if (mounted) setState(() => _processing = false);
    }
  }

  void _handlePaymentError(PaymentFailureResponse response) {
    if (mounted) setState(() => _processing = false);
    Get.snackbar(
      'Payment Cancelled',
      response.message ?? 'Transaction failed or dismissed.',
      snackPosition: SnackPosition.BOTTOM,
      backgroundColor: Colors.red.withValues(alpha: 0.9),
      colorText: Colors.white,
    );
  }

  void _handleExternalWallet(ExternalWalletResponse response) {
    Get.snackbar(
      'External Wallet',
      'Selected wallet: ${response.walletName ?? 'External Wallet'}',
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
    final canConfigure =
        _auth.roleId == AppConstants.roleIdAdmin ||
        _auth.roleId == AppConstants.roleIdSuperAdmin;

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
                        'Razorpay Online Payment',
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
                if (cfg != null && cfg.isConfigured)
                  HospitalStatusBadge(label: cfg.isLive ? 'LIVE' : 'TEST'),
              ],
            ),
            const SizedBox(height: 16),
            if (_loadingConfig)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 28),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (cfg == null || !cfg.isConfigured) ...[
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
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Razorpay Gateway Not Configured',
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Hospital #${widget.hospitalId} has no Razorpay Key ID saved yet.',
                      style: theme.textTheme.bodySmall,
                    ),
                    if (canConfigure) ...[
                      const SizedBox(height: 10),
                      OutlinedButton.icon(
                        onPressed: () {
                          Navigator.of(context).pop();
                          Get.toNamed(AppConstants.adminSettingsRoute);
                        },
                        icon: const Icon(Icons.settings_rounded, size: 16),
                        label: const Text('Configure in Settings'),
                      ),
                    ],
                  ],
                ),
              ),
            ] else ...[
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
                        'Key: ${_maskedKey(cfg.keyId)}',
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
              ),
              const SizedBox(height: 14),
              TextField(
                controller: _amountCtrl,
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
                    _processing ? 'Starting Razorpay...' : 'Pay via Razorpay',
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
