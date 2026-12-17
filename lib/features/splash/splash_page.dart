import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:witte_dental_pms/core/controllers/theme_controller.dart';
import 'package:witte_dental_pms/core/services/version_check_service.dart';
import 'package:witte_dental_pms/core/theme/app_theme.dart';
import 'package:witte_dental_pms/features/auth/presentation/controllers/auth_controller.dart';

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
      duration: const Duration(seconds: 10),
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

    _logoScaleAnimation = Tween<double>(begin: 0.55, end: 1).animate(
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
      curve: const Interval(0.35, 0.95, curve: Curves.easeOut),
    );

    _textSlideAnimation =
        Tween<Offset>(begin: const Offset(0, 0.25), end: Offset.zero).animate(
          CurvedAnimation(
            parent: _entranceController,
            curve: const Interval(0.35, 1, curve: Curves.easeOutCubic),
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
        await Get.offAllNamed(authController.getDashboardRouteForCurrentUser());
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

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final isPureDark =
        (Get.isRegistered<ThemeController>() &&
            Get.find<ThemeController>().isPureDark) ||
        theme.scaffoldBackgroundColor == AppTheme.pureDarkBackgroundColor;
    final size = MediaQuery.sizeOf(context);
    final orbitStageSize = math.min<double>(size.shortestSide * 0.66, 270);

    final bgColor = theme.scaffoldBackgroundColor;
    final auraCenterColor = isDark
        ? (isPureDark
              ? const Color(0xFF0A1936)
              : const Color(0xFF13264A))
        : const Color(0xFFE0ECFF);

    final overlayStyle = isDark
        ? SystemUiOverlayStyle.light
        : SystemUiOverlayStyle.dark;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: overlayStyle,
      child: Scaffold(
        backgroundColor: bgColor,
        body: DecoratedBox(
          decoration: BoxDecoration(
            gradient: RadialGradient(
              center: const Alignment(0, -0.15),
              radius: 1.05,
              colors: [auraCenterColor, bgColor],
            ),
          ),
          child: SafeArea(
            child: Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Spacer(flex: 3),

                    // Animated Orbit + Pulse + Floating Brand Emblem
                    AnimatedBuilder(
                      animation: Listenable.merge([
                        _orbitController,
                        _entranceController,
                        _glowAnimation,
                        _pulseController,
                      ]),
                      builder: (context, child) {
                        final breath = _glowAnimation.value;
                        final floatY = (breath - 0.675) * 8;
                        return FadeTransition(
                          opacity: _logoFadeAnimation,
                          child: ScaleTransition(
                            scale: _logoScaleAnimation,
                            child: SizedBox(
                              width: orbitStageSize,
                              height: orbitStageSize,
                              child: CustomPaint(
                                painter: _SplashOrbitPainter(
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
                                      colorScheme: colorScheme,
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

                    const SizedBox(height: 22),

                    // Staggered Title & Subtitle
                    FadeTransition(
                      opacity: _textFadeAnimation,
                      child: SlideTransition(
                        position: _textSlideAnimation,
                        child: Column(
                          children: [
                            Text(
                              AppConstants.appName,
                              style: theme.textTheme.headlineLarge?.copyWith(
                                fontSize: 30,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 2.2,
                                color: colorScheme.onSurface,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              'Dentalcare Management',
                              style: theme.textTheme.bodyLarge?.copyWith(
                                fontWeight: FontWeight.w500,
                                color: colorScheme.onSurfaceVariant,
                                letterSpacing: 0.3,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),

                    const Spacer(flex: 2),

                    // Subtle Progressive Loading Bar
                    FadeTransition(
                      opacity: _textFadeAnimation,
                      child: _AnimatedLoadingPill(
                        progress: _progressAnimation,
                        colorScheme: colorScheme,
                        isDark: isDark,
                      ),
                    ),

                    const SizedBox(height: 28),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildCenterEmblem({
    required ColorScheme colorScheme,
    required bool isDark,
    required double glow,
  }) {
    return Container(
      width: 94,
      height: 94,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: isDark
            ? colorScheme.surfaceContainerHighest
            : Colors.white,
        borderRadius: BorderRadius.circular(26),
        border: Border.all(
          color: colorScheme.primary.withValues(alpha: isDark ? 0.45 : 0.25),
          width: 1.5,
        ),
        boxShadow: [
          BoxShadow(
            color: colorScheme.primary.withValues(
              alpha: (glow * (isDark ? 0.42 : 0.24)).clamp(0.0, 1.0),
            ),
            blurRadius: 28 * glow,
            spreadRadius: 3 * glow,
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(21),
        child: Image.asset('assets/images/logo.png', fit: BoxFit.cover),
      ),
    );
  }
}

class _AnimatedLoadingPill extends StatelessWidget {
  const _AnimatedLoadingPill({
    required this.progress,
    required this.colorScheme,
    required this.isDark,
  });

  final Animation<double> progress;
  final ColorScheme colorScheme;
  final bool isDark;

  @override
  Widget build(BuildContext context) {
    const trackWidth = 148.0;

    return AnimatedBuilder(
      animation: progress,
      builder: (context, child) {
        final value = progress.value.clamp(0.0, 1.0);

        return Container(
          width: trackWidth,
          height: 5,
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            color: colorScheme.outlineVariant.withValues(
              alpha: isDark ? 0.7 : 0.9,
            ),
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
                    colors: [colorScheme.primary, AppTheme.secondaryColor],
                  ),
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _SplashOrbitPainter extends CustomPainter {
  _SplashOrbitPainter({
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

    // Expanding sonar ripple from emblem
    final rippleRadius =
        (size.width * 0.22) + (pulseProgress * size.width * 0.26);
    final rippleAlpha = ((1 - pulseProgress) * (isDark ? 0.28 : 0.22)).clamp(
      0.0,
      1.0,
    );
    final ripplePaint = Paint()
      ..color = accentColor.withValues(alpha: rippleAlpha)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6;
    canvas.drawCircle(center, rippleRadius, ripplePaint);

    // Harmonic integer multipliers prevent seam jumps when looping at 2*pi
    _drawOrbitRing(
      canvas,
      center: center,
      radius: size.width * 0.27,
      angle: orbitProgress * 2,
      color: accentColor,
      sweepAngle: math.pi * 0.48,
      baseAlpha: isDark ? 0.32 : 0.22,
    );
    _drawOrbitRing(
      canvas,
      center: center,
      radius: size.width * 0.36,
      angle: -orbitProgress + (math.pi / 3),
      color: primaryColor,
      sweepAngle: math.pi * 0.55,
      baseAlpha: isDark ? 0.26 : 0.18,
    );
    _drawOrbitRing(
      canvas,
      center: center,
      radius: size.width * 0.45,
      angle: orbitProgress + (math.pi * 0.9),
      color: tealColor,
      sweepAngle: math.pi * 0.42,
      baseAlpha: isDark ? 0.22 : 0.15,
    );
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
        alpha: (baseAlpha + glowIntensity * 0.14).clamp(0.0, 1.0),
      )
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4;
    canvas.drawCircle(center, radius, ringPaint);

    // Highlighted trailing arc leading up to the orbiting node
    final arcPaint = Paint()
      ..color = color.withValues(
        alpha: (0.45 + glowIntensity * 0.35).clamp(0.0, 1.0),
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

    // Soft outer node glow
    final haloPaint = Paint()
      ..color = color.withValues(alpha: isDark ? 0.36 : 0.28);
    canvas.drawCircle(nodeCenter, 7, haloPaint);

    // Crisp node core
    final nodePaint = Paint()..color = color;
    canvas.drawCircle(nodeCenter, 3.8, nodePaint);
  }

  @override
  bool shouldRepaint(covariant _SplashOrbitPainter oldDelegate) {
    return oldDelegate.orbitProgress != orbitProgress ||
        oldDelegate.pulseProgress != pulseProgress ||
        oldDelegate.glowIntensity != glowIntensity ||
        oldDelegate.isDark != isDark ||
        oldDelegate.primaryColor != primaryColor;
  }
}
