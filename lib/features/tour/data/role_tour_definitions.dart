import 'package:flutter/material.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/theme/app_theme.dart';
import '../../auth/presentation/controllers/auth_controller.dart';
import '../models/app_tour_step.dart';

/// Builds concise, role-scoped interactive tours focusing on the **App Drawer**
/// (opened live) and each visible **Navbar Tab** for every user role.
class RoleTourDefinitions {
  RoleTourDefinitions._();

  static Rect _bottomNavSlotRect(
    Rect barRect,
    EdgeInsets safePadding,
    int index,
    int count,
  ) {
    final safeCount = count < 1 ? 1 : count;
    final slotWidth = barRect.width / safeCount;
    final navHeight = (barRect.height - safePadding.bottom).clamp(56.0, 74.0);
    return Rect.fromLTWH(
      barRect.left + (index * slotWidth) + 4,
      barRect.top + 3,
      slotWidth - 8,
      navHeight - 4,
    );
  }

  static Rect _tabBarSlotRect(Rect tabBarRect, int index, int count) {
    final safeCount = count < 1 ? 1 : count;
    final slotWidth = tabBarRect.width / safeCount;
    return Rect.fromLTWH(
      tabBarRect.left + (index * slotWidth) + 6,
      tabBarRect.top + 4,
      slotWidth - 12,
      tabBarRect.height - 6,
    );
  }

  static List<AppTourStep> _drawerTourSteps({
    required String roleBadge,
    required GlobalKey drawerButtonKey,
    required GlobalKey drawerHeaderKey,
    required GlobalKey drawerMenuKey,
    required Future<void> Function() openDrawer,
    required Future<void> Function() closeDrawer,
    required String identitySummary,
    required List<String> identityHighlights,
    required String menuTitle,
    required String menuDescription,
    required List<String> menuHighlights,
  }) {
    return [
      AppTourStep(
        id: 'drawer_trigger',
        badge: 'APP DRAWER · $roleBadge',
        title: 'Open Workspace Drawer',
        description:
            'Tap this menu button anytime (or swipe from the left edge) to open your full $roleBadge workspace navigation.',
        icon: Icons.menu_rounded,
        targetKey: drawerButtonKey,
        shape: AppTourSpotlightShape.circle,
        onBeforeShow: closeDrawer,
      ),
      AppTourStep(
        id: 'drawer_header',
        badge: 'APP DRAWER',
        title: 'Profile & Context Switcher',
        description: identitySummary,
        icon: Icons.account_circle_outlined,
        accentColor: AppTheme.tealAccent,
        targetKey: drawerHeaderKey,
        highlights: identityHighlights,
        onBeforeShow: openDrawer,
      ),
      AppTourStep(
        id: 'drawer_modules',
        badge: 'APP DRAWER',
        title: menuTitle,
        description: menuDescription,
        icon: Icons.layers_outlined,
        targetKey: drawerMenuKey,
        highlights: menuHighlights,
        onBeforeShow: openDrawer,
      ),
    ];
  }

  static List<AppTourStep> superAdminSteps({
    required GlobalKey drawerButtonKey,
    required GlobalKey drawerHeaderKey,
    required GlobalKey drawerMenuKey,
    required GlobalKey tabBarKey,
    required GlobalKey topActionsKey,
    required Future<void> Function() openDrawer,
    required Future<void> Function() closeDrawer,
    required Future<void> Function(int tabIndex) switchTab,
  }) {
    return [
      ..._drawerTourSteps(
        roleBadge: 'Super Admin',
        drawerButtonKey: drawerButtonKey,
        drawerHeaderKey: drawerHeaderKey,
        drawerMenuKey: drawerMenuKey,
        openDrawer: openDrawer,
        closeDrawer: closeDrawer,
        identitySummary:
            'Tap your profile card to update your Super Admin photo, details, or 2FA security settings.',
        identityHighlights: const [
          'Shows active Super Admin account & photo',
          'Replay this tour anytime from the drawer footer',
        ],
        menuTitle: 'SaaS Governance Modules',
        menuDescription:
            'Switch smoothly between the SaaS Dashboard, Admin Notifications, Platform Audit Logs, and Account Security.',
        menuHighlights: const [
          'Admin Notifications — tenant alerts & broadcasts',
          'Audit Logs — cross-clinic security & compliance trail',
          'Profile & Password — 2FA & active devices',
        ],
      ),
      AppTourStep(
        id: 'superadmin_tab_businesses',
        badge: 'NAVBAR TAB 1',
        title: 'Businesses & Tenants Tab',
        description:
            'Search registered organizations, filter Active or Suspended clinics, inspect branch counts, and toggle tenant access.',
        icon: Icons.apartment_rounded,
        accentColor: AppTheme.successColor,
        targetKey: tabBarKey,
        targetPadding: EdgeInsets.zero,
        borderRadius: 12,
        rectTransform: (r, _) => _tabBarSlotRect(r, 0, 2),
        onBeforeShow: () async {
          await closeDrawer();
          await switchTab(0);
        },
      ),
      AppTourStep(
        id: 'superadmin_tab_plans',
        badge: 'NAVBAR TAB 2',
        title: 'Subscription Plans Tab',
        description:
            'Inspect active SaaS subscription tiers, monthly pricing, maximum hospital branches, and user seat quotas.',
        icon: Icons.workspace_premium_outlined,
        accentColor: AppTheme.tertiaryColor,
        targetKey: tabBarKey,
        targetPadding: EdgeInsets.zero,
        borderRadius: 12,
        rectTransform: (r, _) => _tabBarSlotRect(r, 1, 2),
        onBeforeShow: () async {
          await closeDrawer();
          await switchTab(1);
        },
      ),
      AppTourStep(
        id: 'superadmin_top_actions',
        badge: 'TOP BAR',
        title: 'Audit Logs & Notifications',
        description:
            'Jump straight to platform Audit Logs or check unread Admin Notifications from the top action bar.',
        icon: Icons.notifications_active_outlined,
        targetKey: topActionsKey,
        onBeforeShow: () async {
          await closeDrawer();
          await switchTab(0);
        },
      ),
    ];
  }

