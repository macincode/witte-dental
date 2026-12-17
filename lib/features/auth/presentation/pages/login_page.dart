import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';

import '../../../../core/constants/app_constants.dart';
import '../../../../core/controllers/theme_controller.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/haptic_utils.dart';
import '../../../shared/widgets/network_aware_widget.dart';
import '../controllers/auth_controller.dart';

class LoginPage extends StatefulWidget {
  const LoginPage({super.key});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage>
    with SingleTickerProviderStateMixin {
  final identifierController = TextEditingController();
  final passwordController = TextEditingController();
  final _identifierFocus = FocusNode();
  final _passwordFocus = FocusNode();

  late final AnimationController _entranceController;
  late final Animation<double> _fadeAnimation;
  late final Animation<Offset> _slideAnimation;

  String _loginMode = 'staff'; // 'staff' or 'patient'
  bool _obscurePassword = true;
  bool _showMemberPicker = false;
  bool _isCheckingMobile = false;
  List<Map<String, dynamic>> _members = [];
  Map<String, dynamic>? _selectedMember;

  @override
  void initState() {
    super.initState();
    _entranceController = AnimationController(
      duration: const Duration(milliseconds: 520),
      vsync: this,
    );
    _fadeAnimation = CurvedAnimation(
      parent: _entranceController,
      curve: Curves.easeOut,
    );
    _slideAnimation =
        Tween<Offset>(begin: const Offset(0, 0.04), end: Offset.zero).animate(
          CurvedAnimation(
            parent: _entranceController,
            curve: Curves.easeOutCubic,
          ),
        );
    _entranceController.forward();
  }

  @override
  void dispose() {
    _entranceController.dispose();
    identifierController.dispose();
    passwordController.dispose();
    _identifierFocus.dispose();
    _passwordFocus.dispose();
    super.dispose();
  }

  Future<void> _handleSubmit(AuthController authController) async {
    FocusScope.of(context).unfocus();
    authController.clearError();
    final identifier = identifierController.text.trim();
    final password = passwordController.text;

    if (identifier.isEmpty) {
      HapticUtils.light();
      _identifierFocus.requestFocus();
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
      setState(() => _isCheckingMobile = true);
      final Map<String, dynamic> res;
      try {
        res = await authController.checkPatientMobile(identifier);
      } finally {
        if (mounted) setState(() => _isCheckingMobile = false);
      }
      if (!mounted) return;

      if (res['status'] == true) {
        final rawList = (res['members_list'] as List?) ?? [];
        final parsed = rawList
            .whereType<Map>()
            .map(Map<String, dynamic>.from)
            .toList();
        if (parsed.isNotEmpty) {
          HapticUtils.selection();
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
          if (password.isEmpty) {
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (mounted) _passwordFocus.requestFocus();
            });
          }
        }
      }
      if (password.isEmpty) return;
    }

    if (password.isEmpty) {
      HapticUtils.light();
      _passwordFocus.requestFocus();
      Get.snackbar(
        'Validation',
        'Please enter your password',
        snackPosition: SnackPosition.BOTTOM,
      );
      return;
    }

    HapticUtils.medium();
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

  void _switchMode(String mode) {
    if (_loginMode == mode) return;
    HapticUtils.selection();
    setState(() {
      _loginMode = mode;
      _showMemberPicker = false;
      _selectedMember = null;
      _members = [];
    });
    Get.find<AuthController>().clearError();
  }

  List<Color> _heroGradientColors(bool isDark, bool isPatientMode) {
    if (isPatientMode) {
      return isDark
          ? const [Color(0xFF072235), Color(0xFF0D9488), Color(0xFF0284C7)]
          : const [Color(0xFF0B354D), Color(0xFF0D9488), Color(0xFF0EA5E9)];
    }
    return isDark
        ? const [Color(0xFF0A1D45), Color(0xFF145BD9), Color(0xFF0284C7)]
        : const [Color(0xFF0F2D6B), Color(0xFF145BD9), Color(0xFF0EA5E9)];
  }

  Color _modeAccent(ColorScheme colorScheme, bool isPatientMode) =>
      isPatientMode ? AppTheme.tealAccent : colorScheme.primary;

  bool _isPureDarkSurface(ThemeData theme) {
    if (Get.isRegistered<ThemeController>() &&
        Get.find<ThemeController>().isPureDark) {
      return true;
    }
    return theme.scaffoldBackgroundColor == AppTheme.pureDarkBackgroundColor;
  }

