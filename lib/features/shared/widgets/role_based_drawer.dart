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
import '../../tour/services/app_tour_service.dart';
import 'app_avatar.dart';

/// Skool Deck-inspired slide-over workspace drawer.
///
/// Features:
/// - Signature curved header backdrop behind the brand row and floating role
///   workspace identity deck card, with inline Family / Branch switchers.
/// - Layered deck cards (`BorderRadius.circular(14)`) with tinted icon chips,
///   concise contextual subtitles, and primary active border highlight.
/// - Clean drawer footer showing Sign Out consistently across roles.
class RoleBasedDrawer extends StatelessWidget {
  const RoleBasedDrawer({
    super.key,
    this.tourHeaderKey,
    this.tourMenuKey,
    this.tourFooterKey,
  });

  final GlobalKey? tourHeaderKey;
  final GlobalKey? tourMenuKey;
  final GlobalKey? tourFooterKey;

  /// Returns `null` when [context] is displaying a pushed non-navbar screen
  /// (so the AppBar back button governs navigation without edge-swipe drawer
  /// interference), and returns [RoleBasedDrawer] otherwise.
  static Widget? forScreen(
    BuildContext context, {
    GlobalKey? tourHeaderKey,
    GlobalKey? tourMenuKey,
    GlobalKey? tourFooterKey,
  }) {
    return AppLogoDrawerButton.shouldShowBackButton(context)
        ? null
        : RoleBasedDrawer(
            tourHeaderKey: tourHeaderKey,
            tourMenuKey: tourMenuKey,
            tourFooterKey: tourFooterKey,
          );
  }

