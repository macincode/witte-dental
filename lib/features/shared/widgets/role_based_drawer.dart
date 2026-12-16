import 'dart:async';

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../core/constants/app_assets.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/navigation/role_based_navigation.dart';
import '../../auth/presentation/controllers/auth_controller.dart';

class RoleBasedDrawer extends StatelessWidget {
  const RoleBasedDrawer({super.key});

  String _sectionTitleForAdminRoute(String route) {
    if (route == AppConstants.adminHomeScreen ||
        route == AppConstants.adminDashboard ||
        route == AppConstants.hqCommandRoute) {
      return 'OVERVIEW';
    }
    if (route == AppConstants.inquiryScreen ||
        route == AppConstants.appointmentScreen ||
        route == AppConstants.chairsideQueueRoute ||
        route == AppConstants.patientScreen ||
        route == AppConstants.referralsRoute ||
        route == AppConstants.labCasesRoute ||
        route == AppConstants.sterilizationLogsRoute) {
      return 'CLINICAL & CARE';
    }
    if (route == AppConstants.doctorScreen ||
        route == AppConstants.staffScreen ||
        route == AppConstants.inventoryScreen ||
        route == AppConstants.supplyChainRoute ||
        route == AppConstants.pharmacyScreen) {
      return 'OPERATIONS & TEAM';
    }
    return 'FINANCE & GOVERNANCE';
  }

  String _sectionTitleForPatientRoute(String route) {
    if (route == AppConstants.patientDashboard ||
        route == AppConstants.patientBookAppointmentRoute) {
      return 'CARE & VISITS';
    }
    if (route == AppConstants.patientHistoryRoute ||
        route == AppConstants.labCasesRoute ||
        route == AppConstants.patientDicomRoute) {
      return 'RECORDS & DIAGNOSTICS';
    }
    if (route == AppConstants.patientFamilyRoute ||
        route == AppConstants.membershipsRoute ||
        route == AppConstants.loyaltyWalletRoute ||
        route == AppConstants.patientEnquiryRoute) {
      return 'FAMILY & BENEFITS';
    }
    return 'ACCOUNT & SECURITY';
  }

