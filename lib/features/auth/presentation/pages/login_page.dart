import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../../core/controllers/theme_controller.dart';
import '../../../shared/widgets/network_aware_widget.dart';
import '../controllers/auth_controller.dart';

class LoginPage extends StatefulWidget {
  const LoginPage({super.key});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final identifierController = TextEditingController();
  final passwordController = TextEditingController();

  String _loginMode = 'staff'; // 'staff' or 'patient'
  bool _obscurePassword = true;
  bool _showMemberPicker = false;
  List<Map<String, dynamic>> _members = [];
  Map<String, dynamic>? _selectedMember;

  @override
  void dispose() {
    identifierController.dispose();
    passwordController.dispose();
    super.dispose();
  }

  Future<void> _handleSubmit(AuthController authController) async {
    authController.clearError();
    final identifier = identifierController.text.trim();
    final password = passwordController.text;

    if (identifier.isEmpty) {
      Get.snackbar(
        'Validation',
        _loginMode == 'staff'
            ? 'Please enter your email or phone number'
            : 'Please enter your phone number or email',
        snackPosition: SnackPosition.BOTTOM,
      );
      return;
    }

    // Patient phone flow: look up family profiles first via /check_patient_mobile
    if (_loginMode == 'patient' &&
        !identifier.contains('@') &&
        !_showMemberPicker &&
        _selectedMember == null) {
      final res = await authController.checkPatientMobile(identifier);
      if (res['status'] == true) {
        final rawList = (res['members_list'] as List?) ?? [];
        final parsed = rawList
            .whereType<Map>()
            .map(Map<String, dynamic>.from)
            .toList();
        if (parsed.isNotEmpty) {
          setState(() {
            _members = parsed;
            _showMemberPicker = true;
          });
          return;
        }
        // Fallback when no sub-members exist: proceed straight to password
        if (res['parent_user'] is Map) {
          setState(() {
            _selectedMember = Map<String, dynamic>.from(
              res['parent_user'] as Map,
            );
            _showMemberPicker = false;
          });
        }
      }
      if (password.isEmpty) return;
    }

    if (password.isEmpty) {
      Get.snackbar(
        'Validation',
        'Please enter your password',
        snackPosition: SnackPosition.BOTTOM,
      );
      return;
    }

    final memberId = _selectedMember?['id'] is int
        ? _selectedMember!['id'] as int
        : int.tryParse(_selectedMember?['id']?.toString() ?? '');

    await authController.enhancedLogin(
      identifier: identifier,
      password: password,
      expectedMode: _loginMode,
      memberId: memberId,
      selectedMember: _selectedMember,
    );
  }