  @override
  Widget build(BuildContext context) {
    final authController = Get.find<AuthController>();
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final isPureDark = _isPureDarkSurface(theme);
    final isPatientMode = _loginMode == 'patient';
    final showPasswordField =
        !isPatientMode ||
        identifierController.text.contains('@') ||
        _selectedMember != null;
    final isContinueAction =
        isPatientMode &&
        !identifierController.text.contains('@') &&
        _selectedMember == null;

    return NetworkAwareWidget(
      child: LayoutBuilder(
        builder: (context, constraints) {
          final isDesktopSplit = constraints.maxWidth >= 840;
          final isTablet = constraints.maxWidth >= 600 && !isDesktopSplit;
          final overlayStyle = isDesktopSplit
              ? (isDark
                    ? SystemUiOverlayStyle.light
                    : SystemUiOverlayStyle.dark)
              : SystemUiOverlayStyle.light;

          return AnnotatedRegion<SystemUiOverlayStyle>(
            value: overlayStyle,
            child: Scaffold(
              backgroundColor: theme.scaffoldBackgroundColor,
              body: isDesktopSplit
                  ? _buildDesktopSplitLayout(
                      context,
                      authController: authController,
                      isDark: isDark,
                      isPureDark: isPureDark,
                      isPatientMode: isPatientMode,
                      showPasswordField: showPasswordField,
                      isContinueAction: isContinueAction,
                    )
                  : _buildMobileAndTabletLayout(
                      context,
                      authController: authController,
                      isDark: isDark,
                      isPureDark: isPureDark,
                      isTablet: isTablet,
                      isPatientMode: isPatientMode,
                      showPasswordField: showPasswordField,
                      isContinueAction: isContinueAction,
                    ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildDesktopSplitLayout(
    BuildContext context, {
    required AuthController authController,
    required bool isDark,
    required bool isPureDark,
    required bool isPatientMode,
    required bool showPasswordField,
    required bool isContinueAction,
  }) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Row(
      children: [
        Expanded(
          flex: 5,
          child: _buildHeroContainer(
            context,
            isDark: isDark,
            isPatientMode: isPatientMode,
            isSplitPane: true,
          ),
        ),
        Expanded(
          flex: 6,
          child: SafeArea(
            child: Center(
              child: SingleChildScrollView(
                physics: const BouncingScrollPhysics(),
                padding: const EdgeInsets.symmetric(
                  horizontal: 36,
                  vertical: 28,
                ),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 460),
                  child: _buildAnimatedFormCard(
                    context,
                    authController: authController,
                    theme: theme,
                    colorScheme: colorScheme,
                    isDark: isDark,
                    isPureDark: isPureDark,
                    elevatedCard: true,
                    isPatientMode: isPatientMode,
                    showPasswordField: showPasswordField,
                    isContinueAction: isContinueAction,
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildMobileAndTabletLayout(
    BuildContext context, {
    required AuthController authController,
    required bool isDark,
    required bool isPureDark,
    required bool isTablet,
    required bool isPatientMode,
    required bool showPasswordField,
    required bool isContinueAction,
  }) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return LayoutBuilder(
      builder: (context, viewportConstraints) {
        return SingleChildScrollView(
          physics: const BouncingScrollPhysics(),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              minHeight: viewportConstraints.maxHeight,
            ),
            child: Column(
              children: [
                Stack(
                  children: [
                    _buildHeroContainer(
                      context,
                      isDark: isDark,
                      isPatientMode: isPatientMode,
                      isSplitPane: false,
                      isTablet: isTablet,
                    ),
                    if (!isTablet)
                      Positioned(
                        left: 0,
                        right: 0,
                        bottom: -1,
                        child: Container(
                          height: 26,
                          decoration: BoxDecoration(
                            color: theme.scaffoldBackgroundColor,
                            borderRadius: const BorderRadius.vertical(
                              top: Radius.circular(28),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
                SafeArea(
                  top: false,
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 460),
                      child: Padding(
                        padding: EdgeInsets.fromLTRB(
                          20,
                          isTablet ? 28 : 4,
                          20,
                          24,
                        ),
                        child: _buildAnimatedFormCard(
                          context,
                          authController: authController,
                          theme: theme,
                          colorScheme: colorScheme,
                          isDark: isDark,
                          isPureDark: isPureDark,
                          elevatedCard: isTablet,
                          isPatientMode: isPatientMode,
                          showPasswordField: showPasswordField,
                          isContinueAction: isContinueAction,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildAnimatedFormCard(
    BuildContext context, {
    required AuthController authController,
    required ThemeData theme,
    required ColorScheme colorScheme,
    required bool isDark,
    required bool isPureDark,
    required bool elevatedCard,
    required bool isPatientMode,
    required bool showPasswordField,
    required bool isContinueAction,
  }) {
    final cardSurface = isPureDark
        ? AppTheme.pureDarkContainerHigh
        : colorScheme.surface;

    return FadeTransition(
      opacity: _fadeAnimation,
      child: SlideTransition(
        position: _slideAnimation,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              padding: elevatedCard
                  ? const EdgeInsets.all(26)
                  : const EdgeInsets.fromLTRB(18, 20, 18, 20),
              decoration: BoxDecoration(
                color: cardSurface,
                borderRadius: BorderRadius.circular(22),
                border: Border.all(
                  color: isPureDark
                      ? AppTheme.pureDarkBorderColor
                      : colorScheme.outlineVariant.withValues(
                          alpha: isDark ? 0.8 : 0.9,
                        ),
                ),
                boxShadow: isDark
                    ? null
                    : [
                        BoxShadow(
                          color: const Color(0xFF0F172A)
                              .withValues(alpha: 0.05),
                          blurRadius: 24,
                          offset: const Offset(0, 10),
                        ),
                      ],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _buildFormHeader(context, isPatientMode: isPatientMode),
                  const SizedBox(height: 18),
                  _buildModeSwitcher(context),
                  const SizedBox(height: 20),
                  AnimatedSize(
                    duration: const Duration(milliseconds: 240),
                    curve: Curves.easeOutCubic,
                    alignment: Alignment.topCenter,
                    child: AnimatedSwitcher(
                      duration: const Duration(milliseconds: 220),
                      switchInCurve: Curves.easeOutCubic,
                      switchOutCurve: Curves.easeInCubic,
                      child: _showMemberPicker
                          ? KeyedSubtree(
                              key: const ValueKey('member-picker'),
                              child: _buildMemberPicker(context),
                            )
                          : KeyedSubtree(
                              key: ValueKey('credentials-$_loginMode'),
                              child: _buildCredentialsForm(
                                context,
                                authController: authController,
                                showPasswordField: showPasswordField,
                                isContinueAction: isContinueAction,
                              ),
                            ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            _buildFooterNote(context, isDark: isDark),
          ],
        ),
      ),
    );
  }

  Widget _buildHeroContainer(
    BuildContext context, {
    required bool isDark,
    required bool isPatientMode,
    required bool isSplitPane,
    bool isTablet = false,
  }) {
    final topInset = MediaQuery.paddingOf(context).top;
    final gradientColors = _heroGradientColors(isDark, isPatientMode);

    return ClipRect(
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 360),
        curve: Curves.easeOutCubic,
        width: double.infinity,
        padding: isSplitPane
            ? EdgeInsets.fromLTRB(36, topInset + 36, 36, 36)
            : EdgeInsets.fromLTRB(
                22,
                topInset + (isTablet ? 28 : 20),
                22,
                isTablet ? 36 : 48,
              ),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: gradientColors,
          ),
        ),
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned(
              right: -46,
              top: -54,
              child: IgnorePointer(
                child: Container(
                  width: isSplitPane ? 240 : 170,
                  height: isSplitPane ? 240 : 170,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: Colors.white.withValues(alpha: 0.07),
                  ),
                ),
              ),
            ),
            Positioned(
              left: -38,
              bottom: isSplitPane ? -70 : -46,
              child: IgnorePointer(
                child: Container(
                  width: isSplitPane ? 220 : 136,
                  height: isSplitPane ? 220 : 136,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: Colors.white.withValues(alpha: 0.055),
                  ),
                ),
              ),
            ),
            Positioned(
              right: 28,
              bottom: isSplitPane ? 40 : 18,
              child: IgnorePointer(
                child: Container(
                  width: 64,
                  height: 64,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.09),
                      width: 1.5,
                    ),
                  ),
                ),
              ),
            ),
            if (isSplitPane)
              _buildDesktopHeroContent(context, isPatientMode: isPatientMode)
            else
              _buildCompactHeroContent(context, isPatientMode: isPatientMode),
          ],
        ),
      ),
    );
  }

  Widget _buildCompactHeroContent(
    BuildContext context, {
    required bool isPatientMode,
  }) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            _buildPortalBadge(isPatientMode: isPatientMode),
            if (Get.isRegistered<ThemeController>()) _buildThemeCycleButton(),
          ],
        ),
        const SizedBox(height: 18),
        _buildBrandEmblem(size: 62),
        const SizedBox(height: 12),
        const Text(
          'Witte Dental',
          style: TextStyle(
            color: Colors.white,
            fontSize: 24,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.4,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          'app_subtitle'.tr,
          textAlign: TextAlign.center,
          style: TextStyle(
            color: Colors.white.withValues(alpha: 0.88),
            fontSize: 13.5,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }

  Widget _buildDesktopHeroContent(
    BuildContext context, {
    required bool isPatientMode,
  }) {
    return SafeArea(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              _buildPortalBadge(isPatientMode: isPatientMode),
              if (Get.isRegistered<ThemeController>()) _buildThemeCycleButton(),
            ],
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              _buildBrandEmblem(size: 72),
              const SizedBox(height: 22),
              const Text(
                'Witte Dental',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 32,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.6,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'app_subtitle'.tr,
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.9),
                  fontSize: 15.5,
                  fontWeight: FontWeight.w500,
                ),
              ),
              const SizedBox(height: 28),
              _buildHighlightRow(
                icon: Icons.verified_user_outlined,
                title: 'Role-Based Clinical Workspace',
                subtitle: 'Tailored access for doctors, staff, and admins.',
              ),
              const SizedBox(height: 14),
              _buildHighlightRow(
                icon: Icons.family_restroom_rounded,
                title: 'Unified Family Patient Portal',
                subtitle: 'Manage appointments, prescriptions & records.',
              ),
              const SizedBox(height: 14),
              _buildHighlightRow(
                icon: Icons.sync_lock_rounded,
                title: 'Multi-Branch Real-Time Sync',
                subtitle: 'Consistent care across every clinic branch.',
              ),
            ],
          ),
          Text(
            'v${AppConstants.appVersion}',
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.65),
              fontSize: 12,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPortalBadge({required bool isPatientMode}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5.5),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: Colors.white.withValues(alpha: 0.24)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            isPatientMode
                ? Icons.favorite_outline_rounded
                : Icons.local_hospital_rounded,
            size: 13.5,
            color: Colors.white,
          ),
          const SizedBox(width: 6),
          Text(
            isPatientMode ? 'PATIENT CARE PORTAL' : 'CLINICAL WORKSPACE',
            style: const TextStyle(
              color: Colors.white,
              fontSize: 10.5,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.9,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildThemeCycleButton() {
    final themeController = Get.find<ThemeController>();
    return Obx(() {
      final mode = themeController.currentThemeMode;
      final icon = switch (mode) {
        AppThemeMode.light => Icons.light_mode_rounded,
        AppThemeMode.dark => Icons.dark_mode_rounded,
        AppThemeMode.pureDark => Icons.contrast_rounded,
        AppThemeMode.system => Icons.brightness_auto_rounded,
      };
      final label = switch (mode) {
        AppThemeMode.light => 'Light',
        AppThemeMode.dark => 'Dark',
        AppThemeMode.pureDark => 'OLED',
        AppThemeMode.system => 'Auto',
      };

      return Tooltip(
        message: 'Switch theme ($label)',
        child: Material(
          color: Colors.white.withValues(alpha: 0.14),
          borderRadius: BorderRadius.circular(999),
          child: InkWell(
            onTap: () {
              HapticUtils.selection();
              themeController.toggleTheme();
            },
            borderRadius: BorderRadius.circular(999),
            child: Container(
              padding: const EdgeInsets.symmetric(
                horizontal: 10,
                vertical: 5.5,
              ),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(999),
                border: Border.all(color: Colors.white.withValues(alpha: 0.24)),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(icon, size: 14, color: Colors.white),
                  const SizedBox(width: 5),
                  Text(
                    label,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    });
  }

  Widget _buildBrandEmblem({required double size}) {
    return Container(
      width: size,
      height: size,
      padding: const EdgeInsets.all(4.5),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.18),
        borderRadius: BorderRadius.circular(size * 0.29),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.36),
          width: 1.5,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.18),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(size * 0.22),
        child: Image.asset('assets/images/logo.png', fit: BoxFit.cover),
      ),
    );
  }

  Widget _buildHighlightRow({
    required IconData icon,
    required String title,
    required String subtitle,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 34,
          height: 34,
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.14),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: Colors.white.withValues(alpha: 0.2)),
          ),
          child: Icon(icon, size: 18, color: Colors.white),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.78),
                  fontSize: 12.5,
                  height: 1.35,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildFormHeader(BuildContext context, {required bool isPatientMode}) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    final title = _showMemberPicker
        ? 'Choose a Profile'
        : (isPatientMode ? 'Patient Sign In' : 'Welcome Back');
    final subtitle = _showMemberPicker
        ? 'Select the family profile linked to your mobile number.'
        : (isPatientMode
              ? 'View appointments, prescriptions, and family records.'
              : 'Sign in with your clinic email or registered phone.');

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: theme.textTheme.headlineSmall?.copyWith(
            fontSize: 20,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.3,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          subtitle,
          style: theme.textTheme.bodyMedium?.copyWith(
            color: colorScheme.onSurfaceVariant,
            height: 1.35,
          ),
        ),
      ],
    );
  }

  Widget _buildModeSwitcher(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: _buildRoleCard(
            context,
            mode: 'staff',
            icon: Icons.medical_services_rounded,
            label: 'Staff / Doctor / Admin',
            caption: 'Clinic operations',
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _buildRoleCard(
            context,
            mode: 'patient',
            icon: Icons.person_rounded,
            label: 'Patient Portal',
            caption: 'Family & records',
          ),
        ),
      ],
    );
  }

  Widget _buildRoleCard(
    BuildContext context, {
    required String mode,
    required IconData icon,
    required String label,
    required String caption,
  }) {
    final isSelected = _loginMode == mode;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final isPureDark = _isPureDarkSurface(theme);
    final accent = _modeAccent(colorScheme, mode == 'patient');

    final unselectedBg = isPureDark
        ? AppTheme.pureDarkBackgroundColor
        : (isDark
              ? colorScheme.surfaceContainerHighest.withValues(alpha: 0.55)
              : AppTheme.lightThemeBackgroundColor.withValues(alpha: 0.72));
    final unselectedBorder = isPureDark
        ? AppTheme.pureDarkBorderColor
        : colorScheme.outlineVariant;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () => _switchMode(mode),
        borderRadius: BorderRadius.circular(14),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: isSelected
                ? accent.withValues(alpha: isDark ? 0.16 : 0.08)
                : unselectedBg,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: isSelected ? accent : unselectedBorder,
              width: isSelected ? 1.6 : 1,
            ),
            boxShadow: isSelected && !isDark
                ? [
                    BoxShadow(
                      color: accent.withValues(alpha: 0.12),
                      blurRadius: 10,
                      offset: const Offset(0, 4),
                    ),
                  ]
                : null,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 220),
                    width: 32,
                    height: 32,
                    decoration: BoxDecoration(
                      color: isSelected
                          ? accent
                          : colorScheme.surfaceContainerHighest,
                      borderRadius: BorderRadius.circular(9),
                    ),
                    child: Icon(
                      icon,
                      size: 17,
                      color: isSelected
                          ? Colors.white
                          : colorScheme.onSurfaceVariant,
                    ),
                  ),
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    width: 20,
                    height: 20,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: isSelected ? accent : Colors.transparent,
                      border: Border.all(
                        color: isSelected ? accent : colorScheme.outlineVariant,
                        width: 1.5,
                      ),
                    ),
                    child: isSelected
                        ? const Icon(
                            Icons.check_rounded,
                            size: 13,
                            color: Colors.white,
                          )
                        : null,
                  ),
                ],
              ),
              const SizedBox(height: 10),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  label,
                  maxLines: 1,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: isSelected ? accent : colorScheme.onSurface,
                  ),
                ),
              ),
              const SizedBox(height: 2),
              Text(
                caption,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildMemberPicker(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final accent = _modeAccent(colorScheme, true);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                'Select Patient Profile',
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3.5),
              decoration: BoxDecoration(
                color: accent.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                '${_members.length} ${_members.length == 1 ? 'profile' : 'profiles'}',
                style: theme.textTheme.labelSmall?.copyWith(
                  color: accent,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        ..._members.map((member) {
          final fullName =
              '${member['first_name'] ?? ''} ${member['surname'] ?? ''}'.trim();
          final displayName = fullName.isNotEmpty ? fullName : 'Patient';
          final uhid =
              member['global_patient_id']?.toString() ??
              member['patient_reg_no']?.toString() ??
              'Primary Account';
          final relation = member['relation']?.toString().trim() ?? '';
          final initial = displayName.substring(0, 1).toUpperCase();

          return Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Material(
              color: isDark
                  ? colorScheme.surfaceContainerHighest.withValues(alpha: 0.7)
                  : colorScheme.surfaceContainerHighest.withValues(alpha: 0.38),
              borderRadius: BorderRadius.circular(14),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: () {
                  HapticUtils.selection();
                  setState(() {
                    _selectedMember = member;
                    _showMemberPicker = false;
                  });
                  WidgetsBinding.instance.addPostFrameCallback((_) {
                    if (mounted) _passwordFocus.requestFocus();
                  });
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: colorScheme.outlineVariant),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 42,
                        height: 42,
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: [
                              accent.withValues(alpha: 0.2),
                              colorScheme.primary.withValues(alpha: 0.12),
                            ],
                          ),
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: accent.withValues(alpha: 0.28),
                          ),
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          initial,
                          style: TextStyle(
                            color: accent,
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Flexible(
                                  child: Text(
                                    displayName,
                                    style: theme.textTheme.titleSmall?.copyWith(
                                      fontWeight: FontWeight.w700,
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                                if (relation.isNotEmpty) ...[
                                  const SizedBox(width: 6),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 7,
                                      vertical: 2,
                                    ),
                                    decoration: BoxDecoration(
                                      color: colorScheme.primary.withValues(
                                        alpha: 0.1,
                                      ),
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                    child: Text(
                                      relation,
                                      style: theme.textTheme.labelSmall
                                          ?.copyWith(
                                            color: colorScheme.primary,
                                            fontWeight: FontWeight.w600,
                                          ),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                            const SizedBox(height: 3),
                            Row(
                              children: [
                                Icon(
                                  Icons.badge_outlined,
                                  size: 13,
                                  color: colorScheme.onSurfaceVariant,
                                ),
                                const SizedBox(width: 4),
                                Expanded(
                                  child: Text(
                                    uhid,
                                    style: theme.textTheme.bodySmall?.copyWith(
                                      color: colorScheme.onSurfaceVariant,
                                      fontWeight: FontWeight.w500,
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      Icon(
                        Icons.arrow_forward_ios_rounded,
                        size: 15,
                        color: accent,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        }),
        const SizedBox(height: 6),
        OutlinedButton.icon(
          onPressed: () {
            HapticUtils.light();
            setState(() {
              _showMemberPicker = false;
              _members = [];
              _selectedMember = null;
            });
          },
          icon: const Icon(Icons.arrow_back_rounded, size: 17),
          label: const Text('Back to Phone Number'),
          style: OutlinedButton.styleFrom(
            padding: const EdgeInsets.symmetric(vertical: 12),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
        ),
      ],
    );
  }

  InputDecoration _buildFieldDecoration(
    BuildContext context, {
    required String labelText,
    required String hintText,
    required IconData prefixIcon,
    required Color accent,
    Widget? suffixIcon,
  }) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final isPureDark = _isPureDarkSurface(theme);

    final fillColor = isPureDark
        ? AppTheme.pureDarkBackgroundColor
        : (isDark
              ? colorScheme.surfaceContainerHighest
              : AppTheme.lightThemeBackgroundColor.withValues(alpha: 0.72));
    final borderColor = isPureDark
        ? AppTheme.pureDarkBorderColor
        : colorScheme.outlineVariant;

    return InputDecoration(
      labelText: labelText,
      hintText: hintText,
      filled: true,
      fillColor: fillColor,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 15),
      prefixIcon: Icon(
        prefixIcon,
        color: colorScheme.onSurfaceVariant,
        size: 20,
      ),
      suffixIcon: suffixIcon,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: borderColor),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: borderColor),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: accent, width: 1.7),
      ),
    );
  }

  Widget _buildCredentialsForm(
    BuildContext context, {
    required AuthController authController,
    required bool showPasswordField,
    required bool isContinueAction,
  }) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final isStaffMode = _loginMode == 'staff';
    final accent = _modeAccent(colorScheme, !isStaffMode);

    return AutofillGroup(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_selectedMember != null)
            _buildSelectedMemberCard(context, accent),

          TextField(
            controller: identifierController,
            focusNode: _identifierFocus,
            textInputAction: showPasswordField
                ? TextInputAction.next
                : TextInputAction.done,
            autofillHints: const [AutofillHints.username, AutofillHints.email],
            keyboardType: isStaffMode
                ? TextInputType.emailAddress
                : TextInputType.text,
            onChanged: (_) {
              if (authController.errorMessage.isNotEmpty) {
                authController.clearError();
              }
              if (_selectedMember != null || _members.isNotEmpty) {
                setState(() {
                  _selectedMember = null;
                  _members = [];
                  _showMemberPicker = false;
                });
              } else {
                setState(() {});
              }
            },
            onSubmitted: (_) {
              if (showPasswordField) {
                _passwordFocus.requestFocus();
              } else {
                _handleSubmit(authController);
              }
            },
            decoration: _buildFieldDecoration(
              context,
              labelText: isStaffMode
                  ? 'Email or Phone'
                  : 'Phone Number or Email',
              hintText: isStaffMode
                  ? 'doctor@clinic.com or phone'
                  : 'Registered mobile or email',
              prefixIcon: isStaffMode
                  ? Icons.alternate_email_rounded
                  : Icons.phone_android_rounded,
              accent: accent,
              suffixIcon: identifierController.text.isNotEmpty
                  ? IconButton(
                      tooltip: 'Clear',
                      icon: Icon(
                        Icons.close_rounded,
                        size: 18,
                        color: colorScheme.onSurfaceVariant,
                      ),
                      onPressed: () {
                        identifierController.clear();
                        authController.clearError();
                        setState(() {
                          _selectedMember = null;
                          _members = [];
                          _showMemberPicker = false;
                        });
                      },
                    )
                  : null,
            ),
          ),

          if (isContinueAction) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
              decoration: BoxDecoration(
                color: accent.withValues(alpha: isDark ? 0.14 : 0.08),
                borderRadius: BorderRadius.circular(11),
                border: Border.all(
                  color: accent.withValues(alpha: isDark ? 0.28 : 0.18),
                ),
              ),
              child: Row(
                children: [
                  Icon(Icons.info_outline_rounded, size: 16, color: accent),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'We will locate linked family profiles for your mobile number before password entry.',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: isDark
                            ? const Color(0xFF99F6E4)
                            : const Color(0xFF115E59),
                        height: 1.35,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],

          const SizedBox(height: 14),

          AnimatedSize(
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOutCubic,
            child: showPasswordField
                ? Padding(
                    padding: const EdgeInsets.only(bottom: 16),
                    child: TextField(
                      controller: passwordController,
                      focusNode: _passwordFocus,
                      obscureText: _obscurePassword,
                      textInputAction: TextInputAction.done,
                      autofillHints: const [AutofillHints.password],
                      onChanged: (_) {
                        if (authController.errorMessage.isNotEmpty) {
                          authController.clearError();
                        }
                      },
                      onSubmitted: (_) => _handleSubmit(authController),
                      decoration: _buildFieldDecoration(
                        context,
                        labelText: 'password'.tr,
                        hintText: 'Enter your password',
                        prefixIcon: Icons.lock_outline_rounded,
                        accent: accent,
                        suffixIcon: IconButton(
                          tooltip: _obscurePassword
                              ? 'Show password'
                              : 'Hide password',
                          icon: Icon(
                            _obscurePassword
                                ? Icons.visibility_rounded
                                : Icons.visibility_off_rounded,
                            color: colorScheme.onSurfaceVariant,
                            size: 20,
                          ),
                          onPressed: () {
                            HapticUtils.selection();
                            setState(() {
                              _obscurePassword = !_obscurePassword;
                            });
                          },
                        ),
                      ),
                    ),
                  )
                : const SizedBox.shrink(),
          ),

          Obx(() {
            if (authController.errorMessage.isEmpty) {
              return const SizedBox.shrink();
            }
            return Container(
              padding: const EdgeInsets.fromLTRB(12, 10, 8, 10),
              margin: const EdgeInsets.only(bottom: 16),
              decoration: BoxDecoration(
                color: colorScheme.error.withValues(
                  alpha: isDark ? 0.16 : 0.08,
                ),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: colorScheme.error.withValues(alpha: 0.35),
                ),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.error_outline_rounded,
                    size: 18,
                    color: colorScheme.error,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      authController.errorMessage,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: isDark
                            ? const Color(0xFFFCA5A5)
                            : const Color(0xFF991B1B),
                        fontWeight: FontWeight.w600,
                        height: 1.35,
                      ),
                    ),
                  ),
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(
                      minWidth: 28,
                      minHeight: 28,
                    ),
                    tooltip: 'Dismiss',
                    onPressed: authController.clearError,
                    icon: Icon(
                      Icons.close_rounded,
                      size: 16,
                      color: colorScheme.error,
                    ),
                  ),
                ],
              ),
            );
          }),

          const SizedBox(height: 2),

          Obx(() {
            final isLoading = authController.isLoading;
            final buttonColors = isStaffMode
                ? [colorScheme.primary, const Color(0xFF0EA5E9)]
                : [AppTheme.tealAccent, const Color(0xFF0284C7)];

            return SizedBox(
              width: double.infinity,
              height: 52,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: isLoading
                        ? buttonColors
                              .map((c) => c.withValues(alpha: 0.65))
                              .toList()
                        : buttonColors,
                  ),
                  borderRadius: BorderRadius.circular(14),
                  boxShadow: isLoading
                      ? null
                      : [
                          BoxShadow(
                            color: accent.withValues(alpha: 0.28),
                            blurRadius: 14,
                            offset: const Offset(0, 5),
                          ),
                        ],
                ),
                child: ElevatedButton(
                  onPressed: isLoading
                      ? null
                      : () => _handleSubmit(authController),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.transparent,
                    disabledBackgroundColor: Colors.transparent,
                    shadowColor: Colors.transparent,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  child: isLoading
                      ? Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const SizedBox(
                              height: 18,
                              width: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2.2,
                                valueColor: AlwaysStoppedAnimation<Color>(
                                  Colors.white,
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Text(
                              _isCheckingMobile
                                  ? 'Finding profiles...'
                                  : 'Signing in...',
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                                fontSize: 14.5,
                                color: Colors.white,
                              ),
                            ),
                          ],
                        )
                      : Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              isContinueAction ? 'Continue' : 'login'.tr,
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 15.5,
                                color: Colors.white,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Icon(
                              isContinueAction
                                  ? Icons.arrow_forward_rounded
                                  : Icons.login_rounded,
                              size: 18,
                              color: Colors.white,
                            ),
                          ],
                        ),
                ),
              ),
            );
          }),
        ],
      ),
    );
  }

  Widget _buildSelectedMemberCard(BuildContext context, Color accent) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final fullName =
        '${_selectedMember!['first_name'] ?? ''} ${_selectedMember!['surname'] ?? ''}'
            .trim();
    final uhid =
        _selectedMember!['global_patient_id']?.toString() ??
        _selectedMember!['patient_reg_no']?.toString() ??
        '';

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      margin: const EdgeInsets.only(bottom: 14),
      decoration: BoxDecoration(
        color: accent.withValues(alpha: 0.09),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: accent.withValues(alpha: 0.28)),
      ),
      child: Row(
        children: [
          CircleAvatar(
            radius: 17,
            backgroundColor: accent,
            child: const Icon(
              Icons.person_rounded,
              size: 18,
              color: Colors.white,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  fullName.isNotEmpty ? fullName : 'Patient',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                if (uhid.isNotEmpty)
                  Text(
                    uhid,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
              ],
            ),
          ),
          TextButton(
            onPressed: () {
              HapticUtils.light();
              setState(() {
                _selectedMember = null;
                if (_members.isNotEmpty) {
                  _showMemberPicker = true;
                }
              });
            },
            style: TextButton.styleFrom(
              foregroundColor: accent,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              minimumSize: Size.zero,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            child: const Text(
              'Change',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFooterNote(BuildContext context, {required bool isDark}) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 6),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                Icons.verified_user_outlined,
                size: 14,
                color: colorScheme.onSurfaceVariant,
              ),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  'Encrypted clinic access • Need help? Contact clinic desk',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            'v${AppConstants.appVersion}',
            style: theme.textTheme.labelSmall?.copyWith(
              color: colorScheme.onSurfaceVariant.withValues(
                alpha: isDark ? 0.65 : 0.75,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
