import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../constants/app_constants.dart';

class RoleBasedNavigation {
  static List<NavigationItem> getNavigationItemsForUser({
    required int roleId,
    int? staffCategoryId,
    bool isOwner = false,
    List<String>? rolePermissions,
    List<String>? staffPermissions,
    bool isAdminStaff = false,
  }) {
    final items = switch (roleId) {
      AppConstants.roleIdSuperAdmin => _getSuperAdminNavigation(),
      AppConstants.roleIdAdmin => _getAdminNavigation(),
      AppConstants.roleIdDoctor => _getDoctorNavigation(),
      AppConstants.roleIdStaff => _getStaffNavigation(),
      AppConstants.roleIdPatient => _getPatientNavigation(),
      _ => <NavigationItem>[],
    };

    if (![
      AppConstants.roleIdDoctor,
      AppConstants.roleIdStaff,
      AppConstants.roleIdPatient,
    ].contains(roleId)) {
      return items.where((item) => !item.ownerOnly || isOwner).toList();
    }

    final clinicPermissions = rolePermissions ?? const <String>[];
    final categoryPermissions = staffPermissions ?? const <String>[];
    return items.where((item) {
      if (item.ownerOnly && !isOwner) {
        return false;
      }
      final module = _moduleFor(item.route);
      if (module == null) return true;
      if (!clinicPermissions.contains('*') &&
          !clinicPermissions.contains(module)) {
        return false;
      }
      if (roleId == AppConstants.roleIdStaff &&
          !isAdminStaff &&
          !categoryPermissions.contains('*') &&
          !categoryPermissions.contains(module)) {
        return false;
      }
      return true;
    }).toList();
  }

  static String? _moduleFor(String route) {
    if (route == AppConstants.staffDashboard ||
        route == AppConstants.adminDashboard ||
        route == AppConstants.patientDashboard ||
        route == AppConstants.doctorDashboard) {
      return 'dashboard';
    }
    if (route == AppConstants.appointmentScreen ||
        route == AppConstants.patientBookAppointmentRoute) {
      return 'appointments';
    }
    if (route == AppConstants.inquiryScreen) return 'appointments';
    if (route == AppConstants.patientScreen ||
        route == AppConstants.patientFamilyRoute) {
      return 'patients';
    }
    if (route == AppConstants.doctorScreen) return 'doctors';
    if (route == AppConstants.staffScreen) return 'staff';
    if (route == AppConstants.labCasesRoute) return 'lab-cases';
    if (route == AppConstants.sterilizationLogsRoute) return 'sterilization';
    if (route == AppConstants.inventoryScreen) return 'inventory';
    if (route == AppConstants.pharmacyScreen) return 'pharmacy';
    if (route == AppConstants.billings) return 'accounts';
    if (route == AppConstants.payslipRoute) return 'accounts';
    if (route == AppConstants.auditLogsRoute) return 'reports';
    if (route == AppConstants.businessProfileRoute) return 'settings';
    if (route == AppConstants.patientHistoryRoute) return 'medical-records';
    if (route == AppConstants.patientDicomRoute) return 'dicom';
    if (route == AppConstants.hqCommandRoute) return 'hq-analytics';
    if (route == AppConstants.referralsRoute) return 'referrals';
    if (route == AppConstants.supplyChainRoute) return 'warehouses';
    if (route == AppConstants.membershipsRoute) return 'memberships';
    if (route == AppConstants.loyaltyWalletRoute) return 'loyalty';
    if (route == AppConstants.witteScannerRoute) return 'witte-scanner';
    return null;
  }

  // Legacy helper kept for compatibility
  static List<NavigationItem> getNavigationItems(String role) {
    switch (role) {
      case AppConstants.roleSuperAdmin:
        return _getSuperAdminNavigation();
      case AppConstants.roleDoctor:
        return _getDoctorNavigation();
      case AppConstants.rolePatient:
        return _getPatientNavigation();
      case AppConstants.roleAdmin:
        return _getAdminNavigation();
      case AppConstants.roleStaff:
        return _getStaffNavigation();
      default:
        return [];
    }
  }

