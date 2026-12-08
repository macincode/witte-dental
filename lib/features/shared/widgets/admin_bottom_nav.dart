import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/utils/haptic_utils.dart';
import '../../auth/presentation/controllers/auth_controller.dart';

/// Persistent bottom navigation bar shown exclusively for Admin / Admin-Staff logins.
class AdminBottomNavBar extends StatelessWidget {
  const AdminBottomNavBar({super.key});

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
    HapticUtils.selection();

    if (target == AppConstants.adminHomeScreen) {
      Get.offAllNamed(target);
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
    final scheme = Theme.of(context).colorScheme;
    final currentRoute = Get.currentRoute;
    final selectedIndex = _selectedIndexForRoute(currentRoute);

    return DecoratedBox(
      decoration: BoxDecoration(
        color: scheme.surface,
        border: Border(top: BorderSide(color: scheme.outlineVariant, width: 1)),
      ),
      child: NavigationBar(
        height: 66,
        selectedIndex: selectedIndex,
        backgroundColor: scheme.surface,
        surfaceTintColor: Colors.transparent,
        indicatorColor: scheme.primary.withValues(alpha: 0.14),
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        onDestinationSelected: (idx) =>
            _onDestinationSelected(idx, currentRoute),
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
      ),
    );
  }
}
