import 'dart:io';

import 'package:dio/dio.dart' show Options;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/constants/api_endpoints.dart';
import '../../core/constants/app_constants.dart';
import '../../core/constants/storage_keys.dart';
import '../../core/controllers/theme_controller.dart';
import '../../core/services/dio_service.dart';
import '../../core/services/firebase_service.dart';
import '../../core/services/local_notification_service.dart';
import '../../core/services/security_service.dart';
import '../../core/storage/hive_service.dart';
import '../auth/presentation/controllers/auth_controller.dart';
import '../patients/patient_profile_edit_sheet.dart';
import '../phase2/presentation/widgets/witte_copilot_scanner_widgets.dart';
import '../shared/widgets/role_based_drawer.dart';
import 'legal_document_screen.dart';
import 'widgets/totp_qr_card.dart';

class ProfileSecurityScreen extends StatefulWidget {
  const ProfileSecurityScreen({super.key});

  @override
  State<ProfileSecurityScreen> createState() => _ProfileSecurityScreenState();
}

class _ProfileSecurityScreenState extends State<ProfileSecurityScreen> {
  final ApiServices _api = Get.find<ApiServices>();
  final AuthController _auth = Get.find<AuthController>();
  final SecurityService _security = Get.find<SecurityService>();
  final _formKey = GlobalKey<FormState>();