  static List<NavigationItem> _getSuperAdminNavigation() {
    return [
      NavigationItem(
        title: 'SaaS Dashboard',
        icon: Icons.dashboard_rounded,
        route: AppConstants.superAdminDashboard,
      ),
      NavigationItem(
        title: 'Admin Notifications',
        icon: Icons.notifications_active_rounded,
        route: AppConstants.superAdminNotifications,
      ),
      NavigationItem(
        title: 'Audit Logs',
        icon: Icons.fact_check_rounded,
        route: AppConstants.auditLogsRoute,
      ),
      NavigationItem(
        title: 'Profile & Password',
        icon: Icons.manage_accounts_rounded,
        route: AppConstants.profileSecurityRoute,
      ),
    ];
  }

  static List<NavigationItem> _getAdminNavigation() {
    return [
      NavigationItem(
        title: 'dashboard'.tr,
        icon: Icons.dashboard_rounded,
        route: AppConstants.adminHomeScreen,
      ),
      NavigationItem(
        title: 'Clinical Timeline',
        icon: Icons.timeline_rounded,
        route: AppConstants.clinicalTimelineRoute,
      ),
      NavigationItem(
        title: 'AI Clinical Co-Pilot',
        icon: Icons.auto_awesome_rounded,
        route: AppConstants.witteCopilotRoute,
      ),
      NavigationItem(
        title: 'Witte Scanner',
        icon: Icons.radar_rounded,
        route: AppConstants.witteScannerRoute,
      ),
      NavigationItem(
        title: 'HQ Command',
        icon: Icons.hub_rounded,
        route: AppConstants.hqCommandRoute,
        ownerOnly: true,
      ),
      NavigationItem(
        title: 'Inter-Branch Referrals',
        icon: Icons.swap_horiz_rounded,
        route: AppConstants.referralsRoute,
      ),
      NavigationItem(
        title: 'Inquiries',
        icon: Icons.all_inbox_rounded,
        route: AppConstants.inquiryScreen,
      ),
      NavigationItem(
        title: 'Appointments',
        icon: Icons.calendar_today_rounded,
        route: AppConstants.appointmentScreen,
      ),
      NavigationItem(
        title: 'Chairside Queue',
        icon: Icons.queue_play_next_rounded,
        route: AppConstants.chairsideQueueRoute,
      ),
      NavigationItem(
        title: 'Vitals & Specialty',
        icon: Icons.monitor_heart_rounded,
        route: AppConstants.specialtyVitalsRoute,
      ),
      NavigationItem(
        title: 'Flying Roster & Shift',
        icon: Icons.fingerprint_rounded,
        route: AppConstants.flyingRosterRoute,
      ),
      NavigationItem(
        title: 'Standby Waitlist',
        icon: Icons.hourglass_top_rounded,
        route: AppConstants.waitlistRoute,
      ),
      NavigationItem(
        title: 'Tele-Dentistry',
        icon: Icons.videocam_rounded,
        route: AppConstants.teleDentistryRoute,
      ),
      NavigationItem(
        title: 'Vitals & Specialty',
        icon: Icons.monitor_heart_rounded,
        route: AppConstants.specialtyVitalsRoute,
      ),
      NavigationItem(
        title: 'Flying Roster & Shift',
        icon: Icons.fingerprint_rounded,
        route: AppConstants.flyingRosterRoute,
      ),
      NavigationItem(
        title: 'Patients',
        icon: Icons.group_rounded,
        route: AppConstants.patientScreen,
      ),
      NavigationItem(
        title: 'Doctors',
        icon: Icons.medical_services_rounded,
        route: AppConstants.doctorScreen,
      ),
      NavigationItem(
        title: 'Staff',
        icon: Icons.badge_rounded,
        route: AppConstants.staffScreen,
      ),
      NavigationItem(
        title: 'Lab Cases',
        icon: Icons.biotech_rounded,
        route: AppConstants.labCasesRoute,
      ),
      NavigationItem(
        title: 'Sterilization Logs',
        icon: Icons.cleaning_services_rounded,
        route: AppConstants.sterilizationLogsRoute,
      ),
      NavigationItem(
        title: 'Audit Logs',
        icon: Icons.fact_check_rounded,
        route: AppConstants.auditLogsRoute,
      ),
      NavigationItem(
        title: 'Inventory',
        icon: Icons.inventory_2_rounded,
        route: AppConstants.inventoryScreen,
      ),
      NavigationItem(
        title: 'Supply Chain & FEFO',
        icon: Icons.local_shipping_rounded,
        route: AppConstants.supplyChainRoute,
      ),
      NavigationItem(
        title: 'Pharmacy',
        icon: Icons.local_pharmacy_rounded,
        route: AppConstants.pharmacyScreen,
      ),
      NavigationItem(
        title: 'Memberships & Plans',
        icon: Icons.card_membership_rounded,
        route: AppConstants.membershipsRoute,
      ),
      NavigationItem(
        title: 'Loyalty & Refills',
        icon: Icons.loyalty_rounded,
        route: AppConstants.loyaltyWalletRoute,
      ),
      NavigationItem(
        title: 'Coding & Fee Books',
        icon: Icons.menu_book_rounded,
        route: AppConstants.codingFeeBooksRoute,
      ),
      NavigationItem(
        title: 'Accounts & Billing',
        icon: Icons.account_balance_wallet_rounded,
        route: AppConstants.billings,
      ),
      NavigationItem(
        title: 'Staff Payslips',
        icon: Icons.receipt_long_rounded,
        route: AppConstants.payslipRoute,
      ),
      NavigationItem(
        title: 'Business Profile',
        icon: Icons.business_rounded,
        route: AppConstants.businessProfileRoute,
      ),
      NavigationItem(
        title: 'Profile & Password',
        icon: Icons.manage_accounts_rounded,
        route: AppConstants.profileSecurityRoute,
      ),
    ];
  }

