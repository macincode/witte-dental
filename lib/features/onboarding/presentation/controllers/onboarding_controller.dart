import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../../core/constants/app_constants.dart';
import '../../../../core/storage/hive_service.dart';
import '../../../../core/utils/haptic_utils.dart';
import '../../data/models/onboarding_model.dart';

class OnboardingController extends GetxController
    with GetTickerProviderStateMixin {
  late final PageController pageController;
  late final AnimationController entranceController;
  late final AnimationController ambientController;
  late final AnimationController orbitController;

  final RxInt currentPage = 0.obs;
  final RxDouble pageOffset = 0.0.obs;
  final RxBool isLastPage = false.obs;

  late final Animation<double> fadeAnimation;
  late final Animation<Offset> slideAnimation;
  late final Animation<double> scaleAnimation;

  @override
  void onInit() {
    super.onInit();
    _initControllers();
  }

  void _initControllers() {
    pageController = PageController()
      ..addListener(() {
        if (pageController.hasClients) {
          pageOffset.value = pageController.page ?? 0.0;
        }
      });

    entranceController = AnimationController(
      duration: const Duration(milliseconds: 650),
      vsync: this,
    );

    ambientController = AnimationController(
      duration: const Duration(milliseconds: 2800),
      vsync: this,
    )..repeat(reverse: true);

    orbitController = AnimationController(
      duration: const Duration(seconds: 14),
      vsync: this,
    )..repeat();

    fadeAnimation = CurvedAnimation(
      parent: entranceController,
      curve: const Interval(0, 0.75, curve: Curves.easeOut),
    );

    slideAnimation =
        Tween<Offset>(begin: const Offset(0, 0.18), end: Offset.zero).animate(
          CurvedAnimation(
            parent: entranceController,
            curve: Curves.easeOutCubic,
          ),
        );

    scaleAnimation = Tween<double>(begin: 0.9, end: 1).animate(
      CurvedAnimation(
        parent: entranceController,
        curve: const Interval(0, 0.8, curve: Curves.easeOutBack),
      ),
    );

    entranceController.forward();
  }

  void onPageChanged(int page) {
    currentPage.value = page;
    isLastPage.value = page == OnboardingData.pages.length - 1;
    HapticUtils.selection();
    entranceController
      ..reset()
      ..forward();
  }

  void previousPage() {
    if (currentPage.value <= 0) return;
    HapticUtils.light();
    pageController.previousPage(
      duration: const Duration(milliseconds: 420),
      curve: Curves.easeOutCubic,
    );
  }

  void nextPage() {
    HapticUtils.medium();
    if (isLastPage.value) {
      completeOnboarding();
    } else {
      pageController.nextPage(
        duration: const Duration(milliseconds: 450),
        curve: Curves.easeOutCubic,
      );
    }
  }

  void skipOnboarding() {
    HapticUtils.light();
    completeOnboarding();
  }

  Future<void> completeOnboarding() async {
    await HiveService.saveSetting('onboarding_completed', true);
    await Get.offAllNamed(AppConstants.loginRoute);
  }

  @override
  void onClose() {
    pageController.dispose();
    entranceController.dispose();
    ambientController.dispose();
    orbitController.dispose();
    super.onClose();
  }
}