  static List<AppTourStep> adminSteps({
    required AuthController auth,
    required GlobalKey drawerButtonKey,
    required GlobalKey drawerHeaderKey,
    required GlobalKey drawerMenuKey,
    required GlobalKey bottomNavKey,
    required Future<void> Function() openDrawer,
    required Future<void> Function() closeDrawer,
  }) {
    final roleLabel = auth.isOwner
        ? 'Clinic Owner'
        : (auth.isAdminStaff ? 'Admin Staff' : 'Clinic Admin');

    const navSpecs = [
      (
        id: 'admin_nav_home',
        badge: 'NAVBAR · HOME',
        title: 'Home Tab',
        description:
            'Your clinic command center—view KPIs, active branch switcher, monthly calendar, and live activity timeline.',
        icon: Icons.dashboard_rounded,
        accent: null,
      ),
      (
        id: 'admin_nav_visits',
        badge: 'NAVBAR · VISITS',
        title: 'Visits Tab',
        description:
            'Manage all appointments, filter by date or status, inspect patient visits, and track chairside flow.',
        icon: Icons.calendar_today_rounded,
        accent: AppTheme.tealAccent,
      ),
      (
        id: 'admin_nav_patients',
        badge: 'NAVBAR · PATIENTS',
        title: 'Patients Tab',
        description:
            'Search your patient directory, register new patients with photos, and review tooth charts & clinical records.',
        icon: Icons.groups_rounded,
        accent: AppTheme.successColor,
      ),
      (
        id: 'admin_nav_accounts',
        badge: 'NAVBAR · ACCOUNTS',
        title: 'Accounts Tab',
        description:
            'Track clinic billing, invoices, collected payments, and outstanding patient balances.',
        icon: Icons.account_balance_wallet_rounded,
        accent: AppTheme.warningColor,
      ),
      (
        id: 'admin_nav_settings',
        badge: 'NAVBAR · SETTINGS',
        title: 'Settings Tab',
        description:
            'Configure clinic branches, business profile, appearance themes, and security preferences.',
        icon: Icons.settings_rounded,
        accent: AppTheme.tertiaryColor,
      ),
    ];

    return [
      ..._drawerTourSteps(
        roleBadge: roleLabel,
        drawerButtonKey: drawerButtonKey,
        drawerHeaderKey: drawerHeaderKey,
        drawerMenuKey: drawerMenuKey,
        openDrawer: openDrawer,
        closeDrawer: closeDrawer,
        identitySummary:
            'Tap your profile card to update photo & personal details, or switch Active Branch across your clinics.',
        identityHighlights: [
          'Quick profile & security shortcut at top',
          if (auth.isOwner) 'HQ Command & multi-branch switcher included',
          'App Tour replay & Sign Out pinned in drawer footer',
        ],
        menuTitle: 'All Clinic Modules in One Deck',
        menuDescription:
            'Every module permitted for your clinic is organized into Overview, Clinical & Care, Operations & Team, and Finance & Plans.',
        menuHighlights: const [
          'Overview: Clinical Timeline, Witte Scanner, HQ Command',
          'Clinical: Chairside Queue, Vitals, Flying Roster, Lab Cases & Sterilization',
          'Operations & Finance: Doctors, Staff, Inventory, Supply FEFO, Pharmacy & Payslips',
        ],
      ),
      for (var i = 0; i < navSpecs.length; i++)
        AppTourStep(
          id: navSpecs[i].id,
          badge: navSpecs[i].badge,
          title: navSpecs[i].title,
          description: navSpecs[i].description,
          icon: navSpecs[i].icon,
          accentColor: navSpecs[i].accent,
          targetKey: bottomNavKey,
          targetPadding: EdgeInsets.zero,
          borderRadius: 14,
          rectTransform: (r, pad) => _bottomNavSlotRect(r, pad, i, navSpecs.length),
          onBeforeShow: closeDrawer,
        ),
    ];
  }

