import 'dart:async' show unawaited;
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
import '../../core/theme/app_theme.dart';
import '../../core/utils/haptic_utils.dart';
import '../auth/presentation/controllers/auth_controller.dart';
import '../patients/patient_profile_edit_sheet.dart';
import '../phase2/presentation/widgets/witte_copilot_scanner_widgets.dart';
import '../shared/widgets/app_avatar.dart';
import '../shared/widgets/hospital_ui.dart';
import '../shared/widgets/role_based_drawer.dart';
import '../shared/widgets/theme_aware_app_bar.dart';
import '../tour/services/app_tour_service.dart';
import 'legal_document_screen.dart';
import 'widgets/profile_edit_sheet.dart';
import 'widgets/totp_qr_card.dart';

class ProfileSecurityScreen extends StatefulWidget {
  const ProfileSecurityScreen({
    super.key,
    this.embedded = false,
    this.onOpenDrawer,
  });

  final bool embedded;
  final VoidCallback? onOpenDrawer;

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
  final _totpCodeCtrl = TextEditingController();

  bool _obscurePassword = true;
  bool _obscureConfirm = true;
  bool _submittingPassword = false;
  bool _pushEnabled = true;
  bool _syncingPush = false;

  Map<String, dynamic> _patientProfile = {};
  bool _twoFactorEnabled = false;
  bool _settingUp2fa = false;
  bool _verifying2fa = false;
  bool _disabling2fa = false;
  int? _revokingSessionId;
  String? _twoFactorSecret;
  String? _twoFactorOtpauthUri;
  List<String> _recoveryCodes = [];
  List<String> _savedRecoveryCodes = [];
  bool _showSavedRecoveryCodes = false;
  List<Map<String, dynamic>> _activeSessions = [];

  @override
  void initState() {
    super.initState();
    try {
      _pushEnabled =
          HiveService.getSetting<bool>(StorageKeys.notificationsEnabled) ??
          true;
    } catch (_) {
      _pushEnabled = true;
    }
    _security.refreshBiometricCapabilities();
    _auth.fetchCurrentUserProfile();
    _loadPatientProfile();
    _loadSecuritySettings();
  }

  @override
  void dispose() {
    _passwordCtrl.dispose();
    _confirmCtrl.dispose();
    _totpCodeCtrl.dispose();
    super.dispose();
  }

  bool _isPureDark(BuildContext context) {
    if (Get.isRegistered<ThemeController>() &&
        Get.find<ThemeController>().isPureDark) {
      return true;
    }
    return Theme.of(context).scaffoldBackgroundColor ==
        AppTheme.pureDarkBackgroundColor;
  }

