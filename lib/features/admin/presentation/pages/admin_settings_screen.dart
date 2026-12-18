import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../../core/constants/api_endpoints.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../../core/controllers/theme_controller.dart';
import '../../../../core/services/dio_service.dart';
import '../../../../core/services/security_service.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/haptic_utils.dart';
import '../../../auth/presentation/controllers/auth_controller.dart';
import '../../../phase2/presentation/widgets/witte_copilot_scanner_widgets.dart';
import '../../../shared/widgets/admin_bottom_nav.dart';
import '../../../shared/widgets/hospital_ui.dart';
import '../../../shared/widgets/role_based_drawer.dart';
import '../../../shared/widgets/theme_aware_app_bar.dart';

class AdminSettingsScreen extends StatefulWidget {
  const AdminSettingsScreen({super.key});

  @override
  State<AdminSettingsScreen> createState() => _AdminSettingsScreenState();
}

class _AdminSettingsScreenState extends State<AdminSettingsScreen> {
  final ApiServices _api = Get.find<ApiServices>();
  final AuthController _auth = Get.find<AuthController>();
  final SecurityService _security = Get.find<SecurityService>();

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
  bool _razorpayLive = false;
  String _razorpaySource = 'backend_env';
  Worker? _hospitalSwitchWorker;

  @override
  void initState() {
    super.initState();
    _hospitalSwitchWorker = ever(_auth.hospitalSwitchVersion, (_) {
      if (mounted) _loadHospitalSettings();
    });
    _loadHospitalSettings();
  }

