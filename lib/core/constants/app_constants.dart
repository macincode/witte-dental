class AppConstants {
  // App Info
  static const String appName = 'WITTE';
  static const String appVersion = '1.0.1';

  // User Roles (matching API role_id values)
  static const int roleIdSuperAdmin = 1;
  static const int roleIdAdmin = 2;
  static const int roleIdDoctor = 3;
  static const int roleIdStaff = 4;
  static const int roleIdPatient = 5;

  // Staff Categories (matching API staff_category_id values)
  static const int staffCategoryAdmin = 1;
  static const int staffCategoryClinicalAssistant = 2;
  static const int staffCategoryLaboratory = 3;
  static const int staffCategoryRadiology = 4;
  static const int staffCategoryPharmacist = 5;
  static const int staffCategoryAuditor = 6;
  static const int staffCategoryMaid = 7;

  static const String roleSuperAdmin = 'superadmin'; // role_id: 1
  static const String roleAdmin = 'admin'; // role_id: 2
  static const String roleDoctor = 'doctor'; // role_id: 3
  static const String roleStaff = 'staff'; // role_id: 4
  static const String rolePatient = 'patient'; // role_id: 5

  // Routes
  static const String splashRoute = '/splash';
  static const String onboardingRoute = '/onboarding';
  static const String loginRoute = '/login';
  static const String notificationsRoute = '/notifications';
  static const String profileSecurityRoute = '/profile-security';
  static const String businessProfileRoute = '/business-profile';

  // Super Admin Routes
  static const String superAdminDashboard = '/superadmin';
  static const String superAdminNotifications = '/superadmin/notifications';

  // Doctor Routes
  static const String doctorDashboard = '/doctor';
  static const String doctorPatientsRoute = '/doctor/patients';
  static const String doctorAppointmentsRoute = '/doctor/appointments';
  static const String doctorPrescriptionsRoute = '/doctor/prescriptions';
  static const String doctorEarningsRoute = '/doctor/earnings';

  // Staff Routes
  static const String staffDashboard = '/staff';
  static const String payslipRoute = '/payslip';

  // Patient Routes
  static const String patientDashboard = '/patient';
  static const String patientDetailsRoute = '/patient/details';
  static const String patientDicomRoute = '/patient/dicom';
  static const String patientAppointmentsRoute = '/patient/appointments';
  static const String patientBookAppointmentRoute =
      '/patient/appointments/book';
  static const String patientVisitTimelineRoute = '/patient/visit-timeline';
  static const String patientHistoryRoute = '/patient/history';
  static const String patientPrescriptionsRoute = '/patient/prescriptions';
  static const String patientPaymentsRoute = '/patient/payments';
  static const String patientFamilyRoute = '/patient/family';
  static const String patientEnquiryRoute = '/patient/enquiry';
  static const String clinicMessagesRoute = '/messages';

  // Clinical Operations Routes
  static const String clinicalTimelineRoute = '/clinical-timeline';
  static const String chairsideQueueRoute = '/clinical-ops/queue';
  static const String labCasesRoute = '/clinical-ops/lab-cases';
  static const String sterilizationLogsRoute = '/clinical-ops/sterilization';
  static const String auditLogsRoute = '/clinical-ops/audit-logs';

  // Phase 2 Enterprise Routes
  static const String hqCommandRoute = '/hq-command';
  static const String referralsRoute = '/referrals';
  static const String supplyChainRoute = '/supply-chain';
  static const String membershipsRoute = '/memberships';
  static const String loyaltyWalletRoute = '/loyalty-wallet';
  static const String codingFeeBooksRoute = '/coding-fee-books';
  static const String teleDentistryRoute = '/tele-dentistry';
  static const String waitlistRoute = '/waitlist';
  static const String specialtyVitalsRoute = '/specialty-clinical';
  static const String flyingRosterRoute = '/flying-roster';
  static const String witteCopilotRoute = '/witte-copilot';
  static const String witteScannerRoute = '/witte-scanner';

  // Admin / Operations Routes
  static const String adminHomeScreen = '/admin';
  static const String adminDashboard = '/admin_dashboard';
  static const String hospitalsListRoute = '/admin_hospitals';
  static const String adminSettingsRoute = '/admin_settings';
  static const String adminPatientDetailRoute = '/admin_patient-detail';
  static const String inquiryScreen = '/admin_inquiries';
  static const String inquiryListManagement = '/admin_inquiry-management';
  static const String appointmentScreen = '/admin_appointments';
  static const String appointmentListManagement =
      '/admin_appointments-management';
  static const String patientScreen = '/admin_patients';
  static const String patientListManagement = '/admin_patients-management';
  static const String doctorScreen = '/admin_doctors';
  static const String doctorListManagement = '/admin_doctors-management';
  static const String staffScreen = '/admin_staffs';
  static const String staffListManagement = '/admin_staffs-management';
  static const String inventoryScreen = '/admin_inventory';
  static const String inventoryListManagement = '/admin_inventory-management';
  static const String pharmacyScreen = '/admin_pharmacy';
  static const String pharmacyListManagement = '/admin_pharmacy-management';
  static const String billings = '/billings';

  // Validation (matching App\Rules\StrongPassword on backend)
  static const int minPasswordLength = 6;
  static const int maxPasswordLength = 16;
  static const int maxNameLength = 50;
  static const String phoneRegex = r'^\+?[1-9]\d{1,14}$';

  static String? validateStrongPassword(String? password) {
    final value = password ?? '';
    if (value.length < minPasswordLength || value.length > maxPasswordLength) {
      return 'Password must be between 6 and 16 characters.';
    }
    final missing = <String>[];
    if (!RegExp('[A-Z]').hasMatch(value)) {
      missing.add('1 uppercase letter');
    }
    if (!RegExp('[0-9]').hasMatch(value)) {
      missing.add('1 number');
    }
    if (!RegExp(r'[^A-Za-z0-9\s]').hasMatch(value)) {
      missing.add('1 special character');
    }
    if (missing.isEmpty) return null;
    if (missing.length == 1) {
      return 'Password must contain at least ${missing[0]}.';
    }
    if (missing.length == 2) {
      return 'Password must contain at least ${missing[0]} and ${missing[1]}.';
    }
    return 'Password must contain at least ${missing[0]}, ${missing[1]}, and ${missing[2]}.';
  }

  /// Calculates full age in years from [dob] relative to today.
  static int calculateAgeFromDob(DateTime dob) {
    final now = DateTime.now();
    var age = now.year - dob.year;
    if (now.month < dob.month ||
        (now.month == dob.month && now.day < dob.day)) {
      age--;
    }
    return age < 0 ? 0 : age;
  }

  /// Validates that [value] contains exactly [length] numeric digits.
  static String? validateFixedDigits(
    String? value, {
    required int length,
    required String label,
  }) {
    final digits = (value ?? '').trim();
    if (!RegExp('^\\d{$length}\$').hasMatch(digits)) {
      return '$label must be exactly $length digits.';
    }
    return null;
  }

  /// Normalizes a staff category to canonical IDs (1..7) across branches using
  /// category name fallback when a secondary branch defines custom category IDs.
  static int? resolveStaffCategoryId(int? categoryId, String? categoryName) {
    final name = (categoryName ?? '').trim().toLowerCase();
    if (name.isNotEmpty) {
      if (name == 'admin' || name.contains('administrator')) {
        return staffCategoryAdmin;
      }
      if (name.contains('clinical') || name.contains('assistant')) {
        return staffCategoryClinicalAssistant;
      }
      if (name.contains('lab')) return staffCategoryLaboratory;
      if (name.contains('radio')) return staffCategoryRadiology;
      if (name.contains('pharma')) return staffCategoryPharmacist;
      if (name.contains('auditor')) return staffCategoryAuditor;
      if (name.contains('maid') || name.contains('support')) {
        return staffCategoryMaid;
      }
    }
    return categoryId;
  }

  // Healthcare Standards
  static const int maxFileUploadMB = 10;
  static const List<String> allowedImageTypes = ['jpg', 'jpeg', 'png', 'pdf'];
}
