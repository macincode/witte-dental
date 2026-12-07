import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../../core/constants/api_endpoints.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../../core/controllers/language_controller.dart';
import '../../../../core/controllers/theme_controller.dart';
import '../../../../core/services/dio_service.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../auth/presentation/controllers/auth_controller.dart';
import '../../../shared/widgets/admin_bottom_nav.dart';
import '../../../shared/widgets/hospital_ui.dart';
import '../../../shared/widgets/role_based_drawer.dart';

class AdminSettingsScreen extends StatefulWidget {
  const AdminSettingsScreen({super.key});

  @override
  State<AdminSettingsScreen> createState() => _AdminSettingsScreenState();
}

class _AdminSettingsScreenState extends State<AdminSettingsScreen> {
  final ApiServices _api = Get.find<ApiServices>();
  final AuthController _auth = Get.find<AuthController>();
  final ThemeController _theme = Get.find<ThemeController>();
  final LanguageController _language = Get.find<LanguageController>();

  bool _loadingSettings = true;
  bool _savingNotifications = false;
  Map<String, dynamic> _hospitalSettings = {};
  Map<String, dynamic> _notifications = {
    'appointment_reminders': true,
    'welcome_messages': true,
    'report_notifications': true,
    'bill_notifications': true,
    'payment_confirmations': true,
  };
  String _geminiKey = '';
  String _geminiModel = 'gemini-3.8-flash';
  String _razorpayKeyId = '';
  String _razorpayKeySecret = '';
  String _razorpayWebhookSecret = '';
  bool _razorpayLive = false;

  @override
  void initState() {
    super.initState();
    _loadHospitalSettings();
  }

  int get _hospitalId => _auth.activeHospitalId ?? 1;

  Future<void> _loadHospitalSettings() async {
    setState(() => _loadingSettings = true);
    try {
      final res = await _api.get(
        ApiEndpoints.getHospitalSettings,
        queryParameters: {'hospital_id': _hospitalId},
      );
      final body = res.data;
      if (mounted && body is Map && body['data'] is Map) {
        final data = Map<String, dynamic>.from(body['data'] as Map);
        final notif = data['notification_settings'];
        final ai = data['ai_settings'];
        final pay = data['payment_settings'];
        setState(() {
          _hospitalSettings = data;
          if (notif is Map) {
            _notifications = Map<String, dynamic>.from(notif);
          }
          if (ai is Map) {
            _geminiKey = (ai['gemini_api_key'] ?? '').toString();
            _geminiModel = (ai['gemini_model'] ?? 'gemini-3.8-flash')
                .toString();
          }
          if (pay is Map) {
            _razorpayKeyId = (pay['key_id'] ?? '').toString();
            _razorpayKeySecret = (pay['key_secret'] ?? '').toString();
            _razorpayWebhookSecret = (pay['webhook_secret'] ?? '').toString();
            _razorpayLive = pay['is_live'] == true || pay['is_live'] == 1;
          }
        });
      }

      try {
        final payRes = await _api.get(
          ApiEndpoints.getPaymentSettingsByHospital.replaceAll(
            '{id}',
            '$_hospitalId',
          ),
        );
        final payBody = payRes.data;
        if (mounted && payBody is Map && payBody['data'] is Map) {
          final pData = Map<String, dynamic>.from(payBody['data'] as Map);
          final nested = pData['settings'] is Map
              ? Map<String, dynamic>.from(pData['settings'] as Map)
              : pData;
          setState(() {
            _razorpayKeyId = (nested['key_id'] ?? _razorpayKeyId).toString();
            _razorpayKeySecret = (nested['key_secret'] ?? _razorpayKeySecret)
                .toString();
            _razorpayWebhookSecret =
                (nested['webhook_secret'] ?? _razorpayWebhookSecret).toString();
            _razorpayLive =
                pData['is_live'] == true ||
                pData['is_live'] == 1 ||
                _razorpayLive;
          });
        }
      } catch (_) {}
    } catch (_) {
      // Keep UI functional with local preferences even if settings fetch fails
    } finally {
      if (mounted) setState(() => _loadingSettings = false);
    }
  }

