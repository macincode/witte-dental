import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:witte_dental_pms/core/constants/app_constants.dart';
import 'package:witte_dental_pms/core/navigation/role_based_navigation.dart';
import 'package:witte_dental_pms/core/theme/app_theme.dart';
import 'package:witte_dental_pms/core/utils/treatment_formatter.dart';
import 'package:witte_dental_pms/features/auth/data/models/user_model.dart';

void main() {
  group('AppConstants.validateStrongPassword', () {
    test('rejects short or weak passwords matching backend StrongPassword', () {
      expect(AppConstants.validateStrongPassword('abc'), isNotNull);
      expect(AppConstants.validateStrongPassword('abcdef1!'), isNotNull);
      expect(AppConstants.validateStrongPassword('Abcdefgh!'), isNotNull);
      expect(AppConstants.validateStrongPassword('Abcdefg1'), isNotNull);
      expect(
        AppConstants.validateStrongPassword('TooLongPassword123!'),
        isNotNull,
      );
    });

    test('accepts compliant passwords', () {
      expect(AppConstants.validateStrongPassword('Witte@123'), isNull);
      expect(AppConstants.validateStrongPassword('Pass1!'), isNull);
    });
  });

  group('User.fromJson', () {
    test('parses staff_category_id, global_patient_id, and split names', () {
      final user = User.fromJson({
        'id': '42',
        'first_name': 'Priya',
        'surname': 'Sharma',
        'email': 'priya@witte.test',
        'phone': '9876543210',
        'role_id': 4,
        'staff_category_id': 5,
        'staff_category_name': 'Pharmacist',
        'hospital_id': '3',
        'global_patient_id': 'UHID-001',
      });

      expect(user.id, 42);
      expect(user.name, 'Priya Sharma');
      expect(user.roleId, AppConstants.roleIdStaff);
      expect(user.staffCategoryId, AppConstants.staffCategoryPharmacist);
      expect(user.staffCategoryName, 'Pharmacist');
      expect(user.hospitalId, 3);
      expect(user.globalPatientId, 'UHID-001');
    });
  });

  group('RoleBasedNavigation RBAC matrix', () {
    test('Super Admin only gets SaaS, Notifications, Audit Logs, Profile', () {
      final routes = RoleBasedNavigation.getNavigationItemsForUser(
        roleId: AppConstants.roleIdSuperAdmin,
      ).map((e) => e.route).toList();

      expect(routes, contains(AppConstants.superAdminDashboard));
      expect(routes, contains(AppConstants.superAdminNotifications));
      expect(routes, contains(AppConstants.auditLogsRoute));
      expect(routes, isNot(contains(AppConstants.patientScreen)));
      expect(routes, isNot(contains(AppConstants.pharmacyScreen)));
    });

    test('Doctor sees clinical & earnings modules, not Pharmacy or Staff', () {
      final routes = RoleBasedNavigation.getNavigationItemsForUser(
        roleId: AppConstants.roleIdDoctor,
      ).map((e) => e.route).toList();

      expect(routes, contains(AppConstants.doctorDashboard));
      expect(routes, contains(AppConstants.doctorAppointmentsRoute));
      expect(routes, contains(AppConstants.doctorEarningsRoute));
      expect(routes, contains(AppConstants.labCasesRoute));
      expect(routes, isNot(contains(AppConstants.staffScreen)));
      expect(routes, isNot(contains(AppConstants.pharmacyScreen)));
    });

    test('Staff RBAC scopes modules strictly by staff_category_id', () {
      final pharmacistRoutes = RoleBasedNavigation.getNavigationItemsForUser(
        roleId: AppConstants.roleIdStaff,
        staffCategoryId: AppConstants.staffCategoryPharmacist,
      ).map((e) => e.route).toList();
      expect(pharmacistRoutes, contains(AppConstants.pharmacyScreen));
      expect(pharmacistRoutes, contains(AppConstants.inventoryScreen));
      expect(pharmacistRoutes, isNot(contains(AppConstants.billings)));
      expect(pharmacistRoutes, isNot(contains(AppConstants.labCasesRoute)));

      final auditorRoutes = RoleBasedNavigation.getNavigationItemsForUser(
        roleId: AppConstants.roleIdStaff,
        staffCategoryId: AppConstants.staffCategoryAuditor,
      ).map((e) => e.route).toList();
      expect(auditorRoutes, contains(AppConstants.billings));
      expect(auditorRoutes, contains(AppConstants.auditLogsRoute));
      expect(auditorRoutes, isNot(contains(AppConstants.patientScreen)));
      expect(auditorRoutes, isNot(contains(AppConstants.pharmacyScreen)));

      final maidRoutes = RoleBasedNavigation.getNavigationItemsForUser(
        roleId: AppConstants.roleIdStaff,
        staffCategoryId: AppConstants.staffCategoryMaid,
      ).map((e) => e.route).toList();
      expect(
        maidRoutes,
        equals([
          AppConstants.staffDashboard,
          AppConstants.auditLogsRoute,
          AppConstants.profileSecurityRoute,
        ]),
      );
    });

    test('Patient sees portal features and read-only Lab Cases', () {
      final routes = RoleBasedNavigation.getNavigationItemsForUser(
        roleId: AppConstants.roleIdPatient,
      ).map((e) => e.route).toList();

      expect(routes, contains(AppConstants.patientDashboard));
      expect(routes, contains(AppConstants.patientAppointmentsRoute));
      expect(routes, contains(AppConstants.patientPrescriptionsRoute));
      expect(routes, contains(AppConstants.patientHistoryRoute));
      expect(routes, contains(AppConstants.patientPaymentsRoute));
      expect(routes, contains(AppConstants.patientFamilyRoute));
      expect(routes, contains(AppConstants.patientEnquiryRoute));
      expect(routes, contains(AppConstants.labCasesRoute));
      expect(routes, isNot(contains(AppConstants.sterilizationLogsRoute)));
      expect(routes, isNot(contains(AppConstants.billings)));
    });
  });

  group('Treatment and appointment formatters', () {
    test('parses JSON patient_treatment into readable text', () {
      final summary = formatTreatmentSummary({
        'treatment_name': null,
        'patient_treatment': '{"type":"general","problem":{"id":1,"name":"Dental Caries"},"items":[{"name":"Root Canal Treatment"}],"itemsPr":[{"mname":"Rotary Endodontic Method"}],"discountPrice":2000}',
      });
      expect(
        summary,
        'Root Canal Treatment • Rotary Endodontic Method (Dental Caries) • ₹2000',
      );
    });

    test(
      'formats doctor name without duplicating Dr. prefix and cleans date',
      () {
        expect(formatDoctorName('Dr. John Smith'), 'Dr. John Smith');
        expect(formatDoctorName('Priya'), 'Dr. Priya');
        expect(formatAppointmentDate('2026-12-02 10:10:00'), '2026-12-02');
      },
    );

    test('strips HTML tags and extracts headings/bullets for AI Summary', () {
      const html =
          '<h3>Clinical Overview</h3><p>Patient stable &amp; recovering.</p><ul><li>Amoxicillin <strong>500mg</strong></li></ul>';
      final plain = stripHtmlSummary(html);
      expect(plain.contains('<'), isFalse);
      expect(plain.contains('&amp;'), isFalse);
      expect(plain, contains('Patient stable & recovering.'));

      final blocks = parseSummaryBlocks(html);
      expect(
        blocks.any((b) => b.isHeading && b.text == 'Clinical Overview'),
        isTrue,
      );
      expect(
        blocks.any((b) => b.isBullet && b.text == 'Amoxicillin 500mg'),
        isTrue,
      );
    });
  });

  group('Hospital Light and Dark AppTheme', () {
    test('defines high-contrast light and dark surfaces and onPrimary ink', () {
      expect(AppTheme.lightTheme.brightness, Brightness.light);
      expect(AppTheme.darkTheme.brightness, Brightness.dark);
      expect(AppTheme.lightTheme.colorScheme.onPrimary, Colors.white);
      expect(AppTheme.darkTheme.colorScheme.onPrimary, Colors.white);
      expect(AppTheme.statusColor('Next'), AppTheme.primaryColor);
      expect(AppTheme.statusColor('Completed'), AppTheme.successColor);
    });
  });
}
