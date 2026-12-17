import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../data/models/onboarding_model.dart';

class OnboardingPageWidget extends StatelessWidget {
  const OnboardingPageWidget({
    required this.page,
    required this.index,
    required this.pageOffset,
    required this.fadeAnimation,
    required this.slideAnimation,
    required this.scaleAnimation,
    required this.entranceController,
    required this.ambientController,
    required this.orbitController,
    super.key,
  });

  final OnboardingPage page;
  final int index;
  final double pageOffset;
  final Animation<double> fadeAnimation;
  final Animation<Offset> slideAnimation;
  final Animation<double> scaleAnimation;
  final AnimationController entranceController;
  final AnimationController ambientController;
  final AnimationController orbitController;

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final delta = (pageOffset - index).clamp(-1.0, 1.0);
    final emblemSize = math.min<double>(size.width * 0.56, 240);

    return LayoutBuilder(
      builder: (context, constraints) {
        return SingleChildScrollView(
          physics: const BouncingScrollPhysics(),
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: constraints.maxHeight),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(24, 16, 24, 16),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  // Animated Orbital Clinical Emblem with Scroll Parallax
                  Transform.translate(
                    offset: Offset(delta * -36, 0),
                    child: FadeTransition(
                      opacity: fadeAnimation,
                      child: ScaleTransition(
                        scale: scaleAnimation,
                        child: _AnimatedEmblem(
                          page: page,
                          size: emblemSize,
                          ambientController: ambientController,
                          orbitController: orbitController,
                        ),
                      ),
                    ),
                  ),

                  const SizedBox(height: 28),

                  // Category Pill Badge
                  Transform.translate(
                    offset: Offset(delta * -18, 0),
                    child: FadeTransition(
                      opacity: fadeAnimation,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.16),
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.28),
                          ),
                        ),
                        child: Text(
                          page.badge,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 1.1,
                          ),
                        ),
                      ),
                    ),
                  ),

                  const SizedBox(height: 16),

                  // Staggered Title
                  Transform.translate(
                    offset: Offset(delta * -12, 0),
                    child: FadeTransition(
                      opacity: fadeAnimation,
                      child: SlideTransition(
                        position: slideAnimation,
                        child: Text(
                          page.title,
                          style: const TextStyle(
                            fontSize: 28,
                            fontWeight: FontWeight.w800,
                            color: Colors.white,
                            height: 1.18,
                            letterSpacing: -0.4,
                          ),
                          textAlign: TextAlign.center,
                        ),
                      ),
                    ),
                  ),

                  const SizedBox(height: 14),

                  // Staggered Description
                  FadeTransition(
                    opacity: fadeAnimation,
                    child: SlideTransition(
                      position:
                          Tween<Offset>(
                            begin: const Offset(0, 0.28),
                            end: Offset.zero,
                          ).animate(
                            CurvedAnimation(
                              parent: entranceController,
                              curve: const Interval(
                                0.18,
                                0.95,
                                curve: Curves.easeOutCubic,
                              ),
                            ),
                          ),
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 380),
                        child: Text(
                          page.description,
                          style: TextStyle(
                            fontSize: 15,
                            color: Colors.white.withValues(alpha: 0.88),
                            height: 1.5,
                          ),
                          textAlign: TextAlign.center,
                        ),
                      ),
                    ),
                  ),

                  const SizedBox(height: 22),

                  // Staggered Feature Highlight Chips
                  FadeTransition(
                    opacity: CurvedAnimation(
                      parent: entranceController,
                      curve: const Interval(0.3, 1, curve: Curves.easeOut),
                    ),
                    child: SlideTransition(
                      position:
                          Tween<Offset>(
                            begin: const Offset(0, 0.35),
                            end: Offset.zero,
                          ).animate(
                            CurvedAnimation(
                              parent: entranceController,
                              curve: const Interval(
                                0.3,
                                1,
                                curve: Curves.easeOutCubic,
                              ),
                            ),
                          ),
                      child: Wrap(
                        alignment: WrapAlignment.center,
                        spacing: 8,
                        runSpacing: 8,
                        children: page.highlights
                            .map(
                              (label) => Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 7,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: 0.13),
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(
                                    color: Colors.white.withValues(alpha: 0.22),
                                  ),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      Icons.check_circle_rounded,
                                      size: 14,
                                      color: Colors.white.withValues(
                                        alpha: 0.92,
                                      ),
                                    ),
                                    const SizedBox(width: 6),
                                    Text(
                                      label,
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            )
                            .toList(),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _AnimatedEmblem extends StatelessWidget {
  const _AnimatedEmblem({
    required this.page,
    required this.size,
    required this.ambientController,
    required this.orbitController,
  });

  final OnboardingPage page;
  final double size;
  final AnimationController ambientController;
  final AnimationController orbitController;

  IconData _primaryIcon() {
    switch (page.iconData) {
      case 'dental_practice':
        return Icons.local_hospital_rounded;
      case 'clinical_ai':
        return Icons.auto_awesome_rounded;
      case 'team_roles':
        return Icons.medical_services_rounded;
      case 'patient_portal':
        return Icons.favorite_rounded;
      default:
        return Icons.health_and_safety_rounded;
    }
  }

  List<IconData> _satelliteIcons() {
    switch (page.iconData) {
      case 'dental_practice':
        return const [
          Icons.calendar_month_rounded,
          Icons.queue_play_next_rounded,
          Icons.apartment_rounded,
        ];
      case 'clinical_ai':
        return const [
          Icons.biotech_rounded,
          Icons.image_search_rounded,
          Icons.psychology_rounded,
        ];
      case 'team_roles':
        return const [
          Icons.badge_rounded,
          Icons.local_pharmacy_rounded,
          Icons.cleaning_services_rounded,
        ];
      case 'patient_portal':
        return const [
          Icons.family_restroom_rounded,
          Icons.timeline_rounded,
          Icons.verified_user_rounded,
        ];
      default:
        return const [
          Icons.shield_rounded,
          Icons.analytics_rounded,
          Icons.check_rounded,
        ];
    }
  }

  @override
  Widget build(BuildContext context) {
    final satellites = _satelliteIcons();
    final orbitRadius = size * 0.43;

    return AnimatedBuilder(
      animation: Listenable.merge([ambientController, orbitController]),
      builder: (context, child) {
        final breath = Curves.easeInOut.transform(ambientController.value);
        final floatY = (breath - 0.5) * 10;
        final pulseScale = 0.96 + (breath * 0.08);
        final angle = orbitController.value * 2 * math.pi;

        return SizedBox(
          width: size,
          height: size,
          child: Stack(
            alignment: Alignment.center,
            children: [
              // Outer pulsing halo
              Transform.scale(
                scale: pulseScale,
                child: Container(
                  width: size * 0.92,
                  height: size * 0.92,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: Colors.white.withValues(alpha: 0.07),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.14),
                    ),
                  ),
                ),
              ),

              // Dashed/thin orbital track
              Container(
                width: orbitRadius * 2,
                height: orbitRadius * 2,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.18),
                    width: 1.2,
                  ),
                ),
              ),

              // Orbiting satellite nodes
              for (var i = 0; i < satellites.length; i++)
                Transform.translate(
                  offset: Offset(
                    math.cos(angle + (i * 2 * math.pi / satellites.length)) *
                        orbitRadius,
                    math.sin(angle + (i * 2 * math.pi / satellites.length)) *
                        orbitRadius,
                  ),
                  child: Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: Colors.white.withValues(alpha: 0.2),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.45),
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.12),
                          blurRadius: 8,
                          offset: const Offset(0, 3),
                        ),
                      ],
                    ),
                    child: Icon(
                      satellites[i],
                      size: 17,
                      color: Colors.white,
                    ),
                  ),
                ),

              // Floating core frosted emblem
              Transform.translate(
                offset: Offset(0, floatY),
                child: Container(
                  width: size * 0.48,
                  height: size * 0.48,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [
                        Colors.white.withValues(alpha: 0.28),
                        Colors.white.withValues(alpha: 0.12),
                      ],
                    ),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.42),
                      width: 1.6,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.16),
                        blurRadius: 24,
                        offset: const Offset(0, 10),
                      ),
                    ],
                  ),
                  child: Icon(
                    _primaryIcon(),
                    size: size * 0.24,
                    color: Colors.white,
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
