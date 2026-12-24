import 'dart:async' show unawaited;
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:witte_dental_pms/core/controllers/theme_controller.dart';
import 'package:witte_dental_pms/core/services/firebase_service.dart';
import 'package:witte_dental_pms/core/services/version_check_service.dart';
import 'package:witte_dental_pms/core/theme/app_theme.dart';
import 'package:witte_dental_pms/features/auth/presentation/controllers/auth_controller.dart';

import '../../core/constants/app_assets.dart';
import '../../core/constants/app_constants.dart';
import '../../core/storage/hive_service.dart';

class SplashPage extends StatefulWidget {
  const SplashPage({super.key});

  @override
  State<SplashPage> createState() => _SplashPageState();
}

class _SplashPageState extends State<SplashPage> with TickerProviderStateMixin {
  late final AnimationController _orbitController;
  late final AnimationController _entranceController;
  late final AnimationController _glowController;
  late final AnimationController _pulseController;
  late final AnimationController _progressController;

  late final Animation<double> _logoScaleAnimation;
  late final Animation<double> _logoFadeAnimation;
  late final Animation<double> _textFadeAnimation;
  late final Animation<Offset> _textSlideAnimation;
  late final Animation<double> _glowAnimation;
  late final Animation<double> _progressAnimation;

  @override
  void initState() {
    super.initState();
    _initAnimations();
    _startSequence();
  }

  void _initAnimations() {
    _orbitController = AnimationController(
      duration: const Duration(seconds: 12),
      vsync: this,
    );

    _entranceController = AnimationController(
      duration: const Duration(milliseconds: 1150),
      vsync: this,
    );

    _glowController = AnimationController(
      duration: const Duration(milliseconds: 2200),
      vsync: this,
    );

    _pulseController = AnimationController(
      duration: const Duration(milliseconds: 2600),
      vsync: this,
    );

    _progressController = AnimationController(
      duration: const Duration(milliseconds: 2600),
      vsync: this,
    );

    _progressAnimation = CurvedAnimation(
      parent: _progressController,
      curve: Curves.easeInOutCubic,
    );

    _logoScaleAnimation = Tween<double>(begin: 0.65, end: 1).animate(
      CurvedAnimation(
        parent: _entranceController,
        curve: const Interval(0, 0.72, curve: Curves.easeOutBack),
      ),
    );

    _logoFadeAnimation = CurvedAnimation(
      parent: _entranceController,
      curve: const Interval(0, 0.45, curve: Curves.easeOut),
    );

    _textFadeAnimation = CurvedAnimation(
      parent: _entranceController,
      curve: const Interval(0.32, 0.95, curve: Curves.easeOut),
    );

    _textSlideAnimation =
        Tween<Offset>(begin: const Offset(0, 0.2), end: Offset.zero).animate(
          CurvedAnimation(
            parent: _entranceController,
            curve: const Interval(0.32, 1, curve: Curves.easeOutCubic),
          ),
        );

    _glowAnimation = Tween<double>(begin: 0.35, end: 1).animate(
      CurvedAnimation(parent: _glowController, curve: Curves.easeInOut),
    );
  }

  Future<void> _startSequence() async {
    try {
      await Future.delayed(const Duration(milliseconds: 120));
      if (!mounted) return;
      _entranceController.forward();
      _orbitController.repeat();
      _glowController.repeat(reverse: true);
      _pulseController.repeat();
      _progressController.forward();

      // Allow branding animation to settle before routing
      await Future.delayed(const Duration(milliseconds: 2600));
      if (!mounted) return;

      if (Get.isRegistered<VersionCheckService>()) {
        final versionService = Get.find<VersionCheckService>();
        await versionService.checkForUpdate();
        if (versionService.isBlocked || !mounted) {
          return;
        }
      }

      // Check authentication status
      final authController = Get.find<AuthController>()..checkAuthStatus();

      if (authController.token != null && authController.currentUser != null) {
        final dashboardRoute = authController.getDashboardRouteForCurrentUser();
        unawaited(
          Future<void>.microtask(FirebaseService.consumePendingNotification),
        );
        await Get.offAllNamed(dashboardRoute);
      } else {
        final onboardingCompleted =
            HiveService.getSetting<bool>('onboarding_completed') ?? false;

        if (mounted) {
          if (onboardingCompleted) {
            await Get.offAllNamed(AppConstants.loginRoute);
          } else {
            await Get.offAllNamed(AppConstants.onboardingRoute);
          }
        }
      }
    } catch (_) {
      if (mounted) {
        await Get.offAllNamed(AppConstants.onboardingRoute);
      }
    }
  }