  static List<NavigationItem> _getDoctorNavigation() {
    return [
      NavigationItem(
        title: 'Home & Timeline',
        icon: Icons.home_rounded,
        route: AppConstants.doctorDashboard,
      ),
      NavigationItem(
        title: 'Clinical Timeline',
        icon: Icons.timeline_rounded,
        route: AppConstants.clinicalTimelineRoute,
      ),
      NavigationItem(
        title: 'AI Clinical Co-Pilot',
        icon: Icons.auto_awesome_rounded,
        route: AppConstants.witteCopilotRoute,
      ),
      NavigationItem(
        title: 'Witte Scanner',
        icon: Icons.radar_rounded,
        route: AppConstants.witteScannerRoute,
      ),
      NavigationItem(
        title: 'Chairside Queue',
        icon: Icons.queue_play_next_rounded,
        route: AppConstants.chairsideQueueRoute,
      ),
      NavigationItem(
        title: 'Vitals & Specialty',
        icon: Icons.monitor_heart_rounded,
        route: AppConstants.specialtyVitalsRoute,
      ),
      NavigationItem(
        title: 'Flying Roster & Shift',
        icon: Icons.fingerprint_rounded,
        route: AppConstants.flyingRosterRoute,
      ),
      NavigationItem(
        title: 'Standby Waitlist',
        icon: Icons.hourglass_top_rounded,
        route: AppConstants.waitlistRoute,
      ),
      NavigationItem(
        title: 'Tele-Dentistry',
        icon: Icons.videocam_rounded,
        route: AppConstants.teleDentistryRoute,
      ),
      NavigationItem(
        title: 'Vitals & Specialty',
        icon: Icons.monitor_heart_rounded,
        route: AppConstants.specialtyVitalsRoute,
      ),
      NavigationItem(
        title: 'Flying Roster & Shift',
        icon: Icons.fingerprint_rounded,
        route: AppConstants.flyingRosterRoute,
      ),
      NavigationItem(
        title: 'Sterilization Logs',
        icon: Icons.cleaning_services_rounded,
        route: AppConstants.sterilizationLogsRoute,
      ),
      NavigationItem(
        title: 'Inquiries',
        icon: Icons.all_inbox_rounded,
        route: AppConstants.inquiryScreen,
      ),
      NavigationItem(
        title: 'Inter-Branch Referrals',
        icon: Icons.swap_horiz_rounded,
        route: AppConstants.referralsRoute,
      ),
      NavigationItem(
        title: 'My Payslip',
        icon: Icons.receipt_long_rounded,
        route: AppConstants.payslipRoute,
      ),
      NavigationItem(
        title: 'Profile & Password',
        icon: Icons.manage_accounts_rounded,
        route: AppConstants.profileSecurityRoute,
      ),
    ];
  }

