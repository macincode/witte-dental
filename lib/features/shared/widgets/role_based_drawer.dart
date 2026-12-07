import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/controllers/theme_controller.dart';
import '../../../core/navigation/role_based_navigation.dart';
import '../../auth/presentation/controllers/auth_controller.dart';

class RoleBasedDrawer extends StatelessWidget {
  const RoleBasedDrawer({super.key});

  @override
  Widget build(BuildContext context) {
    final authController = Get.find<AuthController>();

    return Obx(() {
      final user = authController.currentUser;
      if (user == null) return const SizedBox.shrink();

      final navigationItems = RoleBasedNavigation.getNavigationItemsForUser(
        roleId: user.roleId,
        staffCategoryId: user.staffCategoryId,
        isOwner: authController.isOwner,
      );
      final roleSlug = authController.getRoleFromRoleId(user.roleId);
      final hospitals = authController.availableHospitals;
      final activeHospital = authController.currentHospital;

      return SizedBox(
        width: 276,
        child: Drawer(
          backgroundColor: Theme.of(context).scaffoldBackgroundColor,
          child: Column(
            children: [
              // Modern Header with Gradient
              Container(
                padding: const EdgeInsets.only(bottom: 12),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: Theme.of(context).brightness == Brightness.dark
                        ? const [Color(0xFF0F1F38), Color(0xFF162B4D)]
                        : const [Color(0xFF145BD9), Color(0xFF0EA5E9)],
                  ),
                ),
                child: SafeArea(
                  bottom: false,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    user.name,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 16,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    user.email.isNotEmpty
                                        ? user.email
                                        : user.phone,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: Colors.white.withValues(
                                        alpha: 0.9,
                                      ),
                                      fontSize: 11,
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 4,
                                    ),
                                    decoration: BoxDecoration(
                                      color: Colors.white.withValues(
                                        alpha: 0.2,
                                      ),
                                      borderRadius: BorderRadius.circular(12),
                                      border: Border.all(
                                        color: Colors.white.withValues(
                                          alpha: 0.3,
                                        ),
                                      ),
                                    ),
                                    child: Text(
                                      _getRoleDisplayName(
                                        roleSlug,
                                        staffCategoryName:
                                            authController.staffCategoryName,
                                      ),
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 10,
                                        fontWeight: FontWeight.w500,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Stack(
                              children: [
                                Container(
                                  width: 48,
                                  height: 48,
                                  decoration: const BoxDecoration(
                                    shape: BoxShape.circle,
                                    color: Colors.white,
                                  ),
                                  child: Center(
                                    child: Text(
                                      user.name.isNotEmpty
                                          ? user.name[0].toUpperCase()
                                          : 'U',
                                      style: TextStyle(
                                        color: _getRoleColor(roleSlug),
                                        fontSize: 20,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ),
                                ),
                                Positioned(
                                  bottom: 0,
                                  right: 0,
                                  child: Container(
                                    width: 18,
                                    height: 18,
                                    decoration: BoxDecoration(
                                      color: _getRoleColor(roleSlug),
                                      shape: BoxShape.circle,
                                      border: Border.all(
                                        color: Colors.white,
                                        width: 2,
                                      ),
                                    ),
                                    child: Icon(
                                      _getRoleIcon(roleSlug),
                                      color: Colors.white,
                                      size: 10,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                        if (!authController.isSuperAdmin &&
                            hospitals.length > 1 &&
                            activeHospital != null) ...[
                          const SizedBox(height: 10),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.16),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: DropdownButtonHideUnderline(
                              child: DropdownButton<int>(
                                isExpanded: true,
                                dropdownColor: const Color(0xFF145BD9),
                                iconEnabledColor: Colors.white,
                                value: int.tryParse(
                                  activeHospital['id']?.toString() ?? '',
                                ),
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w500,
                                ),
                                items: hospitals.map((h) {
                                  final id =
                                      int.tryParse(h['id']?.toString() ?? '') ??
                                      0;
                                  return DropdownMenuItem<int>(
                                    value: id,
                                    child: Text(
                                      (h['name'] ?? 'Branch').toString(),
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  );
                                }).toList(),
                                onChanged: (selectedId) async {
                                  if (selectedId == null) return;
                                  final target = hospitals.firstWhereOrNull(
                                    (h) =>
                                        int.tryParse(
                                          h['id']?.toString() ?? '',
                                        ) ==
                                        selectedId,
                                  );
                                  if (target != null) {
                                    await authController.switchHospital(target);
                                    if (context.mounted) {
                                      Navigator.pop(context);
                                    }
                                    Get.offAllNamed(
                                      authController
                                          .getDashboardRouteForCurrentUser(),
                                    );
                                  }
                                },
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),

              // Navigation Items
              Expanded(
                child: ListView.builder(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  itemCount: navigationItems.length,
                  itemBuilder: (context, index) {
                    final item = navigationItems[index];
                    final isCurrentRoute = Get.currentRoute == item.route;

                    return Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 1,
                      ),
                      child: Material(
                        color: isCurrentRoute
                            ? Theme.of(context).colorScheme.primary
                                  .withValues(alpha: 0.12)
                            : Colors.transparent,
                        borderRadius: BorderRadius.circular(10),
                        clipBehavior: Clip.antiAlias,
                        child: ListTile(
                          dense: true,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 2,
                          ),
                          leading: Container(
                            width: 32,
                            height: 32,
                            decoration: BoxDecoration(
                              color: isCurrentRoute
                                  ? Theme.of(context).colorScheme.primary
                                  : Theme.of(context)
                                        .colorScheme
                                        .surfaceContainerHighest,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Icon(
                              item.icon,
                              color: isCurrentRoute
                                  ? Theme.of(context).colorScheme.onPrimary
                                  : Theme.of(context)
                                        .colorScheme
                                        .onSurfaceVariant,
                              size: 16,
                            ),
                          ),
                          title: Text(
                            item.title,
                            style: TextStyle(
                              color: isCurrentRoute
                                  ? Theme.of(context).colorScheme.primary
                                  : Theme.of(context).colorScheme.onSurface,
                              fontWeight: isCurrentRoute
                                  ? FontWeight.w600
                                  : FontWeight.w500,
                              fontSize: 14,
                            ),
                          ),
                          onTap: () {
                            Navigator.pop(context);
                            if (!isCurrentRoute) {
                              Get.toNamed(item.route);
                            }
                          },
                        ),
                      ),
                    );
                  },
                ),
              ),

              // Bottom Actions
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  border: Border(
                    top: BorderSide(
                      color: Theme.of(context).dividerColor
                          .withValues(alpha: 0.3),
                    ),
                  ),
                ),
                child: Column(
                  children: [
                    if (Get.isRegistered<ThemeController>())
                      const Padding(
                        padding: EdgeInsets.only(bottom: 10),
                        child: _DrawerThemeSelector(),
                      ),
                    _buildBottomAction(
                      context,
                      icon: Icons.settings_outlined,
                      title: 'settings'.tr,
                      onTap: () {
                        Navigator.pop(context);
                        Get.toNamed(AppConstants.appIconSettings);
                      },
                    ),
                    const SizedBox(height: 10),
                    _buildBottomAction(
                      context,
                      icon: Icons.logout_outlined,
                      title: 'logout'.tr,
                      isDestructive: true,
                      onTap: () {
                        Navigator.pop(context);
                        authController.logout();
                      },
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
    });
  }

  Widget _buildBottomAction(
    BuildContext context, {
    required IconData icon,
    required String title,
    required VoidCallback onTap,
    bool isDestructive = false,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: isDestructive
                ? Theme.of(context).colorScheme.error.withValues(alpha: 0.35)
                : Theme.of(context).colorScheme.outlineVariant,
          ),
        ),
        child: Row(
          children: [
            Icon(
              icon,
              color: isDestructive
                  ? Theme.of(context).colorScheme.error
                  : Theme.of(context).colorScheme.onSurfaceVariant,
              size: 18,
            ),
            const SizedBox(width: 12),
            Text(
              title,
              style: TextStyle(
                color: isDestructive
                    ? Theme.of(context).colorScheme.error
                    : Theme.of(context).colorScheme.onSurface,
                fontWeight: FontWeight.w500,
                fontSize: 15,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Color _getRoleColor(String role) {
    switch (role) {
      case AppConstants.roleSuperAdmin:
        return const Color(0xFF6C5CE7);
      case AppConstants.roleDoctor:
        return const Color(0xFF07BDFF);
      case AppConstants.rolePatient:
        return const Color(0xFF145BD9);
      case AppConstants.roleAdmin:
        return const Color(0xFF4682B4);
      case AppConstants.roleStaff:
        return const Color(0xFF9370DB);
      default:
        return Colors.grey;
    }
  }

  IconData _getRoleIcon(String role) {
    switch (role) {
      case AppConstants.roleSuperAdmin:
        return Icons.security;
      case AppConstants.roleDoctor:
        return Icons.medical_services;
      case AppConstants.rolePatient:
        return Icons.person;
      case AppConstants.roleAdmin:
        return Icons.admin_panel_settings;
      case AppConstants.roleStaff:
        return Icons.support_agent;
      default:
        return Icons.person;
    }
  }

  String _getRoleDisplayName(String role, {String staffCategoryName = ''}) {
    switch (role) {
      case AppConstants.roleSuperAdmin:
        return 'Super Admin';
      case AppConstants.roleDoctor:
        return 'Doctor';
      case AppConstants.rolePatient:
        return 'Patient';
      case AppConstants.roleAdmin:
        return 'Administrator';
      case AppConstants.roleStaff:
        if (staffCategoryName.isNotEmpty && staffCategoryName != 'Unknown') {
          return 'Staff • $staffCategoryName';
        }
        return 'Staff Member';
      default:
        return 'User';
    }
  }
}

class _DrawerThemeSelector extends StatelessWidget {
  const _DrawerThemeSelector();

  @override
  Widget build(BuildContext context) {
    final themeController = Get.find<ThemeController>();
    final scheme = Theme.of(context).colorScheme;

    return Obx(() {
      final current = themeController.currentThemeMode;
      return Container(
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          color: scheme.surfaceContainerHighest.withValues(alpha: 0.65),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: scheme.outlineVariant),
        ),
        child: Row(
          children: [
            _btn(
              context,
              AppThemeMode.light,
              Icons.light_mode_rounded,
              'Light',
              current == AppThemeMode.light,
              themeController,
            ),
            _btn(
              context,
              AppThemeMode.dark,
              Icons.dark_mode_rounded,
              'Dark',
              current == AppThemeMode.dark,
              themeController,
            ),
            _btn(
              context,
              AppThemeMode.system,
              Icons.brightness_auto_rounded,
              'Auto',
              current == AppThemeMode.system,
              themeController,
            ),
          ],
        ),
      );
    });
  }

  Widget _btn(
    BuildContext context,
    AppThemeMode mode,
    IconData icon,
    String label,
    bool active,
    ThemeController controller,
  ) {
    final scheme = Theme.of(context).colorScheme;
    return Expanded(
      child: InkWell(
        onTap: () => controller.setThemeMode(mode),
        borderRadius: BorderRadius.circular(9),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 6),
          decoration: BoxDecoration(
            color: active ? scheme.primary : Colors.transparent,
            borderRadius: BorderRadius.circular(9),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                size: 14,
                color: active ? scheme.onPrimary : scheme.onSurfaceVariant,
              ),
              const SizedBox(width: 4),
              Text(
                label,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: active ? FontWeight.w600 : FontWeight.w500,
                  color: active ? scheme.onPrimary : scheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