  @override
  void dispose() {
    _orbitController.dispose();
    _entranceController.dispose();
    _glowController.dispose();
    _pulseController.dispose();
    _progressController.dispose();
    super.dispose();
  }

  bool _isPureDark(BuildContext context, ThemeData theme) {
    if (Get.isRegistered<ThemeController>() &&
        Get.find<ThemeController>().isPureDark) {
      return true;
    }
    return theme.scaffoldBackgroundColor == AppTheme.pureDarkBackgroundColor;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final isPureDark = _isPureDark(context, theme);

    final bgColor = theme.scaffoldBackgroundColor;
    final surfaceCard = isPureDark
        ? AppTheme.pureDarkContainerHigh
        : (isDark ? AppTheme.darkThemeSurfaceColor : Colors.white);
    final borderColor = isPureDark
        ? AppTheme.pureDarkBorderColor
        : (isDark
              ? AppTheme.darkThemeBorderColor
              : AppTheme.lightThemeBorderColor);
    final auraCenterColor = isDark
        ? (isPureDark ? const Color(0xFF09162C) : const Color(0xFF13274D))
        : const Color(0xFFE3EEFF);

    final overlayStyle = isDark
        ? SystemUiOverlayStyle.light
        : SystemUiOverlayStyle.dark;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: overlayStyle,
      child: Scaffold(
        backgroundColor: bgColor,
        body: Stack(
          fit: StackFit.expand,
          children: [
            // Atmospheric clinical radial glow
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: RadialGradient(
                  center: const Alignment(0, -0.18),
                  radius: 1.08,
                  colors: [auraCenterColor, bgColor],
                ),
              ),
            ),

            // Architectural dental arch & cross backdrop contours
            IgnorePointer(
              child: CustomPaint(
                painter: _DentalBackdropPainter(
                  primaryColor: colorScheme.primary,
                  tealColor: AppTheme.tealAccent,
                  isDark: isDark,
                  isPureDark: isPureDark,
                ),
              ),
            ),

            SafeArea(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final compact = constraints.maxHeight < 620;
                  final emblemStageSize = math.min<double>(
                    math.min(constraints.maxWidth * 0.56, 224),
                    compact ? 176 : 224,
                  );
                  final emblemBoxSize = compact ? 78.0 : 92.0;

                  return Padding(
                    padding: EdgeInsets.fromLTRB(
                      24,
                      compact ? 12 : 18,
                      24,
                      compact ? 14 : 22,
                    ),
                    child: Column(
                      children: [
                        // Top Hospital Identity Pill
                        FadeTransition(
                          opacity: _textFadeAnimation,
                          child: _HospitalBrandPill(
                            surfaceColor: surfaceCard,
                            borderColor: borderColor,
                            primaryColor: colorScheme.primary,
                            textColor: colorScheme.onSurface,
                            isDark: isDark,
                          ),
                        ),

                        const Spacer(flex: 2),

                        // Precision Dental Diagnostic Ring & Brand Emblem
                        AnimatedBuilder(
                          animation: Listenable.merge([
                            _orbitController,
                            _entranceController,
                            _glowAnimation,
                            _pulseController,
                          ]),
                          builder: (context, child) {
                            final breath = _glowAnimation.value;
                            final floatY = (breath - 0.675) * 6.5;
                            return FadeTransition(
                              opacity: _logoFadeAnimation,
                              child: ScaleTransition(
                                scale: _logoScaleAnimation,
                                child: SizedBox(
                                  width: emblemStageSize,
                                  height: emblemStageSize,
                                  child: CustomPaint(
                                    painter: _DentalSplashEmblemPainter(
                                      orbitProgress:
                                          _orbitController.value * 2 * math.pi,
                                      pulseProgress: _pulseController.value,
                                      glowIntensity: breath,
                                      primaryColor: colorScheme.primary,
                                      accentColor: AppTheme.secondaryColor,
                                      tealColor: AppTheme.tealAccent,
                                      isDark: isDark,
                                    ),
                                    child: Center(
                                      child: Transform.translate(
                                        offset: Offset(0, floatY),
                                        child: _buildCenterEmblem(
                                          size: emblemBoxSize,
                                          colorScheme: colorScheme,
                                          surfaceColor: surfaceCard,
                                          borderColor: borderColor,
                                          isDark: isDark,
                                          glow: breath,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            );
                          },
                        ),

                        SizedBox(height: compact ? 14 : 20),

                        // Brand Title, Gradient Rule & Dental Hospital Tagline
                        FadeTransition(
                          opacity: _textFadeAnimation,
                          child: SlideTransition(
                            position: _textSlideAnimation,
                            child: Column(
                              children: [
                                Text(
                                  AppConstants.appName,
                                  style: theme.textTheme.headlineLarge
                                      ?.copyWith(
                                        fontSize: compact ? 28 : 32,
                                        fontWeight: FontWeight.w800,
                                        letterSpacing: 3,
                                        height: 1.05,
                                        color: colorScheme.onSurface,
                                      ),
                                ),
                                const SizedBox(height: 8),
                                Container(
                                  width: 44,
                                  height: 3.5,
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(999),
                                    gradient: LinearGradient(
                                      colors: [
                                        colorScheme.primary,
                                        AppTheme.tealAccent,
                                      ],
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 10),
                                Text(
                                  'Dentalcare Management',
                                  style: theme.textTheme.titleMedium?.copyWith(
                                    fontWeight: FontWeight.w700,
                                    color: colorScheme.onSurface,
                                    letterSpacing: 0.25,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  'Clinical Operations · Imaging · Patient Care',
                                  textAlign: TextAlign.center,
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: colorScheme.onSurfaceVariant,
                                    fontWeight: FontWeight.w500,
                                    letterSpacing: 0.2,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),

                        SizedBox(height: compact ? 14 : 20),

                        // 3-Pillar Clinical Care Strip
                        FadeTransition(
                          opacity: _textFadeAnimation,
                          child: _ClinicalPillarsStrip(
                            surfaceColor: surfaceCard,
                            borderColor: borderColor,
                            primaryColor: colorScheme.primary,
                            textColor: colorScheme.onSurfaceVariant,
                          ),
                        ),

                        const Spacer(flex: 2),

                        // Progress Capsule & Security Caption
                        FadeTransition(
                          opacity: _textFadeAnimation,
                          child: _ClinicalStartupProgressCard(
                            progress: _progressAnimation,
                            surfaceColor: surfaceCard,
                            borderColor: borderColor,
                            colorScheme: colorScheme,
                            isDark: isDark,
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCenterEmblem({
    required double size,
    required ColorScheme colorScheme,
    required Color surfaceColor,
    required Color borderColor,
    required bool isDark,
    required double glow,
  }) {
    final radius = size * 0.28;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Container(
          width: size,
          height: size,
          padding: const EdgeInsets.all(5),
          decoration: BoxDecoration(
            color: surfaceColor,
            borderRadius: BorderRadius.circular(radius),
            border: Border.all(
              color: colorScheme.primary.withValues(
                alpha: isDark ? 0.48 : 0.28,
              ),
              width: 1.5,
            ),
            boxShadow: [
              BoxShadow(
                color: colorScheme.primary.withValues(
                  alpha: (glow * (isDark ? 0.38 : 0.22)).clamp(0.0, 1.0),
                ),
                blurRadius: 28 * glow,
                spreadRadius: 2 * glow,
              ),
              if (!isDark)
                BoxShadow(
                  color: const Color(0xFF0F172A).withValues(alpha: 0.06),
                  blurRadius: 16,
                  offset: const Offset(0, 8),
                ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(radius - 5),
            child: Image.asset(AppAssets.logo, fit: BoxFit.cover),
          ),
        ),
        Positioned(
          right: -4,
          bottom: -4,
          child: Container(
            width: 26,
            height: 26,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [colorScheme.primary, AppTheme.tealAccent],
              ),
              shape: BoxShape.circle,
              border: Border.all(color: surfaceColor, width: 2.2),
              boxShadow: [
                BoxShadow(
                  color: AppTheme.tealAccent.withValues(alpha: 0.32),
                  blurRadius: 8,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: const Icon(
              Icons.medical_services_rounded,
              size: 12.5,
              color: Colors.white,
            ),
          ),
        ),
      ],
    );
  }
}

class _HospitalBrandPill extends StatelessWidget {
  const _HospitalBrandPill({
    required this.surfaceColor,
    required this.borderColor,
    required this.primaryColor,
    required this.textColor,
    required this.isDark,
  });

  final Color surfaceColor;
  final Color borderColor;
  final Color primaryColor;
  final Color textColor;
  final bool isDark;

  @override
  Widget build(BuildContext context) {
    return FittedBox(
      fit: BoxFit.scaleDown,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 6.5),
        decoration: BoxDecoration(
          color: surfaceColor.withValues(alpha: isDark ? 0.92 : 0.95),
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: borderColor),
          boxShadow: isDark
              ? null
              : [
                  BoxShadow(
                    color: const Color(0xFF0F172A).withValues(alpha: 0.04),
                    blurRadius: 10,
                    offset: const Offset(0, 3),
                  ),
                ],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 7,
              height: 7,
              decoration: const BoxDecoration(
                color: AppTheme.successColor,
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 7),
            Icon(Icons.local_hospital_rounded, size: 13.5, color: primaryColor),
            const SizedBox(width: 5),
            Text(
              'DENTAL HOSPITAL SUITE',
              style: TextStyle(
                color: textColor,
                fontSize: 10.5,
                fontWeight: FontWeight.w800,
                letterSpacing: 1,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ClinicalPillarsStrip extends StatelessWidget {
  const _ClinicalPillarsStrip({
    required this.surfaceColor,
    required this.borderColor,
    required this.primaryColor,
    required this.textColor,
  });

  final Color surfaceColor;
  final Color borderColor;
  final Color primaryColor;
  final Color textColor;

  @override
  Widget build(BuildContext context) {
    return FittedBox(
      fit: BoxFit.scaleDown,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: surfaceColor.withValues(alpha: 0.72),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: borderColor.withValues(alpha: 0.85)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            _PillarItem(
              icon: Icons.event_available_rounded,
              label: 'Appointments',
              color: primaryColor,
              textColor: textColor,
            ),
            _PillarDivider(color: borderColor),
            _PillarItem(
              icon: Icons.biotech_rounded,
              label: 'Diagnostics',
              color: AppTheme.tealAccent,
              textColor: textColor,
            ),
            _PillarDivider(color: borderColor),
            _PillarItem(
              icon: Icons.health_and_safety_rounded,
              label: 'Care Plans',
              color: AppTheme.secondaryColor,
              textColor: textColor,
            ),
          ],
        ),
      ),
    );
  }
}

class _PillarItem extends StatelessWidget {
  const _PillarItem({
    required this.icon,
    required this.label,
    required this.color,
    required this.textColor,
  });

  final IconData icon;
  final String label;
  final Color color;
  final Color textColor;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 13.5, color: color),
        const SizedBox(width: 5),
        Text(
          label,
          style: TextStyle(
            color: textColor,
            fontSize: 11,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }
}

class _PillarDivider extends StatelessWidget {
  const _PillarDivider({required this.color});
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 1,
      height: 12,
      margin: const EdgeInsets.symmetric(horizontal: 10),
      color: color,
    );
  }
}

class _ClinicalStartupProgressCard extends StatelessWidget {
  const _ClinicalStartupProgressCard({
    required this.progress,
    required this.surfaceColor,
    required this.borderColor,
    required this.colorScheme,
    required this.isDark,
  });

  final Animation<double> progress;
  final Color surfaceColor;
  final Color borderColor;
  final ColorScheme colorScheme;
  final bool isDark;

  String _statusForProgress(double value) {
    if (value < 0.38) return 'Preparing clinical workspace…';
    if (value < 0.74) return 'Syncing dental & branch records…';
    return 'Securing hospital portal…';
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        AnimatedBuilder(
          animation: progress,
          builder: (context, child) {
            final value = progress.value.clamp(0.0, 1.0);
            final pct = (value * 100).round();

            return Container(
              constraints: const BoxConstraints(maxWidth: 270),
              padding: const EdgeInsets.fromLTRB(14, 10, 14, 11),
              decoration: BoxDecoration(
                color: surfaceColor.withValues(alpha: isDark ? 0.9 : 0.94),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: borderColor),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          _statusForProgress(value),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                            color: colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        '$pct%',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          color: colorScheme.primary,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Container(
                    width: double.infinity,
                    height: 5,
                    clipBehavior: Clip.antiAlias,
                    decoration: BoxDecoration(
                      color: borderColor.withValues(alpha: isDark ? 0.75 : 0.9),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: FractionallySizedBox(
                        widthFactor: value,
                        child: Container(
                          height: 5,
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              colors: [
                                colorScheme.primary,
                                AppTheme.tealAccent,
                              ],
                            ),
                            borderRadius: BorderRadius.circular(999),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        ),
        const SizedBox(height: 10),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.lock_outline_rounded,
                size: 12,
                color: colorScheme.onSurfaceVariant,
              ),
              const SizedBox(width: 5),
              Text(
                'Encrypted Clinical Portal · v${AppConstants.appVersion}',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w500,
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _DentalBackdropPainter extends CustomPainter {
  _DentalBackdropPainter({
    required this.primaryColor,
    required this.tealColor,
    required this.isDark,
    required this.isPureDark,
  });

  final Color primaryColor;
  final Color tealColor;
  final bool isDark;
  final bool isPureDark;

  @override
  void paint(Canvas canvas, Size size) {
    final topGlowPaint = Paint()
      ..shader =
          RadialGradient(
            colors: [
              primaryColor.withValues(
                alpha: isPureDark ? 0.14 : (isDark ? 0.18 : 0.08),
              ),
              Colors.transparent,
            ],
          ).createShader(
            Rect.fromCircle(
              center: Offset(size.width * 0.9, size.height * 0.12),
              radius: size.width * 0.65,
            ),
          );
    canvas.drawCircle(
      Offset(size.width * 0.9, size.height * 0.12),
      size.width * 0.65,
      topGlowPaint,
    );

    final bottomGlowPaint = Paint()
      ..shader =
          RadialGradient(
            colors: [
              tealColor.withValues(
                alpha: isPureDark ? 0.10 : (isDark ? 0.14 : 0.07),
              ),
              Colors.transparent,
            ],
          ).createShader(
            Rect.fromCircle(
              center: Offset(size.width * 0.1, size.height * 0.88),
              radius: size.width * 0.6,
            ),
          );
    canvas.drawCircle(
      Offset(size.width * 0.1, size.height * 0.88),
      size.width * 0.6,
      bottomGlowPaint,
    );

    // Subtle clinical dental-arch contour curves
    final wavePaint = Paint()
      ..color = primaryColor.withValues(
        alpha: isPureDark ? 0.09 : (isDark ? 0.08 : 0.05),
      )
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;

    final topArch = Path()
      ..moveTo(0, size.height * 0.16)
      ..quadraticBezierTo(
        size.width * 0.5,
        size.height * 0.06,
        size.width,
        size.height * 0.18,
      );
    canvas.drawPath(topArch, wavePaint);

    final bottomArch = Path()
      ..moveTo(0, size.height * 0.84)
      ..quadraticBezierTo(
        size.width * 0.5,
        size.height * 0.93,
        size.width,
        size.height * 0.82,
      );
    canvas.drawPath(
      bottomArch,
      wavePaint
        ..color = tealColor.withValues(
          alpha: isPureDark ? 0.09 : (isDark ? 0.08 : 0.05),
        ),
    );
  }

  @override
  bool shouldRepaint(covariant _DentalBackdropPainter oldDelegate) {
    return oldDelegate.primaryColor != primaryColor ||
        oldDelegate.tealColor != tealColor ||
        oldDelegate.isDark != isDark ||
        oldDelegate.isPureDark != isPureDark;
  }
}

class _DentalSplashEmblemPainter extends CustomPainter {
  _DentalSplashEmblemPainter({
    required this.orbitProgress,
    required this.pulseProgress,
    required this.glowIntensity,
    required this.primaryColor,
    required this.accentColor,
    required this.tealColor,
    required this.isDark,
  });

  final double orbitProgress;
  final double pulseProgress;
  final double glowIntensity;
  final Color primaryColor;
  final Color accentColor;
  final Color tealColor;
  final bool isDark;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);

    // Expanding clinical sonar wave from center emblem
    final rippleRadius =
        (size.width * 0.24) + (pulseProgress * size.width * 0.24);
    final rippleAlpha = ((1 - pulseProgress) * (isDark ? 0.26 : 0.18)).clamp(
      0.0,
      1.0,
    );
    final ripplePaint = Paint()
      ..color = tealColor.withValues(alpha: rippleAlpha)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    canvas.drawCircle(center, rippleRadius, ripplePaint);

    // Calibrated diagnostic scale ticks on the outer dial
    final tickRingRadius = size.width * 0.46;
    const totalTicks = 24;
    for (var i = 0; i < totalTicks; i++) {
      final theta = (i / totalTicks) * math.pi * 2;
      final isCardinal = i % 6 == 0;
      final innerR = tickRingRadius - (isCardinal ? 6.5 : 3.5);
      final tickPaint = Paint()
        ..color = (isCardinal ? primaryColor : tealColor).withValues(
          alpha: (isCardinal ? (isDark ? 0.55 : 0.42) : (isDark ? 0.22 : 0.15))
              .clamp(0.0, 1.0),
        )
        ..strokeCap = StrokeCap.round
        ..strokeWidth = isCardinal ? 2.0 : 1.1;
      canvas.drawLine(
        Offset(
          center.dx + innerR * math.cos(theta),
          center.dy + innerR * math.sin(theta),
        ),
        Offset(
          center.dx + tickRingRadius * math.cos(theta),
          center.dy + tickRingRadius * math.sin(theta),
        ),
        tickPaint,
      );
    }

    // Two precision clinical telemetry arcs (integer harmonic speeds prevent seam jumps)
    _drawOrbitRing(
      canvas,
      center: center,
      radius: size.width * 0.30,
      angle: orbitProgress * 2,
      color: primaryColor,
      sweepAngle: math.pi * 0.52,
      baseAlpha: isDark ? 0.24 : 0.16,
    );
    _drawOrbitRing(
      canvas,
      center: center,
      radius: size.width * 0.39,
      angle: -orbitProgress + (math.pi / 4),
      color: tealColor,
      sweepAngle: math.pi * 0.58,
      baseAlpha: isDark ? 0.20 : 0.14,
    );

    // Subtle accent marker on outer calibration ring
    final accentAngle = orbitProgress + math.pi;
    final markerPos = Offset(
      center.dx + tickRingRadius * math.cos(accentAngle),
      center.dy + tickRingRadius * math.sin(accentAngle),
    );
    canvas
      ..drawCircle(
        markerPos,
        5.5,
        Paint()..color = accentColor.withValues(alpha: isDark ? 0.30 : 0.22),
      )
      ..drawCircle(markerPos, 2.8, Paint()..color = accentColor);
  }

  void _drawOrbitRing(
    Canvas canvas, {
    required Offset center,
    required double radius,
    required double angle,
    required Color color,
    required double sweepAngle,
    required double baseAlpha,
  }) {
    final ringPaint = Paint()
      ..color = color.withValues(
        alpha: (baseAlpha + glowIntensity * 0.10).clamp(0.0, 1.0),
      )
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;
    canvas.drawCircle(center, radius, ringPaint);

    final arcPaint = Paint()
      ..color = color.withValues(
        alpha: (0.48 + glowIntensity * 0.34).clamp(0.0, 1.0),
      )
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 2.4;
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      angle - sweepAngle,
      sweepAngle,
      false,
      arcPaint,
    );

    final nodeCenter = Offset(
      center.dx + radius * math.cos(angle),
      center.dy + radius * math.sin(angle),
    );
    canvas
      ..drawCircle(
        nodeCenter,
        6.5,
        Paint()..color = color.withValues(alpha: isDark ? 0.34 : 0.24),
      )
      ..drawCircle(nodeCenter, 3.5, Paint()..color = color);
  }

  @override
  bool shouldRepaint(covariant _DentalSplashEmblemPainter oldDelegate) {
    return oldDelegate.orbitProgress != orbitProgress ||
        oldDelegate.pulseProgress != pulseProgress ||
        oldDelegate.glowIntensity != glowIntensity ||
        oldDelegate.isDark != isDark ||
        oldDelegate.primaryColor != primaryColor;
  }
}
