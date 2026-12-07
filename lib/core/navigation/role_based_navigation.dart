import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../constants/app_constants.dart';

class RoleBasedNavigation {
  static List<NavigationItem> getNavigationItemsForUser({
    required int roleId,
    int? staffCategoryId,
    bool isOwner = false,
  }) {
    switch (roleId) {
      case AppConstants.roleIdSuperAdmin:
        return _getSuperAdminNavigation();
      case AppConstants.roleIdAdmin:
        return _getAdminNavigation();
      case AppConstants.roleIdDoctor:
        return _getDoctorNavigation();
      case AppConstants.roleIdStaff:
        return _getStaffNavigation(staffCategoryId);
      case AppConstants.roleIdPatient:
        return _getPatientNavigation();
      default:
        return [];
    }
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
        return _getStaffNavigation(null);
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
        title: 'Pharmacy',
        icon: Icons.local_pharmacy_rounded,
        route: AppConstants.pharmacyScreen,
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
        title: 'dashboard'.tr,
        icon: Icons.dashboard_rounded,
        route: AppConstants.doctorDashboard,
      ),
      NavigationItem(
        title: 'appointments'.tr,
        icon: Icons.calendar_today_rounded,
        route: AppConstants.doctorAppointmentsRoute,
      ),
      NavigationItem(
        title: 'patients'.tr,
        icon: Icons.people_rounded,
        route: AppConstants.patientScreen,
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
        title: 'Inquiries',
        icon: Icons.all_inbox_rounded,
        route: AppConstants.inquiryScreen,
      ),
      NavigationItem(
        title: 'My Earnings',
        icon: Icons.monetization_on_rounded,
        route: AppConstants.doctorEarningsRoute,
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

  static List<NavigationItem> _getStaffNavigation(int? staffCategoryId) {
    final items = <NavigationItem>[
      NavigationItem(
        title: 'dashboard'.tr,
        icon: Icons.dashboard_rounded,
        route: AppConstants.staffDashboard,
      ),
    ];

    bool allow(List<int> categories) =>
        staffCategoryId != null && categories.contains(staffCategoryId);

    if (allow([1, 2])) {
      items.add(
        NavigationItem(
          title: 'Inquiries',
          icon: Icons.all_inbox_rounded,
          route: AppConstants.inquiryScreen,
        ),
      );
      items.add(
        NavigationItem(
          title: 'Appointments',
          icon: Icons.calendar_today_rounded,
          route: AppConstants.appointmentScreen,
        ),
      );
    }

    if (allow([1, 2, 3, 4, 5])) {
      items.add(
        NavigationItem(
          title: 'Patients',
          icon: Icons.group_rounded,
          route: AppConstants.patientScreen,
        ),
      );
    }

    if (allow([1])) {
      items.addAll([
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
      ]);
    }

    if (allow([1, 2, 3])) {
      items.add(
        NavigationItem(
          title: 'Lab Cases',
          icon: Icons.biotech_rounded,
          route: AppConstants.labCasesRoute,
        ),
      );
    }

    if (allow([1, 2, 3, 4])) {
      items.add(
        NavigationItem(
          title: 'Sterilization Logs',
          icon: Icons.cleaning_services_rounded,
          route: AppConstants.sterilizationLogsRoute,
        ),
      );
    }

    if (allow([1, 3, 4, 5])) {
      items.add(
        NavigationItem(
          title: 'Inventory',
          icon: Icons.inventory_2_rounded,
          route: AppConstants.inventoryScreen,
        ),
      );
    }

    if (allow([1, 5])) {
      items.add(
        NavigationItem(
          title: 'Pharmacy',
          icon: Icons.local_pharmacy_rounded,
          route: AppConstants.pharmacyScreen,
        ),
      );
    }

    if (allow([1, 6])) {
      items.add(
        NavigationItem(
          title: 'Accounts & Billing',
          icon: Icons.account_balance_wallet_rounded,
          route: AppConstants.billings,
        ),
      );
    }

    if (allow([1])) {
      items.add(
        NavigationItem(
          title: 'Business Profile',
          icon: Icons.business_rounded,
          route: AppConstants.businessProfileRoute,
        ),
      );
    }

    items.addAll([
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
    ]);

    return items;
  }

  static List<NavigationItem> _getPatientNavigation() {
    return [
      NavigationItem(
        title: 'Home Dashboard',
        icon: Icons.dashboard_rounded,
        route: AppConstants.patientDashboard,
      ),
      NavigationItem(
        title: 'Book Appointment',
        icon: Icons.calendar_month_rounded,
        route: AppConstants.patientBookAppointmentRoute,
      ),
      NavigationItem(
        title: 'appointments'.tr,
        icon: Icons.event_available_rounded,
        route: AppConstants.patientAppointmentsRoute,
      ),
      NavigationItem(
        title: 'My Clinical Record',
        icon: Icons.assignment_ind_rounded,
        route: AppConstants.patientDetailsRoute,
      ),
      NavigationItem(
        title: 'prescriptions'.tr,
        icon: Icons.medication_rounded,
        route: AppConstants.patientPrescriptionsRoute,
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
        title: 'Payments & Bills',
        icon: Icons.payment_rounded,
        route: AppConstants.patientPaymentsRoute,
      ),
      NavigationItem(
        title: 'Family Profiles',
        icon: Icons.family_restroom_rounded,
        route: AppConstants.patientFamilyRoute,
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
  });
  final String title;
  final IconData icon;
  final String route;
}