  static List<NavigationItem> _getStaffNavigation() {
    return <NavigationItem>[
      NavigationItem(
        title: 'dashboard'.tr,
        icon: Icons.dashboard_rounded,
        route: AppConstants.staffDashboard,
      ),
      NavigationItem(
        title: 'Clinical Timeline',
        icon: Icons.timeline_rounded,
        route: AppConstants.clinicalTimelineRoute,
      ),
      NavigationItem(
        title: 'AI Clinical Co-Pilot',
        icon: Icons.auto_awesome_rounded,
        route: AppConstants.witteCopilotRoute,
      ),
      NavigationItem(
        title: 'Witte Scanner',
        icon: Icons.radar_rounded,
        route: AppConstants.witteScannerRoute,
      ),
      NavigationItem(
        title: 'Inquiries',
        icon: Icons.all_inbox_rounded,
        route: AppConstants.inquiryScreen,
      ),
      NavigationItem(
        title: 'Appointments',
        icon: Icons.calendar_today_rounded,
        route: AppConstants.appointmentScreen,
      ),
      NavigationItem(
        title: 'Chairside Queue',
        icon: Icons.queue_play_next_rounded,
        route: AppConstants.chairsideQueueRoute,
      ),
      NavigationItem(
        title: 'Vitals & Specialty',
        icon: Icons.monitor_heart_rounded,
        route: AppConstants.specialtyVitalsRoute,
      ),
      NavigationItem(
        title: 'Flying Roster & Shift',
        icon: Icons.fingerprint_rounded,
        route: AppConstants.flyingRosterRoute,
      ),
      NavigationItem(
        title: 'Standby Waitlist',
        icon: Icons.hourglass_top_rounded,
        route: AppConstants.waitlistRoute,
      ),
      NavigationItem(
        title: 'Tele-Dentistry',
        icon: Icons.videocam_rounded,
        route: AppConstants.teleDentistryRoute,
      ),
      NavigationItem(
        title: 'Vitals & Specialty',
        icon: Icons.monitor_heart_rounded,
        route: AppConstants.specialtyVitalsRoute,
      ),
      NavigationItem(
        title: 'Flying Roster & Shift',
        icon: Icons.fingerprint_rounded,
        route: AppConstants.flyingRosterRoute,
      ),
      NavigationItem(
        title: 'Patients',
        icon: Icons.group_rounded,
        route: AppConstants.patientScreen,
      ),
      NavigationItem(
        title: 'Doctors',
        icon: Icons.medical_services_rounded,
        route: AppConstants.doctorScreen,
      ),
      NavigationItem(
        title: 'Staff',
        icon: Icons.badge_rounded,
        route: AppConstants.staffScreen,
      ),
      NavigationItem(
        title: 'Lab Cases',
        icon: Icons.biotech_rounded,
        route: AppConstants.labCasesRoute,
      ),
      NavigationItem(
        title: 'Inter-Branch Referrals',
        icon: Icons.swap_horiz_rounded,
        route: AppConstants.referralsRoute,
      ),
      NavigationItem(
        title: 'Sterilization Logs',
        icon: Icons.cleaning_services_rounded,
        route: AppConstants.sterilizationLogsRoute,
      ),
      NavigationItem(
        title: 'Inventory',
        icon: Icons.inventory_2_rounded,
        route: AppConstants.inventoryScreen,
      ),
      NavigationItem(
        title: 'Supply Chain & FEFO',
        icon: Icons.local_shipping_rounded,
        route: AppConstants.supplyChainRoute,
      ),
      NavigationItem(
        title: 'Pharmacy',
        icon: Icons.local_pharmacy_rounded,
        route: AppConstants.pharmacyScreen,
      ),
      NavigationItem(
        title: 'Memberships & Plans',
        icon: Icons.card_membership_rounded,
        route: AppConstants.membershipsRoute,
      ),
      NavigationItem(
        title: 'Loyalty & Refills',
        icon: Icons.loyalty_rounded,
        route: AppConstants.loyaltyWalletRoute,
      ),
      NavigationItem(
        title: 'Coding & Fee Books',
        icon: Icons.menu_book_rounded,
        route: AppConstants.codingFeeBooksRoute,
      ),
      NavigationItem(
        title: 'Accounts & Billing',
        icon: Icons.account_balance_wallet_rounded,
        route: AppConstants.billings,
      ),
      NavigationItem(
        title: 'Business Profile',
        icon: Icons.business_rounded,
        route: AppConstants.businessProfileRoute,
      ),
      NavigationItem(
        title: 'My Payslip',
        icon: Icons.receipt_long_rounded,
        route: AppConstants.payslipRoute,
      ),
      NavigationItem(
        title: 'Audit Logs',
        icon: Icons.fact_check_rounded,
        route: AppConstants.auditLogsRoute,
      ),
      NavigationItem(
        title: 'Profile & Password',
        icon: Icons.manage_accounts_rounded,
        route: AppConstants.profileSecurityRoute,
      ),
    ];
  }

