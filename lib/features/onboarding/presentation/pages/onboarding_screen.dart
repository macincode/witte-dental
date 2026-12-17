import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../shared/widgets/network_aware_widget.dart';
import '../../data/models/onboarding_model.dart';
import '../controllers/onboarding_controller.dart';
import '../widgets/onboarding_page_widget.dart';
import '../widgets/page_indicator.dart';

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  late final OnboardingController controller;

  @override
  void initState() {
    super.initState();
    controller = Get.put(OnboardingController());
  }

  @override
  void dispose() {
    if (Get.isRegistered<OnboardingController>()) {
      Get.delete<OnboardingController>();
    }
    super.dispose();
  }

  List<Color> _interpolatedGradient(double offset) {
    final pages = OnboardingData.pages;
    final clamped = offset.clamp(0.0, (pages.length - 1).toDouble());
    final low = clamped.floor();
    final high = clamped.ceil();
    final t = clamped - low;
    final startColors = pages[low].gradientColors;
    final endColors = pages[high].gradientColors;
    return [
      Color.lerp(startColors[0], endColors[0], t) ?? startColors[0],
      Color.lerp(startColors[1], endColors[1], t) ?? startColors[1],
    ];
  }

  @override
  Widget build(BuildContext context) {

    return NetworkAwareWidget(
      child: Scaffold(
        body: Obx(() {
          final offset = controller.pageOffset.value;
          final gradient = _interpolatedGradient(offset);
          final pageIndex = controller.currentPage.value;
          final isLast = controller.isLastPage.value;

          return DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: gradient,
              ),
            ),
            child: Stack(
              children: [
                // Subtle decorative background glows that drift with page offset
                Positioned(
                  top: -90,
                  right: -60 - (offset * 18),
                  child: IgnorePointer(
                    child: Container(
                      width: 260,
                      height: 260,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: Colors.white.withValues(alpha: 0.08),
                      ),
                    ),
                  ),
                ),
                Positioned(
                  bottom: -110,
                  left: -70 + (offset * 16),
                  child: IgnorePointer(
                    child: Container(
                      width: 290,
                      height: 290,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: Colors.white.withValues(alpha: 0.06),
                      ),
                    ),
                  ),
                ),

                SafeArea(
                  child: Column(
                    children: [
                      // Top Header: Brand mark + Step counter + Frosted Skip button
                      Padding(
                        padding: const EdgeInsets.fromLTRB(20, 12, 20, 4),
                        child: Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 6,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.14),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: Colors.white.withValues(alpha: 0.22),
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  ClipRRect(
                                    borderRadius: BorderRadius.circular(6),
                                    child: Image.asset(
                                      'assets/images/logo.png',
                                      width: 20,
                                      height: 20,
                                      fit: BoxFit.contain,
                                    ),
                                  ),
                                  const SizedBox(width: 7),
                                  const Text(
                                    'WITTE',
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontSize: 12,
                                      fontWeight: FontWeight.w800,
                                      letterSpacing: 1,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const Spacer(),
                            AnimatedOpacity(
                              opacity: isLast ? 0 : 1,
                              duration: const Duration(milliseconds: 250),
                              child: IgnorePointer(
                                ignoring: isLast,
                                child: TextButton(
                                  onPressed: controller.skipOnboarding,
                                  style: TextButton.styleFrom(
                                    backgroundColor: Colors.white.withValues(
                                      alpha: 0.14,
                                    ),
                                    foregroundColor: Colors.white,
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 14,
                                      vertical: 8,
                                    ),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(999),
                                      side: BorderSide(
                                        color: Colors.white.withValues(
                                          alpha: 0.24,
                                        ),
                                      ),
                                    ),
                                  ),
                                  child: const Text(
                                    'Skip',
                                    style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),

                      // Main Paged Slides
                      Expanded(
                        child: PageView.builder(
                          controller: controller.pageController,
                          onPageChanged: controller.onPageChanged,
                          itemCount: OnboardingData.pages.length,
                          itemBuilder: (context, index) {
                            return AnimatedBuilder(
                              animation: Listenable.merge([
                                controller.entranceController,
                                controller.pageController,
                              ]),
                              builder: (context, child) {
                                final liveOffset =
                                    controller.pageController.hasClients
                                    ? (controller.pageController.page ??
                                          pageIndex.toDouble())
                                    : pageIndex.toDouble();
                                return OnboardingPageWidget(
                                  page: OnboardingData.pages[index],
                                  index: index,
                                  pageOffset: liveOffset,
                                  fadeAnimation: controller.fadeAnimation,
                                  slideAnimation: controller.slideAnimation,
                                  scaleAnimation: controller.scaleAnimation,
                                  entranceController:
                                      controller.entranceController,
                                  ambientController:
                                      controller.ambientController,
                                  orbitController: controller.orbitController,
                                );
                              },
                            );
                          },
                        ),
                      ),

                      // Bottom Docked Controls (Zero overlap on any viewport)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            PageIndicator(
                              currentPage: pageIndex,
                              totalPages: OnboardingData.pages.length,
                            ),
                            const SizedBox(height: 20),
                            Row(
                              children: [
                                AnimatedSize(
                                  duration: const Duration(milliseconds: 260),
                                  curve: Curves.easeOutCubic,
                                  child: pageIndex > 0
                                      ? Padding(
                                          padding: const EdgeInsets.only(
                                            right: 12,
                                          ),
                                          child: SizedBox(
                                            height: 52,
                                            child: OutlinedButton(
                                              onPressed:
                                                  controller.previousPage,
                                              style: OutlinedButton.styleFrom(
                                                foregroundColor: Colors.white,
                                                backgroundColor: Colors.white
                                                    .withValues(alpha: 0.12),
                                                side: BorderSide(
                                                  color: Colors.white
                                                      .withValues(alpha: 0.35),
                                                ),
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                      horizontal: 18,
                                                    ),
                                                shape: RoundedRectangleBorder(
                                                  borderRadius:
                                                      BorderRadius.circular(16),
                                                ),
                                              ),
                                              child: const Icon(
                                                Icons.arrow_back_rounded,
                                                size: 20,
                                              ),
                                            ),
                                          ),
                                        )
                                      : const SizedBox.shrink(),
                                ),
                                Expanded(
                                  child: SizedBox(
                                    height: 52,
                                    child: ElevatedButton(
                                      onPressed: controller.nextPage,
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: Colors.white,
                                        foregroundColor: gradient[0],
                                        elevation: 0,
                                        shape: RoundedRectangleBorder(
                                          borderRadius: BorderRadius.circular(
                                            16,
                                          ),
                                        ),
                                      ),
                                      child: AnimatedSwitcher(
                                        duration: const Duration(
                                          milliseconds: 240,
                                        ),
                                        transitionBuilder: (child, anim) =>
                                            FadeTransition(
                                              opacity: anim,
                                              child: SlideTransition(
                                                position: Tween<Offset>(
                                                  begin: const Offset(0, 0.25),
                                                  end: Offset.zero,
                                                ).animate(anim),
                                                child: child,
                                              ),
                                            ),
                                        child: Row(
                                          key: ValueKey(isLast),
                                          mainAxisAlignment:
                                              MainAxisAlignment.center,
                                          children: [
                                            Text(
                                              isLast
                                                  ? 'Get Started'
                                                  : 'Continue',
                                              style: const TextStyle(
                                                fontSize: 15.5,
                                                fontWeight: FontWeight.w700,
                                              ),
                                            ),
                                            const SizedBox(width: 8),
                                            Icon(
                                              isLast
                                                  ? Icons.login_rounded
                                                  : Icons.arrow_forward_rounded,
                                              size: 19,
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          );
        }),
      ),
    );
  }
}