  static List<AppTourStep> doctorSteps({
    required List<String> visibleTabLabels,
    required GlobalKey drawerButtonKey,
    required GlobalKey drawerHeaderKey,
    required GlobalKey drawerMenuKey,
    required GlobalKey bottomNavKey,
    required Future<void> Function() openDrawer,
    required Future<void> Function() closeDrawer,
  }) {
    final tabMetadata =
        <String, ({String title, String desc, IconData icon, Color? accent})>{
          'Home': (
            title: 'Home Tab',
            desc:
                "View today's clinical metrics, next consultation card, chairside shortcuts, and consultation timeline.",
            icon: Icons.home_rounded,
            accent: null,
          ),
          'Schedule': (
            title: 'Schedule Tab',
            desc:
                'Manage your daily appointments, update visit statuses, and jump directly to patient tooth charts.',
            icon: Icons.calendar_today_rounded,
            accent: AppTheme.tealAccent,
          ),
          'Patients': (
            title: 'Patients Tab',
            desc:
                'Browse patient profiles, review clinical histories, and open treatment plans.',
            icon: Icons.groups_rounded,
            accent: AppTheme.successColor,
          ),
          'Lab Cases': (
            title: 'Lab Cases Tab',
            desc:
                'Track crown, aligner, and prosthesis orders, lab shades, and delivery status.',
            icon: Icons.biotech_rounded,
            accent: AppTheme.tertiaryColor,
          ),
          'Profile': (
            title: 'Profile Tab',
            desc:
                'Update your doctor photo, qualification & personal details, 2FA security, and replay this tour.',
            icon: Icons.person_rounded,
            accent: AppTheme.warningColor,
          ),
        };

    return [
      ..._drawerTourSteps(
        roleBadge: 'Doctor',
        drawerButtonKey: drawerButtonKey,
        drawerHeaderKey: drawerHeaderKey,
        drawerMenuKey: drawerMenuKey,
        openDrawer: openDrawer,
        closeDrawer: closeDrawer,
        identitySummary:
            'Tap your profile card to update your doctor photo & details, or switch your active hospital branch.',
        identityHighlights: const [
          'Live doctor avatar & active clinic branch badge',
          'Replay this tour or sign out anytime from the drawer footer',
        ],
        menuTitle: 'Clinical & Earnings Drawer',
        menuDescription:
            'Access specialized clinical workflows and personal earnings right from the side deck.',
        menuHighlights: const [
          'Chairside: Clinical Timeline, Witte Scanner, Chair Queue & Vitals',
          'Practice: Flying Roster, Standby Waitlist, Tele-Dentistry & Sterilization',
          'Personal: Inter-Branch Referrals, My Payslip & My Earnings',
        ],
      ),
      for (var i = 0; i < visibleTabLabels.length; i++)
        () {
          final label = visibleTabLabels[i];
          final meta = tabMetadata[label] ??
              (
                title: '$label Tab',
                desc: 'Switch to the $label section from the bottom navbar.',
                icon: Icons.tab_rounded,
                accent: null,
              );
          return AppTourStep(
            id: 'doctor_nav_${label.toLowerCase().replaceAll(' ', '_')}',
            badge: 'NAVBAR · ${label.toUpperCase()}',
            title: meta.title,
            description: meta.desc,
            icon: meta.icon,
            accentColor: meta.accent,
            targetKey: bottomNavKey,
            targetPadding: EdgeInsets.zero,
            borderRadius: 14,
            rectTransform: (r, pad) =>
                _bottomNavSlotRect(r, pad, i, visibleTabLabels.length),
            onBeforeShow: closeDrawer,
          );
        }(),
    ];
  }