  Future<void> _refreshAll() async {
    await Future.wait([
      _security.refreshBiometricCapabilities(),
      _auth.fetchCurrentUserProfile(),
      _loadPatientProfile(),
      _loadSecuritySettings(),
    ]);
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
    if (_settingUp2fa) return;
    HapticUtils.light();
    setState(() => _settingUp2fa = true);
    try {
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
      } else {
        throw Exception(ApiServices.extractErrorMessage(body));
      }
    } catch (e) {
      if (mounted) {
        Get.snackbar(
          '2FA Setup Failed',
          '$e',
          snackPosition: SnackPosition.BOTTOM,
        );
      }
    } finally {
      if (mounted) setState(() => _settingUp2fa = false);
    }
  }

  Future<void> _copyToClipboard(String text, String label) async {
    HapticUtils.selection();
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
    HapticUtils.light();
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
    if (code.length != 6) {
      HapticUtils.light();
      Get.snackbar(
        'Verification Code',
        'Please enter the 6-digit code from your authenticator app.',
        snackPosition: SnackPosition.BOTTOM,
      );
      return;
    }
    if (_verifying2fa) return;
    setState(() => _verifying2fa = true);
    try {
      final res = await _api.post(
        ApiEndpoints.security2faVerify,
        data: {'code': code},
      );
      if (res.statusCode != null && res.statusCode! < 300) {
        HapticUtils.medium();
        if (mounted) {
          setState(() {
            _twoFactorSecret = null;
            _twoFactorOtpauthUri = null;
            _totpCodeCtrl.clear();
          });
        }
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
    } catch (e) {
      Get.snackbar(
        'Verification Failed',
        '$e',
        snackPosition: SnackPosition.BOTTOM,
      );
    } finally {
      if (mounted) setState(() => _verifying2fa = false);
    }
  }

  Future<void> _confirmDisableTwoFactor() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Disable Two-Factor Auth?'),
        content: const Text(
          'Disabling 2FA removes the extra authenticator code check when signing in to your account.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(ctx).colorScheme.error,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Disable 2FA'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    setState(() => _disabling2fa = true);
    try {
      await _api.post(ApiEndpoints.security2faDisable, data: {});
      await _loadSecuritySettings();
      if (mounted) {
        Get.snackbar(
          '2FA Disabled',
          'Two-factor authentication has been turned off.',
          snackPosition: SnackPosition.BOTTOM,
        );
      }
    } catch (e) {
      if (mounted) {
        Get.snackbar(
          'Error',
          'Could not disable 2FA: $e',
          snackPosition: SnackPosition.BOTTOM,
        );
      }
    } finally {
      if (mounted) setState(() => _disabling2fa = false);
    }
  }

  Future<void> _revokeSession(int tokenId) async {
    if (_revokingSessionId != null) return;
    HapticUtils.light();
    setState(() => _revokingSessionId = tokenId);
    try {
      await _api.delete(
        ApiEndpoints.securityRevokeSession,
        data: {'token_id': tokenId},
      );
      await _loadSecuritySettings();
      if (mounted) {
        Get.snackbar(
          'Session Revoked',
          'The selected device has been signed out.',
          snackPosition: SnackPosition.BOTTOM,
        );
      }
    } catch (e) {
      if (mounted) {
        Get.snackbar(
          'Error',
          'Failed to revoke session: $e',
          snackPosition: SnackPosition.BOTTOM,
        );
      }
    } finally {
      if (mounted) setState(() => _revokingSessionId = null);
    }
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

    HapticUtils.medium();
    setState(() => _submittingPassword = true);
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
      if (mounted) setState(() => _submittingPassword = false);
    }
  }

  Future<void> _togglePushNotifications(bool enable) async {
    HapticUtils.selection();
    setState(() => _syncingPush = true);
    try {
      if (enable) {
        final granted = await FirebaseService.syncDeviceRegistration();
        await HiveService.saveSetting(
          StorageKeys.notificationsEnabled,
          granted,
        );
        unawaited(_syncPushPreference(granted));
        if (mounted) setState(() => _pushEnabled = granted);
      } else {
        await FirebaseService.unregisterDeviceToken();
        await LocalNotificationService.cancelAll();
        await HiveService.saveSetting(StorageKeys.notificationsEnabled, false);
        unawaited(_syncPushPreference(false));
        if (mounted) setState(() => _pushEnabled = false);
      }
    } finally {
      if (mounted) setState(() => _syncingPush = false);
    }
  }

  Future<void> _syncPushPreference(bool enabled) async {
    try {
      if (!Get.isRegistered<ApiServices>()) return;
      await Get.find<ApiServices>().put(
        ApiEndpoints.notificationPreferences,
        data: {'push_enabled': enabled},
        options: Options(
          validateStatus: (status) => status != null && status <= 499,
          sendTimeout: const Duration(seconds: 8),
          receiveTimeout: const Duration(seconds: 8),
          extra: const {'suppressErrorPage': true, 'skipOfflineQueue': true},
        ),
      );
    } catch (_) {
      // Best-effort sync; local Hive preference and device token state already updated.
    }
  }

  Future<void> _confirmDeleteAccount() async {
    final passwordCtrl = TextEditingController();
    final reasonCtrl = TextEditingController();
    final formKey = GlobalKey<FormState>();
    var obscureDeletePassword = true;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: Row(
            children: [
              Icon(
                Icons.warning_amber_rounded,
                color: Theme.of(ctx).colorScheme.error,
              ),
              const SizedBox(width: 8),
              const Expanded(child: Text('Delete Account')),
            ],
          ),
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
                  obscureText: obscureDeletePassword,
                  decoration: InputDecoration(
                    labelText: 'Account Password *',
                    prefixIcon: const Icon(Icons.lock_outline_rounded),
                    suffixIcon: IconButton(
                      icon: Icon(
                        obscureDeletePassword
                            ? Icons.visibility_outlined
                            : Icons.visibility_off_outlined,
                      ),
                      onPressed: () => setDialogState(
                        () => obscureDeletePassword = !obscureDeletePassword,
                      ),
                    ),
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
                    alignLabelWithHint: true,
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
            FilledButton(
              style: FilledButton.styleFrom(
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
      ),
    );

    if (confirmed == true) {
      await _auth.deleteAccount(passwordCtrl.text, reason: reasonCtrl.text);
    }
    passwordCtrl.dispose();
    reasonCtrl.dispose();
  }

  String _resolvedDisplayName() {
    if (_auth.isPatient) {
      final first = (_patientProfile['first_name'] ?? '').toString().trim();
      final surname = (_patientProfile['surname'] ?? '').toString().trim();
      final combined = '$first $surname'.trim();
      if (combined.isNotEmpty) return combined;
      final selected = _auth.selectedMember;
      if (selected != null) {
        final sName =
            '${selected['first_name'] ?? ''} ${selected['surname'] ?? ''}'
                .trim();
        if (sName.isNotEmpty) return sName;
      }
    }
    final prof = _auth.userProfile;
    final pFirst = (prof['first_name'] ?? '').toString().trim();
    final pSurname = (prof['surname'] ?? '').toString().trim();
    final pCombined = '$pFirst $pSurname'.trim();
    if (pCombined.isNotEmpty) return pCombined;
    final pName = (prof['name'] ?? '').toString().trim();
    if (pName.isNotEmpty) return pName;
    final userName = (_auth.currentUser?.name ?? '').trim();
    return userName.isNotEmpty ? userName : 'User';
  }

  void _openEditProfileSheet() {
    HapticUtils.light();
    if (_auth.isPatient) {
      PatientProfileEditSheet.show(
        context,
        initialProfile: _patientProfile,
        onSaved: (updated) {
          if (mounted) {
            setState(() => _patientProfile = updated);
          }
        },
      );
      return;
    }

    ProfileEditSheet.show(
      context,
      initialProfile: _auth.userProfile,
      onSaved: (_) {
        if (mounted) setState(() {});
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final pureDark = _isPureDark(context);
    final cardColor = pureDark ? AppTheme.pureDarkSurfaceColor : scheme.surface;
    final borderColor = pureDark
        ? AppTheme.pureDarkBorderColor
        : scheme.outlineVariant;
    final mutedSurface = pureDark
        ? AppTheme.pureDarkContainerHigh
        : scheme.surfaceContainerHighest.withValues(alpha: isDark ? 0.5 : 0.45);

    final user = _auth.currentUser;
    final roleId = user?.roleId ?? 0;
    final endpoint = _changePasswordEndpoint(roleId);
    final activeBranch = (_auth.currentHospital?['name'] ?? '')
        .toString()
        .trim();

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      drawer: widget.embedded ? null : RoleBasedDrawer.forScreen(context),
      appBar: ThemeAwareAppBar(
        title: 'Profile & Security',
        subtitle: activeBranch.isNotEmpty ? activeBranch : 'Account & Privacy',
        showDrawerLogo: true,
        onOpenDrawer: widget.onOpenDrawer,
        actions: widget.embedded ? const [AppBarNotificationButton()] : null,
        // Preserved Refresh action for reuse (with `import 'dart:async' show unawaited;`):
        // AppBarActionButton(
        //   tooltip: 'Refresh',
        //   icon: Icons.refresh_rounded,
        //   onPressed: () {
        //     HapticUtils.light();
        //     unawaited(_refreshAll());
        //   },
        // ),
      ),
      body: RefreshIndicator(
        color: scheme.primary,
        onRefresh: _refreshAll,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(
            parent: BouncingScrollPhysics(),
          ),
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 36),
          children: [
            Obx(() {
              final reactiveUser = _auth.currentUser;
              final reactiveProfile = _auth.userProfile;
              final reactiveName = _resolvedDisplayName();
              final reactiveEmail = _displayVal(
                _auth.isPatient
                    ? (_patientProfile['email'] ?? reactiveUser?.email)
                    : (reactiveProfile['email'] ?? reactiveUser?.email),
              );
              final reactivePhone = _displayVal(
                _auth.isPatient
                    ? (_patientProfile['phone'] ?? reactiveUser?.phone)
                    : (reactiveProfile['phone'] ?? reactiveUser?.phone),
              );
              final activePhoto = _auth.isPatient
                  ? (_patientProfile['image'] ?? _auth.activeProfileImage)
                  : _auth.activeProfileImage;

              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _buildAccountSummaryCard(
                    context,
                    displayName: reactiveName,
                    email: reactiveEmail,
                    phone: reactivePhone,
                    imageUrl: activePhoto,
                    staffCategory: _auth.staffCategoryName,
                    cardColor: cardColor,
                    borderColor: borderColor,
                    pureDark: pureDark,
                  ),
                  if (roleId == AppConstants.roleIdPatient) ...[
                    const SizedBox(height: 20),
                    const HospitalSectionHeader(
                      title: 'Personal & Emergency Details',
                      subtitle: 'Contact details on file for your care team',
                    ),
                    const SizedBox(height: 10),
                    _buildPatientDetailsCard(
                      context,
                      cardColor: cardColor,
                      borderColor: borderColor,
                      mutedSurface: mutedSurface,
                      pureDark: pureDark,
                    ),
                  ] else ...[
                    const SizedBox(height: 20),
                    const HospitalSectionHeader(
                      title: 'Personal Information',
                      subtitle: 'Profile photo, contact & clinical details',
                    ),
                    const SizedBox(height: 10),
                    _buildGeneralProfileDetailsCard(
                      context,
                      profile: reactiveProfile,
                      cardColor: cardColor,
                      borderColor: borderColor,
                      pureDark: pureDark,
                    ),
                  ],
                ],
              );
            }),

            const SizedBox(height: 20),
            const HospitalSectionHeader(
              title: 'Security & Preferences',
              subtitle: 'Device lock, privacy, alerts & appearance',
            ),
            const SizedBox(height: 10),
            _buildPreferencesCard(
              context,
              cardColor: cardColor,
              borderColor: borderColor,
              mutedSurface: mutedSurface,
              pureDark: pureDark,
            ),

            const SizedBox(height: 20),
            const HospitalSectionHeader(
              title: 'Authentication & Devices',
              subtitle: 'Password, 2FA authenticator & active sessions',
            ),
            const SizedBox(height: 10),
            _buildPasswordCard(
              context,
              endpoint: endpoint,
              cardColor: cardColor,
              borderColor: borderColor,
              pureDark: pureDark,
            ),
            const SizedBox(height: 12),
            _buildTwoFactorAndSessionsCard(
              context,
              cardColor: cardColor,
              borderColor: borderColor,
              mutedSurface: mutedSurface,
              pureDark: pureDark,
            ),

            const SizedBox(height: 20),
            const HospitalSectionHeader(
              title: 'Legal & Account',
              subtitle: 'Privacy policies, terms & account management',
            ),
            const SizedBox(height: 10),
            _buildLegalCard(
              context,
              cardColor: cardColor,
              borderColor: borderColor,
              pureDark: pureDark,
            ),
            const SizedBox(height: 12),
            _buildDangerZoneCard(context, pureDark: pureDark),
          ],
        ),
      ),
    );
  }

  Widget _buildAccountSummaryCard(
    BuildContext context, {
    required String displayName,
    required String email,
    required String phone,
    required dynamic imageUrl,
    required String staffCategory,
    required Color cardColor,
    required Color borderColor,
    required bool pureDark,
  }) {
    final scheme = Theme.of(context).colorScheme;
    final hasCategory = staffCategory.isNotEmpty && staffCategory != 'Unknown';

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: borderColor),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AppAvatar(
            imageUrl: imageUrl,
            name: displayName,
            size: 56,
            enablePreview: true,
            backgroundColor: scheme.primary.withValues(
              alpha: pureDark ? 0.22 : 0.12,
            ),
            foregroundColor: scheme.primary,
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  displayName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.2,
                  ),
                ),
                if (email != '-') ...[
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      Icon(
                        Icons.mail_outline_rounded,
                        size: 14,
                        color: scheme.onSurfaceVariant,
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          email,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ),
                    ],
                  ),
                ],
                const SizedBox(height: 3),
                Row(
                  children: [
                    Icon(
                      Icons.phone_outlined,
                      size: 14,
                      color: scheme.onSurfaceVariant,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        'Phone: $phone',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ),
                  ],
                ),
                if (hasCategory) ...[
                  const SizedBox(height: 3),
                  Row(
                    children: [
                      Icon(
                        Icons.badge_outlined,
                        size: 14,
                        color: scheme.onSurfaceVariant,
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          'Category: $staffCategory',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 8),
          FilledButton.tonalIcon(
            onPressed: _openEditProfileSheet,
            style: FilledButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
              minimumSize: Size.zero,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            icon: const Icon(Icons.edit_outlined, size: 15),
            label: const Text(
              'Edit',
              style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildGeneralProfileDetailsCard(
    BuildContext context, {
    required Map<String, dynamic> profile,
    required Color cardColor,
    required Color borderColor,
    required bool pureDark,
  }) {
    final scheme = Theme.of(context).colorScheme;
    final user = _auth.currentUser;
    final firstName = _displayVal(profile['first_name'] ?? user?.name);
    final surname = _displayVal(profile['surname']);
    final dob = _displayVal(profile['dob']);
    final age = _displayVal(profile['age']);
    final gender = _displayVal(profile['gender']);
    final qualification = _displayVal(profile['qualification']);
    final address = _displayVal(profile['address']);
    final specialist = _displayVal(profile['specialist']);
    final experience = _displayVal(profile['experience']);

    return Container(
      padding: const EdgeInsets.all(16),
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
              _TonalIconBadge(
                icon: Icons.badge_outlined,
                color: scheme.primary,
                pureDark: pureDark,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Profile Details',
                      style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      'Visible across clinic directories',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              // FilledButton.tonalIcon(
              //   onPressed: _openEditProfileSheet,
              //   style: FilledButton.styleFrom(
              //     padding: const EdgeInsets.symmetric(
              //       horizontal: 12,
              //       vertical: 8,
              //     ),
              //     shape: RoundedRectangleBorder(
              //       borderRadius: BorderRadius.circular(12),
              //     ),
              //   ),
              //   icon: const Icon(Icons.edit_outlined, size: 16),
              //   label: const Text(
              //     'Edit',
              //     style: TextStyle(fontWeight: FontWeight.w700),
              //   ),
              // ),
            ],
          ),
          Divider(height: 22, color: borderColor.withValues(alpha: 0.7)),
          _profileInfoRow(
            context,
            icon: Icons.person_outline_rounded,
            label: 'Name',
            value: surname != '-' ? '$firstName $surname' : firstName,
          ),
          const SizedBox(height: 10),
          _profileInfoRow(
            context,
            icon: Icons.cake_outlined,
            label: 'Date of Birth & Age',
            value: dob != '-' || age != '-'
                ? '${dob != '-' ? dob : 'Not added'}${age != '-' ? ' ($age yrs)' : ''}'
                : '-',
          ),
          const SizedBox(height: 10),
          _profileInfoRow(
            context,
            icon: Icons.wc_rounded,
            label: 'Gender',
            value: gender,
          ),
          const SizedBox(height: 10),
          _profileInfoRow(
            context,
            icon: Icons.school_outlined,
            label: 'Qualification',
            value: qualification,
          ),
          if (specialist != '-') ...[
            const SizedBox(height: 10),
            _profileInfoRow(
              context,
              icon: Icons.star_outline_rounded,
              label: 'Specialist',
              value: experience != '-'
                  ? '$specialist • $experience yrs'
                  : specialist,
            ),
          ],
          const SizedBox(height: 10),
          _profileInfoRow(
            context,
            icon: Icons.home_outlined,
            label: 'Address',
            value: address,
          ),
        ],
      ),
    );
  }

  Widget _buildPatientDetailsCard(
    BuildContext context, {
    required Color cardColor,
    required Color borderColor,
    required Color mutedSurface,
    required bool pureDark,
  }) {
    final scheme = Theme.of(context).colorScheme;
    final address = _displayVal(_patientProfile['address']);
    final profession = _displayVal(_patientProfile['profession']);
    final emergencyName = _displayVal(_patientProfile['primary_contact_name']);
    final relationship = _displayVal(_patientProfile['relationship']);
    final altContact = _displayVal(_patientProfile['contact_mobile']);

    final values = [
      address,
      profession,
      emergencyName,
      relationship,
      altContact,
    ];
    final filledCount = values.where((v) => v != '-').length;
    final missingCount = values.length - filledCount;
    final hasEmergencyData = emergencyName != '-' || altContact != '-';

    void openEditSheet() {
      HapticUtils.light();
      PatientProfileEditSheet.show(
        context,
        initialProfile: _patientProfile,
        onSaved: (updated) {
          if (mounted) {
            setState(() => _patientProfile = updated);
          }
        },
      );
    }

    return Container(
      padding: const EdgeInsets.all(16),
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
              _TonalIconBadge(
                icon: Icons.contact_phone_outlined,
                color: scheme.primary,
                pureDark: pureDark,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Profile & Emergency Info',
                      style: Theme.of(context).textTheme.titleSmall
                          ?.copyWith(fontWeight: FontWeight.w700),
                    ),
                    Text(
                      missingCount == 0
                          ? 'All details up to date'
                          : '$missingCount detail${missingCount == 1 ? '' : 's'} not added yet',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
            ],
          ),
          Divider(height: 22, color: borderColor.withValues(alpha: 0.7)),
          _profileInfoRow(
            context,
            icon: Icons.work_outline_rounded,
            label: 'Profession',
            value: profession,
          ),
          const SizedBox(height: 12),
          _profileInfoRow(
            context,
            icon: Icons.home_outlined,
            label: 'Residential Address',
            value: address,
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: mutedSurface,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: borderColor),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(
                      Icons.emergency_outlined,
                      size: 16,
                      color: AppTheme.warningColor,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        'EMERGENCY CONTACT',
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.6,
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                    if (relationship != '-')
                      HospitalStatusBadge(
                        label: relationship,
                        color: scheme.primary,
                      ),
                  ],
                ),
                const SizedBox(height: 10),
                if (hasEmergencyData) ...[
                  Row(
                    children: [
                      Icon(
                        Icons.person_pin_outlined,
                        size: 17,
                        color: scheme.primary,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          emergencyName == '-'
                              ? 'Contact name not added'
                              : emergencyName,
                          style: TextStyle(
                            fontSize: 14.5,
                            fontWeight: emergencyName == '-'
                                ? FontWeight.w400
                                : FontWeight.w700,
                            color: emergencyName == '-'
                                ? scheme.onSurfaceVariant
                                : scheme.onSurface,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Icon(
                        Icons.phone_forwarded_outlined,
                        size: 16,
                        color: scheme.onSurfaceVariant,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          altContact == '-'
                              ? 'Alternate mobile not added'
                              : altContact,
                          style: Theme.of(context).textTheme.bodySmall
                              ?.copyWith(
                                fontWeight: altContact == '-'
                                    ? FontWeight.w400
                                    : FontWeight.w600,
                                color: altContact == '-'
                                    ? scheme.onSurfaceVariant
                                    : scheme.onSurface,
                              ),
                        ),
                      ),
                    ],
                  ),
                ] else
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'No emergency contact added yet.',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ),
                      TextButton(
                        onPressed: openEditSheet,
                        child: const Text('Add Now'),
                      ),
                    ],
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _profileInfoRow(
    BuildContext context, {
    required IconData icon,
    required String label,
    required String value,
  }) {
    final scheme = Theme.of(context).colorScheme;
    final isEmpty = value == '-';
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 2),
          child: Icon(icon, size: 17, color: scheme.onSurfaceVariant),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                isEmpty ? 'Not added' : value,
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: isEmpty ? FontWeight.w400 : FontWeight.w600,
                  color: isEmpty ? scheme.onSurfaceVariant : scheme.onSurface,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildPreferencesCard(
    BuildContext context, {
    required Color cardColor,
    required Color borderColor,
    required Color mutedSurface,
    required bool pureDark,
  }) {
    final scheme = Theme.of(context).colorScheme;
    final dividerColor = borderColor.withValues(alpha: 0.65);

    return Material(
      color: cardColor,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: borderColor),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Obx(
            () => SwitchListTile.adaptive(
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 16,
                vertical: 4,
              ),
              secondary: _TonalIconBadge(
                icon: Icons.fingerprint_rounded,
                color: scheme.primary,
                pureDark: pureDark,
              ),
              title: const Text(
                'Biometric Unlock',
                style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14.5),
              ),
              subtitle: Text(_security.biometricLabel),
              value: _security.biometricEnabled,
              onChanged: (val) {
                HapticUtils.selection();
                _security.setBiometricEnabled(val);
              },
            ),
          ),
          Divider(height: 1, color: dividerColor),
          Obx(
            () => SwitchListTile.adaptive(
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 16,
                vertical: 4,
              ),
              secondary: _TonalIconBadge(
                icon: Icons.screenshot_monitor_outlined,
                color: AppTheme.tealAccent,
                pureDark: pureDark,
              ),
              title: const Text(
                'Screen Capture Protection',
                style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14.5),
              ),
              subtitle: const Text(
                'Block screenshots and hide data in app switcher',
              ),
              value: _security.screenshotRestricted,
              onChanged: (val) {
                HapticUtils.selection();
                _security.setScreenshotRestricted(val);
              },
            ),
          ),
          Divider(height: 1, color: dividerColor),
          Obx(
            () => ListTile(
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 16,
                vertical: 4,
              ),
              leading: _TonalIconBadge(
                icon: Icons.timer_outlined,
                color: AppTheme.warningColor,
                pureDark: pureDark,
              ),
              title: const Text(
                'Auto-Lock Timeout',
                style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14.5),
              ),
              subtitle: Text(
                _security.idleTimeoutMinutes == 0
                    ? 'Disabled'
                    : 'Sign out after ${_security.idleTimeoutMinutes} min idle',
              ),
              trailing: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                decoration: BoxDecoration(
                  color: mutedSurface,
                  borderRadius: BorderRadius.circular(11),
                  border: Border.all(color: borderColor),
                ),
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<int>(
                    value: _security.idleTimeoutMinutes,
                    isDense: true,
                    borderRadius: BorderRadius.circular(14),
                    style: Theme.of(context).textTheme.labelLarge
                        ?.copyWith(fontWeight: FontWeight.w700),
                    items: const [
                      DropdownMenuItem(value: 5, child: Text('5 min')),
                      DropdownMenuItem(value: 15, child: Text('15 min')),
                      DropdownMenuItem(value: 30, child: Text('30 min')),
                      DropdownMenuItem(value: 60, child: Text('60 min')),
                      DropdownMenuItem(value: 0, child: Text('Off')),
                    ],
                    onChanged: (val) {
                      if (val != null) {
                        HapticUtils.selection();
                        _security.setIdleTimeoutMinutes(val);
                      }
                    },
                  ),
                ),
              ),
            ),
          ),
          Divider(height: 1, color: dividerColor),
          SwitchListTile.adaptive(
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 16,
              vertical: 4,
            ),
            secondary: _TonalIconBadge(
              icon: Icons.notifications_active_outlined,
              color: AppTheme.tertiaryColor,
              pureDark: pureDark,
            ),
            title: const Text(
              'Push & Local Notifications',
              style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14.5),
            ),
            subtitle: Text(
              _syncingPush
                  ? 'Updating device registration...'
                  : 'Appointment, payment & care alert updates',
            ),
            value: _pushEnabled,
            onChanged: _syncingPush ? null : _togglePushNotifications,
          ),
          if (!_auth.isPatient && !_auth.isSuperAdmin) ...[
            Divider(height: 1, color: dividerColor),
            Obx(
              () => SwitchListTile.adaptive(
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 4,
                ),
                secondary: _TonalIconBadge(
                  icon: Icons.radar_rounded,
                  color: scheme.primary,
                  pureDark: pureDark,
                ),
                title: const Text(
                  'Witte Scanner Bottom Bar',
                  style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14.5),
                ),
                subtitle: const Text(
                  'Show quick branch scanner dock on dashboard',
                ),
                value: WitteScannerPrefs.isDockEnabled,
                onChanged: (val) {
                  HapticUtils.selection();
                  WitteScannerPrefs.setDockEnabled(val);
                },
              ),
            ),
          ],
          Divider(height: 1, color: dividerColor),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    _TonalIconBadge(
                      icon: Icons.palette_outlined,
                      color: scheme.primary,
                      pureDark: pureDark,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Appearance',
                            style: Theme.of(context).textTheme.titleSmall
                                ?.copyWith(fontWeight: FontWeight.w700),
                          ),
                          Text(
                            'Light · Dark · Pure Dark · System',
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                const HospitalThemeModePicker(),
              ],
            ),
          ),
          Divider(height: 1, color: dividerColor),
          ListTile(
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 16,
              vertical: 6,
            ),
            leading: _TonalIconBadge(
              icon: Icons.explore_outlined,
              color: AppTheme.tealAccent,
              pureDark: pureDark,
            ),
            title: const Text(
              'Interactive App Tour',
              style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14.5),
            ),
            subtitle: const Text('Replay the guided feature tour for your role'),
            trailing: FilledButton.tonalIcon(
              onPressed: () {
                HapticUtils.selection();
                AppTourService.requestReplay(_auth);
              },
              style: FilledButton.styleFrom(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                minimumSize: Size.zero,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(11),
                ),
              ),
              icon: const Icon(Icons.play_arrow_rounded, size: 17),
              label: const Text(
                'Start',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPasswordCard(
    BuildContext context, {
    required String? endpoint,
    required Color cardColor,
    required Color borderColor,
    required bool pureDark,
  }) {
    final scheme = Theme.of(context).colorScheme;

    if (endpoint == null) {
      return Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: cardColor,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: borderColor),
        ),
        child: Row(
          children: [
            _TonalIconBadge(
              icon: Icons.admin_panel_settings_outlined,
              color: scheme.primary,
              pureDark: pureDark,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                'Self-service password updates for Super Admin and Clinic Admin accounts are managed through the SaaS owner portal.',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ),
          ],
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: borderColor),
      ),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                _TonalIconBadge(
                  icon: Icons.lock_reset_rounded,
                  color: scheme.primary,
                  pureDark: pureDark,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Change Password',
                        style: Theme.of(context).textTheme.titleSmall
                            ?.copyWith(fontWeight: FontWeight.w700),
                      ),
                      Text(
                        '6–16 chars with uppercase, number & symbol',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _passwordCtrl,
              obscureText: _obscurePassword,
              decoration: InputDecoration(
                labelText: 'New Password',
                prefixIcon: const Icon(Icons.lock_outline_rounded),
                suffixIcon: IconButton(
                  tooltip: _obscurePassword ? 'Show password' : 'Hide password',
                  icon: Icon(
                    _obscurePassword
                        ? Icons.visibility_outlined
                        : Icons.visibility_off_outlined,
                  ),
                  onPressed: () =>
                      setState(() => _obscurePassword = !_obscurePassword),
                ),
              ),
              validator: AppConstants.validateStrongPassword,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _confirmCtrl,
              obscureText: _obscureConfirm,
              decoration: InputDecoration(
                labelText: 'Confirm Password',
                prefixIcon: const Icon(Icons.verified_user_outlined),
                suffixIcon: IconButton(
                  tooltip: _obscureConfirm ? 'Show password' : 'Hide password',
                  icon: Icon(
                    _obscureConfirm
                        ? Icons.visibility_outlined
                        : Icons.visibility_off_outlined,
                  ),
                  onPressed: () =>
                      setState(() => _obscureConfirm = !_obscureConfirm),
                ),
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
            FilledButton.icon(
              onPressed: _submittingPassword ? null : _changePassword,
              style: FilledButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 13),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(13),
                ),
              ),
              icon: _submittingPassword
                  ? const SizedBox(
                      width: 17,
                      height: 17,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.check_circle_outline_rounded, size: 18),
              label: Text(
                _submittingPassword ? 'Updating...' : 'Update Password',
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTwoFactorAndSessionsCard(
    BuildContext context, {
    required Color cardColor,
    required Color borderColor,
    required Color mutedSurface,
    required bool pureDark,
  }) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(16),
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
              _TonalIconBadge(
                icon: Icons.security_rounded,
                color: _twoFactorEnabled
                    ? AppTheme.successColor
                    : AppTheme.warningColor,
                pureDark: pureDark,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Two-Factor Auth (TOTP)',
                      style: Theme.of(context).textTheme.titleSmall
                          ?.copyWith(fontWeight: FontWeight.w700),
                    ),
                    Text(
                      _twoFactorEnabled
                          ? 'Protected by authenticator app'
                          : 'Add an extra layer of sign-in security',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              HospitalStatusBadge(
                label: _twoFactorEnabled ? 'Enabled' : 'Disabled',
                color: _twoFactorEnabled
                    ? AppTheme.successColor
                    : AppTheme.warningColor,
              ),
            ],
          ),
          const SizedBox(height: 14),
          if (!_twoFactorEnabled && _twoFactorSecret == null)
            SizedBox(
              width: double.infinity,
              child: FilledButton.tonalIcon(
                onPressed: _settingUp2fa ? null : _setupTwoFactor,
                style: FilledButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(13),
                  ),
                ),
                icon: _settingUp2fa
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.key_rounded, size: 17),
                label: Text(
                  _settingUp2fa
                      ? 'Preparing Setup...'
                      : 'Setup Authenticator App (2FA)',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
            ),
          if (_twoFactorEnabled) ...[
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                OutlinedButton.icon(
                  onPressed: _disabling2fa ? null : _confirmDisableTwoFactor,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: scheme.error,
                    side: BorderSide(
                      color: scheme.error.withValues(alpha: 0.35),
                    ),
                  ),
                  icon: _disabling2fa
                      ? const SizedBox(
                          width: 15,
                          height: 15,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.gpp_bad_outlined, size: 16),
                  label: const Text('Disable 2FA'),
                ),
                if (_savedRecoveryCodes.isNotEmpty) ...[
                  OutlinedButton.icon(
                    onPressed: () {
                      HapticUtils.selection();
                      setState(
                        () =>
                            _showSavedRecoveryCodes = !_showSavedRecoveryCodes,
                      );
                    },
                    icon: Icon(
                      _showSavedRecoveryCodes
                          ? Icons.visibility_off_rounded
                          : Icons.visibility_rounded,
                      size: 16,
                    ),
                    label: Text(
                      _showSavedRecoveryCodes ? 'Hide Codes' : 'Recovery Codes',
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
                    onPressed: () =>
                        _downloadOrShareRecoveryCodes(_savedRecoveryCodes),
                    icon: const Icon(Icons.download_rounded, size: 16),
                    label: const Text('Download (.txt)'),
                  ),
                ],
              ],
            ),
            if (_showSavedRecoveryCodes && _savedRecoveryCodes.isNotEmpty) ...[
              const SizedBox(height: 12),
              _buildRecoveryCodesGrid(
                _savedRecoveryCodes,
                mutedSurface: mutedSurface,
                borderColor: borderColor,
              ),
            ],
          ],
          if (_twoFactorSecret != null) ...[
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: mutedSurface,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: borderColor),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if ((_twoFactorOtpauthUri ?? '').isNotEmpty) ...[
                    const Text(
                      '1. Scan QR Code in Google Authenticator / Authy:',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 12.5,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Center(
                      child: TotpQrCodeView(
                        data: _twoFactorOtpauthUri!,
                        size: 176,
                      ),
                    ),
                    const SizedBox(height: 12),
                  ],
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: cardColor,
                      borderRadius: BorderRadius.circular(11),
                      border: Border.all(color: borderColor),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: SelectableText(
                            'Secret Key: $_twoFactorSecret',
                            style: const TextStyle(
                              fontFamily: 'monospace',
                              fontWeight: FontWeight.w700,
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
                  ),
                  if (_recoveryCodes.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        const Expanded(
                          child: Text(
                            '2. Backup Recovery Codes:',
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 12.5,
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
                    _buildRecoveryCodesGrid(
                      _recoveryCodes,
                      mutedSurface: cardColor,
                      borderColor: borderColor,
                    ),
                  ],
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _totpCodeCtrl,
                          maxLength: 6,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                            labelText: '6-digit Verification Code',
                            counterText: '',
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      FilledButton(
                        onPressed: _verifying2fa ? null : _verifyTwoFactor,
                        style: FilledButton.styleFrom(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 18,
                            vertical: 14,
                          ),
                        ),
                        child: _verifying2fa
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : const Text(
                                'Verify',
                                style: TextStyle(fontWeight: FontWeight.w700),
                              ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
          if (_activeSessions.isNotEmpty) ...[
            Divider(height: 24, color: borderColor.withValues(alpha: 0.7)),
            Text(
              'Active Devices (${_activeSessions.length})',
              style: Theme.of(context).textTheme.titleSmall
                  ?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 8),
            ..._activeSessions.map((s) {
              final isCurrent = s['is_current'] == true;
              final tid = int.tryParse('${s['id']}') ?? 0;
              final isRevoking = _revokingSessionId == tid;
              return Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: mutedSurface,
                    borderRadius: BorderRadius.circular(13),
                    border: Border.all(color: borderColor),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.devices_rounded,
                        size: 20,
                        color: isCurrent
                            ? AppTheme.successColor
                            : scheme.onSurfaceVariant,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${s['name'] ?? 'Session'}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                                fontSize: 13.5,
                              ),
                            ),
                            Text(
                              'Last active: ${s['last_used_at'] ?? s['created_at'] ?? '-'}',
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      if (isCurrent)
                        const HospitalStatusBadge(
                          label: 'Current',
                          color: AppTheme.successColor,
                        )
                      else if (tid > 0)
                        TextButton(
                          onPressed: isRevoking
                              ? null
                              : () => _revokeSession(tid),
                          child: isRevoking
                              ? const SizedBox(
                                  width: 14,
                                  height: 14,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : Text(
                                  'Revoke',
                                  style: TextStyle(
                                    color: scheme.error,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                        ),
                    ],
                  ),
                ),
              );
            }),
          ],
        ],
      ),
    );
  }

  Widget _buildRecoveryCodesGrid(
    List<String> codes, {
    required Color mutedSurface,
    required Color borderColor,
  }) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: codes
          .map(
            (c) => Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: mutedSurface,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: borderColor),
              ),
              child: SelectableText(
                c,
                style: const TextStyle(
                  fontFamily: 'monospace',
                  fontWeight: FontWeight.w600,
                  fontSize: 12,
                ),
              ),
            ),
          )
          .toList(),
    );
  }

  Widget _buildLegalCard(
    BuildContext context, {
    required Color cardColor,
    required Color borderColor,
    required bool pureDark,
  }) {
    final scheme = Theme.of(context).colorScheme;
    final dividerColor = borderColor.withValues(alpha: 0.65);

    return Material(
      color: cardColor,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: borderColor),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          ListTile(
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 16,
              vertical: 4,
            ),
            leading: _TonalIconBadge(
              icon: Icons.privacy_tip_outlined,
              color: scheme.primary,
              pureDark: pureDark,
            ),
            title: const Text(
              'Privacy Policy',
              style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14.5),
            ),
            subtitle: const Text('Data collection, security & patient rights'),
            trailing: Icon(
              Icons.chevron_right_rounded,
              color: scheme.onSurfaceVariant,
            ),
            onTap: () {
              HapticUtils.light();
              Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => LegalDocumentScreen(
                    onRequestAccountDeletion: _confirmDeleteAccount,
                  ),
                ),
              );
            },
          ),
          Divider(height: 1, color: dividerColor),
          ListTile(
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 16,
              vertical: 4,
            ),
            leading: _TonalIconBadge(
              icon: Icons.description_outlined,
              color: AppTheme.tealAccent,
              pureDark: pureDark,
            ),
            title: const Text(
              'Terms of Service',
              style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14.5),
            ),
            subtitle: const Text('Authorized use, clinical disclaimer & SLA'),
            trailing: Icon(
              Icons.chevron_right_rounded,
              color: scheme.onSurfaceVariant,
            ),
            onTap: () {
              HapticUtils.light();
              Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => LegalDocumentScreen(
                    initialType: LegalDocumentType.terms,
                    onRequestAccountDeletion: _confirmDeleteAccount,
                  ),
                ),
              );
            },
          ),
          Divider(height: 1, color: dividerColor),
          ListTile(
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 16,
              vertical: 4,
            ),
            leading: _TonalIconBadge(
              icon: Icons.policy_outlined,
              color: AppTheme.tertiaryColor,
              pureDark: pureDark,
            ),
            title: const Text(
              'Account & Data Deletion Guide',
              style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14.5),
            ),
            subtitle: const Text('What gets deleted, retention & timelines'),
            trailing: Icon(
              Icons.chevron_right_rounded,
              color: scheme.onSurfaceVariant,
            ),
            onTap: () {
              HapticUtils.light();
              Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => LegalDocumentScreen(
                    initialType: LegalDocumentType.deleteAccount,
                    onRequestAccountDeletion: _confirmDeleteAccount,
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildDangerZoneCard(BuildContext context, {required bool pureDark}) {
    final scheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Material(
      color: scheme.error.withValues(
        alpha: pureDark ? 0.12 : (isDark ? 0.10 : 0.05),
      ),
      borderRadius: BorderRadius.circular(18),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () {
          HapticUtils.medium();
          _confirmDeleteAccount();
        },
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: scheme.error.withValues(alpha: pureDark ? 0.35 : 0.25),
            ),
          ),
          child: Row(
            children: [
              _TonalIconBadge(
                icon: Icons.delete_forever_rounded,
                color: scheme.error,
                pureDark: pureDark,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Delete Account',
                      style: TextStyle(
                        color: scheme.error,
                        fontWeight: FontWeight.w700,
                        fontSize: 14.5,
                      ),
                    ),
                    Text(
                      'Permanently deactivate account & remove personal data',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Icon(Icons.chevron_right_rounded, color: scheme.error),
            ],
          ),
        ),
      ),
    );
  }
}

class _TonalIconBadge extends StatelessWidget {
  const _TonalIconBadge({
    required this.icon,
    required this.color,
    required this.pureDark,
  });

  final IconData icon;
  final Color color;
  final bool pureDark;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 36,
      height: 36,
      decoration: BoxDecoration(
        color: color.withValues(alpha: pureDark ? 0.22 : 0.12),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Icon(icon, size: 18, color: color),
    );
  }
}
