import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../core/constants/app_assets.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/navigation/role_based_navigation.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/haptic_utils.dart';
import '../../auth/presentation/controllers/auth_controller.dart';

class RoleBasedDrawer extends StatelessWidget {
  const RoleBasedDrawer({super.key});

  /// Returns `null` when [context] is displaying a pushed non-navbar screen
  /// (so the AppBar back button governs navigation without edge-swipe drawer
  /// interference), and returns [RoleBasedDrawer] otherwise.
  static Widget? forScreen(BuildContext context) {
    return AppLogoDrawerButton.shouldShowBackButton(context)
        ? null
        : const RoleBasedDrawer();
  }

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

      final pureDark =
          Theme.of(context).scaffoldBackgroundColor ==
          AppTheme.pureDarkBackgroundColor;
      final drawerWidth = math.min<double>(
        304,
        MediaQuery.sizeOf(context).width * 0.85,
      );
      final headerSurface = pureDark
          ? AppTheme.pureDarkSurfaceColor
          : scheme.surface;

      return SizedBox(
        width: drawerWidth,
        child: Drawer(
          backgroundColor: pureDark
              ? AppTheme.pureDarkBackgroundColor
              : scheme.surface,
          surfaceTintColor: Colors.transparent,
          shape: const RoundedRectangleBorder(
            borderRadius: BorderRadius.horizontal(right: Radius.circular(28)),
          ),
          child: Column(
            children: [
              // Modern Clinical Brand Strip + Floating Workspace Card
              ColoredBox(
                color: headerSurface,
                child: SafeArea(
                  bottom: false,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              width: 32,
                              height: 32,
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(
                                  color: pureDark
                                      ? AppTheme.pureDarkBorderColor
                                      : scheme.outlineVariant,
                                ),
                              ),
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(9),
                                child: Image.asset(
                                  AppAssets.logo,
                                  fit: BoxFit.cover,
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Witte Dental',
                                    style: Theme.of(context)
                                        .textTheme
                                        .titleSmall
                                        ?.copyWith(
                                          fontWeight: FontWeight.w800,
                                          letterSpacing: -0.2,
                                        ),
                                  ),
                                  Text(
                                    'Clinical Workspace',
                                    style: Theme.of(context)
                                        .textTheme
                                        .labelSmall
                                        ?.copyWith(
                                          color: scheme.onSurfaceVariant,
                                          fontSize: 10.5,
                                        ),
                                  ),
                                ],
                              ),
                            ),
                            Tooltip(
                              message: 'Close menu',
                              child: InkWell(
                                borderRadius: BorderRadius.circular(11),
                                onTap: () {
                                  HapticUtils.selection();
                                  Navigator.pop(context);
                                },
                                child: Container(
                                  width: 34,
                                  height: 34,
                                  decoration: BoxDecoration(
                                    color: pureDark
                                        ? AppTheme.pureDarkContainerHigh
                                        : scheme.surfaceContainerHighest
                                              .withValues(alpha: 0.7),
                                    borderRadius: BorderRadius.circular(11),
                                    border: Border.all(
                                      color: pureDark
                                          ? AppTheme.pureDarkBorderColor
                                          : scheme.outlineVariant,
                                    ),
                                  ),
                                  child: Icon(
                                    Icons.close_rounded,
                                    size: 18,
                                    color: scheme.onSurfaceVariant,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(18),
                            gradient: LinearGradient(
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                              colors: isDark
                                  ? [
                                      scheme.primary.withValues(alpha: 0.18),
                                      scheme.secondary.withValues(alpha: 0.10),
                                    ]
                                  : [
                                      scheme.primary.withValues(alpha: 0.08),
                                      scheme.secondary.withValues(alpha: 0.05),
                                    ],
                            ),
                            border: Border.all(
                              color: scheme.primary.withValues(
                                alpha: isDark ? 0.28 : 0.18,
                              ),
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Container(
                                    width: 44,
                                    height: 44,
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      gradient: LinearGradient(
                                        begin: Alignment.topLeft,
                                        end: Alignment.bottomRight,
                                        colors: [
                                          scheme.primary,
                                          scheme.secondary,
                                        ],
                                      ),
                                    ),
                                    child: Center(
                                      child: Text(
                                        displayName.isNotEmpty
                                            ? displayName[0].toUpperCase()
                                            : 'U',
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 18,
                                          fontWeight: FontWeight.w800,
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
                                          style: Theme.of(context)
                                              .textTheme
                                              .titleSmall
                                              ?.copyWith(
                                                fontWeight: FontWeight.w700,
                                                fontSize: 15,
                                              ),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          user.email.isNotEmpty
                                              ? user.email
                                              : user.phone,
                                          style: Theme.of(context)
                                              .textTheme
                                              .bodySmall
                                              ?.copyWith(
                                                color: scheme.onSurfaceVariant,
                                                fontSize: 11.5,
                                              ),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 10),
                              Wrap(
                                spacing: 6,
                                runSpacing: 4,
                                children: [
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 9,
                                      vertical: 4,
                                    ),
                                    decoration: BoxDecoration(
                                      color: scheme.primary.withValues(
                                        alpha: isDark ? 0.22 : 0.12,
                                      ),
                                      borderRadius: BorderRadius.circular(20),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(
                                          _getRoleIcon(roleSlug),
                                          size: 12,
                                          color: scheme.primary,
                                        ),
                                        const SizedBox(width: 5),
                                        Flexible(
                                          child: Text(
                                            _getRoleDisplayName(
                                              roleSlug,
                                              staffCategoryName: authController
                                                  .staffCategoryName,
                                            ),
                                            style: TextStyle(
                                              color: scheme.primary,
                                              fontSize: 11,
                                              fontWeight: FontWeight.w700,
                                            ),
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  if (patientUhid.isNotEmpty)
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 9,
                                        vertical: 4,
                                      ),
                                      decoration: BoxDecoration(
                                        color: scheme.surface.withValues(
                                          alpha: isDark ? 0.65 : 0.9,
                                        ),
                                        borderRadius: BorderRadius.circular(20),
                                        border: Border.all(
                                          color: scheme.outlineVariant,
                                        ),
                                      ),
                                      child: Text(
                                        patientUhid,
                                        style: TextStyle(
                                          color: scheme.onSurfaceVariant,
                                          fontSize: 10.5,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                              if (isPatientView &&
                                  patientMembers.length > 1) ...[
                                const SizedBox(height: 10),
                                _DrawerContextSelector(
                                  icon: Icons.family_restroom_rounded,
                                  label: 'Family Profile',
                                  value: activePatientName.isNotEmpty
                                      ? activePatientName
                                      : 'Select Member',
                                  pureDark: pureDark,
                                  onTap: () => _showPatientMemberPicker(
                                    context,
                                    authController: authController,
                                    patientMembers: patientMembers,
                                    selectedMember: selectedMember,
                                  ),
                                ),
                              ],
                              if (!authController.isSuperAdmin &&
                                  hospitals.length > 1 &&
                                  activeHospital != null) ...[
                                const SizedBox(height: 10),
                                _DrawerContextSelector(
                                  icon: Icons.local_hospital_rounded,
                                  label: 'Active Branch',
                                  value: (activeHospital['name'] ?? 'Branch')
                                      .toString(),
                                  pureDark: pureDark,
                                  onTap: () => _showBranchPicker(
                                    context,
                                    authController: authController,
                                    hospitals: hospitals,
                                    activeHospital: activeHospital,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              Divider(
                height: 1,
                thickness: 1,
                color:
                    (pureDark
                            ? AppTheme.pureDarkBorderColor
                            : scheme.outlineVariant)
                        .withValues(alpha: 0.65),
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
                                ? scheme.primary.withValues(
                                    alpha: isDark ? 0.16 : 0.10,
                                  )
                                : Colors.transparent,
                            borderRadius: BorderRadius.circular(14),
                            clipBehavior: Clip.antiAlias,
                            child: InkWell(
                              onTap: () {
                                HapticUtils.selection();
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
                                  vertical: 8,
                                ),
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(14),
                                  border: isCurrentRoute
                                      ? Border.all(
                                          color: scheme.primary.withValues(
                                            alpha: isDark ? 0.28 : 0.20,
                                          ),
                                        )
                                      : null,
                                ),
                                child: Row(
                                  children: [
                                    Container(
                                      width: 34,
                                      height: 34,
                                      decoration: BoxDecoration(
                                        color: isCurrentRoute
                                            ? scheme.primary
                                            : (pureDark
                                                  ? AppTheme
                                                        .pureDarkContainerHigh
                                                  : scheme
                                                        .surfaceContainerHighest),
                                        borderRadius: BorderRadius.circular(10),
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

              // Footer Settings + Sign Out (respects Android 3-button nav bar insets)
              SafeArea(
                top: false,
                child: Container(
                  padding: const EdgeInsets.fromLTRB(14, 10, 14, 14),
                  decoration: BoxDecoration(
                    color: pureDark
                        ? AppTheme.pureDarkSurfaceColor
                        : scheme.surfaceContainerLow,
                    border: Border(
                      top: BorderSide(
                        color:
                            (pureDark
                                    ? AppTheme.pureDarkBorderColor
                                    : scheme.outlineVariant)
                                .withValues(alpha: 0.7),
                      ),
                    ),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: _buildBottomAction(
                          context,
                          icon: Icons.tune_rounded,
                          title: 'settings'.tr,
                          pureDark: pureDark,
                          onTap: () {
                            HapticUtils.selection();
                            Navigator.pop(context);
                            Get.toNamed(
                              isAdminView
                                  ? AppConstants.adminSettingsRoute
                                  : AppConstants.profileSecurityRoute,
                            );
                          },
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _buildBottomAction(
                          context,
                          icon: Icons.logout_rounded,
                          title: 'logout'.tr,
                          isDestructive: true,
                          pureDark: pureDark,
                          onTap: () {
                            HapticUtils.light();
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

  Future<void> _showPatientMemberPicker(
    BuildContext context, {
    required AuthController authController,
    required List<dynamic> patientMembers,
    required dynamic selectedMember,
  }) async {
    final scheme = Theme.of(context).colorScheme;
    final selectedId = selectedMember?['id'];
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      backgroundColor: scheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetCtx) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Switch Family Profile',
                  style: Theme.of(sheetCtx).textTheme.titleMedium
                      ?.copyWith(fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 10),
                ...patientMembers.whereType<Map>().map((member) {
                  final name =
                      '${member['first_name'] ?? ''} ${member['surname'] ?? ''}'
                          .trim();
                  final isSelected = member['id'] == selectedId;
                  return ListTile(
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                    selected: isSelected,
                    selectedTileColor: scheme.primary.withValues(alpha: 0.10),
                    leading: CircleAvatar(
                      backgroundColor: isSelected
                          ? scheme.primary
                          : scheme.surfaceContainerHighest,
                      child: Icon(
                        Icons.family_restroom_rounded,
                        size: 18,
                        color: isSelected
                            ? scheme.onPrimary
                            : scheme.onSurfaceVariant,
                      ),
                    ),
                    title: Text(
                      name.isNotEmpty ? name : 'Family Profile',
                      style: TextStyle(
                        fontWeight: isSelected
                            ? FontWeight.w700
                            : FontWeight.w500,
                      ),
                    ),
                    trailing: isSelected
                        ? Icon(
                            Icons.check_circle_rounded,
                            color: scheme.primary,
                          )
                        : null,
                    onTap: () async {
                      Navigator.pop(sheetCtx);
                      await authController.selectPatientMember(
                        Map<String, dynamic>.from(member),
                      );
                      if (context.mounted) {
                        Navigator.pop(context);
                      }
                      unawaited(Get.offAllNamed(AppConstants.patientDashboard));
                    },
                  );
                }),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _showBranchPicker(
    BuildContext context, {
    required AuthController authController,
    required List<dynamic> hospitals,
    required dynamic activeHospital,
  }) async {
    final scheme = Theme.of(context).colorScheme;
    final activeId = int.tryParse(activeHospital?['id']?.toString() ?? '');
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      backgroundColor: scheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetCtx) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Switch Active Branch',
                  style: Theme.of(sheetCtx).textTheme.titleMedium
                      ?.copyWith(fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 10),
                ...hospitals.map((h) {
                  final id = int.tryParse(h['id']?.toString() ?? '') ?? 0;
                  final isSelected = id == activeId;
                  return ListTile(
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                    selected: isSelected,
                    selectedTileColor: scheme.primary.withValues(alpha: 0.10),
                    leading: CircleAvatar(
                      backgroundColor: isSelected
                          ? scheme.primary
                          : scheme.surfaceContainerHighest,
                      child: Icon(
                        Icons.local_hospital_rounded,
                        size: 18,
                        color: isSelected
                            ? scheme.onPrimary
                            : scheme.onSurfaceVariant,
                      ),
                    ),
                    title: Text(
                      (h['name'] ?? 'Branch').toString(),
                      style: TextStyle(
                        fontWeight: isSelected
                            ? FontWeight.w700
                            : FontWeight.w500,
                      ),
                    ),
                    trailing: isSelected
                        ? Icon(
                            Icons.check_circle_rounded,
                            color: scheme.primary,
                          )
                        : null,
                    onTap: () async {
                      Navigator.pop(sheetCtx);
                      await authController.switchHospital(h);
                      if (context.mounted) {
                        Navigator.pop(context);
                      }
                      unawaited(
                        Get.offAllNamed(
                          authController.getDashboardRouteForCurrentUser(),
                        ),
                      );
                    },
                  );
                }),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildBottomAction(
    BuildContext context, {
    required IconData icon,
    required String title,
    required VoidCallback onTap,
    bool isDestructive = false,
    bool pureDark = false,
  }) {
    final scheme = Theme.of(context).colorScheme;
    final bgColor = isDestructive
        ? scheme.error.withValues(alpha: 0.08)
        : (pureDark
              ? AppTheme.pureDarkContainerHigh
              : scheme.surfaceContainerHighest.withValues(alpha: 0.65));
    return Material(
      color: bgColor,
      borderRadius: BorderRadius.circular(13),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(13),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(13),
            border: Border.all(
              color: isDestructive
                  ? scheme.error.withValues(alpha: 0.24)
                  : (pureDark
                        ? AppTheme.pureDarkBorderColor
                        : scheme.outlineVariant),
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
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                  ),
                ),
              ),
            ],
          ),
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

/// Renders a modern tonal squircle navigation menu button at the top-left of an
/// AppBar/SliverAppBar to open the workspace drawer cleanly without corner badge overlap.
class AppLogoDrawerButton extends StatelessWidget {
  const AppLogoDrawerButton({this.onPressed, super.key});

  /// Clean AppBar/SliverAppBar leading geometry paired with [AppLogoDrawerButton]
  /// (`14px` start inset + `38px` squircle trigger + `4px` trailing breathing room).
  static const double barLeadingWidth = 56;
  static const double barTitleSpacing = 10;

  final VoidCallback? onPressed;

  /// Whether [route] is a primary bottom-navigation destination for the
  /// currently signed-in role.
  static bool isNavbarRouteForCurrentUser(String? route) {
    if (route == null || route.isEmpty) return false;
    final auth = Get.isRegistered<AuthController>()
        ? Get.find<AuthController>()
        : null;
    if (auth == null) return false;

    if (auth.isPatient) {
      return route == AppConstants.patientDashboard;
    }
    if (auth.isDoctor) {
      return route == AppConstants.doctorDashboard;
    }
    if (auth.isStaff && !auth.isAdminStaff) {
      return route == AppConstants.staffDashboard;
    }
    if (auth.isAdmin || auth.isAdminStaff) {
      return route == AppConstants.adminHomeScreen ||
          route == AppConstants.adminDashboard ||
          route == AppConstants.appointmentScreen ||
          route == AppConstants.patientScreen ||
          route == AppConstants.billings ||
          route == AppConstants.adminSettingsRoute ||
          (auth.isAdminStaff && route == AppConstants.staffDashboard);
    }
    if (auth.isSuperAdmin) {
      return route == AppConstants.superAdminDashboard;
    }
    return false;
  }

  /// Returns true when [context] belongs to a pushed screen outside the role's
  /// bottom navbar that can pop back to its parent screen.
  static bool shouldShowBackButton(BuildContext context) {
    final navigator = Navigator.maybeOf(context);
    if (navigator == null || !navigator.canPop()) return false;
    final routeName = ModalRoute.of(context)?.settings.name;
    return !isNavbarRouteForCurrentUser(routeName);
  }

  /// Returns [AppLogoDrawerButton] for root/navbar screens and [AppBarBackButton]
  /// for non-navbar screens pushed onto the navigation stack.
  static Widget auto(BuildContext context, {VoidCallback? onPressed}) {
    if (onPressed != null) return AppLogoDrawerButton(onPressed: onPressed);
    if (shouldShowBackButton(context)) return const AppBarBackButton();
    return const AppLogoDrawerButton();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final isPureDark =
        theme.scaffoldBackgroundColor == AppTheme.pureDarkBackgroundColor;

    return Tooltip(
      message: 'Open menu',
      child: Padding(
        padding: const EdgeInsetsDirectional.only(start: 14),
        child: Align(
          alignment: AlignmentDirectional.centerStart,
          child: Semantics(
            button: true,
            label: 'Open menu',
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                borderRadius: BorderRadius.circular(13),
                onTap: () {
                  HapticUtils.light();
                  if (onPressed != null) {
                    onPressed!();
                  } else {
                    Scaffold.maybeOf(context)?.openDrawer();
                  }
                },
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(11),
                        border: Border.all(
                          color: isPureDark
                              ? AppTheme.pureDarkBorderColor
                              : scheme.outlineVariant.withValues(
                                  alpha: isDark ? 0.85 : 0.9,
                                ),
                        ),
                        boxShadow: isDark
                            ? null
                            : [
                                BoxShadow(
                                  color: Colors.black.withValues(alpha: 0.06),
                                  blurRadius: 6,
                                  offset: const Offset(0, 2),
                                ),
                              ],
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(10),
                        child: Image.asset(
                          AppAssets.logo,
                          fit: BoxFit.cover,
                        ),
                      ),
                    ),
                    Positioned(
                      right: -4,
                      bottom: -3,
                      child: Container(
                        width: 17,
                        height: 17,
                        decoration: BoxDecoration(
                          color: isPureDark
                              ? AppTheme.pureDarkSurfaceColor
                              : scheme.surface,
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: isPureDark
                                ? AppTheme.pureDarkBorderColor
                                : scheme.outlineVariant,
                            width: 1.2,
                          ),
                          boxShadow: isDark
                              ? null
                              : [
                                  BoxShadow(
                                    color: Colors.black.withValues(alpha: 0.08),
                                    blurRadius: 4,
                                    offset: const Offset(0, 1),
                                  ),
                                ],
                        ),
                        child: Center(
                          child: CustomPaint(
                            size: const Size(9, 7),
                            painter: _StaggeredMenuPainter(
                              color: scheme.onSurface,
                              accentColor: scheme.primary,
                              strokeWidth: 1.35,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class AppBarBackButton extends StatelessWidget {
  const AppBarBackButton({this.onPressed, super.key});

  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final isPureDark =
        theme.scaffoldBackgroundColor == AppTheme.pureDarkBackgroundColor;

    return Tooltip(
      message: 'Back',
      child: Padding(
        padding: const EdgeInsetsDirectional.only(start: 14),
        child: Align(
          alignment: AlignmentDirectional.centerStart,
          child: Semantics(
            button: true,
            label: 'Back',
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                borderRadius: BorderRadius.circular(13),
                onTap: () {
                  HapticUtils.light();
                  if (onPressed != null) {
                    onPressed!();
                  } else {
                    Navigator.of(context).maybePop();
                  }
                },
                child: Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: isPureDark
                        ? AppTheme.pureDarkContainerHigh
                        : (isDark
                              ? scheme.surfaceContainerHighest.withValues(
                                  alpha: 0.72,
                                )
                              : scheme.surfaceContainerHighest.withValues(
                                  alpha: 0.65,
                                )),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: isPureDark
                          ? AppTheme.pureDarkBorderColor
                          : scheme.outlineVariant.withValues(
                              alpha: isDark ? 0.85 : 0.9,
                            ),
                    ),
                    boxShadow: isDark
                        ? null
                        : [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.04),
                              blurRadius: 6,
                              offset: const Offset(0, 2),
                            ),
                          ],
                  ),
                  child: Icon(
                    Icons.arrow_back_rounded,
                    size: 19,
                    color: scheme.onSurface,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _DrawerContextSelector extends StatelessWidget {
  const _DrawerContextSelector({
    required this.icon,
    required this.label,
    required this.value,
    required this.pureDark,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final String value;
  final bool pureDark;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: pureDark
          ? AppTheme.pureDarkContainerHigh
          : scheme.surface.withValues(alpha: 0.88),
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: () {
          HapticUtils.selection();
          onTap();
        },
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: pureDark
                  ? AppTheme.pureDarkBorderColor
                  : scheme.outlineVariant,
            ),
          ),
          child: Row(
            children: [
              Icon(icon, size: 15, color: scheme.primary),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      label,
                      style: TextStyle(
                        color: scheme.onSurfaceVariant,
                        fontSize: 9.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Text(
                      value,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: scheme.onSurface,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(
                Icons.unfold_more_rounded,
                size: 16,
                color: scheme.onSurfaceVariant,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StaggeredMenuPainter extends CustomPainter {
  const _StaggeredMenuPainter({
    required this.color,
    required this.accentColor,
    this.strokeWidth = 2.0,
  });

  final Color color;
  final Color accentColor;
  final double strokeWidth;

  @override
  void paint(Canvas canvas, Size size) {
    final barPaint = Paint()
      ..color = color
      ..strokeCap = StrokeCap.round
      ..strokeWidth = strokeWidth;

    final accentPaint = Paint()
      ..color = accentColor
      ..strokeCap = StrokeCap.round
      ..strokeWidth = strokeWidth;

    final midY = size.height / 2;
    canvas
      ..drawLine(const Offset(1, 1), Offset(size.width - 1, 1), barPaint)
      ..drawLine(Offset(1, midY), Offset(size.width * 0.62, midY), accentPaint)
      ..drawLine(
        Offset(1, size.height - 1),
        Offset(size.width - 2, size.height - 1),
        barPaint,
      );
  }

  @override
  bool shouldRepaint(covariant _StaggeredMenuPainter oldDelegate) =>
      oldDelegate.color != color ||
      oldDelegate.accentColor != accentColor ||
      oldDelegate.strokeWidth != strokeWidth;
}