  static List<AppTourStep> staffSteps({
    required String categoryName,
    required List<({String label, String route})> visibleTabs,
    required GlobalKey drawerButtonKey,
    required GlobalKey drawerHeaderKey,
    required GlobalKey drawerMenuKey,
    required GlobalKey bottomNavKey,
    required Future<void> Function() openDrawer,
    required Future<void> Function() closeDrawer,
  }) {
    ({String title, String desc, IconData icon, Color? accent}) metaForRoute(
      String label,
      String route,
    ) {
      switch (route) {
        case AppConstants.staffDashboard:
          return (
            title: 'Home Tab',
            desc:
                'View your $categoryName metrics, quick workspace shortcuts, and live clinic operations timeline.',
            icon: Icons.home_rounded,
            accent: null,
          );
        case AppConstants.appointmentScreen:
          return (
            title: 'Visits Tab',
            desc:
                'Check scheduled visits, manage walk-ins, and keep the patient queue moving.',
            icon: Icons.calendar_today_rounded,
            accent: AppTheme.tealAccent,
          );
        case AppConstants.patientScreen:
          return (
            title: 'Patients Tab',
            desc:
                'Search patient records, view profile photos, and assist with patient onboarding.',
            icon: Icons.groups_rounded,
            accent: AppTheme.successColor,
          );
        case AppConstants.inquiryScreen:
          return (
            title: 'Inquiries Tab',
            desc: 'Triage walk-in and online clinic inquiries quickly.',
            icon: Icons.all_inbox_rounded,
            accent: AppTheme.warningColor,
          );
        case AppConstants.labCasesRoute:
          return (
            title: 'Lab Cases Tab',
            desc: 'Manage prosthesis orders, shade notes, and lab tracking.',
            icon: Icons.biotech_rounded,
            accent: AppTheme.tertiaryColor,
          );
        case AppConstants.sterilizationLogsRoute:
          return (
            title: 'Sterilize Tab',
            desc: 'Log autoclave cycles and sterilization compliance checks.',
            icon: Icons.cleaning_services_rounded,
            accent: AppTheme.successColor,
          );
        case AppConstants.pharmacyScreen:
          return (
            title: 'Pharmacy Tab',
            desc: 'Monitor dispensary stock, batches, and prescription refills.',
            icon: Icons.local_pharmacy_rounded,
            accent: AppTheme.tealAccent,
          );
        case AppConstants.inventoryScreen:
          return (
            title: 'Inventory Tab',
            desc: 'Track clinic consumables, stock alerts, and equipment levels.',
            icon: Icons.inventory_2_rounded,
            accent: AppTheme.warningColor,
          );
        case AppConstants.billings:
          return (
            title: 'Accounts Tab',
            desc: 'Review clinic billing, collections, and payment logs.',
            icon: Icons.account_balance_wallet_rounded,
            accent: AppTheme.successColor,
          );
        case AppConstants.auditLogsRoute:
          return (
            title: 'Audit Tab',
            desc: 'Inspect clinic activity trails and compliance logs.',
            icon: Icons.fact_check_rounded,
            accent: AppTheme.tertiaryColor,
          );
        case AppConstants.payslipRoute:
          return (
            title: 'Payslip Tab',
            desc: 'View and download your monthly salary statements.',
            icon: Icons.receipt_long_rounded,
            accent: AppTheme.successColor,
          );
        case AppConstants.profileSecurityRoute:
          return (
            title: 'Profile Tab',
            desc:
                'Edit your staff details & photo, manage security preferences, or replay this tour.',
            icon: Icons.person_rounded,
            accent: AppTheme.warningColor,
          );
        default:
          return (
            title: '$label Tab',
            desc: 'Open your permitted $label workflow directly from here.',
            icon: Icons.tab_rounded,
            accent: null,
          );
      }
    }

    return [
      ..._drawerTourSteps(
        roleBadge: categoryName,
        drawerButtonKey: drawerButtonKey,
        drawerHeaderKey: drawerHeaderKey,
        drawerMenuKey: drawerMenuKey,
        openDrawer: openDrawer,
        closeDrawer: closeDrawer,
        identitySummary:
            'Tap your profile card to update details or switch Active Branch across your hospital assignments.',
        identityHighlights: [
          'Scoped automatically to your $categoryName permissions',
          'App Tour replay & Sign Out pinned in drawer footer',
        ],
        menuTitle: 'Your Role-Permitted Modules',
        menuDescription:
            'Only the clinical, lab, pharmacy, inventory, or billing tools authorized for $categoryName appear in your menu deck.',
        menuHighlights: const [
          'Fast jump to any authorized department screen',
          'Includes direct My Payslip & Audit Logs access when permitted',
        ],
      ),
      if (visibleTabs.length >= 2)
        for (var i = 0; i < visibleTabs.length; i++)
          () {
            final tab = visibleTabs[i];
            final meta = metaForRoute(tab.label, tab.route);
            return AppTourStep(
              id: 'staff_nav_${i}_${tab.label.toLowerCase()}',
              badge: 'NAVBAR · ${tab.label.toUpperCase()}',
              title: meta.title,
              description: meta.desc,
              icon: meta.icon,
              accentColor: meta.accent,
              targetKey: bottomNavKey,
              targetPadding: EdgeInsets.zero,
              borderRadius: 14,
              rectTransform: (r, pad) =>
                  _bottomNavSlotRect(r, pad, i, visibleTabs.length),
              onBeforeShow: closeDrawer,
            );
          }(),
    ];
  }