  Future<void> _updateNotificationToggle(String key, bool value) async {
    setState(() {
      _notifications[key] = value;
      _savingNotifications = true;
    });
    try {
      final res = await _api.put(
        ApiEndpoints.updateNotificationSettings,
        data: {
          'hospital_id': _hospitalId,
          'appointment_reminders':
              _notifications['appointment_reminders'] == true,
          'welcome_messages': _notifications['welcome_messages'] == true,
          'report_notifications':
              _notifications['report_notifications'] == true,
          'bill_notifications': _notifications['bill_notifications'] == true,
          'payment_confirmations':
              _notifications['payment_confirmations'] == true,
          'reminder_hours_before':
              _notifications['reminder_hours_before'] ?? 24,
        },
      );
      final ok = res.statusCode != null && res.statusCode! < 300;
      if (!ok) {
        Get.snackbar(
          'Error',
          ApiServices.extractErrorMessage(res.data),
          snackPosition: SnackPosition.BOTTOM,
        );
      }
    } catch (e) {
      Get.snackbar('Error', '$e', snackPosition: SnackPosition.BOTTOM);
    } finally {
      if (mounted) setState(() => _savingNotifications = false);
    }
  }

  Future<void> _openAiConfigDialog() async {
    final keyCtrl = TextEditingController(text: _geminiKey);
    var selectedModel = _geminiModel.isNotEmpty
        ? _geminiModel
        : 'gemini-3.8-flash';
    const models = ['gemini-3.8-flash', 'gemini-2.5-flash', 'gemini-2.5-pro'];
    if (!models.contains(selectedModel)) {
      selectedModel = models.first;
    }

    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => Padding(
          padding: EdgeInsets.fromLTRB(
            20,
            8,
            20,
            MediaQuery.of(ctx).viewInsets.bottom + 24,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'AI Clinical Summary Settings',
                style: Theme.of(ctx).textTheme.titleLarge,
              ),
              const SizedBox(height: 6),
              Text(
                'Configure the Gemini API key used to generate structured patient clinical reports.',
                style: Theme.of(ctx).textTheme.bodySmall,
              ),
              const SizedBox(height: 14),
              TextField(
                controller: keyCtrl,
                decoration: const InputDecoration(
                  labelText: 'Gemini API Key',
                  prefixIcon: Icon(Icons.key_rounded),
                ),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                initialValue: selectedModel,
                decoration: const InputDecoration(labelText: 'Gemini Model'),
                items: models
                    .map((m) => DropdownMenuItem(value: m, child: Text(m)))
                    .toList(),
                onChanged: (v) {
                  if (v != null) setModalState(() => selectedModel = v);
                },
              ),
              const SizedBox(height: 16),
              FilledButton.icon(
                onPressed: () async {
                  final res = await _api.put(
                    ApiEndpoints.updateAiSettings,
                    data: {
                      'hospital_id': _hospitalId,
                      'gemini_api_key': keyCtrl.text.trim(),
                      'gemini_model': selectedModel,
                    },
                  );
                  final ok = res.statusCode != null && res.statusCode! < 300;
                  if (ok && ctx.mounted) {
                    Navigator.of(ctx).pop(true);
                  } else {
                    Get.snackbar(
                      'Error',
                      ApiServices.extractErrorMessage(res.data),
                      snackPosition: SnackPosition.BOTTOM,
                    );
                  }
                },
                icon: const Icon(Icons.save_rounded),
                label: const Text('Save AI Settings'),
              ),
            ],
          ),
        ),
      ),
    );

    if (saved == true) {
      await _loadHospitalSettings();
      Get.snackbar(
        'Saved',
        'AI settings updated for active hospital branch.',
        snackPosition: SnackPosition.BOTTOM,
      );
    }
  }

  Future<void> _openPaymentGatewayConfigDialog() async {
    final keyIdCtrl = TextEditingController(text: _razorpayKeyId);
    final keySecretCtrl = TextEditingController(text: _razorpayKeySecret);
    final webhookCtrl = TextEditingController(text: _razorpayWebhookSecret);
    var isLive = _razorpayLive;
    var showSecret = false;
    var showWebhook = false;
    var saving = false;

    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => Padding(
          padding: EdgeInsets.fromLTRB(
            20,
            8,
            20,
            MediaQuery.of(ctx).viewInsets.bottom + 24,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Razorpay Gateway Configuration',
                  style: Theme.of(ctx).textTheme.titleLarge,
                ),
                const SizedBox(height: 6),
                Text(
                  'Configure Razorpay API credentials for branch #$_hospitalId. Patient checkout uses the Key ID stored here.',
                  style: Theme.of(ctx).textTheme.bodySmall,
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: keyIdCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Razorpay Key ID *',
                    hintText: 'rzp_test_... or rzp_live_...',
                    prefixIcon: Icon(Icons.key_rounded),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: keySecretCtrl,
                  obscureText: !showSecret,
                  decoration: InputDecoration(
                    labelText: 'Razorpay Key Secret *',
                    prefixIcon: const Icon(Icons.lock_outline_rounded),
                    suffixIcon: IconButton(
                      icon: Icon(
                        showSecret
                            ? Icons.visibility_off_outlined
                            : Icons.visibility_outlined,
                      ),
                      onPressed: () =>
                          setModalState(() => showSecret = !showSecret),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: webhookCtrl,
                  obscureText: !showWebhook,
                  decoration: InputDecoration(
                    labelText: 'Webhook Secret (Optional)',
                    prefixIcon: const Icon(Icons.webhook_rounded),
                    suffixIcon: IconButton(
                      icon: Icon(
                        showWebhook
                            ? Icons.visibility_off_outlined
                            : Icons.visibility_outlined,
                      ),
                      onPressed: () =>
                          setModalState(() => showWebhook = !showWebhook),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                SwitchListTile.adaptive(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Live Mode'),
                  subtitle: Text(
                    isLive
                        ? 'Processing real transactions in production'
                        : 'Using Razorpay Test sandbox credentials',
                  ),
                  value: isLive,
                  onChanged: (v) => setModalState(() => isLive = v),
                ),
                const SizedBox(height: 12),
                FilledButton.icon(
                  onPressed: saving
                      ? null
                      : () async {
                          final kid = keyIdCtrl.text.trim();
                          final ksec = keySecretCtrl.text.trim();
                          if (kid.isEmpty || ksec.isEmpty) {
                            Get.snackbar(
                              'Required Fields',
                              'Key ID and Key Secret are required.',
                              snackPosition: SnackPosition.BOTTOM,
                            );
                            return;
                          }
                          setModalState(() => saving = true);
                          try {
                            final res = await _api.put(
                              ApiEndpoints.updatePaymentSettings,
                              data: {
                                'hospital_id': _hospitalId,
                                'provider': 'razorpay',
                                'is_live': isLive,
                                'settings': {
                                  'key_id': kid,
                                  'key_secret': ksec,
                                  'webhook_secret': webhookCtrl.text.trim(),
                                },
                              },
                            );
                            final ok =
                                res.statusCode != null && res.statusCode! < 300;
                            if (ok && ctx.mounted) {
                              Navigator.of(ctx).pop(true);
                            } else {
                              Get.snackbar(
                                'Error',
                                ApiServices.extractErrorMessage(res.data),
                                snackPosition: SnackPosition.BOTTOM,
                              );
                            }
                          } catch (e) {
                            Get.snackbar(
                              'Error',
                              '$e',
                              snackPosition: SnackPosition.BOTTOM,
                            );
                          } finally {
                            if (ctx.mounted) {
                              setModalState(() => saving = false);
                            }
                          }
                        },
                  icon: saving
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Icon(Icons.save_rounded),
                  label: Text(saving ? 'Saving...' : 'Save Razorpay Settings'),
                ),
              ],
            ),
          ),
        ),
      ),
    );

    if (saved == true) {
      await _loadHospitalSettings();
      Get.snackbar(
        'Saved',
        'Razorpay gateway settings saved for hospital #$_hospitalId.',
        snackPosition: SnackPosition.BOTTOM,
      );
    }
  }

  Future<void> _testWhatsapp() async {
    try {
      final res = await _api.post(
        ApiEndpoints.testWhatsappConnection,
        data: {'hospital_id': _hospitalId},
      );
      final body = res.data;
      final ok =
          body is Map && (body['connected'] == true || body['success'] == true);
      Get.snackbar(
        ok ? 'WhatsApp Connected' : 'WhatsApp Status',
        (body is Map && body['message'] != null
                ? body['message']
                : 'Connection checked')
            .toString(),
        snackPosition: SnackPosition.BOTTOM,
      );
    } catch (e) {
      Get.snackbar(
        'WhatsApp Check Failed',
        '$e',
        snackPosition: SnackPosition.BOTTOM,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final paymentConfigured = _hospitalSettings['payment_settings'] != null;
    final waConfigured =
        _hospitalSettings['whatsapp_settings'] != null ||
        _hospitalSettings['whatsapp_env_configured'] == true;
    final aiConfigured = _geminiKey.trim().isNotEmpty;

    return Scaffold(
      drawer: const RoleBasedDrawer(),
      bottomNavigationBar: AdminBottomNavBar.forCurrentUser(),
      appBar: AppBar(
        title: const Text('Hospital Settings'),
        actions: [
          const HospitalThemeAction(),
          IconButton(
            icon: const Icon(Icons.refresh_rounded),
            onPressed: _loadHospitalSettings,
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _loadHospitalSettings,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            // Branch & Clinic Profile Card
            _SettingsSectionTitle('Clinic & Branch Configuration'),
            const SizedBox(height: 8),
            Card(
              child: Column(
                children: [
                  ListTile(
                    leading: _LeadingIcon(
                      icon: Icons.business_rounded,
                      color: scheme.primary,
                    ),
                    title: const Text('Business Profile'),
                    subtitle: const Text(
                      'Clinic identity, UHID prefix & location coordinates',
                    ),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: () => Get.toNamed(AppConstants.businessProfileRoute),
                  ),
                  const Divider(height: 1),
                  ListTile(
                    leading: const _LeadingIcon(
                      icon: Icons.local_hospital_rounded,
                      color: AppTheme.tealAccent,
                    ),
                    title: const Text('Hospital Branches'),
                    subtitle: Obx(
                      () => Text(
                        'Active: ${_auth.currentHospital?['name'] ?? 'Default Branch'}',
                      ),
                    ),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: () => Get.toNamed(AppConstants.hospitalsListRoute),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 20),
            _SettingsSectionTitle('Integrations & Clinical AI'),
            const SizedBox(height: 8),
            if (_loadingSettings)
              const Card(
                child: Padding(
                  padding: EdgeInsets.all(20),
                  child: Center(child: CircularProgressIndicator()),
                ),
              )
            else
              Card(
                child: Column(
                  children: [
                    ListTile(
                      leading: const _LeadingIcon(
                        icon: Icons.auto_awesome_rounded,
                        color: AppTheme.tertiaryColor,
                      ),
                      title: const Text('AI Clinical Summary (Gemini)'),
                      subtitle: Text(
                        aiConfigured
                            ? 'Configured • Model: $_geminiModel'
                            : 'Tap to add Gemini API key for AI reports',
                      ),
                      trailing: HospitalStatusBadge(
                        label: aiConfigured ? 'Active' : 'Pending',
                      ),
                      onTap: _openAiConfigDialog,
                    ),
                    const Divider(height: 1),
                    ListTile(
                      leading: const _LeadingIcon(
                        icon: Icons.credit_card_rounded,
                        color: AppTheme.successColor,
                      ),
                      title: const Text('Payment Gateway (Razorpay)'),
                      subtitle: Text(
                        _razorpayKeyId.isNotEmpty || paymentConfigured
                            ? '${_razorpayLive ? 'LIVE' : 'TEST'} • Key: ${_razorpayKeyId.isNotEmpty ? _razorpayKeyId : 'Configured'}'
                            : 'Tap to add Razorpay Key ID & Secret',
                      ),
                      trailing: HospitalStatusBadge(
                        label: _razorpayKeyId.isNotEmpty || paymentConfigured
                            ? (_razorpayLive ? 'Live' : 'Test Active')
                            : 'Pending',
                      ),
                      onTap: _openPaymentGatewayConfigDialog,
                    ),
                    const Divider(height: 1),
                    ListTile(
                      leading: const _LeadingIcon(
                        icon: Icons.chat_rounded,
                        color: Color(0xFF16A34A),
                      ),
                      title: const Text('WhatsApp Business API'),
                      subtitle: Text(
                        waConfigured
                            ? 'Ready to send automated patient alerts'
                            : 'Credentials not configured',
                      ),
                      trailing: TextButton(
                        onPressed: _testWhatsapp,
                        child: const Text('Test'),
                      ),
                    ),
                  ],
                ),
              ),

            const SizedBox(height: 20),
            _SettingsSectionTitle(
              _savingNotifications
                  ? 'Automated Notifications (Saving...)'
                  : 'Automated Notifications',
            ),
            const SizedBox(height: 8),
            Card(
              child: Column(
                children: [
                  _notifTile(
                    'Appointment Reminders',
                    'reminder for upcoming clinic visits',
                    'appointment_reminders',
                  ),
                  const Divider(height: 1),
                  _notifTile(
                    'Welcome Messages',
                    'Greet newly registered patients',
                    'welcome_messages',
                  ),
                  const Divider(height: 1),
                  _notifTile(
                    'Report Notifications',
                    'Alert patients when lab/scan reports arrive',
                    'report_notifications',
                  ),
                  const Divider(height: 1),
                  _notifTile(
                    'Billing & Payment Confirmations',
                    'Send invoice & receipt confirmations',
                    'payment_confirmations',
                  ),
                ],
              ),
            ),

            const SizedBox(height: 20),
            _SettingsSectionTitle('App Preferences & Appearance'),
            const SizedBox(height: 8),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Hospital Theme Mode',
                      style: Theme.of(context).textTheme.titleSmall,
                    ),
                    const SizedBox(height: 10),
                    Obx(() {
                      final mode = _theme.currentThemeMode;
                      return SegmentedButton<AppThemeMode>(
                        segments: const [
                          ButtonSegment(
                            value: AppThemeMode.light,
                            icon: Icon(Icons.light_mode_rounded),
                            label: Text('Light'),
                          ),
                          ButtonSegment(
                            value: AppThemeMode.dark,
                            icon: Icon(Icons.dark_mode_rounded),
                            label: Text('Dark'),
                          ),
                          ButtonSegment(
                            value: AppThemeMode.system,
                            icon: Icon(Icons.brightness_auto_rounded),
                            label: Text('System'),
                          ),
                        ],
                        selected: {mode},
                        onSelectionChanged: (set) =>
                            _theme.setThemeMode(set.first),
                      );
                    }),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 10),
            Card(
              child: Column(
                children: [
                  Obx(
                    () => ListTile(
                      leading: _LeadingIcon(
                        icon: Icons.language_rounded,
                        color: scheme.primary,
                      ),
                      title: Text('change_language'.tr),
                      subtitle: Text(
                        _language.currentLanguage == 'ta'
                            ? 'தமிழ் (Tamil)'
                            : 'English',
                      ),
                      trailing: const Icon(Icons.chevron_right_rounded),
                      onTap: _language.showLanguageDialog,
                    ),
                  ),
                  const Divider(height: 1),
                  ListTile(
                    leading: const _LeadingIcon(
                      icon: Icons.apps_rounded,
                      color: AppTheme.secondaryColor,
                    ),
                    title: Text('app_icon_settings'.tr),
                    subtitle: const Text('Customize home screen launcher icon'),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: () => Get.toNamed(AppConstants.appIconSettings),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 20),
            _SettingsSectionTitle('Account & Governance'),
            const SizedBox(height: 8),
            Card(
              child: Column(
                children: [
                  ListTile(
                    leading: _LeadingIcon(
                      icon: Icons.manage_accounts_rounded,
                      color: scheme.primary,
                    ),
                    title: const Text('Profile & Security'),
                    subtitle: Text(_auth.currentUser?.email ?? ''),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: () => Get.toNamed(AppConstants.profileSecurityRoute),
                  ),
                  const Divider(height: 1),
                  ListTile(
                    leading: const _LeadingIcon(
                      icon: Icons.fact_check_rounded,
                      color: AppTheme.warningColor,
                    ),
                    title: const Text('Audit Trail Logs'),
                    subtitle: const Text('Inspect clinical & admin actions'),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: () => Get.toNamed(AppConstants.auditLogsRoute),
                  ),
                  const Divider(height: 1),
                  ListTile(
                    leading: _LeadingIcon(
                      icon: Icons.logout_rounded,
                      color: scheme.error,
                    ),
                    title: Text(
                      'logout'.tr,
                      style: TextStyle(
                        color: scheme.error,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    subtitle: const Text('Sign out of this device'),
                    onTap: _auth.logout,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }

  Widget _notifTile(String title, String subtitle, String key) {
    return SwitchListTile(
      title: Text(title),
      subtitle: Text(subtitle),
      value: _notifications[key] == true,
      onChanged: (v) => _updateNotificationToggle(key, v),
    );
  }
}

class _SettingsSectionTitle extends StatelessWidget {
  const _SettingsSectionTitle(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 4),
      child: Text(
        text.toUpperCase(),
        style: Theme.of(context).textTheme.labelSmall
            ?.copyWith(letterSpacing: 0.8, fontWeight: FontWeight.w700),
      ),
    );
  }
}

class _LeadingIcon extends StatelessWidget {
  const _LeadingIcon({required this.icon, required this.color});
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Icon(icon, color: color, size: 20),
    );
  }
}