  String _sectionTitleForClinicalRoute(String route) {
    if (route == AppConstants.adminHomeScreen ||
        route == AppConstants.adminDashboard ||
        route == AppConstants.staffDashboard ||
        route == AppConstants.doctorDashboard ||
        route == AppConstants.superAdminDashboard ||
        route == AppConstants.superAdminNotifications ||
        route == AppConstants.hqCommandRoute ||
        route == AppConstants.clinicalTimelineRoute ||
        route == AppConstants.witteCopilotRoute ||
        route == AppConstants.witteScannerRoute) {
      return 'OVERVIEW';
    }
    if (route == AppConstants.inquiryScreen ||
        route == AppConstants.appointmentScreen ||
        route == AppConstants.chairsideQueueRoute ||
        route == AppConstants.specialtyVitalsRoute ||
        route == AppConstants.flyingRosterRoute ||
        route == AppConstants.waitlistRoute ||
        route == AppConstants.teleDentistryRoute ||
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
    if (route == AppConstants.membershipsRoute ||
        route == AppConstants.loyaltyWalletRoute ||
        route == AppConstants.codingFeeBooksRoute ||
        route == AppConstants.billings ||
        route == AppConstants.payslipRoute ||
        route == AppConstants.doctorEarningsRoute) {
      return 'FINANCE & PLANS';
    }
    return 'GOVERNANCE & ACCOUNT';
  }

  String _sectionTitleForPatientRoute(String route) {
    if (route == AppConstants.patientDashboard ||
        route == AppConstants.patientBookAppointmentRoute ||
        route == AppConstants.teleDentistryRoute ||
        route == AppConstants.waitlistRoute) {
      return 'CARE & VISITS';
    }
    if (route == AppConstants.patientHistoryRoute ||
        route == AppConstants.labCasesRoute ||
        route == AppConstants.patientDicomRoute) {
      return 'RECORDS & DIAGNOSTICS';
    }
    return 'FAMILY & BENEFITS';
  }

  IconData _sectionIcon(String sectionTitle) {
    switch (sectionTitle) {
      case 'CARE & VISITS':
      case 'CLINICAL & CARE':
        return Icons.medical_services_outlined;
      case 'RECORDS & DIAGNOSTICS':
        return Icons.folder_shared_outlined;
      case 'FAMILY & BENEFITS':
        return Icons.card_membership_outlined;
      case 'OPERATIONS & TEAM':
        return Icons.groups_outlined;
      case 'FINANCE & PLANS':
        return Icons.account_balance_wallet_outlined;
      case 'GOVERNANCE & ACCOUNT':
        return Icons.admin_panel_settings_outlined;
      default:
        return Icons.space_dashboard_outlined;
    }
  }

  String? _subtitleForRoute(String route, {required bool isPatientView}) {
    switch (route) {
      // Super Admin
      case AppConstants.superAdminDashboard:
        return 'Platform clinics, tenants & plans';
      case AppConstants.superAdminNotifications:
        return 'System alerts & broadcast feed';

      // Shared / Overview
      case AppConstants.adminHomeScreen:
      case AppConstants.adminDashboard:
        return 'Clinic pulse, KPIs & quick launch';
      case AppConstants.doctorDashboard:
        return 'Today schedule, stats & chairside';
      case AppConstants.staffDashboard:
        return 'Front-desk metrics & quick tools';
      case AppConstants.clinicalTimelineRoute:
        return 'Live patient & visit activity stream';
      case AppConstants.witteCopilotRoute:
        return 'AI clinical intake & note assistant';
      case AppConstants.witteScannerRoute:
        return 'Revenue, clinical & ops signals';
      case AppConstants.hqCommandRoute:
        return 'Multi-branch HQ command center';

      // Clinical & Care
      case AppConstants.referralsRoute:
        return 'Cross-branch specialist handoffs';
      case AppConstants.inquiryScreen:
        return 'Walk-in & online enquiry triage';
      case AppConstants.appointmentScreen:
        return 'Calendar, slots & visit status';
      case AppConstants.chairsideQueueRoute:
        return 'Live operatory & patient queue';
      case AppConstants.specialtyVitalsRoute:
        return 'Chairside vitals & ASA alerts';
      case AppConstants.flyingRosterRoute:
        return 'Clinician shifts & GPS check-in';
      case AppConstants.waitlistRoute:
        return isPatientView
            ? 'Priority early slot alerts'
            : 'Standby slots & patient call-backs';
      case AppConstants.teleDentistryRoute:
        return isPatientView
            ? 'Video consults & recall reminders'
            : 'Video triage rooms & recalls';
      case AppConstants.patientScreen:
        return 'Patient directory & records';
      case AppConstants.labCasesRoute:
        return isPatientView
            ? 'Crown, aligner & lab tracking'
            : 'Prosthesis orders, shades & AWB';
      case AppConstants.sterilizationLogsRoute:
        return 'Autoclave cycles & compliance';

      // Operations & Team
      case AppConstants.doctorScreen:
        return 'Doctors, specialties & credentials';
      case AppConstants.staffScreen:
        return 'Staff directory, roles & access';
      case AppConstants.inventoryScreen:
        return 'Stock levels, consumables & tools';
      case AppConstants.supplyChainRoute:
        return 'Batch expiry & branch transfers';
      case AppConstants.pharmacyScreen:
        return 'Dispensary stock & refills';

      // Finance & Plans
      case AppConstants.membershipsRoute:
        return isPatientView
            ? 'Care plans & savings coverage'
            : 'Clinic plans & member coverage';
      case AppConstants.loyaltyWalletRoute:
        return isPatientView
            ? 'Points, refills & receipt vault'
            : 'Member points, refills & vault';
      case AppConstants.codingFeeBooksRoute:
        return 'CDT/ICD codes & multi-tier tariffs';
      case AppConstants.billings:
        return 'Invoices, collections & ledger';
      case AppConstants.payslipRoute:
        return 'Monthly salary & PDF statements';
      case AppConstants.doctorEarningsRoute:
        return 'Consultations, payouts & totals';

      // Governance & Account
      case AppConstants.auditLogsRoute:
        return 'Security events & activity trail';
      case AppConstants.businessProfileRoute:
        return 'Clinic identity, address & tax IDs';
      case AppConstants.profileSecurityRoute:
        return 'Account profile, PIN & password';

      // Patient
      case AppConstants.patientDashboard:
        return 'Overview & care timeline';
      case AppConstants.patientBookAppointmentRoute:
        return 'Schedule your next dental visit';
      case AppConstants.patientHistoryRoute:
        return 'Past notes, procedures & reports';
      case AppConstants.patientDicomRoute:
        return 'Radiographs & 3D CBCT scans';
      case AppConstants.patientFamilyRoute:
        return 'Linked family members';
      case AppConstants.patientPaymentsRoute:
        return 'Bills, receipts & tax splits';
      case AppConstants.patientEnquiryRoute:
        return 'Message your clinic care team';
      default:
        return null;
    }
  }

  List<_DeckSection> _buildDeckSections(
    List<NavigationItem> items, {
    required bool isPatientView,
  }) {
    final order = isPatientView
        ? const ['CARE & VISITS', 'RECORDS & DIAGNOSTICS', 'FAMILY & BENEFITS']
        : const [
            'OVERVIEW',
            'CLINICAL & CARE',
            'OPERATIONS & TEAM',
            'FINANCE & PLANS',
            'GOVERNANCE & ACCOUNT',
          ];

    final grouped = <String, List<NavigationItem>>{
      for (final s in order) s: <NavigationItem>[],
    };
    for (final item in items) {
      final section = isPatientView
          ? _sectionTitleForPatientRoute(item.route)
          : _sectionTitleForClinicalRoute(item.route);
      grouped.putIfAbsent(section, () => <NavigationItem>[]).add(item);
    }

    return grouped.entries
        .where((e) => e.value.isNotEmpty)
        .map((e) => _DeckSection(title: e.key, items: e.value))
        .toList();
  }

  void _navigateToItem(BuildContext context, NavigationItem item) {
    final isCurrentRoute = Get.currentRoute == item.route;
    HapticUtils.selection();
    Navigator.pop(context);
    if (isCurrentRoute) return;
    final isHomeRoute =
        item.route == AppConstants.adminHomeScreen ||
        item.route == AppConstants.superAdminDashboard ||
        item.route == AppConstants.doctorDashboard ||
        item.route == AppConstants.staffDashboard ||
        item.route == AppConstants.patientDashboard;
    if (isHomeRoute) {
      Get.offAllNamed(item.route);
    } else {
      Get.toNamed(item.route);
    }
  }

  @override
  Widget build(BuildContext context) {
    final authController = Get.find<AuthController>();
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;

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
      final roleDisplayName = _getRoleDisplayName(
        roleSlug,
        staffCategoryName: authController.staffCategoryName,
      );
      final identityDetail = patientUhid.isNotEmpty
          ? patientUhid
          : user.email.trim();

      final pureDark =
          theme.scaffoldBackgroundColor == AppTheme.pureDarkBackgroundColor;
      final drawerWidth = math.min<double>(
        312,
        MediaQuery.sizeOf(context).width * 0.85,
      );
      final shellBg = pureDark
          ? AppTheme.pureDarkBackgroundColor
          : scheme.surface;
      final deckSurface = pureDark
          ? AppTheme.pureDarkContainerHigh
          : (isDark ? scheme.surfaceContainerHigh : const Color(0xFFF6F8FA));
      final cardBg = pureDark ? AppTheme.pureDarkSurfaceColor : scheme.surface;
      final borderColor = pureDark
          ? AppTheme.pureDarkBorderColor
          : scheme.outlineVariant;

      final visibleSections = _buildDeckSections(
        navigationItems,
        isPatientView: isPatientView,
      );
      final headerInk = pureDark ? scheme.onSurface : Colors.white;
      final headerSubtleInk = pureDark
          ? scheme.onSurfaceVariant
          : Colors.white.withValues(alpha: 0.84);

      return SizedBox(
        width: drawerWidth,
        child: Drawer(
          backgroundColor: shellBg,
          surfaceTintColor: Colors.transparent,
          shape: RoundedRectangleBorder(
            borderRadius: const BorderRadius.horizontal(
              right: Radius.circular(24),
            ),
            side: BorderSide(color: borderColor.withValues(alpha: 0.75)),
          ),
          child: Column(
            children: [
              // Skool-Deck Curved Backdrop + Brand Chrome + Floating Identity Deck Card
              Stack(
                children: [
                  Positioned.fill(
                    child: ClipPath(
                      clipper: _SkoolDeckCurveClipper(),
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: pureDark
                                ? [
                                    AppTheme.pureDarkContainerHigh,
                                    scheme.primary.withValues(alpha: 0.24),
                                  ]
                                : isDark
                                ? [
                                    scheme.primary.withValues(alpha: 0.88),
                                    const Color(0xFF0284C7),
                                  ]
                                : [
                                    AppTheme.primaryColor,
                                    const Color(0xFF0EA5E9),
                                  ],
                          ),
                        ),
                        child: Stack(
                          children: [
                            // Subtle 4x4 matrix dots accent matching skool_deck wave header
                            Positioned(
                              top: 18,
                              right: 54,
                              child: Opacity(
                                opacity: pureDark ? 0.12 : 0.18,
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.end,
                                  children: List.generate(
                                    4,
                                    (r) => Row(
                                      children: List.generate(
                                        4,
                                        (c) => Container(
                                          width: 3,
                                          height: 3,
                                          margin: const EdgeInsets.all(2),
                                          decoration: const BoxDecoration(
                                            shape: BoxShape.circle,
                                            color: Colors.white,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            Positioned(
                              left: -18,
                              bottom: 8,
                              child: Container(
                                width: 76,
                                height: 76,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: Colors.white.withValues(
                                    alpha: pureDark ? 0.03 : 0.07,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  SafeArea(
                    bottom: false,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 14, 16, 42),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Container(
                                width: 34,
                                height: 34,
                                decoration: BoxDecoration(
                                  color: pureDark ? cardBg : Colors.white,
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(
                                    color: pureDark
                                        ? borderColor
                                        : Colors.white.withValues(alpha: 0.45),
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
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: theme.textTheme.titleSmall
                                          ?.copyWith(
                                            color: headerInk,
                                            fontWeight: FontWeight.w800,
                                            letterSpacing: -0.25,
                                          ),
                                    ),
                                    Text(
                                      'Clinical Workspace',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: theme.textTheme.labelSmall
                                          ?.copyWith(
                                            color: headerSubtleInk,
                                            fontSize: 10.5,
                                          ),
                                    ),
                                  ],
                                ),
                              ),
                              Tooltip(
                                message: 'Close menu',
                                child: InkWell(
                                  borderRadius: BorderRadius.circular(18),
                                  onTap: () {
                                    HapticUtils.selection();
                                    Navigator.pop(context);
                                  },
                                  child: Container(
                                    width: 32,
                                    height: 32,
                                    decoration: BoxDecoration(
                                      color: pureDark
                                          ? AppTheme.pureDarkSurfaceColor
                                                .withValues(alpha: 0.85)
                                          : Colors.white.withValues(
                                              alpha: 0.18,
                                            ),
                                      shape: BoxShape.circle,
                                      border: Border.all(
                                        color: pureDark
                                            ? borderColor
                                            : Colors.white.withValues(
                                                alpha: 0.35,
                                              ),
                                      ),
                                    ),
                                    child: Icon(
                                      Icons.close_rounded,
                                      size: 17,
                                      color: headerInk,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 14),

                          // Stacked Floating Skool Identity & Switcher Deck Card
                          Container(
                            key: tourHeaderKey,
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: pureDark
                                  ? AppTheme.pureDarkContainerHigh
                                  : cardBg,
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(color: borderColor),
                              boxShadow: isDark
                                  ? null
                                  : [
                                      BoxShadow(
                                        color: Colors.black.withValues(
                                          alpha: 0.08,
                                        ),
                                        blurRadius: 14,
                                        offset: const Offset(0, 5),
                                      ),
                                    ],
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                InkWell(
                                  borderRadius: BorderRadius.circular(12),
                                  onTap: () {
                                    HapticUtils.selection();
                                    Navigator.pop(context);
                                    if (Get.currentRoute !=
                                        AppConstants.profileSecurityRoute) {
                                      Get.toNamed(
                                        AppConstants.profileSecurityRoute,
                                      );
                                    }
                                  },
                                  child: Row(
                                    children: [
                                      AppAvatar(
                                        imageUrl:
                                            authController.activeProfileImage,
                                        name: displayName,
                                        size: 40,
                                        borderRadius: 12,
                                        backgroundColor: scheme.primary,
                                        foregroundColor: scheme.onPrimary,
                                        borderColor: scheme.primary.withValues(
                                          alpha: 0.3,
                                        ),
                                      ),
                                      const SizedBox(width: 11),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              displayName,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: theme.textTheme.titleSmall
                                                  ?.copyWith(
                                                    fontWeight: FontWeight.w700,
                                                    fontSize: 14,
                                                  ),
                                            ),
                                            const SizedBox(height: 3),
                                            Row(
                                              children: [
                                                Container(
                                                  padding:
                                                      const EdgeInsets.symmetric(
                                                        horizontal: 6,
                                                        vertical: 2,
                                                      ),
                                                  decoration: BoxDecoration(
                                                    color: scheme.primary
                                                        .withValues(
                                                          alpha: 0.12,
                                                        ),
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                          6,
                                                        ),
                                                  ),
                                                  child: Row(
                                                    mainAxisSize:
                                                        MainAxisSize.min,
                                                    children: [
                                                      Icon(
                                                        _getRoleIcon(roleSlug),
                                                        size: 11,
                                                        color: scheme.primary,
                                                      ),
                                                      const SizedBox(width: 4),
                                                      Text(
                                                        roleDisplayName,
                                                        style: TextStyle(
                                                          color: scheme.primary,
                                                          fontSize: 10,
                                                          fontWeight:
                                                              FontWeight.w700,
                                                        ),
                                                      ),
                                                    ],
                                                  ),
                                                ),
                                                if (identityDetail
                                                    .isNotEmpty) ...[
                                                  const SizedBox(width: 6),
                                                  Expanded(
                                                    child: Text(
                                                      identityDetail,
                                                      maxLines: 1,
                                                      overflow:
                                                          TextOverflow.ellipsis,
                                                      style: TextStyle(
                                                        color: scheme
                                                            .onSurfaceVariant,
                                                        fontSize: 11,
                                                        fontWeight:
                                                            FontWeight.w600,
                                                      ),
                                                    ),
                                                  ),
                                                ],
                                              ],
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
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
                ],
              ),
              Divider(
                height: 1,
                thickness: 1,
                color: borderColor.withValues(alpha: 0.65),
              ),

              // Layered Skool Deck Navigation Cards
              Expanded(
                child: ColoredBox(
                  key: tourMenuKey,
                  color: pureDark
                      ? AppTheme.pureDarkBackgroundColor
                      : deckSurface.withValues(alpha: isDark ? 0.35 : 0.6),
                  child: ListView.builder(
                    padding: const EdgeInsets.fromLTRB(14, 12, 14, 16),
                    itemCount: visibleSections.length,
                    itemBuilder: (context, sIdx) {
                      final section = visibleSections[sIdx];
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Padding(
                            padding: EdgeInsets.fromLTRB(
                              2,
                              sIdx == 0 ? 0 : 12,
                              2,
                              8,
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  _sectionIcon(section.title),
                                  size: 13.5,
                                  color: scheme.primary,
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  section.title,
                                  style: theme.textTheme.labelSmall?.copyWith(
                                    letterSpacing: 0.9,
                                    fontWeight: FontWeight.w800,
                                    fontSize: 10.5,
                                    color: scheme.onSurfaceVariant,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Divider(
                                    height: 1,
                                    thickness: 0.8,
                                    color: borderColor.withValues(alpha: 0.65),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          for (final item in section.items)
                            _buildDeckTile(
                              context,
                              item: item,
                              isPatientView: isPatientView,
                              cardBg: cardBg,
                              deckSurface: deckSurface,
                              borderColor: borderColor,
                              isDark: isDark,
                            ),
                        ],
                      );
                    },
                  ),
                ),
              ),

              // Footer Action: App Tour & Sign Out
              SafeArea(
                top: false,
                child: Container(
                  key: tourFooterKey,
                  padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
                  decoration: BoxDecoration(
                    color: shellBg,
                    border: Border(
                      top: BorderSide(
                        color: borderColor.withValues(alpha: 0.7),
                      ),
                    ),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: _buildBottomAction(
                          context,
                          icon: Icons.explore_outlined,
                          title: 'App Tour',
                          pureDark: pureDark,
                          onTap: () {
                            HapticUtils.selection();
                            Navigator.pop(context);
                            AppTourService.requestReplay(authController);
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

  Widget _buildDeckTile(
    BuildContext context, {
    required NavigationItem item,
    required bool isPatientView,
    required Color cardBg,
    required Color deckSurface,
    required Color borderColor,
    required bool isDark,
  }) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isCurrentRoute = Get.currentRoute == item.route;
    final subtitle = _subtitleForRoute(
      item.route,
      isPatientView: isPatientView,
    );

    return Padding(
      padding: const EdgeInsets.only(bottom: 7),
      child: Material(
        color: isCurrentRoute
            ? scheme.primary.withValues(alpha: isDark ? 0.16 : 0.09)
            : cardBg,
        borderRadius: BorderRadius.circular(14),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => _navigateToItem(context, item),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 9),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: isCurrentRoute
                    ? scheme.primary.withValues(alpha: 0.48)
                    : borderColor,
                width: isCurrentRoute ? 1.4 : 1,
              ),
            ),
            child: Row(
              children: [
                Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    color: isCurrentRoute ? scheme.primary : deckSurface,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(
                    item.icon,
                    color: isCurrentRoute
                        ? scheme.onPrimary
                        : scheme.onSurfaceVariant,
                    size: 17,
                  ),
                ),
                const SizedBox(width: 11),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        item.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: isCurrentRoute
                              ? scheme.primary
                              : scheme.onSurface,
                          fontWeight: isCurrentRoute
                              ? FontWeight.w800
                              : FontWeight.w600,
                          fontSize: 13.5,
                        ),
                      ),
                      if (subtitle != null) ...[
                        const SizedBox(height: 1.5),
                        Text(
                          subtitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: scheme.onSurfaceVariant,
                            fontSize: 11,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: 6),
                if (isCurrentRoute)
                  Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color: scheme.primary,
                      shape: BoxShape.circle,
                    ),
                  )
                else
                  Icon(
                    Icons.chevron_right_rounded,
                    size: 17,
                    color: scheme.onSurfaceVariant,
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _showPatientMemberPicker(
    BuildContext context, {
    required AuthController authController,
    required List<dynamic> patientMembers,
    required dynamic selectedMember,
  }) async {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final pureDark =
        theme.scaffoldBackgroundColor == AppTheme.pureDarkBackgroundColor;
    final selectedId = selectedMember?['id'];
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      backgroundColor: pureDark
          ? AppTheme.pureDarkContainerHigh
          : scheme.surface,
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
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final pureDark =
        theme.scaffoldBackgroundColor == AppTheme.pureDarkBackgroundColor;
    final activeId = int.tryParse(activeHospital?['id']?.toString() ?? '');
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      backgroundColor: pureDark
          ? AppTheme.pureDarkContainerHigh
          : scheme.surface,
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
                        child: Image.asset(AppAssets.logo, fit: BoxFit.cover),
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

class _DeckSection {
  const _DeckSection({required this.title, required this.items});

  final String title;
  final List<NavigationItem> items;
}

// Signature curved drawer wave header matching skool_deck's AdminDrawerHeaderClipper.
class _SkoolDeckCurveClipper extends CustomClipper<Path> {
  @override
  Path getClip(Size size) {
    final firstControlPoint = Offset(size.width * 0.4, size.height + 10);
    final secondControlPoint = Offset(size.width * 0.75, size.height - 55);
    final endPoint = Offset(size.width, size.height - 20);

    return Path()
      ..lineTo(0, size.height - 35)
      ..cubicTo(
        firstControlPoint.dx,
        firstControlPoint.dy,
        secondControlPoint.dx,
        secondControlPoint.dy,
        endPoint.dx,
        endPoint.dy,
      )
      ..lineTo(size.width, 0)
      ..close();
  }

  @override
  bool shouldReclip(covariant CustomClipper<Path> oldClipper) => false;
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