  @override
  void dispose() {
    _hospitalSwitchWorker?.dispose();
    super.dispose();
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
            _razorpayLive = pay['is_live'] == true || pay['is_live'] == 1;
            _razorpaySource = (pay['source'] ?? 'backend_env').toString();
          }
        });
      }

      if (_razorpayKeyId.isEmpty) {
        try {
          final payRes = await _api.get(
            ApiEndpoints.patientPaymentConfig,
            queryParameters: {'hospital_id': _hospitalId},
          );
          final payBody = payRes.data;
          if (mounted && payBody is Map && payBody['data'] is Map) {
            final pData = Map<String, dynamic>.from(payBody['data'] as Map);
            setState(() {
              _razorpayKeyId = (pData['key_id'] ?? '').toString();
              _razorpayLive = pData['is_live'] == true || pData['is_live'] == 1;
              _razorpaySource = (pData['source'] ?? 'backend_env').toString();
            });
          }
        } catch (_) {}
      }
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
      Get.snackbar(
        'Error',
        ApiServices.friendlyError(
          e,
          fallback: 'Unable to update notification settings.',
        ),
        snackPosition: SnackPosition.BOTTOM,
      );
    } finally {
      if (mounted) setState(() => _savingNotifications = false);
    }
  }

  Future<void> _openAiConfigDialog() async {
    final keyCtrl = TextEditingController(text: _geminiKey);
    var obscureKey = true;
    var selectedModel = _geminiModel.isNotEmpty
        ? _geminiModel
        : 'gemini-3.8-flash';
    const models = ['gemini-3.8-flash', 'gemini-2.5-flash', 'gemini-2.5-pro'];
    if (!models.contains(selectedModel)) {
      selectedModel = models.first;
    }

    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final pureDark =
        (Get.isRegistered<ThemeController>() &&
            Get.find<ThemeController>().isPureDark) ||
        theme.scaffoldBackgroundColor == AppTheme.pureDarkBackgroundColor;
    final sheetColor = pureDark
        ? AppTheme.pureDarkSurfaceColor
        : scheme.surface;

    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: sheetColor,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => Padding(
          padding: EdgeInsets.fromLTRB(
            20,
            6,
            20,
            MediaQuery.of(ctx).viewInsets.bottom + 24,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: AppTheme.tertiaryColor.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(
                      Icons.auto_awesome_rounded,
                      color: AppTheme.tertiaryColor,
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'AI Clinical Summary Settings',
                          style: Theme.of(ctx).textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        Text(
                          'Configure Gemini API key and model for structured clinical reports.',
                          style: Theme.of(ctx).textTheme.bodySmall?.copyWith(
                            color: Theme.of(ctx).colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              TextField(
                controller: keyCtrl,
                obscureText: obscureKey,
                decoration: InputDecoration(
                  labelText: 'Gemini API Key',
                  prefixIcon: const Icon(Icons.key_rounded),
                  suffixIcon: IconButton(
                    icon: Icon(
                      obscureKey ? Icons.visibility : Icons.visibility_off,
                    ),
                    onPressed: () =>
                        setModalState(() => obscureKey = !obscureKey),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                initialValue: selectedModel,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Gemini Model'),
                items: models
                    .map((m) => DropdownMenuItem(value: m, child: Text(m)))
                    .toList(),
                onChanged: (v) {
                  if (v != null) setModalState(() => selectedModel = v);
                },
              ),
              const SizedBox(height: 18),
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(48),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                onPressed: () async {
                  HapticUtils.light();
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
        ApiServices.friendlyError(
          e,
          fallback: 'Unable to verify WhatsApp connection.',
        ),
        snackPosition: SnackPosition.BOTTOM,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final pureDark =
        (Get.isRegistered<ThemeController>() &&
            Get.find<ThemeController>().isPureDark) ||
        theme.scaffoldBackgroundColor == AppTheme.pureDarkBackgroundColor;
    final cardColor = pureDark ? AppTheme.pureDarkSurfaceColor : scheme.surface;
    final borderColor = pureDark
        ? AppTheme.pureDarkBorderColor
        : scheme.outlineVariant;
    final paymentConfigured = _hospitalSettings['payment_settings'] != null;
    final waConfigured =
        _hospitalSettings['whatsapp_settings'] != null ||
        _hospitalSettings['whatsapp_env_configured'] == true;
    final aiConfigured = _geminiKey.trim().isNotEmpty;

    Widget buildSettingsGroup(Widget child) {
      return Material(
        color: cardColor,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: borderColor),
        ),
        clipBehavior: Clip.antiAlias,
        child: child,
      );
    }

    return Scaffold(
      drawer: const RoleBasedDrawer(),
      bottomNavigationBar: AdminBottomNavBar.forCurrentUser(),
      appBar: AppBar(
        backgroundColor: cardColor,
        surfaceTintColor: Colors.transparent,
        leadingWidth: AppLogoDrawerButton.barLeadingWidth,
        titleSpacing: AppLogoDrawerButton.barTitleSpacing,
        leading: AppLogoDrawerButton.auto(context),
        title: const Text('Hospital Settings'),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Divider(
            height: 1,
            thickness: 0.8,
            color: borderColor.withValues(alpha: 0.65),
          ),
        ),
        actions: const [
          AppBarNotificationButton(),
          // Preserved Refresh action for reuse:
          // AppBarActionButton(
          //   tooltip: 'Refresh',
          //   icon: Icons.refresh_rounded,
          //   onPressed: () {
          //     HapticUtils.light();
          //     _loadHospitalSettings();
          //   },
          // ),
          SizedBox(width: 12),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _loadHospitalSettings,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            const _SettingsSectionTitle('Clinic & Branch Configuration'),
            const SizedBox(height: 8),
            buildSettingsGroup(
              Column(
                children: [
                  ListTile(
                    leading: _LeadingIcon(
                      icon: Icons.business_rounded,
                      color: scheme.primary,
                    ),
                    title: const Text(
                      'Business Profile',
                      style: TextStyle(fontWeight: FontWeight.w600),
                    ),
                    subtitle: const Text(
                      'Clinic identity, UHID prefix & location coordinates',
                    ),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: () {
                      HapticUtils.selection();
                      Get.toNamed(AppConstants.businessProfileRoute);
                    },
                  ),
                  Divider(height: 1, color: borderColor),
                  ListTile(
                    leading: const _LeadingIcon(
                      icon: Icons.local_hospital_rounded,
                      color: AppTheme.tealAccent,
                    ),
                    title: const Text(
                      'Hospital Branches',
                      style: TextStyle(fontWeight: FontWeight.w600),
                    ),
                    subtitle: Obx(
                      () => Text(
                        'Active: ${_auth.currentHospital?['name'] ?? 'Default Branch'}',
                      ),
                    ),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: () {
                      HapticUtils.selection();
                      Get.toNamed(AppConstants.hospitalsListRoute);
                    },
                  ),
                ],
              ),
            ),

            const SizedBox(height: 20),
            const _SettingsSectionTitle('Integrations & Clinical AI'),
            const SizedBox(height: 8),
            if (_loadingSettings)
              buildSettingsGroup(
                const Padding(
                  padding: EdgeInsets.all(24),
                  child: Center(child: CircularProgressIndicator()),
                ),
              )
            else
              buildSettingsGroup(
                Column(
                  children: [
                    ListTile(
                      leading: const _LeadingIcon(
                        icon: Icons.auto_awesome_rounded,
                        color: AppTheme.tertiaryColor,
                      ),
                      title: const Text(
                        'AI Clinical Summary (Gemini)',
                        style: TextStyle(fontWeight: FontWeight.w600),
                      ),
                      subtitle: Text(
                        aiConfigured
                            ? 'Configured • Model: $_geminiModel'
                            : 'Tap to add Gemini API key for AI reports',
                      ),
                      trailing: HospitalStatusBadge(
                        label: aiConfigured ? 'Active' : 'Pending',
                        color: aiConfigured
                            ? AppTheme.successColor
                            : AppTheme.warningColor,
                      ),
                      onTap: () {
                        HapticUtils.selection();
                        _openAiConfigDialog();
                      },
                    ),
                    Divider(height: 1, color: borderColor),
                    ListTile(
                      leading: const _LeadingIcon(
                        icon: Icons.credit_card_rounded,
                        color: AppTheme.successColor,
                      ),
                      title: const Text(
                        'Payment Gateway (Razorpay)',
                        style: TextStyle(fontWeight: FontWeight.w600),
                      ),
                      subtitle: Text(
                        _razorpayKeyId.isNotEmpty || paymentConfigured
                            ? '${_razorpaySource == 'backend_env' ? 'Managed by Backend' : 'Branch Override'} • ${_razorpayLive ? 'Live' : 'Sandbox'}'
                            : 'Configured on backend server environment',
                      ),
                      trailing: HospitalStatusBadge(
                        label: _razorpayKeyId.isNotEmpty || paymentConfigured
                            ? (_razorpayLive ? 'Live' : 'Active')
                            : 'Backend',
                        color: AppTheme.successColor,
                      ),
                    ),
                    Divider(height: 1, color: borderColor),
                    ListTile(
                      leading: const _LeadingIcon(
                        icon: Icons.chat_rounded,
                        color: Color(0xFF16A34A),
                      ),
                      title: const Text(
                        'WhatsApp Business API',
                        style: TextStyle(fontWeight: FontWeight.w600),
                      ),
                      subtitle: Text(
                        waConfigured
                            ? 'Ready to send automated patient alerts'
                            : 'Credentials not configured',
                      ),
                      trailing: FilledButton.tonal(
                        style: FilledButton.styleFrom(
                          visualDensity: VisualDensity.compact,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                        onPressed: () {
                          HapticUtils.selection();
                          _testWhatsapp();
                        },
                        child: const Text('Verify'),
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
            buildSettingsGroup(
              Column(
                children: [
                  _notifTile(
                    'Appointment Reminders',
                    'Reminder for upcoming clinic visits',
                    'appointment_reminders',
                  ),
                  Divider(height: 1, color: borderColor),
                  _notifTile(
                    'Welcome Messages',
                    'Greet newly registered patients',
                    'welcome_messages',
                  ),
                  Divider(height: 1, color: borderColor),
                  _notifTile(
                    'Report Notifications',
                    'Alert patients when lab/scan reports arrive',
                    'report_notifications',
                  ),
                  Divider(height: 1, color: borderColor),
                  _notifTile(
                    'Billing & Payment Confirmations',
                    'Send invoice & receipt confirmations',
                    'payment_confirmations',
                  ),
                ],
              ),
            ),

            const SizedBox(height: 20),
            const _SettingsSectionTitle('App Preferences & Appearance'),
            const SizedBox(height: 8),
            buildSettingsGroup(
              Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Hospital Theme Mode',
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 10),
                    const HospitalThemeModePicker(),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 10),
            buildSettingsGroup(
              Obx(
                () => SwitchListTile(
                  secondary: _LeadingIcon(
                    icon: Icons.radar_rounded,
                    color: scheme.primary,
                  ),
                  title: const Text(
                    'Witte Scanner Bottom Bar',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                  subtitle: const Text(
                    'Show quick branch scanner dock on dashboard bottom',
                  ),
                  value: WitteScannerPrefs.isDockEnabled,
                  onChanged: (v) {
                    HapticUtils.selection();
                    WitteScannerPrefs.setDockEnabled(v);
                  },
                ),
              ),
            ),

            const SizedBox(height: 20),
            const _SettingsSectionTitle('Security & Privacy'),
            const SizedBox(height: 8),
            buildSettingsGroup(
              Column(
                children: [
                  Obx(
                    () => SwitchListTile(
                      secondary: _LeadingIcon(
                        icon: Icons.fingerprint_rounded,
                        color: scheme.primary,
                      ),
                      title: const Text(
                        'Biometric Unlock',
                        style: TextStyle(fontWeight: FontWeight.w600),
                      ),
                      subtitle: Text(_security.biometricLabel),
                      value: _security.biometricEnabled,
                      onChanged: (v) {
                        HapticUtils.selection();
                        _security.setBiometricEnabled(v);
                      },
                    ),
                  ),
                  Divider(height: 1, color: borderColor),
                  Obx(
                    () => SwitchListTile(
                      secondary: const _LeadingIcon(
                        icon: Icons.screenshot_monitor_outlined,
                        color: AppTheme.tertiaryColor,
                      ),
                      title: const Text(
                        'Screenshot Restriction',
                        style: TextStyle(fontWeight: FontWeight.w600),
                      ),
                      subtitle: const Text(
                        'Prevent screenshots & hide preview in app switcher',
                      ),
                      value: _security.screenshotRestricted,
                      onChanged: (v) {
                        HapticUtils.selection();
                        _security.setScreenshotRestricted(v);
                      },
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 20),
            const _SettingsSectionTitle('Account & Governance'),
            const SizedBox(height: 8),
            buildSettingsGroup(
              Column(
                children: [
                  ListTile(
                    leading: _LeadingIcon(
                      icon: Icons.manage_accounts_rounded,
                      color: scheme.primary,
                    ),
                    title: const Text(
                      'Profile & Security',
                      style: TextStyle(fontWeight: FontWeight.w600),
                    ),
                    subtitle: Text(_auth.currentUser?.email ?? ''),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: () {
                      HapticUtils.selection();
                      Get.toNamed(AppConstants.profileSecurityRoute);
                    },
                  ),
                  Divider(height: 1, color: borderColor),
                  ListTile(
                    leading: const _LeadingIcon(
                      icon: Icons.fact_check_rounded,
                      color: AppTheme.warningColor,
                    ),
                    title: const Text(
                      'Audit Trail Logs',
                      style: TextStyle(fontWeight: FontWeight.w600),
                    ),
                    subtitle: const Text('Inspect clinical & admin actions'),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: () {
                      HapticUtils.selection();
                      Get.toNamed(AppConstants.auditLogsRoute);
                    },
                  ),
                  Divider(height: 1, color: borderColor),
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
                    onTap: () {
                      HapticUtils.medium();
                      _auth.logout();
                    },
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