  static List<AppTourStep> patientSteps({
    required bool hasMultipleFamilyMembers,
    required List<String> visibleTabLabels,
    required GlobalKey drawerButtonKey,
    required GlobalKey drawerHeaderKey,
    required GlobalKey drawerMenuKey,
    required GlobalKey bottomNavKey,
    required Future<void> Function() openDrawer,
    required Future<void> Function() closeDrawer,
  }) {
    final tabMetadata =
        <String, ({String title, String desc, IconData icon, Color? accent})>{
          'Home': (
            title: 'Home Tab',
            desc:
                'View your dental UHID, book appointments, check your next visit, and follow your visit timeline.',
            icon: Icons.home_rounded,
            accent: null,
          ),
          'Visits': (
            title: 'Visits Tab',
            desc:
                'Track upcoming and past dental appointments, statuses, and reschedule or book check-ups.',
            icon: Icons.event_available_rounded,
            accent: AppTheme.tealAccent,
          ),
          'Clinical': (
            title: 'Clinical Tab',
            desc:
                'Inspect your demographics, residential address, and emergency contact details.',
            icon: Icons.assignment_ind_rounded,
            accent: AppTheme.successColor,
          ),
          'Meds': (
            title: 'Meds Tab',
            desc:
                'Access active digital prescriptions, dosage instructions, and clinic medication history.',
            icon: Icons.medication_rounded,
            accent: AppTheme.tertiaryColor,
          ),
          'Profile': (
            title: 'Profile Tab',
            desc:
                'Update your profile photo, contact details & emergency info, manage 2FA, or replay this tour.',
            icon: Icons.person_rounded,
            accent: AppTheme.warningColor,
          ),
        };

    return [
      ..._drawerTourSteps(
        roleBadge: 'Patient',
        drawerButtonKey: drawerButtonKey,
        drawerHeaderKey: drawerHeaderKey,
        drawerMenuKey: drawerMenuKey,
        openDrawer: openDrawer,
        closeDrawer: closeDrawer,
        identitySummary: hasMultipleFamilyMembers
            ? 'Tap your avatar to view your profile, or switch Family Profile & Active Branch right from this card.'
            : 'Tap your profile card to update your photo and contact details, or switch clinic branches if connected.',
        identityHighlights: [
          if (hasMultipleFamilyMembers)
            'Switch between family members linked to your phone',
          'Access App Tour replay & Sign Out from the drawer footer',
        ],
        menuTitle: 'Care, Records & Benefits Deck',
        menuDescription:
            'Explore Tele-Dentistry recalls, Standby Waitlist, Medical History, DICOM X-Rays, Lab Cases, Payments & Loyalty.',
        menuHighlights: const [
          'Care & Visits: Book, Tele-Dentistry & Standby Waitlist',
          'Records: Medical History, Lab Cases & DICOM Scans',
          'Family & Benefits: Family Profiles, Payments, Memberships & Enquiry',
        ],
      ),
      for (var i = 0; i < visibleTabLabels.length; i++)
        () {
          final label = visibleTabLabels[i];
          final meta = tabMetadata[label] ??
              (
                title: '$label Tab',
                desc: 'Switch to $label from the bottom navigation bar.',
                icon: Icons.tab_rounded,
                accent: null,
              );
          return AppTourStep(
            id: 'patient_nav_${label.toLowerCase()}',
            badge: 'NAVBAR · ${label.toUpperCase()}',
            title: meta.title,
            description: meta.desc,
            icon: meta.icon,
            accentColor: meta.accent,
            targetKey: bottomNavKey,
            targetPadding: EdgeInsets.zero,
            borderRadius: 14,
            rectTransform: (r, pad) =>
                _bottomNavSlotRect(r, pad, i, visibleTabLabels.length),
            onBeforeShow: closeDrawer,
          );
        }(),
    ];
  }
}
