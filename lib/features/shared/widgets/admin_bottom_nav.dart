import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/controllers/theme_controller.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/haptic_utils.dart';
import '../../auth/presentation/controllers/auth_controller.dart';

/// Shared clinical bottom navigation bar with an animated top-edge active
/// indicator, Pure OLED Dark surface support, and haptic feedback.
class HospitalBottomNavBar extends StatefulWidget {
  const HospitalBottomNavBar({
    required this.selectedIndex,
    required this.destinations,
    required this.onDestinationSelected,
    this.initialIndicatorIndex,
    super.key,
  });

  final int selectedIndex;
  final List<NavigationDestination> destinations;
  final ValueChanged<int> onDestinationSelected;

  /// Optional starting index used on mount so the top-edge active pill glides
  /// smoothly even across separate named routes.
  final int? initialIndicatorIndex;

  @override
  State<HospitalBottomNavBar> createState() => _HospitalBottomNavBarState();
}

class _HospitalBottomNavBarState extends State<HospitalBottomNavBar> {
  late int _indicatorIndex;

  @override
  void initState() {
    super.initState();
    final maxIdx = (widget.destinations.length - 1).clamp(0, 99);
    final target = widget.selectedIndex.clamp(0, maxIdx);
    final initial = widget.initialIndicatorIndex?.clamp(0, maxIdx);
    if (initial != null && initial != target) {
      _indicatorIndex = initial;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          setState(() => _indicatorIndex = target);
        }
      });
    } else {
      _indicatorIndex = target;
    }
  }

  @override
  void didUpdateWidget(covariant HospitalBottomNavBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    final maxIdx = (widget.destinations.length - 1).clamp(0, 99);
    final target = widget.selectedIndex.clamp(0, maxIdx);
    if (_indicatorIndex != target) {
      _indicatorIndex = target;
    }
  }

  bool _isPureDark(BuildContext context) {
    if (Get.isRegistered<ThemeController>() &&
        Get.find<ThemeController>().isPureDark) {
      return true;
    }
    return Theme.of(context).scaffoldBackgroundColor ==
        AppTheme.pureDarkBackgroundColor;
  }

  @override
  Widget build(BuildContext context) {
    if (widget.destinations.length < 2) return const SizedBox.shrink();

    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final pureDark = _isPureDark(context);
    final maxIdx = widget.destinations.length - 1;
    final safeIndex = widget.selectedIndex.clamp(0, maxIdx);
    final safeIndicator = _indicatorIndex.clamp(0, maxIdx);
    final surface = pureDark ? AppTheme.pureDarkSurfaceColor : scheme.surface;
    final border = pureDark
        ? AppTheme.pureDarkBorderColor
        : scheme.outlineVariant;

    return DecoratedBox(
      decoration: BoxDecoration(
        color: surface,
        border: Border(top: BorderSide(color: border, width: 1)),
        boxShadow: isDark
            ? null
            : [
                BoxShadow(
                  color: const Color(0xFF0F172A).withValues(alpha: 0.04),
                  blurRadius: 14,
                  offset: const Offset(0, -4),
                ),
              ],
      ),
      child: Stack(
        children: [
          NavigationBar(
            height: 66,
            selectedIndex: safeIndex,
            backgroundColor: surface,
            surfaceTintColor: Colors.transparent,
            indicatorColor: scheme.primary.withValues(
              alpha: isDark ? 0.2 : 0.12,
            ),
            indicatorShape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
            labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
            onDestinationSelected: (idx) {
              HapticUtils.selection();
              widget.onDestinationSelected(idx);
            },
            destinations: widget.destinations,
          ),
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: IgnorePointer(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final slotWidth =
                      constraints.maxWidth / widget.destinations.length;
                  const pillWidth = 28.0;
                  final left =
                      (safeIndicator * slotWidth) +
                      ((slotWidth - pillWidth) / 2);

                  return SizedBox(
                    height: 3,
                    child: Stack(
                      children: [
                        AnimatedPositioned(
                          duration: const Duration(milliseconds: 240),
                          curve: Curves.easeOutCubic,
                          left: left,
                          top: 0,
                          width: pillWidth,
                          height: 3,
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              color: scheme.primary,
                              borderRadius: const BorderRadius.vertical(
                                bottom: Radius.circular(999),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Smoothly animates directional micro-slide and fade transitions between
/// stateful bottom-navigation tabs while preserving each tab's state via [IndexedStack].
class HospitalAnimatedTabStack extends StatefulWidget {
  const HospitalAnimatedTabStack({
    required this.index,
    required this.children,
    super.key,
  });

  final int index;
  final List<Widget> children;

  @override
  State<HospitalAnimatedTabStack> createState() =>
      _HospitalAnimatedTabStackState();
}

class _HospitalAnimatedTabStackState extends State<HospitalAnimatedTabStack>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late Animation<double> _fadeAnimation;
  late Animation<Offset> _slideAnimation;
  int _direction = 1;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 210),
      value: 1,
    );
    _updateAnimations();
  }

  void _updateAnimations() {
    _fadeAnimation = CurvedAnimation(
      parent: _controller,
      curve: Curves.easeOutCubic,
    );
    _slideAnimation =
        Tween<Offset>(
          begin: Offset(0.025 * _direction, 0),
          end: Offset.zero,
        ).animate(
          CurvedAnimation(
            parent: _controller,
            curve: Curves.easeOutCubic,
          ),
        );
  }

  @override
  void didUpdateWidget(covariant HospitalAnimatedTabStack oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.index != widget.index) {
      _direction = widget.index >= oldWidget.index ? 1 : -1;
      _updateAnimations();
      _controller.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: _fadeAnimation,
      child: SlideTransition(
        position: _slideAnimation,
        child: IndexedStack(
          index: widget.index,
          children: widget.children,
        ),
      ),
    );
  }
}

/// Smooth cross-fade transition for route-backed bottom navigation tabs so
/// switching destinations never slides the anchored bar laterally.
class AdminTabRouteTransition extends CustomTransition {
  @override
  Widget buildTransition(
    BuildContext context,
    Curve? curve,
    Alignment? alignment,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    final curved = CurvedAnimation(
      parent: animation,
      curve: Curves.easeOutCubic,
      reverseCurve: Curves.easeInCubic,
    );
    return FadeTransition(
      opacity: curved,
      child: child,
    );
  }
}

/// Persistent bottom navigation bar shown exclusively for Admin / Admin-Staff logins.
class AdminBottomNavBar extends StatelessWidget {
  const AdminBottomNavBar({super.key});

  static int? _lastSelectedIndex;

  /// Returns `AdminBottomNavBar` when the signed-in user has Admin access, or `null` otherwise.
  static Widget? forCurrentUser() {
    if (!Get.isRegistered<AuthController>()) return null;
    final auth = Get.find<AuthController>();
    if (!auth.isAdmin && !auth.isAdminStaff) return null;
    return const AdminBottomNavBar();
  }

  int _selectedIndexForRoute(String route) {
    if (route == AppConstants.appointmentScreen ||
        route == AppConstants.appointmentListManagement) {
      return 1;
    }
    if (route == AppConstants.patientScreen ||
        route == AppConstants.patientListManagement) {
      return 2;
    }
    if (route == AppConstants.billings) {
      return 3;
    }
    if (route == AppConstants.adminSettingsRoute ||
        route == AppConstants.appIconSettings ||
        route == AppConstants.businessProfileRoute ||
        route == AppConstants.hospitalsListRoute) {
      return 4;
    }
    return 0;
  }

  void _onDestinationSelected(int index, String currentRoute) {
    const routes = [
      AppConstants.adminHomeScreen,
      AppConstants.appointmentScreen,
      AppConstants.patientScreen,
      AppConstants.billings,
      AppConstants.adminSettingsRoute,
    ];
    final target = routes[index];
    if (currentRoute == target) return;

    _lastSelectedIndex = _selectedIndexForRoute(currentRoute);

    if (target == AppConstants.adminHomeScreen) {
      var reachedHome = false;
      Get.until((route) {
        final name = route.settings.name;
        if (name == AppConstants.adminHomeScreen ||
            name == AppConstants.adminDashboard) {
          reachedHome = true;
          return true;
        }
        return route.isFirst;
      });
      if (!reachedHome) {
        Get.offAllNamed(target);
      }
      return;
    }

    if (currentRoute == AppConstants.adminHomeScreen ||
        currentRoute == AppConstants.adminDashboard) {
      Get.toNamed(target);
    } else {
      Get.offNamed(target);
    }
  }

  @override
  Widget build(BuildContext context) {
    final currentRoute = Get.currentRoute;
    final selectedIndex = _selectedIndexForRoute(currentRoute);
    final initialIndicator = _lastSelectedIndex;
    _lastSelectedIndex = selectedIndex;

    return HospitalBottomNavBar(
      selectedIndex: selectedIndex,
      initialIndicatorIndex: initialIndicator,
      onDestinationSelected: (idx) => _onDestinationSelected(idx, currentRoute),
      destinations: const [
        NavigationDestination(
          icon: Icon(Icons.dashboard_outlined),
          selectedIcon: Icon(Icons.dashboard_rounded),
          label: 'Home',
        ),
        NavigationDestination(
          icon: Icon(Icons.calendar_today_outlined),
          selectedIcon: Icon(Icons.calendar_today_rounded),
          label: 'Visits',
        ),
        NavigationDestination(
          icon: Icon(Icons.groups_outlined),
          selectedIcon: Icon(Icons.groups_rounded),
          label: 'Patients',
        ),
        NavigationDestination(
          icon: Icon(Icons.account_balance_wallet_outlined),
          selectedIcon: Icon(Icons.account_balance_wallet_rounded),
          label: 'Accounts',
        ),
        NavigationDestination(
          icon: Icon(Icons.settings_outlined),
          selectedIcon: Icon(Icons.settings_rounded),
          label: 'Settings',
        ),
      ],
    );
  }
}
