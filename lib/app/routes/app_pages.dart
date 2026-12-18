import 'package:get/get.dart';
import 'package:witte_dental_pms/features/admin/presentation/pages/admin_home_screen.dart';
import 'package:witte_dental_pms/features/admin/presentation/pages/admin_settings_screen.dart';
import 'package:witte_dental_pms/features/admin/presentation/pages/appointment_list_management.dart';
import 'package:witte_dental_pms/features/admin/presentation/pages/appointment_screen.dart';
import 'package:witte_dental_pms/features/admin/presentation/pages/billings.dart';
import 'package:witte_dental_pms/features/admin/presentation/pages/doctor_list_management.dart';
import 'package:witte_dental_pms/features/admin/presentation/pages/doctor_screen.dart';
import 'package:witte_dental_pms/features/admin/presentation/pages/hospital_branches_screen.dart';
import 'package:witte_dental_pms/features/admin/presentation/pages/inquiries_screen.dart';
import 'package:witte_dental_pms/features/admin/presentation/pages/inquiry_list_management.dart';
import 'package:witte_dental_pms/features/admin/presentation/pages/inventory_list_management.dart';
import 'package:witte_dental_pms/features/admin/presentation/pages/inventory_screen.dart';
import 'package:witte_dental_pms/features/admin/presentation/pages/patient_list_management.dart';
import 'package:witte_dental_pms/features/admin/presentation/pages/patient_screen.dart';
import 'package:witte_dental_pms/features/admin/presentation/pages/pharmacy_list_management.dart';
import 'package:witte_dental_pms/features/admin/presentation/pages/pharmacy_screen.dart';
import 'package:witte_dental_pms/features/admin/presentation/pages/staff_list_management.dart';
import 'package:witte_dental_pms/features/admin/presentation/pages/staff_screen.dart';
import 'package:witte_dental_pms/features/patients/presentation/screens/patient_details_screen.dart';
import 'package:witte_dental_pms/features/patients/presentation/screens/patient_list_screen.dart';
import 'package:witte_dental_pms/features/staff/presentation/screens/staff_details_screen.dart';
import 'package:witte_dental_pms/features/staff/presentation/screens/staff_list_screen.dart';

import '../../core/constants/app_constants.dart';
import '../../core/middleware/auth_middleware.dart';
import '../../features/auth/presentation/pages/login_page.dart';
import '../../features/clinical_ops/presentation/pages/chairside_queue_screen.dart';
import '../../features/clinical_ops/presentation/pages/clinical_ops_screen.dart';
import '../../features/doctors/doctor_appointments_screen.dart';
import '../../features/doctors/doctor_dashboard.dart';
import '../../features/doctors/doctor_earnings_screen.dart';
import '../../features/notifications/presentation/pages/notifications_screen.dart';
import '../../features/onboarding/presentation/pages/onboarding_screen.dart';
import '../../features/patients/patient_book_appointment_screen.dart';
import '../../features/patients/patient_dashboard.dart';
import '../../features/patients/patient_my_details_screen.dart';
import '../../features/patients/patient_portal_screens.dart';
import '../../features/patients/clinic_messages_screen.dart';
import '../../features/patients/patient_visit_timeline_screen.dart';
import '../../features/payroll/payslip_screen.dart';
import '../../features/phase2/presentation/pages/coding_fee_books_screen.dart';
import '../../features/phase2/presentation/pages/flying_roster_screen.dart';
import '../../features/phase2/presentation/pages/hq_command_screen.dart';
import '../../features/phase2/presentation/pages/loyalty_membership_screen.dart';
import '../../features/phase2/presentation/pages/memberships_screen.dart';
import '../../features/phase2/presentation/pages/referrals_screen.dart';
import '../../features/phase2/presentation/pages/specialty_vitals_screen.dart';
import '../../features/phase2/presentation/pages/supply_chain_screen.dart';
import '../../features/phase2/presentation/pages/tele_dentistry_screen.dart';
import '../../features/phase2/presentation/pages/waitlist_screen.dart';
import '../../features/phase2/presentation/pages/witte_copilot_screen.dart';
import '../../features/phase2/presentation/pages/witte_scanner_screen.dart';
import '../../features/settings/business_profile_screen.dart';
import '../../features/settings/profile_security_screen.dart';
import '../../features/shared/screens/dedicated_timeline_screen.dart';
import '../../features/shared/widgets/admin_bottom_nav.dart';
import '../../features/splash/splash_page.dart';
import '../../features/staff/presentation/pages/staff_dashboard_screen.dart';
import '../../features/superadmin/presentation/pages/admin_notifications_screen.dart';
import '../../features/superadmin/presentation/pages/super_admin_dashboard_screen.dart';