  static List<NavigationItem> _getPatientNavigation() {
    return [
      NavigationItem(
        title: 'Home & Timeline',
        icon: Icons.home_rounded,
        route: AppConstants.patientDashboard,
      ),
      NavigationItem(
        title: 'AI Care Assistant',
        icon: Icons.auto_awesome_rounded,
        route: AppConstants.witteCopilotRoute,
      ),
      NavigationItem(
        title: 'Book Appointment',
        icon: Icons.calendar_month_rounded,
        route: AppConstants.patientBookAppointmentRoute,
      ),
      NavigationItem(
        title: 'Tele-Dentistry & Recalls',
        icon: Icons.videocam_rounded,
        route: AppConstants.teleDentistryRoute,
      ),
      NavigationItem(
        title: 'Standby Waitlist',
        icon: Icons.hourglass_top_rounded,
        route: AppConstants.waitlistRoute,
      ),
      NavigationItem(
        title: 'medical_history'.tr,
        icon: Icons.history_rounded,
        route: AppConstants.patientHistoryRoute,
      ),
      NavigationItem(
        title: 'Lab Cases',
        icon: Icons.biotech_rounded,
        route: AppConstants.labCasesRoute,
      ),
      NavigationItem(
        title: 'DICOM Scans',
        icon: Icons.image_search_rounded,
        route: AppConstants.patientDicomRoute,
      ),
      NavigationItem(
        title: 'Family Profiles',
        icon: Icons.family_restroom_rounded,
        route: AppConstants.patientFamilyRoute,
      ),
      NavigationItem(
        title: 'Memberships',
        icon: Icons.card_membership_rounded,
        route: AppConstants.membershipsRoute,
      ),
      NavigationItem(
        title: 'Loyalty & Refills',
        icon: Icons.loyalty_rounded,
        route: AppConstants.loyaltyWalletRoute,
      ),
      NavigationItem(
        title: 'Coding & Fee Books',
        icon: Icons.menu_book_rounded,
        route: AppConstants.codingFeeBooksRoute,
      ),
      NavigationItem(
        title: 'Clinic Enquiry',
        icon: Icons.support_agent_rounded,
        route: AppConstants.patientEnquiryRoute,
      ),
      NavigationItem(
        title: 'Profile & Security',
        icon: Icons.verified_user_rounded,
        route: AppConstants.profileSecurityRoute,
      ),
    ];
  }
}

class NavigationItem {
  NavigationItem({
    required this.title,
    required this.icon,
    required this.route,
    this.ownerOnly = false,
  });
  final String title;
  final IconData icon;
  final String route;
  final bool ownerOnly;
}