  final _passwordCtrl = TextEditingController();
  final _confirmCtrl = TextEditingController();
  bool _obscure = true;
  bool _submitting = false;
  bool _pushEnabled = true;
  bool _syncingPush = false;
  Map<String, dynamic> _patientProfile = {};
  bool _twoFactorEnabled = false;
  String? _twoFactorSecret;
  String? _twoFactorOtpauthUri;
  List<String> _recoveryCodes = [];
  List<String> _savedRecoveryCodes = [];
  bool _showSavedRecoveryCodes = false;
  List<Map<String, dynamic>> _activeSessions = [];
  final _totpCodeCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _pushEnabled =
        HiveService.getSetting<bool>(StorageKeys.notificationsEnabled) ?? true;
    _security.refreshBiometricCapabilities();
    _loadPatientProfile();
    _loadSecuritySettings();
  }

  Future<void> _loadSecuritySettings() async {
    try {
      final res = await _api.get(
        ApiEndpoints.securitySettings,
        options: Options(extra: const {'suppressErrorPage': true}),
      );
      final body = res.data;
      if (body is Map && body['data'] is Map && mounted) {
        final d = body['data'] as Map;
        setState(() {
          _twoFactorEnabled = d['two_factor_enabled'] == true;
          _savedRecoveryCodes = ((d['recovery_codes'] as List?) ?? [])
              .map((e) => e.toString())
              .toList();
          _activeSessions = ((d['sessions'] as List?) ?? [])
              .whereType<Map>()
              .map(Map<String, dynamic>.from)
              .toList();
        });
      }
    } catch (_) {}
  }

  Future<void> _setupTwoFactor() async {
    final res = await _api.post(ApiEndpoints.security2faSetup, data: {});
    final body = res.data;
    if (body is Map && body['data'] is Map && mounted) {
      final d = body['data'] as Map;
      setState(() {
        _twoFactorSecret = '${d['secret'] ?? ''}';
        _twoFactorOtpauthUri = '${d['otpauth_uri'] ?? ''}';
        _recoveryCodes = ((d['recovery_codes'] as List?) ?? [])
            .map((e) => e.toString())
            .toList();
      });
    }
  }

  Future<void> _copyToClipboard(String text, String label) async {
    await Clipboard.setData(ClipboardData(text: text));
    if (mounted) {
      Get.snackbar(
        'Copied',
        '$label copied to clipboard.',
        snackPosition: SnackPosition.BOTTOM,
      );
    }
  }

  Future<void> _downloadOrShareRecoveryCodes(List<String> codes) async {
    if (codes.isEmpty) return;
    try {
      final dir = await getTemporaryDirectory();
      final file = File('${dir.path}/witte-dental-2fa-recovery-codes.txt');
      final content = [
        'Witte Dental - Two-Factor Authentication Recovery Codes',
        'Generated: ${DateTime.now().toIso8601String()}',
        '',
        'Store these single-use backup codes securely:',
        ...codes.asMap().entries.map((e) => '${e.key + 1}. ${e.value}'),
        '',
      ].join('\n');
      await file.writeAsString(content);
      await SharePlus.instance.share(
        ShareParams(
          files: [XFile(file.path)],
          subject: 'Witte Dental 2FA Recovery Codes',
          text: 'Witte Dental backup recovery codes',
        ),
      );
    } catch (_) {
      await _copyToClipboard(codes.join('\n'), 'Recovery codes');
    }
  }

  Future<void> _verifyTwoFactor() async {
    final code = _totpCodeCtrl.text.trim();
    if (code.length != 6) return;
    final res = await _api.post(
      ApiEndpoints.security2faVerify,
      data: {'code': code},
    );
    if (res.statusCode != null && res.statusCode! < 300) {
      setState(() {
        _twoFactorSecret = null;
        _twoFactorOtpauthUri = null;
        _totpCodeCtrl.clear();
      });
      await _loadSecuritySettings();
      Get.snackbar(
        '2FA Enabled',
        'Two-factor authentication is now active.',
        snackPosition: SnackPosition.BOTTOM,
      );
    } else {
      Get.snackbar(
        'Invalid Code',
        ApiServices.extractErrorMessage(res.data),
        snackPosition: SnackPosition.BOTTOM,
      );
    }
  }

  Future<void> _disableTwoFactor() async {
    await _api.post(ApiEndpoints.security2faDisable, data: {});
    await _loadSecuritySettings();
  }

  Future<void> _revokeSession(int tokenId) async {
    await _api.delete(
      ApiEndpoints.securityRevokeSession,
      data: {'token_id': tokenId},
    );
    await _loadSecuritySettings();
  }

  Future<void> _loadPatientProfile() async {
    final user = _auth.currentUser;
    if (user == null || user.roleId != AppConstants.roleIdPatient) return;

    final selected = _auth.selectedMember ?? const <String, dynamic>{};
    final merged = <String, dynamic>{
      'id': selected['id'] ?? user.id,
      'first_name': selected['first_name'] ?? user.name,
      'surname': selected['surname'] ?? '',
      'email': selected['email'] ?? user.email,
      'phone': selected['phone'] ?? user.phone,
      'global_patient_id':
          selected['global_patient_id'] ?? user.globalPatientId,
      ...selected,
    };
    if (mounted) setState(() => _patientProfile = merged);

    final uhid =
        (merged['global_patient_id'] ??
                user.globalPatientId ??
                user.patientRegNo ??
                '')
            .toString()
            .trim();
    if (!uhid.startsWith('UHID')) return;

    try {
      final res = await _api.get(
        ApiEndpoints.patientByGlobalId.replaceAll('{id}', uhid),
        options: Options(extra: const {'suppressErrorPage': true}),
      );
      final body = res.data;
      if (body is Map && body['data'] is Map && mounted) {
        setState(() {
          _patientProfile = {
            ...merged,
            ...Map<String, dynamic>.from(body['data'] as Map),
          };
        });
      }
    } catch (_) {}
  }

  String _displayVal(dynamic v) {
    final s = (v ?? '').toString().trim();
    return (s.isEmpty || s == 'null') ? '-' : s;
  }

  @override
  void dispose() {
    _passwordCtrl.dispose();
    _confirmCtrl.dispose();
    _totpCodeCtrl.dispose();
    super.dispose();
  }

  String? _changePasswordEndpoint(int roleId) {
    switch (roleId) {
      case AppConstants.roleIdDoctor:
        return ApiEndpoints.doctorChangePassword;
      case AppConstants.roleIdStaff:
        return ApiEndpoints.staffChangePassword;
      case AppConstants.roleIdPatient:
        return ApiEndpoints.patientChangePassword;
      default:
        return null;
    }
  }

  Future<void> _changePassword() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final user = _auth.currentUser;
    if (user == null) return;

    final endpoint = _changePasswordEndpoint(user.roleId);
    if (endpoint == null) return;

    setState(() => _submitting = true);
    try {
      final isPatientMember =
          user.roleId == AppConstants.roleIdPatient &&
          _auth.selectedMember != null;
      final targetId = isPatientMember ? _auth.selectedMember!['id'] : user.id;

      final payload = <String, dynamic>{
        'id': targetId,
        'password': _passwordCtrl.text,
        'confirm_password': _confirmCtrl.text,
        if (isPatientMember) 'is_member': true,
      };

      final response = await _api.post(endpoint, data: payload);
      final body = response.data;
      final ok =
          response.statusCode != null &&
          response.statusCode! < 300 &&
          !(body is Map && body['status'] == false);

      Get.snackbar(
        ok ? 'Success' : 'Error',
        ok
            ? 'Password updated successfully.'
            : ApiServices.extractErrorMessage(body),
        snackPosition: SnackPosition.BOTTOM,
      );
      if (ok) {
        _passwordCtrl.clear();
        _confirmCtrl.clear();
      }
    } catch (e) {
      Get.snackbar(
        'Error',
        'Password update failed: $e',
        snackPosition: SnackPosition.BOTTOM,
      );
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  Future<void> _togglePushNotifications(bool enable) async {
    setState(() => _syncingPush = true);
    try {
      if (enable) {
        final granted = await FirebaseService.syncDeviceRegistration();
        await HiveService.saveSetting(
          StorageKeys.notificationsEnabled,
          granted,
        );
        if (mounted) setState(() => _pushEnabled = granted);
      } else {
        await FirebaseService.unregisterDeviceToken();
        await LocalNotificationService.cancelAll();
        await HiveService.saveSetting(StorageKeys.notificationsEnabled, false);
        if (mounted) setState(() => _pushEnabled = false);
      }
    } finally {
      if (mounted) setState(() => _syncingPush = false);
    }
  }

  Future<void> _sendTestLocalNotification() async {
    await LocalNotificationService.requestPermissions();
    await LocalNotificationService.showNotification(
      title: 'Witte Dental Alerts Active',
      body: 'Local and push notifications are configured properly.',
      data: {'type': 'general'},
    );
  }

  Future<void> _confirmDeleteAccount() async {
    final passwordCtrl = TextEditingController();
    final reasonCtrl = TextEditingController();
    final formKey = GlobalKey<FormState>();

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Account'),
        content: Form(
          key: formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'This permanently deactivates your login access, clears active device tokens, and removes personal login identifiers. Enter your password to confirm.',
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: passwordCtrl,
                obscureText: true,
                decoration: const InputDecoration(
                  labelText: 'Account Password *',
                  border: OutlineInputBorder(),
                ),
                validator: (v) =>
                    (v == null || v.isEmpty) ? 'Password is required' : null,
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: reasonCtrl,
                maxLines: 2,
                decoration: const InputDecoration(
                  labelText: 'Reason (optional)',
                  border: OutlineInputBorder(),
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Theme.of(ctx).colorScheme.error,
              foregroundColor: Colors.white,
            ),
            onPressed: () {
              if (formKey.currentState?.validate() ?? false) {
                Navigator.of(ctx).pop(true);
              }
            },
            child: const Text('Delete Permanently'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      await _auth.deleteAccount(passwordCtrl.text, reason: reasonCtrl.text);
    }
    passwordCtrl.dispose();
    reasonCtrl.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final user = _auth.currentUser;
    final roleId = user?.roleId ?? 0;
    final endpoint = _changePasswordEndpoint(roleId);
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      drawer: const RoleBasedDrawer(),
      appBar: AppBar(
        leadingWidth: AppLogoDrawerButton.barLeadingWidth,
        titleSpacing: AppLogoDrawerButton.barTitleSpacing,
        leading: AppLogoDrawerButton.auto(context),
        title: const Text('Profile & Security'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: ListTile(
              leading: const CircleAvatar(child: Icon(Icons.person)),
              title: Text(
                user?.name ?? 'User',
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              subtitle: Text(
                '${user?.email ?? ''}\nPhone: ${user?.phone ?? '-'}'
                '${_auth.staffCategoryName.isNotEmpty ? '\nCategory: ${_auth.staffCategoryName}' : ''}',
              ),
              isThreeLine: true,
            ),
          ),
          const SizedBox(height: 16),

          if (roleId == AppConstants.roleIdPatient) ...[
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          Icons.contact_phone_outlined,
                          color: scheme.primary,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Personal & Emergency Details',
                            style: Theme.of(context).textTheme.titleMedium
                                ?.copyWith(fontWeight: FontWeight.bold),
                          ),
                        ),
                        FilledButton.tonalIcon(
                          onPressed: () => PatientProfileEditSheet.show(
                            context,
                            initialProfile: _patientProfile,
                            onSaved: (updated) {
                              if (mounted) {
                                setState(() => _patientProfile = updated);
                              }
                            },
                          ),
                          icon: const Icon(Icons.edit_outlined, size: 16),
                          label: const Text('Edit'),
                        ),
                      ],
                    ),
                    const Divider(height: 20),
                    _profileRow(
                      'Address',
                      _displayVal(_patientProfile['address']),
                    ),
                    _profileRow(
                      'Profession',
                      _displayVal(_patientProfile['profession']),
                    ),
                    _profileRow(
                      'Emergency Contact',
                      _displayVal(_patientProfile['primary_contact_name']),
                    ),
                    _profileRow(
                      'Relationship',
                      _displayVal(_patientProfile['relationship']),
                    ),
                    _profileRow(
                      'Alt Contact',
                      _displayVal(_patientProfile['contact_mobile']),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
          ],

          // App Security & Privacy Controls
          Card(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 6),
                  child: Text(
                    'App Security & Privacy',
                    style: Theme.of(context).textTheme.titleMedium
                        ?.copyWith(fontWeight: FontWeight.bold),
                  ),
                ),
                Obx(
                  () => SwitchListTile(
                    secondary: Icon(
                      Icons.fingerprint_rounded,
                      color: scheme.primary,
                    ),
                    title: const Text('Biometric Unlock'),
                    subtitle: Text(_security.biometricLabel),
                    value: _security.biometricEnabled,
                    onChanged: _security.setBiometricEnabled,
                  ),
                ),
                const Divider(height: 1),
                Obx(
                  () => SwitchListTile(
                    secondary: Icon(
                      Icons.screenshot_monitor_outlined,
                      color: scheme.primary,
                    ),
                    title: const Text(
                      'Screenshot & Screen Recording Protection',
                    ),
                    subtitle: const Text(
                      'Block screenshots and hide clinical data in app switcher',
                    ),
                    value: _security.screenshotRestricted,
                    onChanged: _security.setScreenshotRestricted,
                  ),
                ),
                const Divider(height: 1),
                Obx(
                  () => ListTile(
                    leading: Icon(Icons.timer_outlined, color: scheme.primary),
                    title: const Text('Auto-Lock Inactivity Timeout'),
                    subtitle: Text(
                      _security.idleTimeoutMinutes == 0
                          ? 'Disabled'
                          : 'Sign out after ${_security.idleTimeoutMinutes} minutes idle',
                    ),
                    trailing: DropdownButton<int>(
                      value: _security.idleTimeoutMinutes,
                      underline: const SizedBox.shrink(),
                      items: const [
                        DropdownMenuItem(value: 5, child: Text('5 min')),
                        DropdownMenuItem(value: 15, child: Text('15 min')),
                        DropdownMenuItem(value: 30, child: Text('30 min')),
                        DropdownMenuItem(value: 60, child: Text('60 min')),
                        DropdownMenuItem(value: 0, child: Text('Off')),
                      ],
                      onChanged: (val) {
                        if (val != null) {
                          _security.setIdleTimeoutMinutes(val);
                        }
                      },
                    ),
                  ),
                ),
                const Divider(height: 1),
                SwitchListTile(
                  secondary: Icon(
                    Icons.notifications_active_outlined,
                    color: scheme.primary,
                  ),
                  title: const Text('Push & Local Notifications'),
                  subtitle: Text(
                    _syncingPush
                        ? 'Updating device registration...'
                        : 'Receive appointment, payment & alert notifications',
                  ),
                  value: _pushEnabled,
                  onChanged: _syncingPush ? null : _togglePushNotifications,
                ),
                if (!_auth.isPatient && !_auth.isSuperAdmin) ...[
                  const Divider(height: 1),
                  Obx(
                    () => SwitchListTile(
                      secondary: Icon(
                        Icons.radar_rounded,
                        color: scheme.primary,
                      ),
                      title: const Text('Witte Scanner Bottom Bar'),
                      subtitle: const Text(
                        'Show quick branch scanner dock on dashboard bottom',
                      ),
                      value: WitteScannerPrefs.isDockEnabled,
                      onChanged: WitteScannerPrefs.setDockEnabled,
                    ),
                  ),
                ],
                const Divider(height: 1),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'App Theme Mode',
                        style: Theme.of(context).textTheme.titleSmall
                            ?.copyWith(fontWeight: FontWeight.w600),
                      ),
                      const SizedBox(height: 8),
                      Obx(() {
                        final theme = Get.find<ThemeController>();
                        final mode = theme.currentThemeMode;
                        const options = [
                          (
                            AppThemeMode.light,
                            Icons.light_mode_rounded,
                            'Light',
                          ),
                          (AppThemeMode.dark, Icons.dark_mode_rounded, 'Dark'),
                          (
                            AppThemeMode.pureDark,
                            Icons.contrast_rounded,
                            'Pure Dark',
                          ),
                          (
                            AppThemeMode.system,
                            Icons.brightness_auto_rounded,
                            'System',
                          ),
                        ];
                        return Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: options.map((opt) {
                            return ChoiceChip(
                              avatar: Icon(opt.$2, size: 17),
                              label: Text(opt.$3),
                              selected: mode == opt.$1,
                              onSelected: (_) => theme.setThemeMode(opt.$1),
                            );
                          }).toList(),
                        );
                      }),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                  child: Align(
                    alignment: Alignment.centerRight,
                    child: OutlinedButton.icon(
                      onPressed: _sendTestLocalNotification,
                      icon: const Icon(
                        Icons.notifications_none_rounded,
                        size: 18,
                      ),
                      label: const Text('Send Test Notification'),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          if (endpoint == null)
            const Card(
              child: Padding(
                padding: EdgeInsets.all(16),
                child: Text(
                  'Self-service password updates for Super Admin and Clinic Admin accounts are managed through the SaaS owner portal.',
                ),
              ),
            )
          else
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        'Change Password',
                        style: Theme.of(context).textTheme.titleMedium
                            ?.copyWith(fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Password must be 6–16 characters and include 1 uppercase letter, 1 number, and 1 special character.',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                      const SizedBox(height: 14),
                      TextFormField(
                        controller: _passwordCtrl,
                        obscureText: _obscure,
                        decoration: InputDecoration(
                          labelText: 'New Password',
                          border: const OutlineInputBorder(),
                          suffixIcon: IconButton(
                            icon: Icon(
                              _obscure
                                  ? Icons.visibility
                                  : Icons.visibility_off,
                            ),
                            onPressed: () =>
                                setState(() => _obscure = !_obscure),
                          ),
                        ),
                        validator: AppConstants.validateStrongPassword,
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _confirmCtrl,
                        obscureText: _obscure,
                        decoration: const InputDecoration(
                          labelText: 'Confirm Password',
                          border: OutlineInputBorder(),
                        ),
                        validator: (val) {
                          if (val == null || val.isEmpty) {
                            return 'Please confirm your password.';
                          }
                          if (val != _passwordCtrl.text) {
                            return 'Passwords do not match.';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 16),
                      FilledButton(
                        onPressed: _submitting ? null : _changePassword,
                        child: _submitting
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Text('Update Password'),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          const SizedBox(height: 16),

          // Two-Factor Authentication & Active Sessions
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.security_rounded, size: 20),
                      const SizedBox(width: 8),
                      const Expanded(
                        child: Text(
                          'Two-Factor Auth (TOTP) & Active Devices',
                          style: TextStyle(fontWeight: FontWeight.bold),
                        ),
                      ),
                      Chip(
                        label: Text(
                          _twoFactorEnabled ? 'ON' : 'OFF',
                          style: const TextStyle(fontSize: 11),
                        ),
                        visualDensity: VisualDensity.compact,
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  if (!_twoFactorEnabled && _twoFactorSecret == null)
                    OutlinedButton.icon(
                      onPressed: _setupTwoFactor,
                      icon: const Icon(Icons.key_rounded, size: 16),
                      label: const Text('Setup Authenticator App (2FA)'),
                    ),
                  if (_twoFactorEnabled) ...[
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        OutlinedButton(
                          onPressed: _disableTwoFactor,
                          child: const Text('Disable 2FA'),
                        ),
                        if (_savedRecoveryCodes.isNotEmpty) ...[
                          OutlinedButton.icon(
                            onPressed: () => setState(
                              () => _showSavedRecoveryCodes =
                                  !_showSavedRecoveryCodes,
                            ),
                            icon: Icon(
                              _showSavedRecoveryCodes
                                  ? Icons.visibility_off_rounded
                                  : Icons.visibility_rounded,
                              size: 16,
                            ),
                            label: Text(
                              _showSavedRecoveryCodes
                                  ? 'Hide Codes'
                                  : 'Recovery Codes',
                            ),
                          ),
                          OutlinedButton.icon(
                            onPressed: () => _copyToClipboard(
                              _savedRecoveryCodes.join('\n'),
                              'Recovery codes',
                            ),
                            icon: const Icon(Icons.copy_rounded, size: 16),
                            label: const Text('Copy Codes'),
                          ),
                          OutlinedButton.icon(
                            onPressed: () => _downloadOrShareRecoveryCodes(
                              _savedRecoveryCodes,
                            ),
                            icon: const Icon(Icons.download_rounded, size: 16),
                            label: const Text('Download (.txt)'),
                          ),
                        ],
                      ],
                    ),
                    if (_showSavedRecoveryCodes &&
                        _savedRecoveryCodes.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: _savedRecoveryCodes
                            .map(
                              (c) => Chip(
                                label: SelectableText(
                                  c,
                                  style: const TextStyle(
                                    fontFamily: 'monospace',
                                    fontSize: 12,
                                  ),
                                ),
                                visualDensity: VisualDensity.compact,
                              ),
                            )
                            .toList(),
                      ),
                    ],
                  ],
                  if (_twoFactorSecret != null) ...[
                    const SizedBox(height: 8),
                    if ((_twoFactorOtpauthUri ?? '').isNotEmpty) ...[
                      const Text(
                        '1. Scan QR Code in Google Authenticator / Authy:',
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 12,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Center(
                        child: TotpQrCodeView(
                          data: _twoFactorOtpauthUri!,
                          size: 176,
                        ),
                      ),
                      const SizedBox(height: 10),
                    ],
                    Row(
                      children: [
                        Expanded(
                          child: SelectableText(
                            'Secret Key: $_twoFactorSecret',
                            style: const TextStyle(
                              fontFamily: 'monospace',
                              fontWeight: FontWeight.bold,
                              fontSize: 12,
                            ),
                          ),
                        ),
                        IconButton(
                          tooltip: 'Copy Secret Key',
                          onPressed: () => _copyToClipboard(
                            _twoFactorSecret ?? '',
                            'Secret key',
                          ),
                          icon: const Icon(Icons.copy_rounded, size: 18),
                        ),
                      ],
                    ),
                    if (_recoveryCodes.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          const Expanded(
                            child: Text(
                              '2. Backup Recovery Codes:',
                              style: TextStyle(
                                fontWeight: FontWeight.w600,
                                fontSize: 12,
                              ),
                            ),
                          ),
                          TextButton.icon(
                            onPressed: () => _copyToClipboard(
                              _recoveryCodes.join('\n'),
                              'Recovery codes',
                            ),
                            icon: const Icon(Icons.copy_rounded, size: 15),
                            label: const Text('Copy'),
                          ),
                          TextButton.icon(
                            onPressed: () =>
                                _downloadOrShareRecoveryCodes(_recoveryCodes),
                            icon: const Icon(Icons.download_rounded, size: 15),
                            label: const Text('Save'),
                          ),
                        ],
                      ),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: _recoveryCodes
                            .map(
                              (c) => Chip(
                                label: SelectableText(
                                  c,
                                  style: const TextStyle(
                                    fontFamily: 'monospace',
                                    fontSize: 11,
                                  ),
                                ),
                                visualDensity: VisualDensity.compact,
                              ),
                            )
                            .toList(),
                      ),
                    ],
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _totpCodeCtrl,
                            maxLength: 6,
                            keyboardType: TextInputType.number,
                            decoration: const InputDecoration(
                              labelText: '6-digit Code',
                              counterText: '',
                              border: OutlineInputBorder(),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        FilledButton(
                          onPressed: _verifyTwoFactor,
                          child: const Text('Verify'),
                        ),
                      ],
                    ),
                  ],
                  if (_activeSessions.isNotEmpty) ...[
                    const Divider(height: 20),
                    ..._activeSessions.map((s) {
                      final isCurrent = s['is_current'] == true;
                      final tid = int.tryParse('${s['id']}') ?? 0;
                      return ListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        leading: const Icon(Icons.devices_rounded, size: 18),
                        title: Text(
                          '${s['name'] ?? 'Session'}${isCurrent ? ' (Current)' : ''}',
                        ),
                        subtitle: Text(
                          'Last active: ${s['last_used_at'] ?? s['created_at'] ?? ''}',
                        ),
                        trailing: isCurrent || tid == 0
                            ? null
                            : TextButton(
                                onPressed: () => _revokeSession(tid),
                                child: const Text('Revoke'),
                              ),
                      );
                    }),
                  ],
                ],
              ),
            ),
          ),

          const SizedBox(height: 16),

          // Legal & Account Deletion
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.privacy_tip_outlined),
                  title: const Text('Privacy Policy'),
                  subtitle: const Text(
                    'Data collection, security & patient rights',
                  ),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => LegalDocumentScreen(
                        onRequestAccountDeletion: _confirmDeleteAccount,
                      ),
                    ),
                  ),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.description_outlined),
                  title: const Text('Terms of Service'),
                  subtitle: const Text(
                    'Authorized use, clinical disclaimer & SLA',
                  ),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => LegalDocumentScreen(
                        initialType: LegalDocumentType.terms,
                        onRequestAccountDeletion: _confirmDeleteAccount,
                      ),
                    ),
                  ),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.policy_outlined),
                  title: const Text('Account & Data Deletion Guide'),
                  subtitle: const Text(
                    'What gets deleted, retention & timelines',
                  ),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => LegalDocumentScreen(
                        initialType: LegalDocumentType.deleteAccount,
                        onRequestAccountDeletion: _confirmDeleteAccount,
                      ),
                    ),
                  ),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: Icon(
                    Icons.delete_forever_rounded,
                    color: scheme.error,
                  ),
                  title: Text(
                    'Delete Account',
                    style: TextStyle(
                      color: scheme.error,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  subtitle: const Text(
                    'Permanently deactivate account & remove personal data',
                  ),
                  onTap: _confirmDeleteAccount,
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
        ],
      ),
    );
  }

  Widget _profileRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 140,
            child: Text(label, style: Theme.of(context).textTheme.bodySmall),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(fontWeight: FontWeight.w500),
            ),
          ),
        ],
      ),
    );
  }
}