class AppPages {
  static final _adminTabTransition = AdminTabRouteTransition();
  static const _adminTabTransitionDuration = Duration(milliseconds: 200);

  static final routes = [
    GetPage(name: AppConstants.splashRoute, page: () => const SplashPage()),
    GetPage(
      name: AppConstants.onboardingRoute,
      page: () => const OnboardingScreen(),
    ),
    GetPage(name: AppConstants.loginRoute, page: () => const LoginPage()),

    GetPage(
      name: AppConstants.notificationsRoute,
      page: () => const NotificationsScreen(),
      middlewares: [AuthMiddleware()],
    ),
    GetPage(
      name: AppConstants.profileSecurityRoute,
      page: () => const ProfileSecurityScreen(),
      middlewares: [AuthMiddleware()],
    ),
    GetPage(
      name: AppConstants.businessProfileRoute,
      page: () => const BusinessProfileScreen(),
      middlewares: [
        RoleMiddleware(
          allowedRoleIds: const [
            AppConstants.roleIdSuperAdmin,
            AppConstants.roleIdAdmin,
            AppConstants.roleIdStaff,
          ],
          staffCategories: const [AppConstants.staffCategoryAdmin],
        ),
      ],
    ),

    // Super Admin routes
    GetPage(
      name: AppConstants.superAdminDashboard,
      page: () => const SuperAdminDashboardScreen(),
      middlewares: [
        RoleMiddleware(allowedRoleIds: const [AppConstants.roleIdSuperAdmin]),
      ],
    ),
    GetPage(
      name: AppConstants.superAdminNotifications,
      page: () => const AdminNotificationsScreen(),
      middlewares: [
        RoleMiddleware(allowedRoleIds: const [AppConstants.roleIdSuperAdmin]),
      ],
    ),

    // Doctor routes
    GetPage(
      name: AppConstants.doctorDashboard,
      page: () => const DoctorDashboard(),
      middlewares: [
        RoleMiddleware(allowedRoleIds: const [AppConstants.roleIdDoctor]),
      ],
    ),
    GetPage(
      name: AppConstants.doctorAppointmentsRoute,
      page: () => const DoctorAppointmentsScreen(),
      middlewares: [
        RoleMiddleware(allowedRoleIds: const [AppConstants.roleIdDoctor]),
      ],
    ),
    GetPage(
      name: AppConstants.doctorEarningsRoute,
      page: () => const DoctorEarningsScreen(),
      middlewares: [
        RoleMiddleware(allowedRoleIds: const [AppConstants.roleIdDoctor]),
      ],
    ),

    // Staff routes
    GetPage(
      name: AppConstants.staffDashboard,
      page: () => const StaffDashboardScreen(),
      middlewares: [
        RoleMiddleware(allowedRoleIds: const [AppConstants.roleIdStaff]),
      ],
    ),
    GetPage(
      name: AppConstants.payslipRoute,
      page: () => const PayslipScreen(),
      middlewares: [
        RoleMiddleware(
          allowedRoleIds: const [
            AppConstants.roleIdSuperAdmin,
            AppConstants.roleIdAdmin,
            AppConstants.roleIdDoctor,
            AppConstants.roleIdStaff,
          ],
        ),
      ],
    ),

    // Patient routes
    GetPage(
      name: AppConstants.patientDashboard,
      page: () => const PatientDashboard(),
      middlewares: [
        RoleMiddleware(allowedRoleIds: const [AppConstants.roleIdPatient]),
      ],
    ),
    GetPage(
      name: AppConstants.patientDetailsRoute,
      page: () => const PatientMyDetailsScreen(),
      middlewares: [
        RoleMiddleware(allowedRoleIds: const [AppConstants.roleIdPatient]),
      ],
    ),
    GetPage(
      name: AppConstants.patientDicomRoute,
      page: () => const PatientMyDetailsScreen(initialTabIndex: 6),
      middlewares: [
        RoleMiddleware(allowedRoleIds: const [AppConstants.roleIdPatient]),
      ],
    ),
    GetPage(
      name: AppConstants.patientAppointmentsRoute,
      page: () => const PatientAppointmentsScreen(),
      middlewares: [
        RoleMiddleware(allowedRoleIds: const [AppConstants.roleIdPatient]),
      ],
    ),
    GetPage(
      name: AppConstants.patientBookAppointmentRoute,
      page: () => const PatientBookAppointmentScreen(),
      middlewares: [
        RoleMiddleware(allowedRoleIds: const [AppConstants.roleIdPatient]),
      ],
    ),
    GetPage(
      name: AppConstants.patientVisitTimelineRoute,
      page: () => const PatientVisitTimelineScreen(),
      middlewares: [
        RoleMiddleware(allowedRoleIds: const [AppConstants.roleIdPatient]),
      ],
    ),
    GetPage(
      name: AppConstants.patientPrescriptionsRoute,
      page: () => const PatientPrescriptionsScreen(),
      middlewares: [
        RoleMiddleware(allowedRoleIds: const [AppConstants.roleIdPatient]),
      ],
    ),
    GetPage(
      name: AppConstants.patientHistoryRoute,
      page: () => const PatientHistoryScreen(),
      middlewares: [
        RoleMiddleware(allowedRoleIds: const [AppConstants.roleIdPatient]),
      ],
    ),
    GetPage(
      name: AppConstants.patientPaymentsRoute,
      page: () => const PatientPaymentsScreen(),
      middlewares: [
        RoleMiddleware(allowedRoleIds: const [AppConstants.roleIdPatient]),
      ],
    ),
    GetPage(
      name: AppConstants.patientFamilyRoute,
      page: () => const PatientFamilyScreen(),
      middlewares: [
        RoleMiddleware(allowedRoleIds: const [AppConstants.roleIdPatient]),
      ],
    ),
    GetPage(
      name: AppConstants.patientEnquiryRoute,
      page: () => const PatientEnquiryScreen(),
      middlewares: [
        RoleMiddleware(allowedRoleIds: const [AppConstants.roleIdPatient]),
      ],
    ),

    // Clinical Operations routes
    GetPage(
      name: AppConstants.labCasesRoute,
      page: () => const ClinicalOpsScreen(module: 'lab_cases'),
      middlewares: [
        RoleMiddleware(
          allowedRoleIds: const [
            AppConstants.roleIdSuperAdmin,
            AppConstants.roleIdAdmin,
            AppConstants.roleIdDoctor,
            AppConstants.roleIdStaff,
            AppConstants.roleIdPatient,
          ],
          staffCategories: const [
            AppConstants.staffCategoryAdmin,
            AppConstants.staffCategoryClinicalAssistant,
            AppConstants.staffCategoryLaboratory,
          ],
        ),
      ],
    ),
    GetPage(
      name: AppConstants.sterilizationLogsRoute,
      page: () => const ClinicalOpsScreen(module: 'sterilization_logs'),
      middlewares: [
        RoleMiddleware(
          allowedRoleIds: const [
            AppConstants.roleIdSuperAdmin,
            AppConstants.roleIdAdmin,
            AppConstants.roleIdDoctor,
            AppConstants.roleIdStaff,
          ],
          staffCategories: const [
            AppConstants.staffCategoryAdmin,
            AppConstants.staffCategoryClinicalAssistant,
            AppConstants.staffCategoryLaboratory,
            AppConstants.staffCategoryRadiology,
          ],
        ),
      ],
    ),
    GetPage(
      name: AppConstants.auditLogsRoute,
      page: () => const ClinicalOpsScreen(module: 'audit_logs'),
      middlewares: [
        RoleMiddleware(
          allowedRoleIds: const [
            AppConstants.roleIdSuperAdmin,
            AppConstants.roleIdAdmin,
            AppConstants.roleIdStaff,
          ],
          staffCategories: const [
            AppConstants.staffCategoryAdmin,
            AppConstants.staffCategoryClinicalAssistant,
            AppConstants.staffCategoryLaboratory,
            AppConstants.staffCategoryRadiology,
            AppConstants.staffCategoryPharmacist,
            AppConstants.staffCategoryAuditor,
            AppConstants.staffCategoryMaid,
          ],
        ),
      ],
    ),

    // Admin & Operations routes (shared with permitted staff categories per RBAC)
    GetPage(
      name: AppConstants.adminHomeScreen,
      page: () => const AdminHomeScreen(),
      customTransition: _adminTabTransition,
      transitionDuration: _adminTabTransitionDuration,
      middlewares: [
        RoleMiddleware(
          allowedRoleIds: const [
            AppConstants.roleIdSuperAdmin,
            AppConstants.roleIdAdmin,
            AppConstants.roleIdStaff,
          ],
          staffCategories: const [AppConstants.staffCategoryAdmin],
        ),
      ],
    ),
    GetPage(
      name: AppConstants.adminDashboard,
      page: AdminHomeScreen.new,
      customTransition: _adminTabTransition,
      transitionDuration: _adminTabTransitionDuration,
      middlewares: [
        RoleMiddleware(
          allowedRoleIds: const [
            AppConstants.roleIdSuperAdmin,
            AppConstants.roleIdAdmin,
            AppConstants.roleIdStaff,
          ],
          staffCategories: const [AppConstants.staffCategoryAdmin],
        ),
      ],
    ),
    GetPage(
      name: AppConstants.hospitalsListRoute,
      page: () => const HospitalBranchesScreen(),
      middlewares: [
        RoleMiddleware(
          allowedRoleIds: const [
            AppConstants.roleIdSuperAdmin,
            AppConstants.roleIdAdmin,
            AppConstants.roleIdStaff,
          ],
          staffCategories: const [AppConstants.staffCategoryAdmin],
        ),
      ],
    ),
    GetPage(
      name: AppConstants.adminSettingsRoute,
      page: () => const AdminSettingsScreen(),
      customTransition: _adminTabTransition,
      transitionDuration: _adminTabTransitionDuration,
      middlewares: [
        RoleMiddleware(
          allowedRoleIds: const [
            AppConstants.roleIdSuperAdmin,
            AppConstants.roleIdAdmin,
            AppConstants.roleIdStaff,
          ],
          staffCategories: const [AppConstants.staffCategoryAdmin],
        ),
      ],
    ),
    GetPage(
      name: AppConstants.inquiryScreen,
      page: () => const InquiryScreen(),
      middlewares: [
        RoleMiddleware(
          allowedRoleIds: const [
            AppConstants.roleIdSuperAdmin,
            AppConstants.roleIdAdmin,
            AppConstants.roleIdDoctor,
            AppConstants.roleIdStaff,
          ],
          staffCategories: const [
            AppConstants.staffCategoryAdmin,
            AppConstants.staffCategoryClinicalAssistant,
          ],
        ),
      ],
    ),
    GetPage(
      name: AppConstants.inquiryListManagement,
      page: () => const InquirylistManagement(),
      middlewares: [
        RoleMiddleware(
          allowedRoleIds: const [
            AppConstants.roleIdSuperAdmin,
            AppConstants.roleIdAdmin,
            AppConstants.roleIdDoctor,
            AppConstants.roleIdStaff,
          ],
          staffCategories: const [
            AppConstants.staffCategoryAdmin,
            AppConstants.staffCategoryClinicalAssistant,
          ],
        ),
      ],
    ),
    GetPage(
      name: AppConstants.appointmentScreen,
      page: () => const AppointmentScreen(),
      customTransition: _adminTabTransition,
      transitionDuration: _adminTabTransitionDuration,
      middlewares: [
        RoleMiddleware(
          allowedRoleIds: const [
            AppConstants.roleIdSuperAdmin,
            AppConstants.roleIdAdmin,
            AppConstants.roleIdDoctor,
            AppConstants.roleIdStaff,
          ],
          staffCategories: const [
            AppConstants.staffCategoryAdmin,
            AppConstants.staffCategoryClinicalAssistant,
          ],
        ),
      ],
    ),
    GetPage(
      name: AppConstants.appointmentListManagement,
      page: () => const AppointmentlistManagement(),
      middlewares: [
        RoleMiddleware(
          allowedRoleIds: const [
            AppConstants.roleIdSuperAdmin,
            AppConstants.roleIdAdmin,
            AppConstants.roleIdDoctor,
            AppConstants.roleIdStaff,
          ],
          staffCategories: const [
            AppConstants.staffCategoryAdmin,
            AppConstants.staffCategoryClinicalAssistant,
          ],
        ),
      ],
    ),
    GetPage(
      name: AppConstants.patientScreen,
      page: () => const PatientScreen(),
      customTransition: _adminTabTransition,
      transitionDuration: _adminTabTransitionDuration,
      middlewares: [
        RoleMiddleware(
          allowedRoleIds: const [
            AppConstants.roleIdSuperAdmin,
            AppConstants.roleIdAdmin,
            AppConstants.roleIdDoctor,
            AppConstants.roleIdStaff,
          ],
          staffCategories: const [
            AppConstants.staffCategoryAdmin,
            AppConstants.staffCategoryClinicalAssistant,
            AppConstants.staffCategoryLaboratory,
            AppConstants.staffCategoryRadiology,
            AppConstants.staffCategoryPharmacist,
          ],
        ),
      ],
    ),
    GetPage(
      name: AppConstants.patientListManagement,
      page: () => const PatientlistManagement(),
      middlewares: [
        RoleMiddleware(
          allowedRoleIds: const [
            AppConstants.roleIdSuperAdmin,
            AppConstants.roleIdAdmin,
            AppConstants.roleIdDoctor,
            AppConstants.roleIdStaff,
          ],
          staffCategories: const [
            AppConstants.staffCategoryAdmin,
            AppConstants.staffCategoryClinicalAssistant,
            AppConstants.staffCategoryLaboratory,
            AppConstants.staffCategoryRadiology,
            AppConstants.staffCategoryPharmacist,
          ],
        ),
      ],
    ),
    GetPage(
      name: AppConstants.doctorScreen,
      page: () => const DoctorScreen(),
      middlewares: [
        RoleMiddleware(
          allowedRoleIds: const [
            AppConstants.roleIdSuperAdmin,
            AppConstants.roleIdAdmin,
            AppConstants.roleIdStaff,
          ],
          staffCategories: const [AppConstants.staffCategoryAdmin],
        ),
      ],
    ),
    GetPage(
      name: AppConstants.doctorListManagement,
      page: () => const DoctorlistManagement(),
      middlewares: [
        RoleMiddleware(
          allowedRoleIds: const [
            AppConstants.roleIdSuperAdmin,
            AppConstants.roleIdAdmin,
            AppConstants.roleIdStaff,
          ],
          staffCategories: const [AppConstants.staffCategoryAdmin],
        ),
      ],
    ),
    GetPage(
      name: AppConstants.staffScreen,
      page: () => const StaffScreen(),
      middlewares: [
        RoleMiddleware(
          allowedRoleIds: const [
            AppConstants.roleIdSuperAdmin,
            AppConstants.roleIdAdmin,
            AppConstants.roleIdStaff,
          ],
          staffCategories: const [AppConstants.staffCategoryAdmin],
        ),
      ],
    ),
    GetPage(
      name: AppConstants.staffListManagement,
      page: () => const StafflistManagement(),
      middlewares: [
        RoleMiddleware(
          allowedRoleIds: const [
            AppConstants.roleIdSuperAdmin,
            AppConstants.roleIdAdmin,
            AppConstants.roleIdStaff,
          ],
          staffCategories: const [AppConstants.staffCategoryAdmin],
        ),
      ],
    ),
    GetPage(
      name: AppConstants.inventoryScreen,
      page: () => const InventoryScreen(),
      middlewares: [
        RoleMiddleware(
          allowedRoleIds: const [
            AppConstants.roleIdSuperAdmin,
            AppConstants.roleIdAdmin,
            AppConstants.roleIdStaff,
          ],
          staffCategories: const [
            AppConstants.staffCategoryAdmin,
            AppConstants.staffCategoryLaboratory,
            AppConstants.staffCategoryRadiology,
            AppConstants.staffCategoryPharmacist,
          ],
        ),
      ],
    ),
    GetPage(
      name: AppConstants.inventoryListManagement,
      page: () => const InventorylistManagement(),
      middlewares: [
        RoleMiddleware(
          allowedRoleIds: const [
            AppConstants.roleIdSuperAdmin,
            AppConstants.roleIdAdmin,
            AppConstants.roleIdStaff,
          ],
          staffCategories: const [
            AppConstants.staffCategoryAdmin,
            AppConstants.staffCategoryLaboratory,
            AppConstants.staffCategoryRadiology,
            AppConstants.staffCategoryPharmacist,
          ],
        ),
      ],
    ),
    GetPage(
      name: AppConstants.pharmacyScreen,
      page: () => const PharmacyScreen(),
      middlewares: [
        RoleMiddleware(
          allowedRoleIds: const [
            AppConstants.roleIdSuperAdmin,
            AppConstants.roleIdAdmin,
            AppConstants.roleIdStaff,
          ],
          staffCategories: const [
            AppConstants.staffCategoryAdmin,
            AppConstants.staffCategoryPharmacist,
          ],
        ),
      ],
    ),
    GetPage(
      name: AppConstants.pharmacyListManagement,
      page: () => const PharmacylistManagement(),
      middlewares: [
        RoleMiddleware(
          allowedRoleIds: const [
            AppConstants.roleIdSuperAdmin,
            AppConstants.roleIdAdmin,
            AppConstants.roleIdStaff,
          ],
          staffCategories: const [
            AppConstants.staffCategoryAdmin,
            AppConstants.staffCategoryPharmacist,
          ],
        ),
      ],
    ),
    GetPage(
      name: '/patient-list',
      page: () => const PatientListScreen(),
      middlewares: [
        RoleMiddleware(
          allowedRoleIds: const [
            AppConstants.roleIdSuperAdmin,
            AppConstants.roleIdAdmin,
            AppConstants.roleIdDoctor,
            AppConstants.roleIdStaff,
          ],
          staffCategories: const [
            AppConstants.staffCategoryAdmin,
            AppConstants.staffCategoryClinicalAssistant,
            AppConstants.staffCategoryLaboratory,
            AppConstants.staffCategoryRadiology,
            AppConstants.staffCategoryPharmacist,
          ],
        ),
      ],
    ),
    GetPage(
      name: '/patient-details',
      page: () => const PatientDetailsScreen(),
      middlewares: [
        RoleMiddleware(
          allowedRoleIds: const [
            AppConstants.roleIdSuperAdmin,
            AppConstants.roleIdAdmin,
            AppConstants.roleIdDoctor,
            AppConstants.roleIdStaff,
          ],
          staffCategories: const [
            AppConstants.staffCategoryAdmin,
            AppConstants.staffCategoryClinicalAssistant,
            AppConstants.staffCategoryLaboratory,
            AppConstants.staffCategoryRadiology,
            AppConstants.staffCategoryPharmacist,
          ],
        ),
      ],
    ),
    GetPage(
      name: '/staff-list',
      page: () => const StaffListScreen(),
      middlewares: [
        RoleMiddleware(
          allowedRoleIds: const [
            AppConstants.roleIdSuperAdmin,
            AppConstants.roleIdAdmin,
            AppConstants.roleIdStaff,
          ],
          staffCategories: const [AppConstants.staffCategoryAdmin],
        ),
      ],
    ),
    GetPage(
      name: '/staff-details',
      page: () => const StaffDetailsScreen(),
      middlewares: [
        RoleMiddleware(
          allowedRoleIds: const [
            AppConstants.roleIdSuperAdmin,
            AppConstants.roleIdAdmin,
            AppConstants.roleIdStaff,
          ],
          staffCategories: const [AppConstants.staffCategoryAdmin],
        ),
      ],
    ),
    GetPage(
      name: AppConstants.billings,
      page: () => const BillingScreen(),
      customTransition: _adminTabTransition,
      transitionDuration: _adminTabTransitionDuration,
      middlewares: [
        RoleMiddleware(
          allowedRoleIds: const [
            AppConstants.roleIdSuperAdmin,
            AppConstants.roleIdAdmin,
            AppConstants.roleIdStaff,
          ],
          staffCategories: const [
            AppConstants.staffCategoryAdmin,
            AppConstants.staffCategoryAuditor,
          ],
        ),
      ],
    ),
    GetPage(
      name: AppConstants.chairsideQueueRoute,
      page: () => const ChairsideQueueScreen(),
      middlewares: [
        RoleMiddleware(
          allowedRoleIds: const [
            AppConstants.roleIdSuperAdmin,
            AppConstants.roleIdAdmin,
            AppConstants.roleIdDoctor,
            AppConstants.roleIdStaff,
          ],
          staffCategories: const [
            AppConstants.staffCategoryAdmin,
            AppConstants.staffCategoryClinicalAssistant,
            AppConstants.staffCategoryLaboratory,
            AppConstants.staffCategoryRadiology,
            AppConstants.staffCategoryPharmacist,
          ],
        ),
      ],
    ),
    GetPage(
      name: AppConstants.hqCommandRoute,
      page: () => const HqCommandScreen(),
      middlewares: [
        RoleMiddleware(
          allowedRoleIds: const [
            AppConstants.roleIdSuperAdmin,
            AppConstants.roleIdAdmin,
            AppConstants.roleIdStaff,
          ],
          staffCategories: const [AppConstants.staffCategoryAdmin],
        ),
      ],
    ),
    GetPage(
      name: AppConstants.referralsRoute,
      page: () => const ReferralsScreen(),
      middlewares: [
        RoleMiddleware(
          allowedRoleIds: const [
            AppConstants.roleIdSuperAdmin,
            AppConstants.roleIdAdmin,
            AppConstants.roleIdDoctor,
            AppConstants.roleIdStaff,
          ],
          staffCategories: const [
            AppConstants.staffCategoryAdmin,
            AppConstants.staffCategoryClinicalAssistant,
          ],
        ),
      ],
    ),
    GetPage(
      name: AppConstants.supplyChainRoute,
      page: () => const SupplyChainScreen(),
      middlewares: [
        RoleMiddleware(
          allowedRoleIds: const [
            AppConstants.roleIdSuperAdmin,
            AppConstants.roleIdAdmin,
            AppConstants.roleIdStaff,
          ],
          staffCategories: const [
            AppConstants.staffCategoryAdmin,
            AppConstants.staffCategoryLaboratory,
            AppConstants.staffCategoryRadiology,
            AppConstants.staffCategoryPharmacist,
          ],
        ),
      ],
    ),
    GetPage(
      name: AppConstants.membershipsRoute,
      page: () => const MembershipsScreen(),
      middlewares: [
        RoleMiddleware(
          allowedRoleIds: const [
            AppConstants.roleIdSuperAdmin,
            AppConstants.roleIdAdmin,
            AppConstants.roleIdDoctor,
            AppConstants.roleIdStaff,
            AppConstants.roleIdPatient,
          ],
        ),
      ],
    ),
    GetPage(
      name: AppConstants.loyaltyWalletRoute,
      page: () => const LoyaltyMembershipScreen(),
      middlewares: [
        RoleMiddleware(
          allowedRoleIds: const [
            AppConstants.roleIdSuperAdmin,
            AppConstants.roleIdAdmin,
            AppConstants.roleIdStaff,
            AppConstants.roleIdPatient,
          ],
        ),
      ],
    ),
    GetPage(
      name: AppConstants.codingFeeBooksRoute,
      page: () => const CodingFeeBooksScreen(),
      middlewares: [
        RoleMiddleware(
          allowedRoleIds: const [
            AppConstants.roleIdSuperAdmin,
            AppConstants.roleIdAdmin,
            AppConstants.roleIdDoctor,
            AppConstants.roleIdStaff,
          ],
          staffCategories: const [
            AppConstants.staffCategoryAdmin,
            AppConstants.staffCategoryClinicalAssistant,
            AppConstants.staffCategoryAuditor,
          ],
        ),
      ],
    ),
    GetPage(
      name: AppConstants.teleDentistryRoute,
      page: () => const TeleDentistryScreen(),
      middlewares: [
        RoleMiddleware(
          allowedRoleIds: const [
            AppConstants.roleIdSuperAdmin,
            AppConstants.roleIdAdmin,
            AppConstants.roleIdDoctor,
            AppConstants.roleIdStaff,
            AppConstants.roleIdPatient,
          ],
        ),
      ],
    ),
    GetPage(
      name: AppConstants.waitlistRoute,
      page: () => const WaitlistScreen(),
      middlewares: [
        RoleMiddleware(
          allowedRoleIds: const [
            AppConstants.roleIdSuperAdmin,
            AppConstants.roleIdAdmin,
            AppConstants.roleIdDoctor,
            AppConstants.roleIdStaff,
            AppConstants.roleIdPatient,
          ],
        ),
      ],
    ),
    GetPage(
      name: AppConstants.specialtyVitalsRoute,
      page: () => const SpecialtyVitalsScreen(),
      middlewares: [
        RoleMiddleware(
          allowedRoleIds: const [
            AppConstants.roleIdSuperAdmin,
            AppConstants.roleIdAdmin,
            AppConstants.roleIdDoctor,
            AppConstants.roleIdStaff,
          ],
          staffCategories: const [
            AppConstants.staffCategoryAdmin,
            AppConstants.staffCategoryClinicalAssistant,
          ],
        ),
      ],
    ),
    GetPage(
      name: AppConstants.flyingRosterRoute,
      page: () => const FlyingRosterScreen(),
      middlewares: [
        RoleMiddleware(
          allowedRoleIds: const [
            AppConstants.roleIdSuperAdmin,
            AppConstants.roleIdAdmin,
            AppConstants.roleIdDoctor,
            AppConstants.roleIdStaff,
          ],
        ),
      ],
    ),
    GetPage(
      name: AppConstants.witteCopilotRoute,
      page: () => const WitteCopilotScreen(),
      middlewares: [
        RoleMiddleware(
          allowedRoleIds: const [
            AppConstants.roleIdSuperAdmin,
            AppConstants.roleIdAdmin,
            AppConstants.roleIdDoctor,
            AppConstants.roleIdStaff,
            AppConstants.roleIdPatient,
          ],
        ),
      ],
    ),
    GetPage(
      name: AppConstants.witteScannerRoute,
      page: () => const WitteScannerScreen(),
      middlewares: [
        RoleMiddleware(
          allowedRoleIds: const [
            AppConstants.roleIdSuperAdmin,
            AppConstants.roleIdAdmin,
            AppConstants.roleIdDoctor,
            AppConstants.roleIdStaff,
          ],
        ),
      ],
    ),
    GetPage(
      name: AppConstants.clinicMessagesRoute,
      page: () => const ClinicMessagesScreen(),
      middlewares: [
        RoleMiddleware(
          allowedRoleIds: const [
            AppConstants.roleIdSuperAdmin,
            AppConstants.roleIdAdmin,
            AppConstants.roleIdDoctor,
            AppConstants.roleIdStaff,
            AppConstants.roleIdPatient,
          ],
        ),
      ],
    ),
    GetPage(
      name: AppConstants.clinicalTimelineRoute,
      page: () => const DedicatedTimelineScreen(),
      middlewares: [
        RoleMiddleware(
          allowedRoleIds: const [
            AppConstants.roleIdSuperAdmin,
            AppConstants.roleIdAdmin,
            AppConstants.roleIdDoctor,
            AppConstants.roleIdStaff,
          ],
        ),
      ],
    ),
  ];
}