  @override
  Widget build(BuildContext context) {
    final authController = Get.find<AuthController>();
    final themeController = Get.find<ThemeController>();
    final colorScheme = Theme.of(context).colorScheme;

    return NetworkAwareWidget(
      child: Scaffold(
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          elevation: 0,
          actions: [
            Obx(
              () => PopupMenuButton<AppThemeMode>(
                icon: Icon(_getThemeIcon(themeController.currentThemeMode)),
                tooltip: 'theme_settings'.tr,
                onSelected: themeController.setThemeMode,
                itemBuilder: (context) => [
                  PopupMenuItem(
                    value: AppThemeMode.light,
                    child: Row(
                      children: [
                        const Icon(Icons.light_mode),
                        const SizedBox(width: 8),
                        Text('light'.tr),
                        if (themeController.currentThemeMode ==
                            AppThemeMode.light)
                          const Spacer(),
                        if (themeController.currentThemeMode ==
                            AppThemeMode.light)
                          const Icon(Icons.check),
                      ],
                    ),
                  ),
                  PopupMenuItem(
                    value: AppThemeMode.dark,
                    child: Row(
                      children: [
                        const Icon(Icons.dark_mode),
                        const SizedBox(width: 8),
                        Text('dark'.tr),
                        if (themeController.currentThemeMode ==
                            AppThemeMode.dark)
                          const Spacer(),
                        if (themeController.currentThemeMode ==
                            AppThemeMode.dark)
                          const Icon(Icons.check),
                      ],
                    ),
                  ),
                  PopupMenuItem(
                    value: AppThemeMode.pureDark,
                    child: Row(
                      children: [
                        const Icon(Icons.contrast_rounded),
                        const SizedBox(width: 8),
                        const Text('Pure Dark'),
                        if (themeController.currentThemeMode ==
                            AppThemeMode.pureDark)
                          const Spacer(),
                        if (themeController.currentThemeMode ==
                            AppThemeMode.pureDark)
                          const Icon(Icons.check),
                      ],
                    ),
                  ),
                  PopupMenuItem(
                    value: AppThemeMode.system,
                    child: Row(
                      children: [
                        const Icon(Icons.settings_suggest),
                        const SizedBox(width: 8),
                        Text('system'.tr),
                        if (themeController.currentThemeMode ==
                            AppThemeMode.system)
                          const Spacer(),
                        if (themeController.currentThemeMode ==
                            AppThemeMode.system)
                          const Icon(Icons.check),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        body: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: SizedBox(
                    width: MediaQuery.of(context).size.width * 0.5,
                    height: 96,
                    child: Image.asset(
                      'assets/images/login_logo.png',
                      fit: BoxFit.contain,
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'app_subtitle'.tr,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodyLarge
                      ?.copyWith(color: colorScheme.onSecondary),
                ),
                const SizedBox(height: 28),

                // Login Mode Toggle: Staff/Admin/Doctor vs Patient
                Container(
                  decoration: BoxDecoration(
                    color: colorScheme.surfaceContainerHighest.withValues(
                      alpha: 0.4,
                    ),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: colorScheme.outline.withValues(alpha: 0.2),
                    ),
                  ),
                  padding: const EdgeInsets.all(4),
                  child: Row(
                    children: [
                      Expanded(
                        child: _buildModeButton(
                          context,
                          mode: 'staff',
                          icon: Icons.medical_services_outlined,
                          label: 'Staff / Doctor / Admin',
                        ),
                      ),
                      Expanded(
                        child: _buildModeButton(
                          context,
                          mode: 'patient',
                          icon: Icons.person_outline,
                          label: 'Patient Portal',
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),

                if (_showMemberPicker) ...[
                  Text(
                    'Select Patient Profile',
                    style: Theme.of(context).textTheme.titleMedium
                        ?.copyWith(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 8),
                  ..._members.map((member) {
                    final fullName =
                        '${member['first_name'] ?? ''} ${member['surname'] ?? ''}'
                            .trim();
                    final uhid =
                        member['global_patient_id']?.toString() ??
                        member['patient_reg_no']?.toString() ??
                        'Primary Account';
                    return Card(
                      margin: const EdgeInsets.only(bottom: 10),
                      color: colorScheme.surfaceContainerHighest.withValues(
                        alpha: 0.45,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                        side: BorderSide(color: colorScheme.outlineVariant),
                      ),
                      child: ListTile(
                        leading: CircleAvatar(
                          backgroundColor: colorScheme.primary.withValues(
                            alpha: 0.14,
                          ),
                          child: Icon(Icons.person, color: colorScheme.primary),
                        ),
                        title: Text(
                          fullName.isNotEmpty ? fullName : 'Patient',
                          style: TextStyle(
                            fontWeight: FontWeight.w600,
                            color: colorScheme.onSurface,
                          ),
                        ),
                        subtitle: Text(
                          uhid,
                          style: TextStyle(color: colorScheme.onSurfaceVariant),
                        ),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              'Select',
                              style: TextStyle(
                                color: colorScheme.primary,
                                fontWeight: FontWeight.w600,
                                fontSize: 12,
                              ),
                            ),
                            const SizedBox(width: 4),
                            Icon(
                              Icons.arrow_forward_rounded,
                              size: 16,
                              color: colorScheme.primary,
                            ),
                          ],
                        ),
                        onTap: () {
                          setState(() {
                            _selectedMember = member;
                            _showMemberPicker = false;
                          });
                        },
                      ),
                    );
                  }),
                  TextButton(
                    onPressed: () {
                      setState(() {
                        _showMemberPicker = false;
                        _members = [];
                        _selectedMember = null;
                      });
                    },
                    child: const Text('Back to Phone Number'),
                  ),
                ] else ...[
                  if (_selectedMember != null)
                    Container(
                      padding: const EdgeInsets.all(12),
                      margin: const EdgeInsets.only(bottom: 16),
                      decoration: BoxDecoration(
                        color: colorScheme.primary.withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            Icons.account_circle,
                            color: colorScheme.primary,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              'Profile: ${_selectedMember!['first_name'] ?? ''} ${_selectedMember!['surname'] ?? ''}'
                                  .trim(),
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          TextButton(
                            onPressed: () {
                              setState(() {
                                _selectedMember = null;
                                if (_members.isNotEmpty) {
                                  _showMemberPicker = true;
                                }
                              });
                            },
                            child: const Text('Change'),
                          ),
                        ],
                      ),
                    ),

                  TextField(
                    controller: identifierController,
                    onChanged: (_) {
                      if (_selectedMember != null || _members.isNotEmpty) {
                        setState(() {
                          _selectedMember = null;
                          _members = [];
                          _showMemberPicker = false;
                        });
                      }
                    },
                    decoration: InputDecoration(
                      labelText: _loginMode == 'staff'
                          ? 'Email or Phone'
                          : 'Phone Number or Email',
                      prefixIcon: Icon(
                        _loginMode == 'staff' ? Icons.email : Icons.phone,
                        color: const Color(0xff9ca3af),
                      ),
                      filled: true,
                      fillColor: colorScheme.surfaceContainerHighest.withValues(
                        alpha: 0.3,
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    keyboardType: TextInputType.emailAddress,
                  ),
                  const SizedBox(height: 16),

                  if (_loginMode == 'staff' ||
                      identifierController.text.contains('@') ||
                      _selectedMember != null) ...[
                    TextField(
                      controller: passwordController,
                      obscureText: _obscurePassword,
                      decoration: InputDecoration(
                        labelText: 'password'.tr,
                        prefixIcon: const Icon(
                          Icons.lock,
                          color: Color(0xff9ca3af),
                        ),
                        suffixIcon: IconButton(
                          icon: Icon(
                            _obscurePassword
                                ? Icons.visibility_rounded
                                : Icons.visibility_off_rounded,
                            color: const Color(0xff9ca3af),
                          ),
                          onPressed: () {
                            setState(() {
                              _obscurePassword = !_obscurePassword;
                            });
                          },
                        ),
                        filled: true,
                        fillColor: colorScheme.surfaceContainerHighest
                            .withValues(alpha: 0.3),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                    const SizedBox(height: 20),
                  ],

                  Obx(() {
                    if (authController.errorMessage.isNotEmpty) {
                      return Container(
                        padding: const EdgeInsets.all(12),
                        margin: const EdgeInsets.only(bottom: 16),
                        decoration: BoxDecoration(
                          color: colorScheme.errorContainer,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              Icons.error,
                              color: colorScheme.onErrorContainer,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                authController.errorMessage,
                                style: TextStyle(
                                  color: colorScheme.onErrorContainer,
                                ),
                              ),
                            ),
                          ],
                        ),
                      );
                    }
                    return const SizedBox.shrink();
                  }),

                  Obx(
                    () => SizedBox(
                      width: double.infinity,
                      height: 48,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: [
                              colorScheme.secondary,
                              colorScheme.primary,
                            ],
                            begin: Alignment.bottomLeft,
                            end: Alignment.topRight,
                          ),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: ElevatedButton(
                          onPressed: authController.isLoading
                              ? null
                              : () => _handleSubmit(authController),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.transparent,
                            shadowColor: Colors.transparent,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          child: authController.isLoading
                              ? const SizedBox(
                                  height: 20,
                                  width: 20,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    valueColor: AlwaysStoppedAnimation<Color>(
                                      Colors.white,
                                    ),
                                  ),
                                )
                              : Text(
                                  (_loginMode == 'patient' &&
                                          !identifierController.text.contains(
                                            '@',
                                          ) &&
                                          _selectedMember == null)
                                      ? 'Continue'
                                      : 'login'.tr,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w600,
                                    fontSize: 16,
                                    color: Colors.white,
                                  ),
                                ),
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildModeButton(
    BuildContext context, {
    required String mode,
    required IconData icon,
    required String label,
  }) {
    final isSelected = _loginMode == mode;
    final colorScheme = Theme.of(context).colorScheme;
    return GestureDetector(
      onTap: () {
        setState(() {
          _loginMode = mode;
          _showMemberPicker = false;
          _selectedMember = null;
          _members = [];
        });
        Get.find<AuthController>().clearError();
      },
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
        decoration: BoxDecoration(
          color: isSelected ? colorScheme.primary : Colors.transparent,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              size: 16,
              color: isSelected ? Colors.white : colorScheme.onSurfaceVariant,
            ),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                label,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: isSelected
                      ? Colors.white
                      : colorScheme.onSurfaceVariant,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  IconData _getThemeIcon(AppThemeMode mode) {
    switch (mode) {
      case AppThemeMode.light:
        return Icons.light_mode;
      case AppThemeMode.dark:
        return Icons.dark_mode;
      case AppThemeMode.pureDark:
        return Icons.contrast_rounded;
      case AppThemeMode.system:
        return Icons.settings_suggest;
    }
  }
}