  @override
  Widget build(BuildContext context) {
    final authController = Get.find<AuthController>();
    final scheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Obx(() {
      final user = authController.currentUser;
      if (user == null) return const SizedBox.shrink();

      final navigationItems = RoleBasedNavigation.getNavigationItemsForUser(
        roleId: user.roleId,
        staffCategoryId: authController.effectiveStaffCategoryId,
        isOwner: authController.isOwner,
        rolePermissions: user.rolePermissions,
        staffPermissions: user.permissions,
        isAdminStaff: authController.isAdminStaff,
      );
      final roleSlug = authController.getRoleFromRoleId(user.roleId);
      final hospitals = authController.availableHospitals;
      final activeHospital = authController.currentHospital;
      final isAdminView = authController.isAdmin || authController.isAdminStaff;
      final isPatientView = authController.isPatient;
      final patientMembers = authController.patientMembers;
      final selectedMember = authController.selectedMember;
      final activePatientName = isPatientView && selectedMember != null
          ? '${selectedMember['first_name'] ?? ''} ${selectedMember['surname'] ?? ''}'
                .trim()
          : '';
      final displayName = activePatientName.isNotEmpty
          ? activePatientName
          : user.name;
      final patientUhid = isPatientView
          ? (selectedMember?['global_patient_id'] ??
                    user.globalPatientId ??
                    user.patientRegNo ??
                    '')
                .toString()
          : '';

      return SizedBox(
        width: 292,
        child: Drawer(
          backgroundColor: scheme.surface,
          shape: const RoundedRectangleBorder(
            borderRadius: BorderRadius.horizontal(right: Radius.circular(24)),
          ),
          child: Column(
            children: [
              // Dashboard Hero-matched Clinical Header
              ClipRect(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: isDark
                          ? const [
                              Color(0xFF0F2D6B),
                              Color(0xFF145BD9),
                              Color(0xFF0284C7),
                            ]
                          : const [Color(0xFF145BD9), Color(0xFF0EA5E9)],
                    ),
                  ),
                  child: Stack(
                    children: [
                      Positioned(
                        right: -24,
                        top: -22,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: Colors.white.withValues(alpha: 0.09),
                          ),
                          child: const SizedBox(width: 120, height: 120),
                        ),
                      ),
                      Positioned(
                        right: -12,
                        bottom: -18,
                        child: Icon(
                          _getRoleIcon(roleSlug),
                          size: 96,
                          color: Colors.white.withValues(alpha: 0.08),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.only(bottom: 14),
                        child: SafeArea(
                          bottom: false,
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(18, 14, 18, 4),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Container(
                                      width: 46,
                                      height: 46,
                                      decoration: BoxDecoration(
                                        shape: BoxShape.circle,
                                        color: Colors.white.withValues(
                                          alpha: 0.2,
                                        ),
                                        border: Border.all(
                                          color: Colors.white.withValues(
                                            alpha: 0.4,
                                          ),
                                          width: 1.5,
                                        ),
                                      ),
                                      child: Center(
                                        child: Text(
                                          displayName.isNotEmpty
                                              ? displayName[0].toUpperCase()
                                              : 'U',
                                          style: const TextStyle(
                                            color: Colors.white,
                                            fontSize: 19,
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            displayName,
                                            style: const TextStyle(
                                              color: Colors.white,
                                              fontSize: 16,
                                              fontWeight: FontWeight.w700,
                                            ),
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                          const SizedBox(height: 2),
                                          Text(
                                            user.email.isNotEmpty
                                                ? user.email
                                                : user.phone,
                                            style: TextStyle(
                                              color: Colors.white.withValues(
                                                alpha: 0.82,
                                              ),
                                              fontSize: 11.5,
                                            ),
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                          const SizedBox(height: 6),
                                          Wrap(
                                            spacing: 6,
                                            runSpacing: 4,
                                            children: [
                                              Container(
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                      horizontal: 8,
                                                      vertical: 3,
                                                    ),
                                                decoration: BoxDecoration(
                                                  color: Colors.white
                                                      .withValues(alpha: 0.18),
                                                  borderRadius:
                                                      BorderRadius.circular(20),
                                                ),
                                                child: Row(
                                                  mainAxisSize:
                                                      MainAxisSize.min,
                                                  children: [
                                                    Icon(
                                                      _getRoleIcon(roleSlug),
                                                      size: 11,
                                                      color: Colors.white,
                                                    ),
                                                    const SizedBox(width: 5),
                                                    Flexible(
                                                      child: Text(
                                                        _getRoleDisplayName(
                                                          roleSlug,
                                                          staffCategoryName:
                                                              authController
                                                                  .staffCategoryName,
                                                        ),
                                                        style: const TextStyle(
                                                          color: Colors.white,
                                                          fontSize: 10.5,
                                                          fontWeight:
                                                              FontWeight.w600,
                                                        ),
                                                        overflow: TextOverflow
                                                            .ellipsis,
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                              if (patientUhid.isNotEmpty)
                                                Container(
                                                  padding:
                                                      const EdgeInsets.symmetric(
                                                        horizontal: 8,
                                                        vertical: 3,
                                                      ),
                                                  decoration: BoxDecoration(
                                                    color: Colors.white
                                                        .withValues(
                                                          alpha: 0.14,
                                                        ),
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                          20,
                                                        ),
                                                  ),
                                                  child: Text(
                                                    patientUhid,
                                                    style: const TextStyle(
                                                      color: Colors.white,
                                                      fontSize: 10,
                                                      fontWeight:
                                                          FontWeight.w600,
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
                                if (isPatientView &&
                                    patientMembers.length > 1) ...[
                                  const SizedBox(height: 12),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 2,
                                    ),
                                    decoration: BoxDecoration(
                                      color: Colors.white.withValues(
                                        alpha: 0.15,
                                      ),
                                      borderRadius: BorderRadius.circular(12),
                                      border: Border.all(
                                        color: Colors.white.withValues(
                                          alpha: 0.25,
                                        ),
                                      ),
                                    ),
                                    child: DropdownButtonHideUnderline(
                                      child: DropdownButton<dynamic>(
                                        isExpanded: true,
                                        isDense: true,
                                        dropdownColor: isDark
                                            ? const Color(0xFF1A3154)
                                            : const Color(0xFF145BD9),
                                        iconEnabledColor: Colors.white,
                                        value: selectedMember?['id'],
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 12,
                                          fontWeight: FontWeight.w600,
                                        ),
                                        items: patientMembers.whereType<Map>().map((
                                          m,
                                        ) {
                                          final memberName =
                                              '${m['first_name'] ?? ''} ${m['surname'] ?? ''}'
                                                  .trim();
                                          return DropdownMenuItem<dynamic>(
                                            value: m['id'],
                                            child: Row(
                                              children: [
                                                const Icon(
                                                  Icons.family_restroom_rounded,
                                                  size: 14,
                                                  color: Colors.white,
                                                ),
                                                const SizedBox(width: 6),
                                                Expanded(
                                                  child: Text(
                                                    memberName.isNotEmpty
                                                        ? memberName
                                                        : 'Family Profile',
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          );
                                        }).toList(),
                                        onChanged: (memberId) async {
                                          final target = patientMembers
                                              .whereType<
                                                Map<dynamic, dynamic>
                                              >()
                                              .cast<Map<dynamic, dynamic>?>()
                                              .firstWhere(
                                                (m) => m?['id'] == memberId,
                                                orElse: () => null,
                                              );
                                          if (target != null) {
                                            await authController
                                                .selectPatientMember(
                                                  Map<String, dynamic>.from(
                                                    target,
                                                  ),
                                                );
                                            if (context.mounted) {
                                              Navigator.pop(context);
                                            }
                                            unawaited(
                                              Get.offAllNamed(
                                                AppConstants.patientDashboard,
                                              ),
                                            );
                                          }
                                        },
                                      ),
                                    ),
                                  ),
                                ],
                                if (!authController.isSuperAdmin &&
                                    hospitals.length > 1 &&
                                    activeHospital != null) ...[
                                  const SizedBox(height: 12),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 2,
                                    ),
                                    decoration: BoxDecoration(
                                      color: Colors.white.withValues(
                                        alpha: 0.15,
                                      ),
                                      borderRadius: BorderRadius.circular(12),
                                      border: Border.all(
                                        color: Colors.white.withValues(
                                          alpha: 0.25,
                                        ),
                                      ),
                                    ),
                                    child: DropdownButtonHideUnderline(
                                      child: DropdownButton<int>(
                                        isExpanded: true,
                                        isDense: true,
                                        dropdownColor: isDark
                                            ? const Color(0xFF1A3154)
                                            : const Color(0xFF145BD9),
                                        iconEnabledColor: Colors.white,
                                        value: int.tryParse(
                                          activeHospital['id']?.toString() ??
                                              '',
                                        ),
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 12,
                                          fontWeight: FontWeight.w600,
                                        ),
                                        items: hospitals.map((h) {
                                          final id =
                                              int.tryParse(
                                                h['id']?.toString() ?? '',
                                              ) ??
                                              0;
                                          return DropdownMenuItem<int>(
                                            value: id,
                                            child: Row(
                                              children: [
                                                const Icon(
                                                  Icons.local_hospital_rounded,
                                                  size: 14,
                                                  color: Colors.white,
                                                ),
                                                const SizedBox(width: 6),
                                                Expanded(
                                                  child: Text(
                                                    (h['name'] ?? 'Branch')
                                                        .toString(),
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          );
                                        }).toList(),
                                        onChanged: (selectedId) async {
                                          if (selectedId == null) return;
                                          final target = hospitals
                                              .firstWhereOrNull(
                                                (h) =>
                                                    int.tryParse(
                                                      h['id']?.toString() ?? '',
                                                    ) ==
                                                    selectedId,
                                              );
                                          if (target != null) {
                                            await authController.switchHospital(
                                              target,
                                            );
                                            if (context.mounted) {
                                              Navigator.pop(context);
                                            }
                                            unawaited(
                                              Get.offAllNamed(
                                                authController
                                                    .getDashboardRouteForCurrentUser(),
                                              ),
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
                    ],
                  ),
                ),
              ),

              // Grouped Modern Navigation List
              Expanded(
                child: ListView.builder(
                  padding: const EdgeInsets.fromLTRB(10, 10, 10, 10),
                  itemCount: navigationItems.length,
                  itemBuilder: (context, index) {
                    final item = navigationItems[index];
                    final isCurrentRoute = Get.currentRoute == item.route;
                    final hasSections = isAdminView || isPatientView;
                    final section = isAdminView
                        ? _sectionTitleForAdminRoute(item.route)
                        : (isPatientView
                              ? _sectionTitleForPatientRoute(item.route)
                              : '');
                    final prevSection = (hasSections && index > 0)
                        ? (isAdminView
                              ? _sectionTitleForAdminRoute(
                                  navigationItems[index - 1].route,
                                )
                              : _sectionTitleForPatientRoute(
                                  navigationItems[index - 1].route,
                                ))
                        : '';
                    final showHeader =
                        hasSections && (index == 0 || section != prevSection);
                    final isBookingShortcut =
                        isPatientView &&
                        item.route == AppConstants.patientBookAppointmentRoute;

                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (showHeader)
                          Padding(
                            padding: EdgeInsets.fromLTRB(
                              12,
                              index == 0 ? 2 : 12,
                              12,
                              4,
                            ),
                            child: Text(
                              section,
                              style: Theme.of(context).textTheme.labelSmall
                                  ?.copyWith(
                                    letterSpacing: 0.9,
                                    fontWeight: FontWeight.w700,
                                    fontSize: 10.5,
                                  ),
                            ),
                          ),
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 2),
                          child: Material(
                            color: isCurrentRoute
                                ? scheme.primary.withValues(alpha: 0.12)
                                : Colors.transparent,
                            borderRadius: BorderRadius.circular(12),
                            clipBehavior: Clip.antiAlias,
                            child: InkWell(
                              onTap: () {
                                Navigator.pop(context);
                                if (isCurrentRoute) return;
                                final isHomeRoute =
                                    item.route ==
                                        AppConstants.adminHomeScreen ||
                                    item.route ==
                                        AppConstants.superAdminDashboard ||
                                    item.route ==
                                        AppConstants.doctorDashboard ||
                                    item.route == AppConstants.staffDashboard ||
                                    item.route == AppConstants.patientDashboard;
                                if (isHomeRoute) {
                                  Get.offAllNamed(item.route);
                                } else {
                                  Get.toNamed(item.route);
                                }
                              },
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 9,
                                ),
                                child: Row(
                                  children: [
                                    Container(
                                      width: 3,
                                      height: 20,
                                      margin: const EdgeInsets.only(right: 8),
                                      decoration: BoxDecoration(
                                        color: isCurrentRoute
                                            ? scheme.primary
                                            : Colors.transparent,
                                        borderRadius: BorderRadius.circular(4),
                                      ),
                                    ),
                                    Container(
                                      width: 32,
                                      height: 32,
                                      decoration: BoxDecoration(
                                        color: isCurrentRoute
                                            ? scheme.primary
                                            : scheme.surfaceContainerHighest,
                                        borderRadius: BorderRadius.circular(9),
                                      ),
                                      child: Icon(
                                        item.icon,
                                        color: isCurrentRoute
                                            ? scheme.onPrimary
                                            : scheme.onSurfaceVariant,
                                        size: 16,
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Text(
                                        item.title,
                                        style: TextStyle(
                                          color: isCurrentRoute
                                              ? scheme.primary
                                              : scheme.onSurface,
                                          fontWeight: isCurrentRoute
                                              ? FontWeight.w700
                                              : FontWeight.w500,
                                          fontSize: 13.5,
                                        ),
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                    if (isCurrentRoute)
                                      Icon(
                                        Icons.chevron_right_rounded,
                                        size: 18,
                                        color: scheme.primary,
                                      )
                                    else if (isBookingShortcut)
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 7,
                                          vertical: 2,
                                        ),
                                        decoration: BoxDecoration(
                                          color: scheme.primary.withValues(
                                            alpha: 0.12,
                                          ),
                                          borderRadius: BorderRadius.circular(
                                            8,
                                          ),
                                        ),
                                        child: Text(
                                          'BOOK',
                                          style: TextStyle(
                                            color: scheme.primary,
                                            fontSize: 9.5,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ),

              // Footer Settings + Logout (respects Android 3-button nav bar insets)
              SafeArea(
                top: false,
                child: Container(
                  padding: const EdgeInsets.fromLTRB(14, 10, 14, 14),
                  decoration: BoxDecoration(
                    border: Border(
                      top: BorderSide(color: scheme.outlineVariant),
                    ),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: _buildBottomAction(
                          context,
                          icon: Icons.settings_outlined,
                          title: 'settings'.tr,
                          onTap: () {
                            Navigator.pop(context);
                            Get.toNamed(
                              isAdminView
                                  ? AppConstants.adminSettingsRoute
                                  : AppConstants.profileSecurityRoute,
                            );
                          },
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _buildBottomAction(
                          context,
                          icon: Icons.logout_outlined,
                          title: 'logout'.tr,
                          isDestructive: true,
                          onTap: () {
                            Navigator.pop(context);
                            authController.logout();
                          },
                        ),
                      ),
                    ],
                  ),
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
    final scheme = Theme.of(context).colorScheme;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: isDestructive
                ? scheme.error.withValues(alpha: 0.35)
                : scheme.outlineVariant,
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              color: isDestructive ? scheme.error : scheme.onSurfaceVariant,
              size: 16,
            ),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: isDestructive ? scheme.error : scheme.onSurface,
                  fontWeight: FontWeight.w600,
                  fontSize: 13,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  IconData _getRoleIcon(String role) {
    switch (role) {
      case AppConstants.roleSuperAdmin:
        return Icons.security_rounded;
      case AppConstants.roleDoctor:
        return Icons.medical_services_rounded;
      case AppConstants.rolePatient:
        return Icons.person_rounded;
      case AppConstants.roleAdmin:
        return Icons.admin_panel_settings_rounded;
      case AppConstants.roleStaff:
        return Icons.badge_rounded;
      default:
        return Icons.person_rounded;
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

/// Renders the Witte Dental app logo at the top-left of an AppBar/SliverAppBar
/// instead of the default hamburger menu icon, while opening the navigation
/// drawer when tapped.
class AppLogoDrawerButton extends StatelessWidget {
  const AppLogoDrawerButton({this.onPressed, super.key});

  /// Tight AppBar/SliverAppBar geometry paired with [AppLogoDrawerButton]
  /// (`14px` start inset + `34px` logo = `48px`, leaving a `10px` title gap).
  static const double barLeadingWidth = 48;
  static const double barTitleSpacing = 10;

  final VoidCallback? onPressed;

  /// Returns `AppLogoDrawerButton` for any drawer-enabled screen across all
  /// role logins, regardless of navigation stack depth.
  static Widget auto(BuildContext context, {VoidCallback? onPressed}) {
    if (onPressed != null) return AppLogoDrawerButton(onPressed: onPressed);
    return const AppLogoDrawerButton();
  }

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: 'Open menu',
      child: Padding(
        padding: const EdgeInsetsDirectional.only(start: 14),
        child: Align(
          alignment: AlignmentDirectional.centerStart,
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              borderRadius: BorderRadius.circular(11),
              onTap: onPressed ?? () => Scaffold.maybeOf(context)?.openDrawer(),
              child: Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: Theme.of(context).colorScheme.outlineVariant
                        .withValues(alpha: 0.65),
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.08),
                      blurRadius: 6,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(9),
                  child: Image.asset(AppAssets.logo, fit: BoxFit.cover),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
